#if DEBUG
import Foundation
import Observation

@MainActor @Observable
final class ExperimentStore {
    private(set) var experiment = GenerationExperiment()
    private(set) var isLoaded = false
    let directory: URL

    init(directory: URL) { self.directory = directory }

    static func applicationStore() -> ExperimentStore {
        let root = URL.applicationSupportDirectory.appending(path: "GenerationLab", directoryHint: .isDirectory)
        return ExperimentStore(directory: root)
    }

    func load() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let manifest = directory.appending(path: "experiment.json")
        if FileManager.default.fileExists(atPath: manifest.path) {
            experiment = try JSONDecoder().decode(GenerationExperiment.self, from: Data(contentsOf: manifest))
        }
        isLoaded = true
    }

    func save(_ candidate: GenerationExperiment) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(candidate)
        try data.write(to: directory.appending(path: "experiment.json"), options: .atomic)
        experiment = candidate
    }

    func newExperiment() throws { try save(GenerationExperiment()) }

    func updateProfile(_ profile: CharacterProfile) throws {
        guard experiment.characterImageFile == nil else { throw ExperimentError.lockedProfile }
        var candidate = experiment
        candidate.profile = profile
        try save(candidate)
    }

    func importReference(from url: URL) throws {
        try importReference(data: Data(contentsOf: url))
    }

    func importReference(data: Data) throws {
        guard experiment.characterImageFile == nil else { throw ExperimentError.lockedProfile }
        let file = try storeImage(data: data)
        var candidate = experiment
        candidate.importedReferenceFile = file
        do { try save(candidate) } catch {
            try? FileManager.default.removeItem(at: imageURL(file))
            throw error
        }
    }

    func removeImportedReference() throws {
        guard experiment.characterImageFile == nil else { throw ExperimentError.lockedProfile }
        var candidate = experiment
        candidate.importedReferenceFile = nil
        try save(candidate)
    }

    func accept(_ request: GenerationRequest, from temporaryURL: URL) throws {
        // OS가 반환한 URL은 임시 파일이므로 시스템 생성 화면이 닫히기 전에 복사한다.
        let file = try storeImage(from: temporaryURL)
        var candidate = experiment
        do {
            try candidate.accept(request, outputFile: file)
            try save(candidate)
        } catch {
            try? FileManager.default.removeItem(at: imageURL(file))
            throw error
        }
    }

    func updateReview(sceneID: String, review: VisualReview) throws {
        var candidate = experiment
        guard let index = candidate.scenes.firstIndex(where: { $0.id == sceneID }) else {
            throw ExperimentError.unknownScene
        }
        guard candidate.scenes[index].imageFile != nil else { throw ExperimentError.invalidImage }
        candidate.scenes[index].review = review
        try save(candidate)
    }

    func imageURL(_ filename: String) -> URL { directory.appending(path: filename) }

    private func storeImage(from url: URL) throws -> String {
        try storeImage(data: Data(contentsOf: url))
    }

    private func storeImage(data: Data) throws -> String {
        do { return try LocalImageFiles.save(data, to: directory) } catch DayCinemaError.invalidImage {
            throw ExperimentError.invalidImage
        }
    }

    func reportData() throws -> Data {
        var evidence: [String: Data] = [:]
        let files =
            experiment.records.map(\.outputFile)
            + [experiment.importedReferenceFile, experiment.characterImageFile].compactMap { $0 }
        for file in Set(files) { evidence[file] = try Data(contentsOf: imageURL(file)) }
        let report = ExperimentReport(
            exportedAt: Date(), operatingSystem: ProcessInfo.processInfo.operatingSystemVersionString,
            experiment: experiment, images: evidence
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(report)
    }
}

struct ExperimentReport: Codable {
    let exportedAt: Date
    let operatingSystem: String
    let experiment: GenerationExperiment
    // JSON에 이미지를 base64로 포함해 임시 URL이나 기기 경로에 의존하지 않는다.
    let images: [String: Data]
}
#endif
