import AVFoundation

@MainActor
enum ReelAudioSession {
    private static var active = false
    static func requestRecordingPermission() async -> Bool {
        #if os(macOS)
        return await AVCaptureDevice.requestAccess(for: .audio)
        #else
        return await AVAudioApplication.requestRecordPermission()
        #endif
    }

    static func activateRecording() async throws {
        #if !os(macOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try await activate(session)
        #endif
    }

    static func activatePlayback() async throws {
        #if !os(macOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try await activate(session)
        #endif
    }

    #if !os(macOS)
    private static func activate(_ session: AVAudioSession) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            session.activate(options: []) { activated, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if !activated {
                    continuation.resume(throwing: NarrationError.cannotPlay)
                } else {
                    continuation.resume()
                }
            }
        }
        active = true
    }
    #endif

    static func deactivate() {
        #if !os(macOS)
        guard active else { return }
        active = false
        AVAudioSession.sharedInstance().deactivate(options: .notifyOthersOnDeactivation) { _, _ in }
        #endif
    }
}

enum NarrationError: LocalizedError {
    case permissionDenied, cannotRecord, invalidAudio, cannotPlay
    var errorDescription: String? {
        switch self {
        case .permissionDenied: String(localized: "마이크를 사용할 수 없어요. 기기 설정에서 DayCinema의 마이크 접근을 허용해 주세요.")
        case .cannotRecord: String(localized: "녹음을 시작하지 못했어요. 마이크 연결과 사용 상태를 확인해 주세요.")
        case .invalidAudio: String(localized: "녹음 파일을 읽을 수 없거나 비어 있어요. 다시 녹음해 주세요.")
        case .cannotPlay: String(localized: "녹음을 재생하지 못했어요. 파일과 오디오 연결을 확인해 주세요.")
        }
    }
}
