import XCTest

@MainActor
final class DayCinemaFlowTests: XCTestCase {
    func testVideoExportContinuesAfterClosingTheater() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 20))
        app.buttons["welcome-start"].tap()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 10))
        app.buttons["new-diary"].tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 10))
        app.buttons["scene-card-0"].tap()
        app.buttons["scene-method-photo"].tap()
        let title = app.textFields["scene-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.tap()
        title.typeText("Export test")
        app.navigationBars.buttons["적용"].tap()
        let preview = app.buttons["상영 미리보기"]
        reveal(preview, in: app)
        preview.tap()
        let export = app.buttons["theater-export"]
        XCTAssertTrue(export.waitForExistence(timeout: 10))
        export.tap()
        app.buttons["theater-close"].tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 10))
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        XCTAssertTrue(app.staticTexts["사진 보관함에 영상을 저장했어요."].waitForExistence(timeout: 30))
    }

    func testSceneCardsKeepEqualHeightAndReuseEmptyScene() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        app.buttons["welcome-start"].tap()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 10))
        app.buttons["new-diary"].tap()
        XCTAssertTrue(app.buttons["장면 추가"].waitForExistence(timeout: 10))
        app.buttons["장면 추가"].tap()
        XCTAssertTrue(app.buttons["scene-method-character"].waitForExistence(timeout: 10))
        #if targetEnvironment(simulator)
        XCTAssertFalse(app.buttons["scene-method-character"].isEnabled)
        #endif
        app.buttons["scene-method-photo"].tap()
        let firstTitle = app.textFields["scene-title"]
        XCTAssertTrue(firstTitle.waitForExistence(timeout: 10))
        firstTitle.tap()
        firstTitle.typeText("First scene")
        app.navigationBars.buttons["적용"].tap()
        let first = app.buttons["scene-card-0"]
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["scene-card-1"].exists)
        app.buttons["장면 추가"].tap()
        XCTAssertTrue(app.buttons["scene-method-photo"].waitForExistence(timeout: 10))
        app.navigationBars.buttons["적용"].tap()
        let second = app.buttons["scene-card-1"]
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        XCTAssertTrue(second.exists)
        XCTAssertEqual(first.frame.height, second.frame.height, accuracy: 1)
        app.buttons["장면 추가"].tap()
        XCTAssertTrue(app.buttons["scene-method-photo"].waitForExistence(timeout: 10))
        app.buttons["scene-method-photo"].tap()
        let title = app.textFields["scene-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.tap()
        title.typeText("Second scene")
        app.navigationBars.buttons["적용"].tap()
        XCTAssertTrue(app.buttons["scene-card-1"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["scene-card-2"].exists)
        app.buttons["장면 추가"].tap()
        XCTAssertTrue(app.buttons["scene-method-photo"].waitForExistence(timeout: 10))
        app.navigationBars.buttons["적용"].tap()
        XCTAssertTrue(app.buttons["scene-card-2"].waitForExistence(timeout: 10))
    }
    func testSceneModeSwitchShowsRelevantFields() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        app.buttons["welcome-start"].tap()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 10))
        app.buttons["new-diary"].tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 10))
        app.buttons["scene-card-0"].tap()
        let character = app.buttons["scene-method-character"]
        XCTAssertTrue(character.waitForExistence(timeout: 10))
        guard character.isEnabled else {
            throw XCTSkip("Character mode is unavailable on this device.")
        }
        character.tap()
        XCTAssertTrue(app.textFields["scene-background"].waitForExistence(timeout: 5))
        app.buttons["scene-choose-character"].tap()
        XCTAssertTrue(app.buttons["cast-choose-default"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["취소"].tap()
        XCTAssertTrue(app.buttons["generate-scene-image"].exists)
        XCTAssertFalse(app.buttons["upload-photo"].exists)
        let caption = app.descendants(matching: .any).matching(identifier: "scene-caption").firstMatch
        XCTAssertTrue(caption.exists)
        XCTAssertLessThan(app.buttons["generate-scene-image"].frame.minY, caption.frame.minY)
        app.buttons["scene-method-photo"].tap()
        XCTAssertFalse(app.textFields["scene-background"].exists)
        XCTAssertFalse(app.buttons["generate-scene-image"].exists)
        XCTAssertTrue(app.buttons["upload-photo"].exists)
        XCTAssertLessThan(app.textFields["scene-title"].frame.minY, app.buttons["upload-photo"].frame.minY)
        XCTAssertLessThan(app.buttons["upload-photo"].frame.minY, caption.frame.minY)
        XCTAssertLessThan(caption.frame.minY, app.buttons["narration-record"].frame.minY)
        character.tap()
        XCTAssertTrue(app.textFields["scene-background"].waitForExistence(timeout: 5))
    }

    func testScenePhotoMethodShowsOnlyRelevantFields() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        app.buttons["welcome-start"].tap()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 10))
        app.buttons["new-diary"].tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 10))
        app.buttons["scene-card-0"].tap()
        let photo = app.buttons["scene-method-photo"]
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        XCTAssertFalse(app.textFields["scene-title"].exists)
        photo.tap()
        XCTAssertTrue(app.textFields["scene-title"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["scene-background"].exists)
        XCTAssertFalse(app.buttons["generate-scene-image"].exists)
        XCTAssertTrue(app.buttons["upload-photo"].exists)
    }

    func testDiaryCardsExitConfirmationPersistenceAndSinglePhotoSlot() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        capture(app, "01-Welcome")
        app.buttons["welcome-start"].tap()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 5))
        capture(app, "02-Home")
        app.buttons["new-diary"].tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 5))
        capture(app, "03-Horizontal-Scene-Cards")
        app.buttons["scene-card-0"].tap()
        app.buttons["scene-method-photo"].tap()
        let title = app.textFields["scene-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        reveal(title, in: app)
        title.tap()
        title.typeText("Morning walk")
        capture(app, "04-Scene-Editor")
        app.navigationBars.buttons["적용"].tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["01  Morning walk"].exists)
        app.scrollViews["scene-carousel"].swipeLeft()
        capture(app, "05-Scrolled-Cards")
        let diaryTitle = app.textFields["diary-title"]
        reveal(diaryTitle, in: app)
        diaryTitle.tap()
        diaryTitle.typeText("A day to remember")
        app.navigationBars.buttons["닫기"].tap()
        XCTAssertTrue(app.alerts["작성을 그만하고 나갈까요?"].waitForExistence(timeout: 5))
        capture(app, "06-Exit-Confirmation")
        app.alerts.buttons["계속 작성"].tap()
        XCTAssertTrue(diaryTitle.exists)
        app.navigationBars.buttons["닫기"].tap()
        app.alerts.buttons["나가기"].tap()
        XCTAssertTrue(app.staticTexts["A day to remember"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["A day to remember"].waitForExistence(timeout: 10))
        capture(app, "07-Restored-Draft")
        app.buttons["setup-character"].tap()
        XCTAssertTrue(app.navigationBars["나의 주인공"].waitForExistence(timeout: 5))
        let reference = app.descendants(matching: .any).matching(identifier: "reference-front").firstMatch
        reveal(reference, in: app)
        XCTAssertTrue(app.staticTexts["참고 사진 한 장"].exists)
        XCTAssertTrue(reference.isHittable)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "reference-side").firstMatch.exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "reference-standing").firstMatch.exists)
        capture(app, "08-Single-Reference-Photo")
        app.navigationBars.buttons["닫기"].tap()
        XCTAssertTrue(app.alerts["주인공 만들기를 나갈까요?"].waitForExistence(timeout: 5))
        app.alerts.buttons["나가기"].tap()
    }

    func testDayEntrySceneFirstOrderAndReflectionPersistence() throws {
        continueAfterFailure = false
        for (language, locale, close, apply, happy, textComplete) in [
            ("ko", "ko_KR", "닫기", "적용", "행복", "글로만 기록 완료"),
            ("en", "en_US", "Close", "Apply", "Happy", "Finish as a text entry")
        ] {
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
            app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
            app.launch()
            XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
            app.buttons["welcome-start"].tap()
            app.buttons["new-diary"].tap()
            let date = app.descendants(matching: .any).matching(identifier: "diary-date").firstMatch
            let card = app.buttons["scene-card-0"]
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            XCTAssertTrue(date.isHittable)
            XCTAssertTrue(card.isHittable)
            XCTAssertLessThanOrEqual(date.frame.maxY, card.frame.minY)
            let originalDate = date.buttons.firstMatch.value as? String ?? date.value as? String ?? date.label
            XCTAssertFalse(originalDate.isEmpty)
            capture(app, "DayEntry-\(language)-Scenes-Top")
            let review = app.buttons["review-diary"]
            for _ in 0..<4 {
                if review.frame.minY > app.navigationBars.allElementsBoundByIndex.map({ $0.frame.maxY }).max() ?? 0,
                    review.frame.maxY < app.windows.firstMatch.frame.maxY - 20 { break }
                app.scrollViews["diary-editor-scroll"].swipeUp()
            }
            XCTAssertFalse(review.isEnabled)
            capture(app, "DayEntry-\(language)-Empty-Reflection")
            app.navigationBars.buttons[close].tap()
            let leave = language == "ko" ? "저장하지 않고 나가기" : "Leave without saving"
            let keepWriting = language == "ko" ? "계속 작성" : "Keep writing"
            let exitBody = language == "ko" ? "나가면 작성한 내용이 저장되지 않아요." : "If you leave, your entry won't be saved."
            XCTAssertTrue(app.alerts.buttons[leave].waitForExistence(timeout: 5))
            XCTAssertTrue(app.alerts.staticTexts[exitBody].exists)
            capture(app, "DayEntry-\(language)-Translated-Exit")
            app.alerts.buttons[keepWriting].tap()
            XCTAssertFalse(app.buttons["diary-character"].exists)
            card.tap()
            app.buttons["scene-method-photo"].tap()
            let sceneTitle = app.textFields["scene-title"]
            XCTAssertTrue(sceneTitle.waitForExistence(timeout: 5))
            let generate = app.buttons["generate-scene-image"]
            if generate.exists { XCTAssertFalse(generate.isEnabled) }
            sceneTitle.tap()
            sceneTitle.typeText("Morning \(language)")
            app.navigationBars.buttons[apply].tap()
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            let summary = app.textFields["diary-summary"].exists
                ? app.textFields["diary-summary"] : app.textViews["diary-summary"]
            let title = app.textFields["diary-title"]
            let mood = app.descendants(matching: .any).matching(identifier: "diary-mood").firstMatch
            reveal(title, in: app)
            XCTAssertTrue(review.isEnabled)
            XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "diary-summary-help").firstMatch.exists)
            XCTAssertLessThan(title.frame.maxY, summary.frame.minY)
            XCTAssertLessThan(summary.frame.maxY, mood.frame.minY)
            capture(app, "DayEntry-\(language)-Reflection")
            let summaryText = "A quiet walk and a warm meal. \(language)"
            let titleText = language == "ko" ? "" : "Reflection \(language)"
            revealDiaryControlAboveKeyboard(summary, in: app)
            summary.tap()
            summary.typeText(summaryText)
            let selectedMood = app.buttons[happy]
            revealDiaryControlAboveKeyboard(selectedMood, in: app)
            selectedMood.tap()
            XCTAssertTrue(selectedMood.isSelected)
            if !titleText.isEmpty {
                revealDiaryControlAboveKeyboard(title, in: app)
                title.tap()
                title.typeText(titleText + "\n")
            }
            revealDiaryControlAboveKeyboard(review, in: app)
            review.tap()
            let complete = app.buttons["complete-diary"]
            for _ in 0..<6 {
                if complete.isHittable { break }
                app.scrollViews.firstMatch.swipeUp()
            }
            XCTAssertEqual(complete.label, textComplete)
            complete.tap()
            XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 5))
            app.terminate()
            app.launch()
            XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 15))
            let record = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "archive-record-")).firstMatch
            archiveReveal(record, in: app)
            for _ in 0..<4 {
                if record.frame.midY < app.buttons["new-diary"].frame.minY - 20 { break }
                app.scrollViews["archive-scroll"].swipeUp()
            }
            XCTAssertTrue(app.staticTexts[summaryText].exists)
            capture(app, "DayEntry-\(language)-Library-Stored")
            record.tap()
            XCTAssertTrue(card.waitForExistence(timeout: 5), app.debugDescription)
            XCTAssertEqual(date.buttons.firstMatch.value as? String ?? date.value as? String ?? date.label, originalDate)
            reveal(title, in: app)
            XCTAssertEqual(title.value as? String, titleText.isEmpty ? title.placeholderValue : titleText)
            XCTAssertEqual(summary.value as? String, summaryText)
            XCTAssertTrue(selectedMood.isSelected)
            XCTAssertTrue(card.label.contains("Morning \(language)"))
            app.terminate()
        }
    }

    private func revealDiaryControlAboveKeyboard(_ element: XCUIElement, in app: XCUIApplication) {
        let scroll = app.scrollViews["diary-editor-scroll"]
        let window = app.windows.firstMatch
        for _ in 0..<6 {
            if element.isHittable { return }
            let navigationBottom = app.navigationBars.allElementsBoundByIndex.map { $0.frame.maxY }.max() ?? scroll.frame.minY
            let top = max(scroll.frame.minY, navigationBottom) + 20
            // Keyboard.frame에는 위쪽 예측 입력 도구 막대가 포함되지 않는다.
            let assistant = app.otherElements["SystemInputAssistantView"].firstMatch
            let keyboardTop = app.keyboards.firstMatch.exists
                ? min(app.keyboards.firstMatch.frame.minY, assistant.exists ? assistant.frame.minY : app.keyboards.firstMatch.frame.minY)
                : scroll.frame.maxY
            let bottom = min(scroll.frame.maxY, keyboardTop) - 20
            let scrollDown = element.frame.maxY < top
            let start = window.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: scroll.frame.midX, dy: scrollDown ? top + 20 : bottom - 20))
            let end = window.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: scroll.frame.midX, dy: scrollDown ? bottom - 20 : top + 20))
            // 키보드가 스크롤 뷰 일부를 덮으므로 실제로 보이는 콘텐츠 영역에서 드래그한다.
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        }
        XCTAssertTrue(element.isHittable, app.debugDescription)
    }

    func testLongPressDragReordersSceneCards() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        app.buttons["welcome-start"].tap()
        app.buttons["new-diary"].tap()
        let first = app.buttons["scene-card-0"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        let originalID = try XCTUnwrap(first.value as? String)
        let carousel = app.scrollViews["scene-carousel"]
        capture(app, "Drag-Before")
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(
                forDuration: 1, thenDragTo: carousel.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.5)),
                withVelocity: .slow, thenHoldForDuration: 1)
        let changed = NSPredicate { _, _ in
            (app.buttons["scene-card-0"].value as? String) != originalID
        }
        expectation(for: changed, evaluatedWith: nil)
        waitForExpectations(timeout: 8)
        capture(app, "Drag-After")
        XCTAssertNotEqual(app.buttons["scene-card-0"].value as? String, originalID)
    }

    func testUploadedImagesPlayWithoutAI() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        app.buttons["welcome-start"].tap()
        prepareUploadedDiary(in: app)
        let preview = app.buttons["상영 미리보기"]
        reveal(preview, in: app)
        preview.tap()
        XCTAssertTrue(app.buttons["theater-play-pause"].waitForExistence(timeout: 10))
        capture(app, "Theater-Uploaded-Images")
        let pause = app.buttons["theater-play-pause"]
        pause.tap()
        XCTAssertEqual(pause.label, "재생")
        XCTAssertTrue(app.staticTexts["A small scene from today."].exists)
        XCUIDevice.shared.orientation = .landscapeLeft
        waitForTheaterOrientation(app, landscape: true, playButton: pause)
        XCTAssertTrue(app.staticTexts["A small scene from today."].exists)
        assertTheaterAlignment(app)
        captureScreen("Theater-Landscape-Paused")
        XCUIDevice.shared.orientation = .portrait
        waitForTheaterOrientation(app, landscape: false, playButton: pause)
        assertTheaterAlignment(app)
        captureScreen("Theater-Portrait-Paused")
        pause.tap()
        XCTAssertTrue(app.staticTexts["오늘도, 한 편의 이야기."].waitForExistence(timeout: 15))
        capture(app, "Theater-Ending")
    }

    func testSceneNarrationControlsWithoutCharacterOrImage() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        app.buttons["welcome-start"].tap()
        app.buttons["new-diary"].tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 5))
        app.buttons["scene-card-0"].tap()
        app.buttons["scene-method-photo"].tap()
        let record = app.buttons["narration-record"]
        reveal(record, in: app)
        XCTAssertTrue(record.isEnabled)
        XCTAssertTrue(app.staticTexts["이 장면에 목소리를 남겨요"].exists)
        capture(app, "Scene-Narration-Controls")
        // 실제 마이크 수음은 이 UI 테스트에서 시작하지 않는다.
        app.navigationBars.buttons["적용"].tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 5))
    }

    func testCompletionReviewEditsSceneAndCompletesTextOnlyDiary() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        app.buttons["welcome-start"].tap()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 5))
        app.buttons["new-diary"].tap()
        let review = app.buttons["review-diary"]
        reveal(review, in: app)
        review.tap()
        XCTAssertTrue(app.navigationBars["상영 준비 확인"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1개 중 0개 장면 상영"].exists, app.debugDescription)
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "readiness-summary").firstMatch.exists)
        XCTAssertTrue(app.buttons["readiness-scene-1"].exists)
        capture(app, "Completion-Review-Text-Only")
        app.buttons["readiness-scene-1"].tap()
        if app.buttons["scene-method-photo"].exists {
            app.buttons["scene-method-photo"].tap()
        }
        XCTAssertTrue(app.textFields["scene-title"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.navigationBars["상영 준비 확인"].exists)
        capture(app, "Completion-Review-Scene-Editor")
        app.navigationBars.buttons["적용"].tap()
        XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 5))
        reveal(review, in: app)
        review.tap()
        XCTAssertTrue(app.navigationBars["상영 준비 확인"].waitForExistence(timeout: 5))
        let complete = app.buttons["complete-diary"]
        for _ in 0..<6 {
            if complete.isHittable { break }
            app.scrollViews.firstMatch.swipeUp()
        }
        XCTAssertTrue(complete.isHittable, app.debugDescription)
        XCTAssertEqual(complete.label, "글로만 기록 완료")
        capture(app, "Completion-Review-Confirm")
        complete.tap()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.staticTexts["나의 기록"].exists, app.debugDescription)
        XCTAssertFalse(app.navigationBars["상영 준비 확인"].exists)
        capture(app, "Completion-Review-Home")
    }

    func testSingleCharacterReferencePhotoCanBeSelected() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        app.buttons["welcome-start"].tap()
        XCTAssertTrue(app.buttons["setup-character"].waitForExistence(timeout: 5))
        app.buttons["setup-character"].tap()
        XCTAssertTrue(app.navigationBars["나의 주인공"].waitForExistence(timeout: 5))
        let slot = app.descendants(matching: .any).matching(identifier: "reference-front").firstMatch
        reveal(slot, in: app)
        XCTAssertTrue(app.staticTexts["참고 사진 한 장"].exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "reference-side").firstMatch.exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "reference-standing").firstMatch.exists)
        capture(app, "Single-Reference-Empty")
        let select = app.buttons
            .matching(NSPredicate(format: "identifier == %@ AND label == %@", "reference-front", "사진 선택")).firstMatch
        XCTAssertTrue(select.isHittable, app.debugDescription)
        select.tap()
        let photo = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 10), app.debugDescription)
        capture(app, "Single-Reference-Photo-Picker")
        photo.tap()
        let remove = app.buttons
            .matching(NSPredicate(format: "identifier == %@ AND label == %@", "reference-front", "제거")).firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 10), app.debugDescription)
        capture(app, "Single-Reference-Selected")
        app.navigationBars.buttons["닫기"].tap()
        XCTAssertTrue(app.alerts["주인공 만들기를 나갈까요?"].waitForExistence(timeout: 5))
        app.alerts.buttons["나가기"].tap()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 5))
    }

    func testSplashRoutesFirstLaunchToWelcomeAndReturningLaunchToHome() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        // XCUI는 앱이 idle 상태가 된 후 launch를 반환하므로 짧은 인트로의 캡처는 별도 simctl 캡처로 확인한다.
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertFalse(app.buttons["new-diary"].exists)
        capture(app, "Splash-First-Launch-Welcome")
        app.buttons["welcome-start"].tap()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 5), app.debugDescription)
        capture(app, "Splash-After-Welcome-Home")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertFalse(app.buttons["welcome-start"].exists)
        XCTAssertFalse(app.buttons["startup-retry"].exists)
        capture(app, "Splash-Returning-Launch-Home")
    }

    func testCalendarArchiveCreatesSelectedDayRecordAndBrowsesYear() throws {
        continueAfterFailure = false
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        let now = Date()
        let components = calendar.dateComponents([.year, .month, .day], from: now)
        let year = try XCTUnwrap(components.year)
        let month = try XCTUnwrap(components.month)
        let today = try XCTUnwrap(components.day)
        let target = today > 1 ? today - 1 : 2
        let monthID = String(format: "%04d-%02d", year, month)
        let targetID = String(format: "%@-%02d", monthID, target)
        let todayID = String(format: "%@-%02d", monthID, today)
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        app.buttons["welcome-start"].tap()
        XCTAssertTrue(app.buttons["archive-day-\(todayID)"].waitForExistence(timeout: 5))
        capture(app, "Archive-Monthly-Empty")
        let day = app.buttons["archive-day-\(targetID)"]
        XCTAssertTrue(day.label.hasSuffix("0편"), day.label)
        day.tap()
        XCTAssertTrue(day.isSelected)
        XCTAssertEqual(
            XCTWaiter.wait(
                for: [
                    XCTNSPredicateExpectation(
                        predicate: NSPredicate(format: "isEnabled == true"), object: app.buttons["new-diary"])
                ], timeout: 5), .completed)
        app.buttons["new-diary"].tap()
        let title = app.textFields["diary-title"]
        reveal(title, in: app)
        title.tap()
        title.typeText("Calendar selected day")
        app.navigationBars.buttons["닫기"].tap()
        XCTAssertTrue(app.alerts["작성을 그만하고 나갈까요?"].waitForExistence(timeout: 5))
        app.alerts.buttons["나가기"].tap()
        XCTAssertTrue(app.buttons["archive-day-\(targetID)"].waitForExistence(timeout: 5))
        XCTAssertTrue(day.label.hasSuffix("1편"), day.label)
        archiveReveal(app.staticTexts["Calendar selected day"], in: app)
        capture(app, "Archive-Monthly-Selected-Record")
        archiveReveal(app.buttons["archive-day-\(todayID)"], in: app, upward: false)
        app.buttons["archive-day-\(todayID)"].tap()
        XCTAssertFalse(app.staticTexts["Calendar selected day"].exists)
        day.tap()
        archiveReveal(app.staticTexts["Calendar selected day"], in: app)
        archiveReveal(app.buttons["archive-previous-month"], in: app, upward: false)
        let previousDate = try XCTUnwrap(calendar.date(byAdding: .month, value: -1, to: now))
        let previousComponents = calendar.dateComponents([.year, .month], from: previousDate)
        let previousMonthID = String(
            format: "%04d-%02d", try XCTUnwrap(previousComponents.year), try XCTUnwrap(previousComponents.month))
        app.buttons["archive-previous-month"].tap()
        XCTAssertTrue(app.buttons["archive-day-\(previousMonthID)-01"].waitForExistence(timeout: 5))
        app.buttons["archive-next-month"].tap()
        XCTAssertTrue(day.waitForExistence(timeout: 5))
        XCTAssertTrue(day.label.hasSuffix("1편"), day.label)
        day.tap()
        archiveReveal(app.staticTexts["Calendar selected day"], in: app)
        capture(app, "Archive-Month-Reloaded-Record")
        archiveReveal(app.segmentedControls["archive-mode"], in: app, upward: false)
        app.segmentedControls["archive-mode"].buttons["연간"].tap()
        XCTAssertTrue(app.staticTexts["archive-year-summary"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["archive-year-summary"].label, "1일의 기록 · 1편")
        capture(app, "Archive-Annual-Month-Cards")
        let monthCard = app.buttons["archive-month-\(monthID)"]
        archiveReveal(monthCard, in: app)
        capture(app, "Archive-Annual-Recorded-Month")
        monthCard.tap()
        XCTAssertTrue(day.waitForExistence(timeout: 5))
        XCTAssertTrue(day.isSelected)
        archiveReveal(app.buttons["archive-select-year"], in: app, upward: false)
        app.buttons["archive-select-year"].tap()
        XCTAssertTrue(app.buttons["archive-year-\(year)"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "archive-date-picker").firstMatch.exists)
        capture(app, "Archive-Year-Date-Selection")
        app.buttons["archive-year-\(year)"].tap()
        app.buttons["archive-today"].tap()
        XCTAssertTrue(app.buttons["archive-day-\(todayID)"].isSelected)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["archive-day-\(todayID)"].waitForExistence(timeout: 15))
        app.buttons["archive-day-\(targetID)"].tap()
        archiveReveal(app.staticTexts["Calendar selected day"], in: app)
        capture(app, "Archive-Restored-Record")
    }

    func testLocalizedWelcomeAndMonthlyArchiveWithEnglishFallback() throws {
        continueAfterFailure = false
        let cases: [(language: String, locale: String, welcome: String, monthly: String)] = [
            ("en", "en_US", "Start my first day", "Monthly"),
            ("es", "es_ES", "Empezar mi primer día", "Mensual"),
            ("zh-Hans", "zh_CN", "开始我的第一天", "月度"),
            ("zh-Hant", "zh_TW", "開始我的第一天", "月度"),
            ("ja", "ja_JP", "最初の一日を始める", "月別"),
            ("ko", "ko_KR", "나의 첫 하루 시작하기", "월별"),
            ("fr", "fr_FR", "Start my first day", "Monthly")
        ]
        for item in cases {
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(\(item.language))", "-AppleLocale", item.locale]
            app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
            app.launch()
            let welcome = app.buttons["welcome-start"]
            XCTAssertTrue(welcome.waitForExistence(timeout: 15), "\(item.language): \(app.debugDescription)")
            XCTAssertEqual(welcome.label, item.welcome, item.language)
            capture(app, "Localized-Welcome-\(item.language)")
            welcome.tap()
            let mode = app.segmentedControls["archive-mode"]
            XCTAssertTrue(mode.waitForExistence(timeout: 5), "\(item.language): \(app.debugDescription)")
            XCTAssertTrue(mode.buttons[item.monthly].exists, "\(item.language): \(app.debugDescription)")
            XCTAssertTrue(app.buttons["archive-today"].exists)
            capture(app, "Localized-Monthly-\(item.language)")
            app.terminate()
        }
    }

    func testContentRightsGuidesFromSettingsImageAndNarration() throws {
        continueAfterFailure = false
        for (language, locale, settings, done) in [
            ("ko", "ko_KR", "설정", "완료"),
            ("en", "en_US", "Settings", "Done"),
            ("es", "es_ES", "Ajustes", "Listo")
        ] {
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
            app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
            app.launch()
            XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
            app.buttons["welcome-start"].tap()
            XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 5))
            app.buttons[settings].tap()
            let settingsLink = app.buttons["settings-content-rights"]
            for _ in 0..<6 {
                if settingsLink.isHittable { break }
                app.swipeUp()
            }
            XCTAssertTrue(settingsLink.isHittable, app.debugDescription)
            settingsLink.tap()
            XCTAssertTrue(app.descendants(matching: .any)["content-rights-guide"].waitForExistence(timeout: 5))
            capture(app, "Rights-\(language)-Settings-Top")
            app.swipeUp()
            app.swipeUp()
            capture(app, "Rights-\(language)-Settings-Bottom")
            if language == "ko" {
                XCTAssertTrue(
                    app.staticTexts["위 안내는 관련 법령에 따라 인정되는 이용자의 권리나, 서비스 제공자가 부담하는 법적 책임을 배제하거나 제한하지 않습니다."].exists)
            }
            app.navigationBars.buttons["BackButton"].tap()
            XCTAssertTrue(app.buttons["settings-content-rights"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.navigationBars.buttons[done].waitForExistence(timeout: 5))
            app.navigationBars.buttons[done].tap()
            app.buttons["new-diary"].tap()
            XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 5))
            app.buttons["scene-card-0"].tap()
            app.buttons["scene-method-photo"].tap()
            let narrationDetails = app.buttons["narration-content-rights-details"]
            reveal(narrationDetails, in: app)
            capture(app, "Rights-\(language)-Narration-Notice")
            narrationDetails.tap()
            XCTAssertTrue(app.descendants(matching: .any)["content-rights-guide"].waitForExistence(timeout: 5))
            capture(app, "Rights-\(language)-Narration-Guide")
            app.navigationBars.buttons[done].tap()
            XCTAssertTrue(app.buttons["narration-record"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["narration-record"].isEnabled)
            let imageDetails = app.buttons["image-content-rights-details"]
            reveal(imageDetails, in: app)
            capture(app, "Rights-\(language)-Image-Notice")
            imageDetails.tap()
            XCTAssertTrue(app.descendants(matching: .any)["content-rights-guide"].waitForExistence(timeout: 5))
            capture(app, "Rights-\(language)-Image-Guide")
            app.navigationBars.buttons[done].tap()
            XCTAssertTrue(app.buttons["upload-photo"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["upload-file"].exists)
            app.terminate()
        }
    }

    func testDayCinemaBrandingAcrossWelcomeArchiveSettingsAndRights() throws {
        continueAfterFailure = false
        for (language, locale, settings, done) in [
            ("ko", "ko_KR", "설정", "완료"),
            ("en", "en_US", "Settings", "Done"),
            ("es", "es_ES", "Ajustes", "Listo"),
            ("zh-Hant", "zh_TW", "設置", "完成")
        ] {
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
            app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
            app.launch()
            XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
            assertBrandLogo(app, identifier: "welcome-brand-logo")
            XCTAssertFalse(app.staticTexts["DayReel"].exists)
            capture(app, "DayCinema-\(language)-Welcome")
            app.buttons["welcome-start"].tap()
            XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 5))
            assertBrandLogo(app, identifier: "home-brand-logo")
            XCTAssertFalse(app.staticTexts["DayReel"].exists)
            capture(app, "DayCinema-\(language)-Monthly")
            app.buttons[settings].tap()
            let settingsLink = app.buttons["settings-content-rights"]
            for _ in 0..<6 {
                if settingsLink.isHittable { break }
                app.swipeUp()
            }
            assertBrandLogo(app, identifier: "settings-brand-logo")
            XCTAssertFalse(app.staticTexts["DayReel"].exists)
            capture(app, "DayCinema-\(language)-Settings")
            settingsLink.tap()
            XCTAssertTrue(app.descendants(matching: .any)["content-rights-guide"].waitForExistence(timeout: 5))
            let generatedNotice = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "DayCinema")).firstMatch
            XCTAssertTrue(generatedNotice.exists)
            XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "DayReel")).firstMatch.exists)
            capture(app, "DayCinema-\(language)-Rights")
            app.navigationBars.buttons["BackButton"].tap()
            XCTAssertTrue(app.buttons["settings-content-rights"].waitForExistence(timeout: 5))
            if language == "ko" {
                let lab = app.buttons["이미지 일관성 실험"]
                for _ in 0..<6 {
                    if lab.isHittable { break }
                    app.swipeUp()
                }
                XCTAssertTrue(lab.isHittable)
                lab.tap()
                assertBrandLogo(app, identifier: "lab-brand-logo")
                let reset = app.buttons["새 실험"]
                XCTAssertTrue(reset.waitForExistence(timeout: 5))
                XCTAssertTrue(reset.isHittable)
                XCTAssertTrue(reset.isEnabled)
                capture(app, "DayCinema-ko-Lab")
                reset.tap()
                XCTAssertTrue(app.alerts["새 실험을 시작할까요?"].waitForExistence(timeout: 5))
                app.alerts.buttons["취소"].tap()
                app.navigationBars.buttons["BackButton"].firstMatch.tap()
                XCTAssertTrue(app.buttons["settings-content-rights"].waitForExistence(timeout: 5))
            }
            app.navigationBars.buttons[done].tap()
            assertBrandLogo(app, identifier: "home-brand-logo")
            if language == "ko" {
                app.scrollViews["archive-scroll"].swipeUp()
                capture(app, "DayCinema-ko-Empty-Day")
                app.buttons["new-diary"].tap()
                XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 5))
                capture(app, "DayCinema-ko-Scene-Cards")
            }
            app.terminate()
        }
    }

    private func assertBrandLogo(_ app: XCUIApplication, identifier: String) {
        let logo = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(logo.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(logo.label, "DayCinema")
        XCTAssertGreaterThan(logo.frame.width, logo.frame.height)
        XCTAssertGreaterThan(logo.frame.height, 0)
        XCTAssertGreaterThanOrEqual(logo.frame.minX, app.windows.firstMatch.frame.minX)
        XCTAssertLessThanOrEqual(logo.frame.maxX, app.windows.firstMatch.frame.maxX)
    }

    func testSavedCharacterEditingAndSceneOutfit() throws {
        continueAfterFailure = false
        for (language, locale, settings, apply) in [
            ("ko", "ko_KR", "설정", "적용"),
            ("en", "en_US", "Settings", "Apply")
        ] {
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
            app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
            app.launch()
            XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
            app.buttons["welcome-start"].tap()
            XCTAssertTrue(app.buttons["setup-character"].waitForExistence(timeout: 5))
            app.buttons["setup-character"].tap()
            let name = app.textFields["character-name"]
            reveal(name, in: app)
            name.tap()
            name.typeText("Original Hero")
            let upload = app.buttons["upload-photo"]
            revealCharacterAbove(upload, in: app)
            upload.tap()
            let photo = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
            XCTAssertTrue(photo.waitForExistence(timeout: 10), app.debugDescription)
            photo.tap()
            let create = app.buttons["character-save"]
            XCTAssertTrue(create.waitForExistence(timeout: 10))
            revealCharacterAbove(create, in: app)
            create.tap()
            XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 5))
            app.buttons[settings].tap()
            let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "edit-character-")).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            let characterIdentifier = row.identifier
            row.tap()
            XCTAssertTrue(app.buttons["character-save-toolbar"].waitForExistence(timeout: 5))
            capture(app, "CharacterEdit-\(language)-Prefilled")
            reveal(name, in: app)
            XCTAssertEqual(name.value as? String, "Original Hero")
            name.tap()
            name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 13))
            name.typeText("Edited Hero")
            capture(app, "CharacterEdit-\(language)-Changed")
            app.buttons["character-save-toolbar"].tap()
            XCTAssertTrue(app.buttons[characterIdentifier].waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["Edited Hero"].exists)
            app.terminate()
            app.launch()
            XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 15))
            app.buttons[settings].tap()
            XCTAssertTrue(app.buttons[characterIdentifier].waitForExistence(timeout: 5))
            app.buttons[characterIdentifier].tap()
            reveal(name, in: app)
            XCTAssertEqual(name.value as? String, "Edited Hero")
            capture(app, "CharacterEdit-\(language)-Restored")
            app.terminate()
            app.launch()
            XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 15))
            app.buttons["new-diary"].tap()
            XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 5))
            app.buttons["scene-card-0"].tap()
            let characterMethod = app.buttons["scene-method-character"]
            guard characterMethod.isEnabled else {
                throw XCTSkip("Character image generation is unavailable on this device.")
            }
            characterMethod.tap()
            let outfit = app.descendants(matching: .any).matching(identifier: "scene-outfit").firstMatch
            reveal(outfit, in: app)
            XCTAssertTrue(outfit.isHittable)
            capture(app, "SceneOutfit-\(language)-Default")
            outfit.tap()
            outfit.typeText("Red coat")
            app.navigationBars.buttons[apply].tap()
            XCTAssertTrue(app.buttons["scene-card-0"].waitForExistence(timeout: 5))
            app.buttons["scene-card-0"].tap()
            app.buttons["scene-method-character"].tap()
            reveal(outfit, in: app)
            XCTAssertEqual(outfit.value as? String, "Red coat")
            capture(app, "SceneOutfit-\(language)-Saved")
            app.terminate()
        }
    }

    func testTheaterCloseHitAreaWhilePlayingAndPaused() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["DAYCINEMA_TEST_SESSION"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 15))
        app.buttons["welcome-start"].tap()
        prepareUploadedDiary(in: app)
        let offsets: [(CGFloat, CGFloat)] = [(0, 0), (-17, 0), (17, 0), (0, -17), (0, 17), (-13, -13)]
        for (index, offset) in offsets.enumerated() {
            let preview = app.buttons["상영 미리보기"]
            reveal(preview, in: app)
            preview.tap()
            let pause = app.buttons["theater-play-pause"]
            XCTAssertTrue(pause.waitForExistence(timeout: 10))
            let landscape = index % 2 == 1
            XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
            waitForTheaterOrientation(app, landscape: landscape, playButton: pause)
            if index % 3 == 1 { pause.tap() }
            if index % 3 == 2 {
                pause.tap()
                pause.tap()
            }
            if index % 2 == 1 { app.buttons["다음 장면"].tap() }
            assertTheaterClose(app, offset: offset, label: "Preview-\(index)")
            XCTAssertTrue(preview.waitForExistence(timeout: 5))
        }
        XCUIDevice.shared.orientation = .portrait
        let endingPreview = app.buttons["상영 미리보기"]
        reveal(endingPreview, in: app)
        endingPreview.tap()
        XCTAssertTrue(app.staticTexts["오늘도, 한 편의 이야기."].waitForExistence(timeout: 15))
        app.buttons["다시 보기"].tap()
        XCTAssertEqual(app.buttons["theater-play-pause"].label, "일시 정지")
        assertTheaterClose(app, offset: (0, -17), label: "Replay")
        XCTAssertTrue(endingPreview.waitForExistence(timeout: 5))
        app.navigationBars.buttons["닫기"].tap()
        app.alerts.buttons["나가기"].tap()
        XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 5))
        for index in 0..<2 {
            let play = app.buttons["상영"]
            archiveReveal(play, in: app)
            play.tap()
            let pause = app.buttons["theater-play-pause"]
            XCTAssertTrue(pause.waitForExistence(timeout: 10))
            XCUIDevice.shared.orientation = index == 0 ? .portrait : .landscapeLeft
            waitForTheaterOrientation(app, landscape: index == 1, playButton: pause)
            if index == 1 { pause.tap() }
            assertTheaterClose(app, offset: index == 0 ? (17, 0) : (0, 17), label: "Archive-\(index)")
            XCTAssertTrue(app.buttons["new-diary"].waitForExistence(timeout: 5))
        }
        XCUIDevice.shared.orientation = .portrait
    }

    private func assertTheaterClose(_ app: XCUIApplication, offset: (CGFloat, CGFloat), label: String) {
        let close = app.buttons["극장 닫기"]
        XCTAssertTrue(close.exists)
        let frame = close.frame
        let window = app.windows.firstMatch
        let point = window.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
            .withOffset(CGVector(dx: frame.midX + offset.0, dy: frame.midY + offset.1))
        captureScreen("Close-HitArea-\(label)")
        point.tap()
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: close)
        XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 3), .completed, "44pt 닫기 영역 \(label), offset \(offset)")
    }

    private func prepareUploadedDiary(in app: XCUIApplication) {
        app.buttons["new-diary"].tap()
        for index in 0..<2 {
            let card = app.buttons["scene-card-\(index)"]
            if !card.isHittable { app.scrollViews["scene-carousel"].swipeLeft() }
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            card.tap()
            let caption = app.textFields["화면 자막"].exists ? app.textFields["화면 자막"] : app.textViews["화면 자막"]
            reveal(caption, in: app)
            caption.tap()
            caption.typeText("A small scene from today.")
            app.navigationBars.buttons["적용"].tap()
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            card.tap()
            let upload = app.buttons["upload-photo"]
            reveal(upload, in: app)
            upload.tap()
            let cell = app.images.matching(identifier: "PXGGridLayout-Info").element(boundBy: index)
            XCTAssertTrue(cell.waitForExistence(timeout: 10), app.debugDescription)
            capture(app, "Photo-Picker-\(index)")
            cell.tap()
            let use = app.buttons["이 장면 사용"]
            XCTAssertTrue(use.waitForExistence(timeout: 10), app.debugDescription)
            if !use.isHittable { app.swipeUp() }
            use.tap()
            app.navigationBars.buttons["적용"].tap()
        }
    }

    private func assertTheaterAlignment(_ app: XCUIApplication) {
        let header = app.descendants(matching: .any).matching(identifier: "theater-header").firstMatch
        let screen = app.descendants(matching: .any).matching(identifier: "theater-cinema-screen").firstMatch
        let controls = app.descendants(matching: .any).matching(identifier: "theater-controls").firstMatch
        XCTAssertTrue(header.exists)
        XCTAssertTrue(screen.exists)
        XCTAssertTrue(controls.exists)
        XCTAssertEqual(header.frame.minX, controls.frame.minX, accuracy: 1)
        XCTAssertEqual(header.frame.maxX, controls.frame.maxX, accuracy: 1)
        XCTAssertEqual(screen.frame.midX, header.frame.midX, accuracy: 1)
        XCTAssertEqual(header.frame.midX, app.windows.firstMatch.frame.midX, accuracy: 1)
        // 세로의 fill 이미지는 크롭 이전 크기가 접근성 경계에 포함되므로 가로에서만 양 끝을 비교한다.
        if app.windows.firstMatch.frame.width > app.windows.firstMatch.frame.height {
            XCTAssertEqual(header.frame.minX, screen.frame.minX, accuracy: 1)
            XCTAssertEqual(header.frame.maxX, screen.frame.maxX, accuracy: 1)
        }
    }

    private func waitForTheaterOrientation(_ app: XCUIApplication, landscape: Bool, playButton: XCUIElement) {
        let condition = NSPredicate { _, _ in
            let frame = app.windows.firstMatch.frame
            return (frame.width > frame.height) == landscape && playButton.isHittable
        }
        let ready = XCTNSPredicateExpectation(predicate: condition, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed)
    }

    private func captureScreen(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func revealCharacterAbove(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<9 {
            if element.isHittable { return }
            app.scrollViews["character-setup-scroll"].swipeDown()
        }
        XCTAssertTrue(element.isHittable, app.debugDescription)
    }

    private func archiveReveal(_ element: XCUIElement, in app: XCUIApplication, upward: Bool = true) {
        for _ in 0..<9 {
            if element.isHittable { return }
            if upward {
                app.scrollViews["archive-scroll"].swipeUp()
            } else {
                app.scrollViews["archive-scroll"].swipeDown()
            }
        }
        XCTAssertTrue(element.isHittable, app.debugDescription)
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<9 {
            if element.isHittable { return }
            let scroll: XCUIElement
            if app.scrollViews["scene-editor-scroll"].exists {
                scroll = app.scrollViews["scene-editor-scroll"]
            } else if app.scrollViews["character-setup-scroll"].exists {
                scroll = app.scrollViews["character-setup-scroll"]
            } else {
                scroll = app.scrollViews["diary-editor-scroll"]
            }
            scroll.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "필요한 요소가 화면에 나타나야 합니다.")
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
