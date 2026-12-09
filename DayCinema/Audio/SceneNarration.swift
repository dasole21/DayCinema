import Foundation

struct SceneNarration: Codable, Equatable {
    let filename: String
    let duration: TimeInterval
}

struct TheaterNarrationCue: Equatable {
    let sceneID: UUID
    let filename: String
    let offset: TimeInterval
    let remaining: TimeInterval

    init?(playback: TheaterPlayback) {
        guard playback.isPlaying, !playback.hasEnded, let scene = playback.current,
            let narration = scene.narration
        else { return nil }
        let end = min(playback.duration, narration.duration)
        guard playback.elapsed < end else { return nil }
        sceneID = scene.id
        filename = narration.filename
        offset = playback.elapsed
        remaining = end - playback.elapsed
    }
}
