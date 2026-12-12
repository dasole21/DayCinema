import Foundation
import Testing
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
@testable import DayCinema

@Suite("생성 요청과 실제 이미지 품질 판정의 경계")
@MainActor
struct GenerationExperimentTests {
    @Test("새 장면의 분위기는 비어 있고 저장된 분위기는 유지")
    func sceneMoodDefaultsToEmptyAndPreservesSavedValue() throws {
        #expect(SceneContent().mood.isEmpty)
        var scene = SceneContent()
        scene.mood = "차분함"
        let data = try JSONEncoder().encode(scene)
        let restored = try JSONDecoder().decode(SceneContent.self, from: data)
        #expect(restored.mood == "차분함")
    }

    @Test("새 장면의 구도는 비어 있고 저장된 구도는 유지")
    func sceneFramingDefaultsToEmptyAndPreservesSavedValue() throws {
        #expect(SceneContent().framing.isEmpty)
        var scene = SceneContent()
        scene.framing = "상반신, 정면"
        let data = try JSONEncoder().encode(scene)
        let restored = try JSONDecoder().decode(SceneContent.self, from: data)
        #expect(restored.framing == "상반신, 정면")
    }

    @Test("기준 캐릭터 없이는 장면 생성 금지")
    func sceneRequiresCharacter() throws {
        let experiment = GenerationExperiment()
        #expect(throws: ExperimentError.self) { try experiment.request(sceneID: "cafe") }
        #expect(try experiment.request().sourceImageFile == nil)
    }

    @Test("가져온 사진은 캐릭터 생성 입력, 확정 캐릭터는 모든 장면 입력")
    func importedPhotoAndCharacterHaveDifferentRoles() throws {
        var experiment = GenerationExperiment()
        experiment.importedReferenceFile = "photo.png"
        let character = try experiment.request()
        #expect(character.sourceImageFile == "photo.png")
        try experiment.accept(character, outputFile: "character.png")
        for scene in experiment.scenes {
            let request = try experiment.request(sceneID: scene.id)
            #expect(request.sourceImageFile == "character.png")
            #expect(request.concepts.contains(experiment.profile.description))
            #expect(request.concepts.contains(GenerationExperiment.styleConcept))
        }
    }

    @Test("앞 장면 결과를 다음 장면 기준으로 연결하지 않음")
    func doesNotAccumulateCharacterDrift() throws {
        var experiment = try withCharacter()
        try experiment.accept(experiment.request(sceneID: "commute"), outputFile: "commute.png")
        let cafe = try experiment.request(sceneID: "cafe")
        #expect(cafe.sourceImageFile == "character.png")
        #expect(cafe.concepts.contains { $0.contains("작은 카페 창가") })
        #expect(!cafe.concepts.contains { $0.contains("가방을 메고") })
    }

    @Test("다른 실험이나 외형이 바뀐 요청의 늦은 완료는 거부")
    func rejectsStaleCompletion() throws {
        var experiment = GenerationExperiment()
        let old = try experiment.request()
        experiment.profile.hair = "금발 긴 머리"
        #expect(throws: ExperimentError.self) { try experiment.accept(old, outputFile: "stale.png") }
        var other = GenerationExperiment()
        #expect(throws: ExperimentError.self) { try other.accept(old, outputFile: "other.png") }
        #expect(experiment.characterImageFile == nil)
        #expect(other.characterImageFile == nil)
    }

    @Test("같은 생성 완료를 중복 수신해도 재확정하지 않음")
    func rejectsDuplicateCompletion() throws {
        var experiment = GenerationExperiment()
        let request = try experiment.request()
        try experiment.accept(request, outputFile: "character.png")
        #expect(throws: ExperimentError.self) { try experiment.accept(request, outputFile: "duplicate.png") }
        #expect(experiment.characterImageFile == "character.png")
        #expect(experiment.records.count == 1)
    }

    @Test("장면 재생성 시 그 장면의 판정만 초기화")
    func regenerationRequiresNewReview() throws {
        var experiment = try withCharacter()
        for id in ["commute", "cafe"] {
            try experiment.accept(experiment.request(sceneID: id), outputFile: "\(id).png")
        }
        experiment.scenes[0].review = allMatchedReview
        experiment.scenes[1].review = allMatchedReview
        try experiment.accept(experiment.request(sceneID: "commute"), outputFile: "new.png")
        #expect(experiment.scenes[0].review.passed == nil)
        #expect(experiment.scenes[1].review.passed == true)
        #expect(experiment.records.count == 4)
    }

    @Test("기준 캐릭터 교체 시 이전 장면과 판정을 새 결과로 재사용하지 않음")
    func replacingCharacterInvalidatesScenes() throws {
        var experiment = try withCharacter()
        try experiment.accept(experiment.request(sceneID: "cafe"), outputFile: "cafe.png")
        experiment.scenes[1].review = allMatchedReview
        try experiment.accept(experiment.request(), outputFile: "new-character.png")
        #expect(experiment.scenes.allSatisfy { $0.imageFile == nil && $0.review.passed == nil })
        #expect(try experiment.request(sceneID: "home").sourceImageFile == "new-character.png")
    }

    @Test("미확인은 일관성 성공으로 집계하지 않음")
    func incompleteReviewDoesNotPass() {
        var review = allMatchedReview
        #expect(review.passed == true)
        review.face = nil
        #expect(!review.isComplete)
        #expect(review.passed == nil)
        review.face = false
        #expect(review.passed == false)
    }

