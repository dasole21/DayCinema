import Foundation

struct DiaryFileEntry: Codable, Equatable, Identifiable {
    let id: UUID
    let revision: UUID
    let day: DiaryDay
    let title: String
    let mood: String
    let sceneCount: Int
    let readySceneCount: Int
    let isPublished: Bool
    let coverFile: String?
    // 이전 색인에는 참조 목록이 없다. nil은 미확인이고 빈 집합은 참조 없음이다.
    var imageFiles: Set<String>?
    var audioFiles: Set<String>?
    var sortDate: Date?
    var playbackVersion: Int?
    var calendarDay: DiaryDay { day }

    init(record: DiaryRecord, revision: UUID = UUID()) {
        id = record.id
        self.revision = revision
        day = record.calendarDay
        title = record.title
        mood = record.mood
        sceneCount = record.scenes.count
        readySceneCount = record.readyScenes.count
        isPublished = record.isPublished
        coverFile = record.readyScenes.compactMap(\.image?.filename).first
        var references = DayCinemaLibrary()
        references.diaries = [record]
        imageFiles = references.imageFiles
        audioFiles = references.audioFiles
        sortDate = record.createdAt ?? record.date
        playbackVersion = 1
    }
    func matches(_ record: DiaryRecord) -> Bool {
        let current = DiaryFileEntry(record: record, revision: revision)
        let expectedReadyCount = playbackVersion == nil ? record.scenes.filter { $0.image != nil }.count : current.readySceneCount
        return id == current.id && day == current.day && title == current.title && mood == current.mood
            && sceneCount == current.sceneCount && readySceneCount == expectedReadyCount
            && isPublished == current.isPublished && coverFile == current.coverFile
            && (imageFiles == nil || imageFiles == current.imageFiles)
            && (audioFiles == nil || audioFiles == current.audioFiles)
            && (sortDate == nil || sortDate == current.sortDate)
    }
}

private struct LibrarySettings: Codable {
    let hasSeenWelcome: Bool
    let character: CharacterSnapshot?
    let characterDraft: CharacterDraft?
    let characterEditDrafts: [CharacterDraft]?
    let savedCharacters: [CharacterSnapshot]?
    init(_ library: DayCinemaLibrary) {
        hasSeenWelcome = library.hasSeenWelcome
        character = library.character
        characterDraft = library.characterDraft
        characterEditDrafts = library.characterEditDrafts
        savedCharacters = library.savedCharacters
    }
    var library: DayCinemaLibrary {
        var library = DayCinemaLibrary()
        library.hasSeenWelcome = hasSeenWelcome
        library.character = character
        library.characterDraft = characterDraft
        library.characterEditDrafts = characterEditDrafts
        library.savedCharacters = savedCharacters
        return library
    }
}

private struct SplitLibraryManifest: Codable {
    let schemaVersion: Int
    let settings: LibrarySettings
    let diaries: [DiaryFileEntry]
}

struct DiaryFileStorage {
    let directory: URL
    var manifestURL: URL { directory.appending(path: "library.json") }
    var diariesDirectory: URL { directory.appending(path: "Diaries", directoryHint: .isDirectory) }
    func recordURL(_ entry: DiaryFileEntry) -> URL {
        diariesDirectory.appending(path: entry.id.uuidString, directoryHint: .isDirectory)
            .appending(path: "\(entry.revision.uuidString).json")
    }

