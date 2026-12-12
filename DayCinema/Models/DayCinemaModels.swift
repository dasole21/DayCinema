import Foundation

struct CharacterSnapshot: Codable, Equatable, Identifiable {
    let id: UUID
    let profile: CharacterProfile
    let imageFile: String
    var frontReferenceFile: String?
    // 이전 세 방향 사진 데이터는 보존하며 새 생성 입력에는 포함하지 않는다.
    var sideReferenceFile: String?
    var standingReferenceFile: String?
    var allImageFiles: Set<String> {
        Set([imageFile, frontReferenceFile, sideReferenceFile, standingReferenceFile].compactMap { $0 })
    }
}

struct CharacterDraft: Codable, Equatable {
    var id = UUID()
    var editingCharacterID: UUID?
    var baseImageFile: String?
    var profile: CharacterProfile = .empty
    var referenceFile: String?
    var sideReferenceFile: String?
    var standingReferenceFile: String?
    var referenceFiles: [String] { [referenceFile, sideReferenceFile, standingReferenceFile].compactMap { $0 } }
    func file(for angle: ReferenceAngle) -> String? {
        switch angle {
        case .front: referenceFile
        case .side: sideReferenceFile
        case .standing: standingReferenceFile
        }
    }
    mutating func setFile(_ filename: String?, for angle: ReferenceAngle) {
        switch angle {
        case .front: referenceFile = filename
        case .side: sideReferenceFile = filename
        case .standing: standingReferenceFile = filename
        }
    }
    var candidate: GeneratedSceneImage?
}

struct SceneContent: Codable, Equatable {
    var title = ""
    var action = ""
    var background = ""
    var mood = ""
    var time = ""
    var weather = ""
    var expression = ""
    var props = ""
    var framing = ""
    var outfit = ""
    var caption = ""
    var duration: Double = 5

    var isReady: Bool {
        !action.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !background.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var visualDescription: String {
        """
        배경: \(background). 행동: \(action). 분위기: \(mood).
        시간대: \(time). 날씨와 계절: \(weather). 표정과 자세: \(expression).
        소품: \(props). 구도: \(framing). 장면 의상: \(outfit).
        """
    }
}

struct ImageGenerationInput: Codable, Equatable, Identifiable {
    let id: UUID
    let concepts: [String]
    let sourceFile: String?
    // 캐릭터 생성은 선택한 참고 사진 한 장만 전달한다. 이전 입력의 배열 필드는 호환을 위해 유지한다.
    var referenceFiles: [String]?
    var contextID: UUID?
    var additionalSourceFiles: [String]?
    var allSourceFiles: [String] { [sourceFile].compactMap { $0 } + (additionalSourceFiles ?? []) }

    init(
        concepts: [String], sourceFile: String?, referenceFiles: [String]? = nil, contextID: UUID? = nil,
        additionalSourceFiles: [String]? = nil
    ) {
        id = UUID()
        self.concepts = concepts
        self.sourceFile = sourceFile
        self.referenceFiles = referenceFiles
        self.contextID = contextID
        self.additionalSourceFiles = additionalSourceFiles
    }

    func matches(_ other: Self) -> Bool {
        concepts == other.concepts && sourceFile == other.sourceFile && referenceFiles == other.referenceFiles
            && contextID == other.contextID && (additionalSourceFiles ?? []) == (other.additionalSourceFiles ?? [])
    }
}

enum ImageOrigin: String, Codable { case uploaded }

struct GeneratedSceneImage: Codable, Equatable {
    let filename: String
    let input: ImageGenerationInput
    // nil은 기존 AI 생성 이미지와 호환한다.
    var origin: ImageOrigin?
}

struct DiaryScene: Codable, Equatable, Identifiable {
    var id = UUID()
    var content = SceneContent()
    var image: GeneratedSceneImage?
    var candidate: GeneratedSceneImage?
    // 이전 저장 형식. 새 선택은 castBinding에 기본값 연결과 추가 인물을 분리해 저장한다.
    var characterOverride: CharacterSnapshot?
    var charactersOverride: [CharacterSnapshot]?
    var narration: SceneNarration?
    var castBinding: SceneCastBinding?
    var selectedCharacters: [CharacterSnapshot]? { charactersOverride ?? characterOverride.map { [$0] } }
    var followsDiaryCharacter: Bool { castBinding?.usesDiaryDefault ?? (selectedCharacters == nil) }

