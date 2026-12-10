import StoreKitTest
import XCTest

@MainActor
final class AdRemovalUITests: XCTestCase {
    private var session: SKTestSession!
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["DAYCINEMA_VERIFY_PURCHASES"] == "1",
            "Opt-in integration check: uses only Xcode's local StoreKit configuration.")
        continueAfterFailure = false
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "DayCinema", withExtension: "storekit"))
        session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
    }

    override func tearDownWithError() throws {
        app?.terminate()
        session?.clearTransactions()
        session?.resetToDefaultState()
        session = nil
        app = nil
    }

    func testPurchaseRelaunchAndRestore() throws {
        launchSettings()
        let purchase = app.buttons["purchase-ad-removal"]
        waitForEnabled(purchase)
        XCTAssertTrue(purchase.label.contains("1.99"))
        capture("Purchase-Available")
        purchase.tap()
        let purchased = app.descendants(matching: .any).matching(identifier: "ad-removal-purchased").firstMatch
        XCTAssertTrue(purchased.waitForExistence(timeout: 15))
        XCTAssertFalse(purchase.exists)
        capture("Purchase-Completed")
        app.terminate()
        app.launch()
        openSettings()
        reveal(purchased)
        XCTAssertTrue(purchased.waitForExistence(timeout: 10))
        capture("Purchase-Restored-On-Relaunch")
        let restore = app.buttons["restore-ad-removal"]
        reveal(restore)
        restore.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10))
        capture("Purchase-Explicit-Restore")
        XCTAssertTrue(app.alerts.staticTexts["Your ad removal purchase has been restored."].exists)
        app.alerts.buttons.firstMatch.tap()
        XCTAssertTrue(purchased.exists)
    }

    func testCancelPurchaseKeepsFreeAccess() throws {
        session.disableDialogs = false
        launchSettings()
        let purchase = app.buttons["purchase-ad-removal"]
        waitForEnabled(purchase)
        capture("Purchase-Before-Cancel")
        purchase.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let cancelLabels = NSPredicate(format: "label IN %@", ["Cancel", "Close", "취소", "닫기"])
        let appCancel = app.buttons.matching(cancelLabels).firstMatch
        let systemCancel = springboard.buttons.matching(cancelLabels).firstMatch
        let presented = NSPredicate { _, _ in appCancel.exists || systemCancel.exists }
        expectation(for: presented, evaluatedWith: nil)
        waitForExpectations(timeout: 15)
        capture("Purchase-Local-StoreKit-Dialog")
        print("STOREKIT_QA buttons=\(app.buttons.allElementsBoundByIndex.map { $0.label })")
        let cancel = appCancel.exists ? appCancel : systemCancel
        XCTAssertTrue(cancel.exists)
        cancel.tap()
        waitForEnabled(purchase)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "ad-removal-purchased").firstMatch.exists)
        XCTAssertTrue(session.allTransactions().isEmpty)
        capture("Purchase-Cancelled")
    }

    func testUnavailableProductCanRetry() async throws {
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        launchSettings()
        let purchase = app.buttons["purchase-ad-removal"]
        let retry = app.buttons["retry-ad-removal"]
        reveal(retry)
        XCTAssertTrue(retry.waitForExistence(timeout: 10))
        XCTAssertFalse(purchase.isEnabled)
        capture("Purchase-Product-Unavailable")
        try await session.setSimulatedError(nil, forAPI: .loadProducts)
        retry.tap()
        waitForEnabled(purchase)
        capture("Purchase-Product-Retry-Success")
    }

    private func launchSettings() {
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        app.buttons["welcome-start"].tap()
        openSettings()
    }

    private func openSettings() {
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 10))
        app.navigationBars.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        reveal(app.buttons["restore-ad-removal"])
    }

    private func reveal(_ element: XCUIElement) {
        for _ in 0..<5 {
            if element.exists && element.isHittable { return }
            app.swipeUp()
        }
    }

    private func waitForEnabled(_ element: XCUIElement) {
        reveal(element)
        XCTAssertTrue(element.waitForExistence(timeout: 10))
        let ready = NSPredicate { _, _ in element.isEnabled }
        expectation(for: ready, evaluatedWith: nil)
        waitForExpectations(timeout: 15)
    }

    private func capture(_ name: String) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let hierarchy = XCTAttachment(string: app.debugDescription)
        hierarchy.name = name + "-Hierarchy"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
    }
}
