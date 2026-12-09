import Foundation
import SwiftUI
import Observation
import AVFoundation

@MainActor @Observable
final class DayCinemaStore {
    private(set) var library = DayCinemaLibrary()
    private(set) var isLoaded = false
    private(set) var diaryIndex = DiaryCalendarIndex(entries: [])
    private(set) var loadedMonth: DiaryMonth?
    private(set) var loadingMonth: DiaryMonth?
    var monthLoadError: String?
    private var monthRequest = 0
    private var diaryFiles: [UUID: DiaryFileEntry] = [:]
    private var transientDiaryID: UUID?
    private var persistence: DiaryFileStorage { DiaryFileStorage(directory: directory) }
    var errorMessage: String?
    var importingReferences: Set<ReferenceAngle> = []
    let directory: URL
    var imagesDirectory: URL { directory.appending(path: "Images", directoryHint: .isDirectory) }
    var audioDirectory: URL { directory.appending(path: "Audio", directoryHint: .isDirectory) }

    // 앱 이름 변경 전 보관함 경로를 유지해 기존 일기·이미지·녹음을 그대로 읽는다.
    init(directory: URL = URL.applicationSupportDirectory.appending(path: "DayReel", directoryHint: .isDirectory)) {
        self.directory = directory
    }

    func load() throws {
        let loaded = try persistence.load()
        library = loaded.library
        diaryFiles = loaded.entries
        diaryIndex = DiaryCalendarIndex(entries: Array(diaryFiles.values))
        isLoaded = true
    }

    /// library.diaries는 현재 읽은 본문의 캐시다. 전체 목록·건수는 diaryIndex를 사용한다.
    func records(on day: DiaryDay) -> [DiaryRecord] {
        let cache = Dictionary(uniqueKeysWithValues: library.diaries.map { ($0.id, $0) })
        return diaryIndex.records(on: day).compactMap { cache[$0.id] }
    }

    @discardableResult func loadDiary(_ id: UUID) throws -> DiaryRecord {
        if let record = diary(id) { return record }
        guard let entry = diaryFiles[id] else { throw DayCinemaError.missingRecord }
        let record = try persistence.readRecord(entry)
        library.diaries.append(record)
        diaryFiles[id] = DiaryFileEntry(record: record, revision: entry.revision)
        diaryIndex = DiaryCalendarIndex(entries: Array(diaryFiles.values))
        return record
    }

    func loadMonth(_ month: DiaryMonth) throws {
        let entries = diaryIndex.records(in: month)
        let records = try entries.map { try persistence.readRecord($0) }
        monthRequest += 1
        applyMonth(records, entries: entries, month: month)
    }

    func monthTheaterDiary(_ month: DiaryMonth) async throws -> DiaryRecord? {
        let entries = diaryIndex.records(in: month)
            .filter { $0.isPublished && $0.readySceneCount > 0 }
            .sorted {
                if $0.day != $1.day { return $0.day < $1.day }
                if $0.sortDate != $1.sortDate { return ($0.sortDate ?? .distantPast) < ($1.sortDate ?? .distantPast) }
                return $0.id.uuidString < $1.id.uuidString
            }
        guard !entries.isEmpty else { return nil }
        let urls = entries.map(persistence.recordURL)
        let reader = Task.detached(priority: .userInitiated) {
            try urls.map { url in
                try Task.checkCancellation()
                return try Data(contentsOf: url)
            }
        }
        let data = try await withTaskCancellationHandler {
            try await reader.value
        } onCancel: {
            reader.cancel()
        }
        try Task.checkCancellation()
        guard entries.allSatisfy({ diaryFiles[$0.id]?.revision == $0.revision }) else {
            throw DiaryStorageError.invalidIndex
        }
        let records = try zip(data, entries).map { try persistence.decodeRecord($0.0, entry: $0.1) }
        var result = DiaryRecord(character: nil, date: month.days[0].date() ?? Date())
        result.title = String(localized: "\(month.displayTitle) 모아보기")
        result.scenes = records.flatMap(\.readyScenes)
        return result.scenes.isEmpty ? nil : result
    }

