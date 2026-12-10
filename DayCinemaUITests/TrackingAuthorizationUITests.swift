import XCTest

@MainActor
final class TrackingAuthorizationUITests: XCTestCase {
    func testKoreanTrackingDenialKeepsDiaryUsable() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["DAYCINEMA_VERIFY_ATT"] == "1",
            "Opt-in native ATT and Google test banner check; run on a fresh isolated simulator.")
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launchEnvironment["DAYCINEMA_TEST_ADS"] = "1"
        app.launch()
        defer { app.terminate() }
        // Google's official sample app can show its UMP pre-prompt before the native ATT alert.
        let consentContinue = app.buttons["Continue"].firstMatch
        if consentContinue.waitForExistence(timeout: 20) {
            capture(app, "ATT-Sample-UMP-Preprompt")
            consentContinue.tap()
        }
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let trackingAlert = springboard.alerts.firstMatch
        XCTAssertTrue(trackingAlert.waitForExistence(timeout: 45))
        capture(app, "ATT-Korean-Native-Prompt", system: true)
        let purpose = "동의하시면 광고 식별자를 사용해 맞춤형 광고를 제공하고 광고 효과를 측정합니다. 추적을 허용하지 않아도 앱을 이용할 수 있어요."
        XCTAssertTrue(trackingAlert.staticTexts[purpose].exists)
        let deny = trackingAlert.buttons.matching(NSPredicate(
            format: "label CONTAINS %@ OR label CONTAINS %@", "금지", "Not to Track")).firstMatch
        XCTAssertTrue(deny.exists)
        deny.tap()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 10))
        capture(app, "ATT-Denied-Welcome")
        app.buttons["welcome-start"].tap()
        let newDiary = app.buttons["new-diary"]
        XCTAssertTrue(newDiary.waitForExistence(timeout: 10))
        let banner = app.descendants(matching: .any).matching(identifier: "archive-ad-banner").firstMatch
        let hasBanner = banner.waitForExistence(timeout: 20)
        print("ATT_QA testBannerExistsAfterDenial=\(hasBanner)")
        if hasBanner {
            let visible = NSPredicate { _, _ in
                banner.frame.height == 0 || banner.frame.maxY <= app.windows.firstMatch.frame.maxY
            }
            expectation(for: visible, evaluatedWith: nil)
            waitForExpectations(timeout: 10)
        }
        XCTAssertTrue(newDiary.isHittable)
        capture(app, "ATT-Denied-Archive")
        newDiary.tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 10))
        capture(app, "ATT-Denied-Entry")
        app.navigationBars.buttons["닫기"].tap()
        XCTAssertTrue(app.alerts.buttons["저장하지 않고 나가기"].waitForExistence(timeout: 5))
        app.alerts.buttons["저장하지 않고 나가기"].tap()
        XCTAssertTrue(newDiary.waitForExistence(timeout: 5))
        app.navigationBars.buttons["설정"].tap()
        XCTAssertTrue(app.navigationBars["설정"].waitForExistence(timeout: 5))
        capture(app, "ATT-Denied-Settings")
    }

    private func capture(_ app: XCUIApplication, _ name: String, system: Bool = false) {
        let screenshot = XCTAttachment(screenshot: system ? XCUIScreen.main.screenshot() : app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let target = system ? XCUIApplication(bundleIdentifier: "com.apple.springboard") : app
        let hierarchy = XCTAttachment(string: target.debugDescription)
        hierarchy.name = name + "-Hierarchy"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
    }
}
