import XCTest

final class StoreScreenshotTests: XCTestCase {
    func testCaptureKoreanStoreScreens() throws {
        captureStoreScreens(language: "ko", locale: "ko_KR")
    }

    func testCaptureEnglishStoreScreens() throws {
        captureStoreScreens(language: "en", locale: "en_US")
    }

    private func captureStoreScreens(language: String, locale: String) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()

        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 20))
        capture("01-welcome")
        app.buttons["welcome-start"].tap()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 10))
        capture("02-calendar")

        app.buttons["new-diary"].tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 10))
        capture("03-diary")
        app.buttons["scene-card-0"].tap()
        XCTAssertTrue(app.buttons["scene-method-photo"].waitForExistence(timeout: 10))
        app.buttons["scene-method-photo"].tap()
        XCTAssertTrue(app.textFields["scene-title"].waitForExistence(timeout: 10))
        capture("04-scene")
        let record = app.buttons["narration-record"]
        for _ in 0..<8 {
            if record.isHittable { break }
            app.scrollViews["scene-editor-scroll"].swipeUp()
        }
        XCTAssertTrue(record.isHittable)
        capture("05-narration")
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
