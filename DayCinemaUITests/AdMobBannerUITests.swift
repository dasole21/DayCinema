import XCTest

@MainActor
final class AdMobBannerUITests: XCTestCase {
    func testArchiveBannerLayoutAndNavigationWithTestAds() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["DAYCINEMA_VERIFY_ADS"] == "1",
            "Opt-in integration check: requires network access to Google's test advertising services.")
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launchEnvironment["DAYCINEMA_TEST_ADS"] = "1"
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        defer {
            app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 20))
        capture(app, "Ads-Welcome")
        app.buttons["welcome-start"].tap()
        let newDiary = app.buttons["new-diary"]
        XCTAssertTrue(newDiary.waitForExistence(timeout: 10))
        let banner = app.descendants(matching: .any).matching(identifier: "archive-ad-banner").firstMatch
        let bannerAppeared = banner.waitForExistence(timeout: 20)
        print("ADMOB_QA bannerAppeared=\(bannerAppeared)")
        if bannerAppeared {
            print("ADMOB_QA bannerFrame=\(banner.frame)")
            let visibleBanner = NSPredicate { _, _ in
                banner.frame.height == 0 || banner.frame.maxY <= app.windows.firstMatch.frame.maxY
            }
            expectation(for: visibleBanner, evaluatedWith: nil)
            waitForExpectations(timeout: 10)
        }
        assertUnobstructedEntryButton(newDiary, banner: banner, in: app)
        capture(app, "Ads-Archive-Portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(newDiary.waitForExistence(timeout: 5))
        let landscape = NSPredicate { _, _ in
            let window = app.windows.firstMatch.frame
            return window.width > window.height
        }
        expectation(for: landscape, evaluatedWith: nil)
        waitForExpectations(timeout: 10)
        assertUnobstructedEntryButton(newDiary, banner: banner, in: app)
        capture(app, "Ads-Archive-Landscape")
        newDiary.tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 10))
        capture(app, "Ads-Entry-Opens")
        app.navigationBars.buttons["Close"].tap()
        let leave = app.alerts.buttons["Leave without saving"]
        XCTAssertTrue(leave.waitForExistence(timeout: 5))
        leave.tap()
        XCTAssertTrue(newDiary.waitForExistence(timeout: 5))
        capture(app, "Ads-Archive-After-Entry")
        app.navigationBars.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        capture(app, "Ads-Settings")
        app.navigationBars["Settings"].buttons["Done"].tap()
        XCTAssertTrue(newDiary.waitForExistence(timeout: 5))
    }

    private func assertUnobstructedEntryButton(_ button: XCUIElement, banner: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(button.isHittable)
        if banner.exists && banner.frame.height > 0 {
            XCTAssertGreaterThanOrEqual(banner.frame.minY, button.frame.maxY + 8)
            XCTAssertLessThanOrEqual(banner.frame.maxY, app.windows.firstMatch.frame.maxY)
        }
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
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