    var displayTitle: String { content.title.isEmpty ? String(localized: "이름 없는 장면") : content.title }
    var isUntouched: Bool {
        content == SceneContent() && image == nil && candidate == nil && narration == nil
            && characterOverride == nil && charactersOverride == nil
            && (castBinding == nil || (castBinding?.usesDiaryDefault == true && castBinding?.additionalCharacters.isEmpty == true))
    }
    nonisolated var playbackCaption: String {
        if !content.caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return content.caption }
        if let _ = image { return "" }
        if !content.action.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return content.action }
        return content.title
    }
    nonisolated var isPlayable: Bool {
        if let _ = image { return true }
        if let _ = narration { return true }
        return !playbackCaption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct DiaryRecord: Codable, Equatable, Identifiable {
    let id: UUID
    var date: Date
    var recordedDay: DiaryDay?
    // 이전 기록의 실제 작성 시각은 복원할 수 없으므로 optional로 둔다.
    var createdAt: Date?
    var calendarDay: DiaryDay { recordedDay ?? DiaryDay(date: date) }
    var title = ""
    var summary = ""
    var mood = "평온"
    var outfit: String
    // 일기를 시작할 때의 캐릭터를 보관한다. 기본 캐릭터 변경은 기존 일기에 전파하지 않는다.
    var character: CharacterSnapshot?
    var scenes: [DiaryScene]
    var isPublished = false
    var updatedAt: Date

    init(character: CharacterSnapshot?, date: Date = Date()) {
        id = UUID()
        self.date = date
        recordedDay = DiaryDay(date: date)
        createdAt = Date()
        updatedAt = createdAt ?? date
        self.character = character
        outfit = character?.profile.outfit ?? ""
        scenes = [DiaryScene()]
    }

    var displayTitle: String { title.isEmpty ? String(localized: "아직 이름 없는 하루") : title }
    var readyScenes: [DiaryScene] { scenes.filter(\.isPlayable) }

    var hasEntryContent: Bool {
        if [title, summary].contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            return true
        }
        // 기본 기분·구도·재생 시간과 빈 장면 카드는 사용자가 남긴 내용으로 보지 않는다.
        return scenes.contains { scene in
            scene.image != nil || scene.candidate != nil || scene.narration != nil
                || [scene.content.title, scene.content.action, scene.content.background, scene.content.caption,
                    scene.content.time, scene.content.weather, scene.content.expression, scene.content.props,
                    scene.content.outfit]
                    .contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
    }

    func characters(for scene: DiaryScene) -> [CharacterSnapshot] {
        if let binding = scene.castBinding { return binding.resolved(defaultCharacter: character) }
        return scene.selectedCharacters ?? character.map { [$0] } ?? []
    }

    mutating func migrateLegacyCastBindings() {
        for index in scenes.indices where scenes[index].castBinding == nil {
            let legacy = scenes[index].selectedCharacters
            let includesDefault =
                legacy == nil || (character != nil && legacy?.contains(where: { $0.id == character?.id }) == true)
            // 현재 인물 목록과 이미지는 유지하고, 기본 주인공과 추가 인물의 연결만 분리한다.
            scenes[index].castBinding = SceneCastBinding(
                usesDiaryDefault: includesDefault,
                additionalCharacters: (legacy ?? []).filter { !includesDefault || $0.id != character?.id })
        }
    }
    func character(for scene: DiaryScene) -> CharacterSnapshot? { characters(for: scene).first }

    func outfit(for character: CharacterSnapshot, in scene: DiaryScene) -> String {
        let sceneOutfit = scene.content.outfit.trimmingCharacters(in: .whitespacesAndNewlines)
        if !sceneOutfit.isEmpty { return sceneOutfit }
        // 기존 일기의 기본 의상은 기록 당시 값으로 보존한다. 추가 인물은 각자의 기본값을 쓴다.
        if scene.followsDiaryCharacter && character.id == self.character?.id,
            !outfit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        {
            return outfit
        }
        return character.profile.outfit
    }

    func generationInput(for scene: DiaryScene) throws -> ImageGenerationInput {
        let cast = characters(for: scene)
        guard let character = cast.first else { throw DayCinemaError.missingCharacter }
        guard scene.content.isReady else { throw DayCinemaError.incompleteScene }
        // 의상을 지정하지 않은 장면은 기존 프롬프트 문구를 유지해 불필요한 이미지 갱신 표시를 줄인다.
        let hasSceneOutfit = !scene.content.outfit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if cast.count > 1 {
            let descriptions = cast.enumerated()
                .map { index, character in
                    var profile = character.profile
                    profile.outfit = outfit(for: character, in: scene)
                    return "등장인물 \(index + 1): \(profile.description)"
                }
            return ImageGenerationInput(
                concepts: [
                    "통일된 일러스트 화풍. 서로 다른 \(cast.count)명의 등장인물을 한 장면에 함께 그린다. 각 인물의 얼굴과 특징을 섞지 않는다."
                ] + descriptions + [
                    hasSceneOutfit
                        ? "기준 이미지는 등장인물 설명과 같은 순서다. 얼굴, 머리와 체형은 유지하되 의상은 위 등장인물 설명에 지정된 의상을 따른다. 기준 이미지 속 의상보다 장면에 지정한 의상을 우선한다."
                        : "기준 이미지는 등장인물 설명과 같은 순서다. 각 인물의 얼굴, 머리, 체형과 기본 의상을 유지한다. 장면 의상을 지정했다면 장면 설명의 대상 인물에 적용한다.",
                    scene.content.visualDescription,
                ], sourceFile: character.imageFile, contextID: scene.id,
                additionalSourceFiles: cast.dropFirst().map(\.imageFile))
        }
        var profile = character.profile
        profile.outfit = outfit(for: character, in: scene)
        return ImageGenerationInput(
            concepts: [
                "통일된 일러스트 화풍. 한 명의 같은 주인공.",
                profile.description,
                hasSceneOutfit
                    ? "기준 이미지와 동일한 얼굴, 머리, 특징과 체형을 유지한다. 의상은 위 인물 설명에 지정된 의상을 따른다. 기준 이미지 속 의상보다 장면에 지정한 의상을 우선한다."
                    : "기준 이미지와 동일한 얼굴, 머리, 특징과 체형을 유지한다. 오늘의 기본 의상: \(scene.followsDiaryCharacter ? outfit : character.profile.outfit). 장면 의상 지정이 있으면 해당 장면 의상만 변경한다.",
                scene.content.visualDescription,
            ], sourceFile: character.imageFile, contextID: scene.id)
    }

    func needsImageUpdate(_ scene: DiaryScene) -> Bool {
        guard let image = scene.image else { return false }
        if image.origin == .uploaded { return false }
        guard let input = try? generationInput(for: scene) else { return true }
        return !image.input.matches(input)
    }
}

struct DayCinemaLibrary: Codable, Equatable {
    var schemaVersion = 1
    var hasSeenWelcome = false
    var character: CharacterSnapshot?
    var characterDraft: CharacterDraft?
    var characterEditDrafts: [CharacterDraft]?
    // 기존 단일 캐릭터 저장 파일도 읽도록 optional로 추가한다.
    var savedCharacters: [CharacterSnapshot]?
    var characters: [CharacterSnapshot] {
        var result = savedCharacters ?? []
        if let character, !result.contains(where: { $0.id == character.id }) { result.append(character) }
        return result
    }
    var diaries: [DiaryRecord] = []

    var audioFiles: Set<String> {
        Set(diaries.flatMap { $0.scenes.compactMap { $0.narration?.filename } })
    }

    var imageFiles: Set<String> {
        var files: Set<String> = []
        for character in characters { files.formUnion(character.allImageFiles) }
        for draft in (characterDraft.map { [$0] } ?? []) + (characterEditDrafts ?? []) {
            files.formUnion(draft.referenceFiles)
            if let baseImageFile = draft.baseImageFile { files.insert(baseImageFile) }
            if let candidate = draft.candidate { files.insert(candidate.filename) }
        }
        for diary in diaries {
            if let character = diary.character { files.formUnion(character.allImageFiles) }
            for scene in diary.scenes {
                for character in (scene.selectedCharacters ?? []) + (scene.castBinding?.additionalCharacters ?? []) {
                    files.formUnion(character.allImageFiles)
                }
                if let image = scene.image { files.insert(image.filename) }
                if let candidate = scene.candidate { files.insert(candidate.filename) }
            }
        }
        return files
    }
}

enum DayCinemaError: LocalizedError {
    case invalidImage, missingCharacter, incompleteScene, missingRecord, staleImage, sceneLimit, lastScene,
        unsupportedSchema

    var errorDescription: String? {
        switch self {
        case .invalidImage: String(localized: "이미지 파일을 읽을 수 없어요. 다른 이미지를 선택해 주세요.")
        case .missingCharacter: String(localized: "먼저 주인공을 만들고 이 일기에 연결해 주세요.")
        case .incompleteScene: String(localized: "어디에서 무슨 일이 있었는지 적어 주세요.")
        case .missingRecord: String(localized: "기록을 찾을 수 없어요.")
        case .staleImage: String(localized: "생성할 때의 설정과 달라졌어요. 이미지를 다시 만들어 주세요.")
        case .sceneLimit: String(localized: "한 편에는 최대 8개의 장면을 담을 수 있어요.")
        case .lastScene: String(localized: "장면은 하나 이상 남겨 주세요.")
        case .unsupportedSchema: String(localized: "이 버전에서 읽을 수 없는 기록이에요. 앱 업데이트를 확인해 주세요.")
        }
    }
}

enum ReferenceAngle: String, CaseIterable, Identifiable, Hashable {
    case front, side, standing
    var id: String { rawValue }
}