    @Test("임시 생성 파일 삭제 후에도 기준·장면 이미지와 요청 기록 복구")
    func persistsImagesBeforeTemporaryFilesDisappear() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = ExperimentStore(directory: fixture.root.appending(path: "store"))
        try store.load()
        try store.importReference(from: fixture.image)
        let imported = try #require(store.experiment.importedReferenceFile)
        try store.accept(store.experiment.request(), from: fixture.image)
        try store.accept(store.experiment.request(sceneID: "cafe"), from: fixture.image)
        try store.updateReview(sceneID: "cafe", review: allMatchedReview)
        try FileManager.default.removeItem(at: fixture.image)

        let restored = ExperimentStore(directory: store.directory)
        try restored.load()
        #expect(restored.experiment == store.experiment)
        #expect(FileManager.default.fileExists(atPath: restored.imageURL(imported).path))
        let base = try #require(restored.experiment.characterImageFile)
        #expect(CGImageSourceCreateWithURL(restored.imageURL(base) as CFURL, nil) != nil)
        #expect(restored.experiment.scenes[1].review.passed == true)
    }

    @Test("잘못된 이미지·임시 파일 유실 시 이전 확정 결과 보존")
    func failedSaveDoesNotReplaceExistingEvidence() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = ExperimentStore(directory: fixture.root.appending(path: "store"))
        try store.load()
        try store.accept(store.experiment.request(), from: fixture.image)
        let before = store.experiment
        let bad = fixture.root.appending(path: "bad.txt")
        try Data("not an image".utf8).write(to: bad)
        #expect(throws: ExperimentError.self) { try store.accept(store.experiment.request(), from: bad) }
        #expect(throws: (any Error).self) {
            try store.accept(store.experiment.request(), from: fixture.root.appending(path: "missing.png"))
        }
        #expect(store.experiment == before)
    }

    @Test("기준 캐릭터 확정 후 외형·참고 이미지 변경 차단")
    func locksGenerationInputs() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = ExperimentStore(directory: fixture.root.appending(path: "store"))
        try store.load()
        try store.accept(store.experiment.request(), from: fixture.image)
        let originalProfile = store.experiment.profile
        var profile = originalProfile
        profile.outfit = "검은 코트"
        #expect(throws: ExperimentError.self) { try store.updateProfile(profile) }
        #expect(throws: ExperimentError.self) { try store.importReference(from: fixture.image) }
        #expect(throws: ExperimentError.self) { try store.removeImportedReference() }
        #expect(store.experiment.profile == originalProfile)
    }

    @Test("실패한 manifest 저장은 메모리 결과와 확정 파일을 변경하지 않음")
    func manifestFailureKeepsCurrentExperiment() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = ExperimentStore(directory: fixture.root.appending(path: "store"))
        try store.load()
        let before = store.experiment
        // 파일이 있어야 하는 위치를 디렉터리로 만들어 실제 쓰기 실패를 재현한다.
        try FileManager.default.createDirectory(
            at: store.directory.appending(path: "experiment.json"), withIntermediateDirectories: true)
        #expect(throws: (any Error).self) { try store.accept(store.experiment.request(), from: fixture.image) }
        #expect(store.experiment == before)
        let files = try FileManager.default.contentsOfDirectory(atPath: store.directory.path)
        #expect(files == ["experiment.json"])
    }

    @Test("내보낸 보고서만으로 원본·기준·장면 이미지와 판정 재검토 가능")
    func reportContainsActualEvidence() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = ExperimentStore(directory: fixture.root.appending(path: "store"))
        try store.load()
        try store.importReference(from: fixture.image)
        try store.accept(store.experiment.request(), from: fixture.image)
        try store.accept(store.experiment.request(sceneID: "cafe"), from: fixture.image)
        let report = try JSONDecoder().decode(ExperimentReport.self, from: store.reportData())
        #expect(report.images.count == 3)
        #expect(report.experiment.scenes[1].review.passed == nil)
        for data in report.images.values {
            #expect(data == (try Data(contentsOf: fixture.image)))
        }
        #expect(!report.operatingSystem.isEmpty)
    }

    private func withCharacter() throws -> GenerationExperiment {
        var experiment = GenerationExperiment()
        try experiment.accept(experiment.request(), outputFile: "character.png")
        return experiment
    }

    private var allMatchedReview: VisualReview {
        VisualReview(
            face: true, hair: true, outfit: true, build: true, scene: true, notes: "테스트 픽스처의 판정이며 실제 이미지 품질 검증이 아님")
    }
}

struct Fixture {
    let root: URL
    let image: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        image = root.appending(path: "temporary.png")
        // 단색 파일은 입출력 테스트 전용이다. 생성 이미지의 일관성 증거로 사용하지 않는다.
        let context = try #require(
            CGContext(
                data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 32,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 0.2, green: 0.6, blue: 0.4, alpha: 1))
        context
            .fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        let cgImage = try #require(context.makeImage())
        let destination = try #require(
            CGImageDestinationCreateWithURL(image as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, cgImage, nil)
        #expect(CGImageDestinationFinalize(destination))
    }

    func remove() { try? FileManager.default.removeItem(at: root) }
}