    func load() throws -> (library: DayCinemaLibrary, entries: [UUID: DiaryFileEntry]) {
        guard FileManager.default.fileExists(atPath: manifestURL.path) else { return (DayCinemaLibrary(), [:]) }
        let data = try Data(contentsOf: manifestURL)
        struct Header: Decodable { let schemaVersion: Int }
        let version = try JSONDecoder().decode(Header.self, from: data).schemaVersion
        if version == 1 {
            var library = try JSONDecoder().decode(DayCinemaLibrary.self, from: data)
            guard Set(library.diaries.map(\.id)).count == library.diaries.count else {
                throw DiaryStorageError.invalidIndex
            }
            for index in library.diaries.indices {
                library.diaries[index].migrateLegacyCastBindings()
                library.diaries[index].recordedDay = library.diaries[index].calendarDay
            }
            let backup = directory.appending(path: "library-v1.backup.json")
            if !FileManager.default.fileExists(atPath: backup.path) { try data.write(to: backup, options: .atomic) }
            let entries = try save(library, previous: DayCinemaLibrary(), entries: [:])
            var settingsOnly = library
            settingsOnly.diaries = []
            return (settingsOnly, entries)
        }
        guard version == 2 else { throw DayCinemaError.unsupportedSchema }
        let manifest = try JSONDecoder().decode(SplitLibraryManifest.self, from: data)
        let library = manifest.settings.library
        var entries: [UUID: DiaryFileEntry] = [:]
        for entry in manifest.diaries {
            guard entries[entry.id] == nil, entry.day.isValid else { throw DiaryStorageError.invalidIndex }
            if entry.playbackVersion == nil, let record = try? readRecord(entry) {
                entries[entry.id] = DiaryFileEntry(record: record, revision: entry.revision)
            } else {
                entries[entry.id] = entry
            }
        }
        return (library, entries)
    }

    func decodeRecord(_ data: Data, entry: DiaryFileEntry) throws -> DiaryRecord {
        let record = try JSONDecoder().decode(DiaryRecord.self, from: data)
        guard record.recordedDay != nil, entry.matches(record) else { throw DiaryStorageError.invalidIndex }
        return record
    }

    func readRecord(_ entry: DiaryFileEntry) throws -> DiaryRecord {
        try decodeRecord(Data(contentsOf: recordURL(entry)), entry: entry)
    }

    func save(
        _ library: DayCinemaLibrary, previous: DayCinemaLibrary, entries: [UUID: DiaryFileEntry],
        deleting: Set<UUID> = []
    ) throws -> [UUID: DiaryFileEntry] {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard Set(library.diaries.map(\.id)).count == library.diaries.count else {
            throw DiaryStorageError.invalidIndex
        }
        let oldRecords = Dictionary(uniqueKeysWithValues: previous.diaries.map { ($0.id, $0) })
        var next = entries.filter { !deleting.contains($0.key) }
        var staged: [URL] = []
        do {
            for record in library.diaries {
                guard record.recordedDay != nil, record.calendarDay.isValid else {
                    throw DiaryStorageError.invalidIndex
                }
                if oldRecords[record.id] == record, let entry = entries[record.id] {
                    next[record.id] = entry
                } else {
                    let entry = DiaryFileEntry(record: record)
                    let url = recordURL(entry)
                    try FileManager.default.createDirectory(
                        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                    staged.append(url)
                    try JSONEncoder().encode(record).write(to: url, options: .atomic)
                    next[record.id] = entry
                }
            }
            let manifest = SplitLibraryManifest(
                schemaVersion: 2, settings: LibrarySettings(library),
                diaries: next.values.sorted { $0.id.uuidString < $1.id.uuidString })
            // 불변 본문 파일을 먼저 쓰고 마지막에 목록을 교체한다. 목록 저장 실패 시 기존 본문은 건드리지 않는다.
            try JSONEncoder().encode(manifest).write(to: manifestURL, options: .atomic)
        } catch {
            for url in staged { try? FileManager.default.removeItem(at: url) }
            throw error
        }
        let referenced = Set(next.values.map { recordURL($0).standardizedFileURL.resolvingSymlinksInPath().path })
        // 앱이 쓰기 도중 종료돼 남긴 미참조 revision도 확정된 목록을 기준으로 정리한다.
        if let folders = try? FileManager.default.contentsOfDirectory(
            at: diariesDirectory, includingPropertiesForKeys: nil)
        {
            for folder in folders where UUID(uuidString: folder.lastPathComponent) != nil {
                if let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                {
                    for file in files
                    where file.pathExtension == "json"
                        && UUID(uuidString: file.deletingPathExtension().lastPathComponent) != nil
                        && !referenced.contains(file.standardizedFileURL.resolvingSymlinksInPath().path)
                    {
                        try? FileManager.default.removeItem(at: file)
                    }
                }
            }
        }
        return next
    }
}

enum DiaryStorageError: LocalizedError {
    case invalidIndex
    var errorDescription: String? { String(localized: "기록 목록과 일기 파일을 확인하지 못했어요. 저장된 기록을 확인해 주세요.") }
}