    func releaseMonth() {
        monthRequest += 1
        library.diaries = []
        loadedMonth = nil
        loadingMonth = nil
        monthLoadError = nil
    }

    func selectMonth(_ month: DiaryMonth) async {
        let entries = diaryIndex.records(in: month)
        if loadedMonth == month, Set(library.diaries.map(\.id)) == Set(entries.map(\.id)) { return }
        monthRequest += 1
        let request = monthRequest
        loadedMonth = nil
        loadingMonth = month
        monthLoadError = nil
        library.diaries = []
        let urls = entries.map(persistence.recordURL)
        // 파일 읽기는 메인 액터 밖에서 수행하고, 취소·월 변경 후에는 결과를 적용하지 않는다.
        let reader = Task.detached(priority: .userInitiated) {
            try urls.map { url in
                try Task.checkCancellation()
                return try Data(contentsOf: url)
            }
        }
        do {
            let data = try await withTaskCancellationHandler {
                try await reader.value
            } onCancel: {
                reader.cancel()
            }
            try Task.checkCancellation()
            guard request == monthRequest else { return }
            let current = diaryIndex.records(in: month)
            guard current.map(\.id) == entries.map(\.id), current.map(\.revision) == entries.map(\.revision) else {
                await selectMonth(month)
                return
            }
            let records = try zip(data, entries).map { try persistence.decodeRecord($0.0, entry: $0.1) }
            applyMonth(records, entries: entries, month: month)
        } catch {
            guard request == monthRequest else { return }
            loadingMonth = nil
            if !(error is CancellationError) && !Task.isCancelled { monthLoadError = error.localizedDescription }
        }
    }

    private func applyMonth(_ records: [DiaryRecord], entries: [DiaryFileEntry], month: DiaryMonth) {
        library.diaries = records
        for (record, entry) in zip(records, entries) {
            diaryFiles[record.id] = DiaryFileEntry(record: record, revision: entry.revision)
        }
        diaryIndex = DiaryCalendarIndex(entries: Array(diaryFiles.values))
        loadedMonth = month
        loadingMonth = nil
        monthLoadError = nil
    }

    func perform(_ action: () throws -> Void) {
        do { try action() } catch { errorMessage = error.localizedDescription }
    }

