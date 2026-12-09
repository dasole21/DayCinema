#if DEBUG
import Foundation

struct SceneScenario: Codable, Equatable, Identifiable {
    let id: String
    var title: String
    var background: String
    var action: String
    var mood: String
    var framing: String

    static let samples: [Self] = [
        .init(
            id: "commute", title: "출근길", background: "햇살이 비치는 아침 거리", action: "가방을 메고 걷는다", mood: "산뜻함",
            framing: "전신, 정면"),
        .init(
            id: "cafe", title: "카페에서 잠깐", background: "비가 그친 해 질 무렵, 작은 카페 창가", action: "흰 머그컵을 두 손으로 감싼다",
            mood: "차분함과 안도감", framing: "상반신, 3/4 측면"),
        .init(
            id: "park", title: "공원의 오후", background: "가을 오후의 공원 벤치", action: "앉아서 책을 읽는다", mood: "평온함",
            framing: "앉은 전신, 측면"),
        .init(
            id: "kitchen", title: "저녁 준비", background: "따뜻한 조명의 집 주방", action: "접시에 저녁 음식을 담는다", mood: "포근함",
            framing: "상반신, 정면"),
        .init(
            id: "home", title: "집으로 가는 길", background: "가로등이 켜진 밤 골목", action: "천천히 걸으며 하늘을 본다", mood: "잔잔한 여운",
            framing: "전신, 3/4 정면")
    ]
}

struct VisualReview: Codable, Equatable {
    // nil은 미확인이다. 미확인을 성공으로 집계하지 않는다.
    var face: Bool?
    var hair: Bool?
    var outfit: Bool?
    var build: Bool?
    var scene: Bool?
    var notes = ""

    var isComplete: Bool { [face, hair, outfit, build, scene].allSatisfy { $0 != nil } }
    var passed: Bool? {
        guard isComplete else { return nil }
        return [face, hair, outfit, build, scene].allSatisfy { $0 == true }
    }
}

struct SceneResult: Codable, Equatable, Identifiable {
    var scenario: SceneScenario
    var imageFile: String?
    var review = VisualReview()
    var id: String { scenario.id }
}

struct GenerationRequest: Codable, Equatable, Identifiable {
    let id: UUID
    let experimentID: UUID
    let sceneID: String?
    let sourceImageFile: String?
    let concepts: [String]
}

struct GenerationRecord: Codable, Equatable {
    let request: GenerationRequest
    let outputFile: String
    let createdAt: Date
}

struct GenerationExperiment: Codable, Equatable {
    let id: UUID
    let createdAt: Date
    var profile: CharacterProfile
    var importedReferenceFile: String?
    var characterImageFile: String?
    var scenes: [SceneResult]
    var records: [GenerationRecord] = []

    init(profile: CharacterProfile = CharacterProfile()) {
        id = UUID()
        createdAt = Date()
        self.profile = profile
        scenes = SceneScenario.samples.map { SceneResult(scenario: $0) }
    }

    static let styleConcept = "통일된 일러스트 화풍. 한 명의 같은 주인공."

    func request(sceneID: String? = nil) throws -> GenerationRequest {
        var concepts = [Self.styleConcept, profile.description]
        let source: String?
        if let sceneID {
            guard let scene = scenes.first(where: { $0.id == sceneID }) else { throw ExperimentError.unknownScene }
            guard let characterImageFile else { throw ExperimentError.missingCharacter }
            source = characterImageFile
            concepts.append("기준 이미지 속 동일한 인물의 얼굴, 머리, 안경, 체형과 의상을 유지한다.")
            concepts.append(
                "배경: \(scene.scenario.background). 행동: \(scene.scenario.action). 분위기: \(scene.scenario.mood). 구도: \(scene.scenario.framing)."
            )
        } else {
            source = importedReferenceFile
            concepts.append("캐릭터 기준 이미지. 얼굴과 의상 특징이 보이는 정면 전신. 단순한 배경.")
            if source != nil { concepts.append("참고 이미지의 인물을 바탕으로 캐릭터를 만든다.") }
        }
        return GenerationRequest(
            id: UUID(), experimentID: id, sceneID: sceneID, sourceImageFile: source, concepts: concepts)
    }

    mutating func accept(_ request: GenerationRequest, outputFile: String) throws {
        guard request.experimentID == id,
            !records.contains(where: { $0.request.id == request.id })
        else { throw ExperimentError.staleRequest }
        let current = try self.request(sceneID: request.sceneID)
        guard current.concepts == request.concepts,
            current.sourceImageFile == request.sourceImageFile
        else { throw ExperimentError.staleRequest }
        if let sceneID = request.sceneID {
            guard let index = scenes.firstIndex(where: { $0.id == sceneID }) else { throw ExperimentError.unknownScene }
            scenes[index].imageFile = outputFile
            scenes[index].review = VisualReview()
        } else {
            // 기준 캐릭터가 바뀌면 과거 장면의 판정을 새 캐릭터의 결과처럼 표시하지 않는다.
            characterImageFile = outputFile
            for index in scenes.indices {
                scenes[index].imageFile = nil
                scenes[index].review = VisualReview()
            }
        }
        records.append(GenerationRecord(request: request, outputFile: outputFile, createdAt: Date()))
    }
}

enum ExperimentError: LocalizedError {
    case missingCharacter, unknownScene, staleRequest, invalidImage, lockedProfile

    var errorDescription: String? {
        switch self {
        case .missingCharacter: String(localized: "먼저 기준 캐릭터 이미지를 생성해 주세요.")
        case .unknownScene: String(localized: "장면을 찾을 수 없습니다.")
        case .staleRequest: String(localized: "생성 중 기준 정보가 바뀌었습니다. 다시 생성해 주세요.")
        case .invalidImage: String(localized: "읽을 수 있는 이미지 파일을 선택해 주세요.")
        case .lockedProfile: String(localized: "기준 캐릭터 확정 후에는 새 실험에서 외형을 변경해 주세요.")
        }
    }
}
#endif