    private func commit(_ candidate: DayCinemaLibrary, deleting: Set<UUID> = []) throws {
        var persistedCandidate = candidate
        var persistedPrevious = library
        if let transientDiaryID {
            persistedCandidate.diaries.removeAll { $0.id == transientDiaryID }
            persistedPrevious.diaries.removeAll { $0.id == transientDiaryID }
        }
        let files = try persistence.save(persistedCandidate, previous: persistedPrevious, entries: diaryFiles, deleting: deleting)
        library = candidate
        diaryFiles = files
        diaryIndex = DiaryCalendarIndex(entries: Array(files.values))
        // 저장 성공 후에만 참조가 사라진 이미지를 지운다. 다른 일기의 캐릭터는 보존한다.
        // 읽지 않은 월의 참조도 색인에서 보존한다. 이전 색인의 참조가 미확인이면 정리를 보류한다.
        let imagesKnown = files.values.allSatisfy { $0.imageFiles != nil }
        let audioKnown = files.values.allSatisfy { $0.audioFiles != nil }
        let images = files.values.reduce(into: candidate.imageFiles) { $0.formUnion($1.imageFiles ?? []) }
        let audio = files.values.reduce(into: candidate.audioFiles) { $0.formUnion($1.audioFiles ?? []) }
        if imagesKnown,
            let files = try? FileManager.default.contentsOfDirectory(
                at: imagesDirectory, includingPropertiesForKeys: nil)
        {
            for file in files where !images.contains(file.lastPathComponent) {
                try? FileManager.default.removeItem(at: file)
            }
        }
        if audioKnown,
            let files = try? FileManager.default.contentsOfDirectory(
                at: audioDirectory, includingPropertiesForKeys: nil)
        {
            for file in files where !audio.contains(file.lastPathComponent) {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    func saveNarration(from url: URL, diaryID: UUID, sceneID: UUID) throws {
        let audio = try AVAudioFile(forReading: url)
        let duration = Double(audio.length) / audio.processingFormat.sampleRate
        guard duration.isFinite, duration > 0 else { throw NarrationError.invalidAudio }
        let filename = "\(UUID().uuidString).\(url.pathExtension.isEmpty ? "m4a" : url.pathExtension)"
        try FileManager.default.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
        let destination = audioURL(filename)
        try Data(contentsOf: url).write(to: destination, options: .atomic)
        do {
            // 장면 길이를 초과해도 원본을 잘라 저장하지 않는다. 재생할 때만 제한한다.
            try editScene(diaryID: diaryID, sceneID: sceneID) {
                $0.narration = SceneNarration(filename: filename, duration: duration)
            }
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    func removeNarration(diaryID: UUID, sceneID: UUID) throws {
        try editScene(diaryID: diaryID, sceneID: sceneID) { $0.narration = nil }
    }

    func audioURL(_ filename: String) -> URL { audioDirectory.appending(path: filename) }

    func finishWelcome() throws {
        var candidate = library
        candidate.hasSeenWelcome = true
        try commit(candidate)
    }

    func beginCharacterSetup() throws {
        guard library.characterDraft == nil else { return }
        var candidate = library
        var draft = CharacterDraft()
        draft.profile = .empty
        candidate.characterDraft = draft
        try commit(candidate)
    }

    func characterDraft(for characterID: UUID? = nil) -> CharacterDraft? {
        guard let characterID else { return library.characterDraft }
        return library.characterEditDrafts?.first { $0.editingCharacterID == characterID }
    }

    func beginCharacterEditing(_ characterID: UUID) throws {
        guard let character = library.characters.first(where: { $0.id == characterID }) else {
            throw DayCinemaError.missingCharacter
        }
        guard characterDraft(for: characterID) == nil else { return }
        var draft = CharacterDraft()
        draft.editingCharacterID = characterID
        draft.baseImageFile = character.imageFile
        draft.profile = character.profile
        draft.referenceFile = character.frontReferenceFile
        draft.sideReferenceFile = character.sideReferenceFile
        draft.standingReferenceFile = character.standingReferenceFile
        var candidate = library
        // 만들던 새 캐릭터와 다른 인물의 편집 초안을 덮어쓰지 않는다.
        candidate.characterEditDrafts = (candidate.characterEditDrafts ?? []) + [draft]
        try commit(candidate)
    }

    func editCharacter(characterID: UUID? = nil, _ edit: (inout CharacterDraft) -> Void) throws {
        var candidate = library
        guard var draft = characterDraft(for: characterID) else { throw DayCinemaError.missingRecord }
        let before = draft
        edit(&draft)
        if (before.profile != draft.profile || before.referenceFile != draft.referenceFile),
            draft.candidate?.origin != .uploaded
        {
            draft.candidate = nil
        }
        if let characterID {
            guard let index = candidate.characterEditDrafts?.firstIndex(where: { $0.editingCharacterID == characterID })
            else {
                throw DayCinemaError.missingCharacter
            }
            candidate.characterEditDrafts?[index] = draft
        } else {
            candidate.characterDraft = draft
        }
        try commit(candidate)
    }

    func importReference(_ data: Data, angle: ReferenceAngle = .front, characterID: UUID? = nil) throws {
        let filename = try LocalImageFiles.save(data, to: imagesDirectory)
        do { try editCharacter(characterID: characterID) { $0.setFile(filename, for: angle) } } catch {
            try? FileManager.default.removeItem(at: imageURL(filename))
            throw error
        }
    }

    func characterInput(characterID: UUID? = nil) throws -> ImageGenerationInput {
        guard let draft = characterDraft(for: characterID) else { throw DayCinemaError.missingRecord }
        return ImageGenerationInput(
            concepts: [
                "통일된 일러스트 화풍. 한 명의 같은 주인공.", draft.profile.description,
                "얼굴과 의상 특징이 보이는 정면 전신 캐릭터, 단순한 배경. 참고 이미지가 있으면 그 인물의 외형을 참고한다.",
            ], sourceFile: draft.referenceFile, referenceFiles: draft.referenceFile.map { [$0] } ?? [],
            contextID: draft.id)
    }

    func stageCharacterImage(_ url: URL, input: ImageGenerationInput, characterID: UUID? = nil) throws {
        guard input.matches(try characterInput(characterID: characterID)) else { throw DayCinemaError.staleImage }
        let filename = try LocalImageFiles.save(Data(contentsOf: url), to: imagesDirectory)
        do {
            try editCharacter(characterID: characterID) {
                $0.candidate = GeneratedSceneImage(filename: filename, input: input)
            }
        } catch {
            try? FileManager.default.removeItem(at: imageURL(filename))
            throw error
        }
    }

    func stageUploadedCharacterImage(_ data: Data, draftID: UUID, characterID: UUID? = nil) throws {
        guard let draft = characterDraft(for: characterID), draft.id == draftID else { throw DayCinemaError.staleImage }
        let filename = try LocalImageFiles.save(data, to: imagesDirectory)
        let input = ImageGenerationInput(concepts: [], sourceFile: nil, contextID: draft.id)
        do {
            try editCharacter(characterID: characterID) {
                $0.candidate = GeneratedSceneImage(filename: filename, input: input, origin: .uploaded)
            }
        } catch {
            try? FileManager.default.removeItem(at: imageURL(filename))
            throw error
        }
    }

    func confirmCharacter(characterID: UUID? = nil) throws {
        guard let draft = characterDraft(for: characterID),
            let imageFile = draft.candidate?.filename ?? draft.baseImageFile
        else {
            throw DayCinemaError.invalidImage
        }
        if let image = draft.candidate, image.origin != .uploaded {
            guard image.input.matches(try characterInput(characterID: characterID)) else {
                throw DayCinemaError.staleImage
            }
        }
        let updated = CharacterSnapshot(
            id: characterID ?? draft.id, profile: draft.profile, imageFile: imageFile,
            frontReferenceFile: draft.referenceFile, sideReferenceFile: draft.sideReferenceFile,
            standingReferenceFile: draft.standingReferenceFile)
        var candidate = library
        var characters = candidate.characters
        if let characterID {
            guard let index = characters.firstIndex(where: { $0.id == characterID }) else {
                throw DayCinemaError.missingCharacter
            }
            characters[index] = updated
            if candidate.character?.id == characterID { candidate.character = updated }
            candidate.characterEditDrafts?.removeAll { $0.editingCharacterID == characterID }
        } else {
            characters.append(updated)
            candidate.character = updated
            candidate.characterDraft = nil
        }
        // 이전 일기·장면은 당시의 스냅샷을 보존한다. 저장 목록의 같은 ID만 갱신한다.
        candidate.savedCharacters = characters
        try commit(candidate)
    }

    @discardableResult func createDiary(date: Date = Date()) throws -> UUID {
        var candidate = library
        var diary = DiaryRecord(character: candidate.character, date: date)
        diary.migrateLegacyCastBindings()
        candidate.diaries.insert(diary, at: 0)
        try commit(candidate)
        return diary.id
    }

    @discardableResult func createDiary(on day: DiaryDay) throws -> UUID {
        guard day.isValid, let date = day.date() else { throw DiaryStorageError.invalidIndex }
        var candidate = library
        var record = DiaryRecord(character: library.character, date: date)
        record.recordedDay = day
        record.migrateLegacyCastBindings()
        candidate.diaries.insert(record, at: 0)
        try commit(candidate)
        return record.id
    }

    @discardableResult func beginNewDiary(on day: DiaryDay) throws -> UUID {
        guard transientDiaryID == nil, day.isValid, let date = day.date() else { throw DiaryStorageError.invalidIndex }
        var record = DiaryRecord(character: library.character, date: date)
        record.recordedDay = day
        record.migrateLegacyCastBindings()
        transientDiaryID = record.id
        library.diaries.insert(record, at: 0)
        return record.id
    }

    func saveNewDiary(_ id: UUID) throws {
        guard transientDiaryID == id, diary(id) != nil else { throw DayCinemaError.missingRecord }
        var previous = library
        previous.diaries.removeAll { $0.id == id }
        let files = try persistence.save(library, previous: previous, entries: diaryFiles, deleting: [])
        diaryFiles = files
        diaryIndex = DiaryCalendarIndex(entries: Array(files.values))
        transientDiaryID = nil
    }

    func discardNewDiary(_ id: UUID) throws {
        guard transientDiaryID == id else { throw DayCinemaError.missingRecord }
        var candidate = library
        candidate.diaries.removeAll { $0.id == id }
        try commit(candidate)
        transientDiaryID = nil
    }

    func setDiaryDay(_ day: DiaryDay, diaryID: UUID) throws {
        guard day.isValid, let date = day.date() else { throw DiaryStorageError.invalidIndex }
        try editDiary(diaryID) {
            $0.recordedDay = day
            $0.date = date
        }
    }

    func diary(_ id: UUID) -> DiaryRecord? { library.diaries.first { $0.id == id } }

    func editDiary(_ id: UUID, _ edit: (inout DiaryRecord) throws -> Void) throws {
        try loadDiary(id)
        var candidate = library
        guard let index = candidate.diaries.firstIndex(where: { $0.id == id }) else {
            throw DayCinemaError.missingRecord
        }
        let originalDate = candidate.diaries[index].date
        let originalDay = candidate.diaries[index].recordedDay
        try edit(&candidate.diaries[index])
        if candidate.diaries[index].date != originalDate && candidate.diaries[index].recordedDay == originalDay {
            candidate.diaries[index].recordedDay = DiaryDay(date: candidate.diaries[index].date)
        }
        candidate.diaries[index].updatedAt = Date()
        if transientDiaryID == id {
            library = candidate
        } else {
            try commit(candidate)
        }
    }

    func attachCharacter(to id: UUID) throws {
        guard let character = library.character else { throw DayCinemaError.missingCharacter }
        try editDiary(id) { diary in
            guard diary.character == nil else { return }
            diary.character = character
            diary.outfit = character.profile.outfit
        }
    }

    func setDefaultCharacter(_ characterID: UUID) throws {
        guard let character = library.characters.first(where: { $0.id == characterID }) else {
            throw DayCinemaError.missingCharacter
        }
        var candidate = library
        candidate.character = character
        try commit(candidate)
    }

    func selectCharacter(_ characterID: UUID, diaryID: UUID) throws {
        guard let selected = library.characters.first(where: { $0.id == characterID }) else {
            throw DayCinemaError.missingCharacter
        }
        try editDiary(diaryID) { diary in
            guard diary.character != selected else { return }
            diary.character = selected
            diary.outfit = selected.profile.outfit
            for index in diary.scenes.indices where diary.scenes[index].followsDiaryCharacter {
                if diary.scenes[index].candidate?.origin != .uploaded { diary.scenes[index].candidate = nil }
            }
        }
    }

    func selectSceneCharacter(_ characterID: UUID?, diaryID: UUID, sceneID: UUID) throws {
        try selectSceneCharacters(characterID.map { [$0] }, diaryID: diaryID, sceneID: sceneID)
    }

    func selectSceneCharacters(_ characterIDs: [UUID]?, diaryID: UUID, sceneID: UUID) throws {
        let selected: [CharacterSnapshot]?
        if let characterIDs {
            guard !characterIDs.isEmpty else { throw DayCinemaError.missingCharacter }
            var resolved: [CharacterSnapshot] = []
            for id in characterIDs {
                guard let character = library.characters.first(where: { $0.id == id }) else {
                    throw DayCinemaError.missingCharacter
                }
                if !resolved.contains(where: { $0.id == id }) { resolved.append(character) }
            }
            selected = resolved
        } else {
            selected = nil
        }
        try editScene(diaryID: diaryID, sceneID: sceneID) { scene in
            if scene.selectedCharacters != selected, scene.candidate?.origin != .uploaded { scene.candidate = nil }
            // 단일 선택은 기존 필드로 유지해 이전 기록과 생성 입력을 보존한다.
            scene.characterOverride = selected?.count == 1 ? selected?.first : nil
            scene.charactersOverride = (selected?.count ?? 0) > 1 ? selected : nil
            scene.castBinding = SceneCastBinding(
                usesDiaryDefault: selected == nil, additionalCharacters: selected ?? [])
        }
    }

    func selectSceneCast(usesDiaryDefault: Bool, additionalIDs: [UUID], diaryID: UUID, sceneID: UUID) throws {
        try loadDiary(diaryID)
        guard let diary = diary(diaryID) else { throw DayCinemaError.missingRecord }
        var additional: [CharacterSnapshot] = []
        let existing = diary.scenes.first(where: { $0.id == sceneID }).map { diary.characters(for: $0) } ?? []
        for id in additionalIDs {
            guard let character = (library.characters + existing).first(where: { $0.id == id }) else {
                throw DayCinemaError.missingCharacter
            }
            if !additional.contains(where: { $0.id == id }) { additional.append(character) }
        }
        let binding = SceneCastBinding(usesDiaryDefault: usesDiaryDefault, additionalCharacters: additional)
        guard !binding.resolved(defaultCharacter: diary.character).isEmpty else {
            throw DayCinemaError.missingCharacter
        }
        try editScene(diaryID: diaryID, sceneID: sceneID) { scene in
            if scene.castBinding != binding, scene.candidate?.origin != .uploaded { scene.candidate = nil }
            scene.castBinding = binding
            // 새 선택은 castBinding으로만 읽고 이전 필드와의 이중 해석을 피한다.
            scene.characterOverride = nil
            scene.charactersOverride = nil
        }
    }

    func editScene(diaryID: UUID, sceneID: UUID, _ edit: (inout DiaryScene) -> Void) throws {
        try editDiary(diaryID) { diary in
            guard let index = diary.scenes.firstIndex(where: { $0.id == sceneID }) else {
                throw DayCinemaError.missingRecord
            }
            edit(&diary.scenes[index])
        }
    }

    @discardableResult func addScene(to id: UUID, duplicate sceneID: UUID? = nil) throws -> UUID {
        var newScene = DiaryScene()
        try editDiary(id) { diary in
            guard diary.scenes.count < 8 else { throw DayCinemaError.sceneLimit }
            if let sceneID {
                guard let original = diary.scenes.first(where: { $0.id == sceneID }) else {
                    throw DayCinemaError.missingRecord
                }
                newScene.content = original.content
                newScene.characterOverride = original.characterOverride
                newScene.charactersOverride = original.charactersOverride
                newScene.narration = original.narration
                newScene.castBinding = original.castBinding
            }
            diary.scenes.append(newScene)
        }
        return newScene.id
    }

    func deleteScene(diaryID: UUID, sceneID: UUID) throws {
        try editDiary(diaryID) { diary in
            guard diary.scenes.count > 1 else { throw DayCinemaError.lastScene }
            diary.scenes.removeAll { $0.id == sceneID }
        }
    }

    func reorderScenes(diaryID: UUID, from: IndexSet, to: Int) throws {
        try editDiary(diaryID) { $0.scenes.move(fromOffsets: from, toOffset: to) }
    }

    // 위치 인덱스 대신 안정적인 장면 ID로 반영해 드래그 중 카드 상태를 보존한다.
    func reorderScenes(diaryID: UUID, movingIDs: [UUID], before destinationID: UUID?) throws {
        guard let diary = diary(diaryID) else { throw DayCinemaError.missingRecord }
        let moving = Set(movingIDs)
        guard !moving.isEmpty else { return }
        let knownIDs = Set(diary.scenes.map(\.id))
        guard moving.isSubset(of: knownIDs), destinationID.map({ knownIDs.contains($0) }) ?? true else {
            throw DayCinemaError.missingRecord
        }
        guard destinationID.map({ !moving.contains($0) }) ?? true else { return }
        let moved = diary.scenes.filter { moving.contains($0.id) }
        var reordered = diary.scenes.filter { !moving.contains($0.id) }
        let destination = destinationID.flatMap { id in reordered.firstIndex { $0.id == id } } ?? reordered.endIndex
        reordered.insert(contentsOf: moved, at: destination)
        guard reordered.map(\.id) != diary.scenes.map(\.id) else { return }
        try editDiary(diaryID) { $0.scenes = reordered }
    }

    func sceneInput(diaryID: UUID, sceneID: UUID) throws -> ImageGenerationInput {
        try loadDiary(diaryID)
        guard let diary = diary(diaryID), let scene = diary.scenes.first(where: { $0.id == sceneID }) else {
            throw DayCinemaError.missingRecord
        }
        return try diary.generationInput(for: scene)
    }

    func stageSceneImage(_ url: URL, diaryID: UUID, sceneID: UUID, input: ImageGenerationInput) throws {
        guard input.matches(try sceneInput(diaryID: diaryID, sceneID: sceneID)) else { throw DayCinemaError.staleImage }
        let filename = try LocalImageFiles.save(Data(contentsOf: url), to: imagesDirectory)
        do {
            try editScene(diaryID: diaryID, sceneID: sceneID) {
                $0.candidate = GeneratedSceneImage(filename: filename, input: input)
            }
        } catch {
            try? FileManager.default.removeItem(at: imageURL(filename))
            throw error
        }
    }

    func stageUploadedSceneImage(_ data: Data, diaryID: UUID, sceneID: UUID) throws {
        try loadDiary(diaryID)
        guard diary(diaryID)?.scenes.contains(where: { $0.id == sceneID }) == true else {
            throw DayCinemaError.missingRecord
        }
        let filename = try LocalImageFiles.save(data, to: imagesDirectory)
        let input = ImageGenerationInput(concepts: [], sourceFile: nil, contextID: sceneID)
        do {
            try editScene(diaryID: diaryID, sceneID: sceneID) {
                $0.candidate = GeneratedSceneImage(filename: filename, input: input, origin: .uploaded)
            }
        } catch {
            try? FileManager.default.removeItem(at: imageURL(filename))
            throw error
        }
    }

    func confirmSceneImage(diaryID: UUID, sceneID: UUID) throws {
        try loadDiary(diaryID)
        guard let scene = diary(diaryID)?.scenes.first(where: { $0.id == sceneID }), let image = scene.candidate else {
            throw DayCinemaError.invalidImage
        }
        if image.origin != .uploaded {
            guard image.input.matches(try sceneInput(diaryID: diaryID, sceneID: sceneID)) else {
                throw DayCinemaError.staleImage
            }
        }
        try editScene(diaryID: diaryID, sceneID: sceneID) {
            $0.image = image
            $0.candidate = nil
        }
    }

    func deleteDiary(_ id: UUID) throws {
        var candidate = library
        candidate.diaries.removeAll { $0.id == id }
        try commit(candidate, deleting: [id])
    }

    func imageURL(_ filename: String) -> URL { imagesDirectory.appending(path: filename) }

    var narrationStorageBytes: Int64 { bytes(in: audioDirectory) }
    var storageBytes: Int64 { bytes(in: imagesDirectory) }

    private func bytes(in folder: URL) -> Int64 {
        let files =
            (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return files.reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }
}
