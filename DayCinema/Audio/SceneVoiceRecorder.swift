import Foundation
import AVFoundation
import Observation

@MainActor @Observable
final class SceneVoiceRecorder: NSObject, @preconcurrency AVAudioRecorderDelegate, AVAudioPlayerDelegate {
    private(set) var isRecording = false
    private(set) var isPreviewing = false
    private(set) var previewScope: NarrationPreviewScope?
    private var previewStopTask: Task<Void, Never>?
    private(set) var requestingPermission = false
    private(set) var startedAt: Date?
    var errorMessage: String?
    private var recorder: AVAudioRecorder?
    private var preview: AVAudioPlayer?
    private var temporaryURL: URL?
    private var onSave: ((URL) throws -> Void)?
    private var requestGeneration = 0

    func start(onSave: @escaping (URL) throws -> Void) async {
        guard !isRecording, !requestingPermission else { return }
        stopPreview()
        requestGeneration += 1
        let generation = requestGeneration
        requestingPermission = true
        defer { if generation == requestGeneration { requestingPermission = false } }
        let permitted = await ReelAudioSession.requestRecordingPermission()
        guard generation == requestGeneration else { return }
        guard permitted else {
            errorMessage = NarrationError.permissionDenied.localizedDescription
            return
        }
        do {
            try await ReelAudioSession.activateRecording()
            guard generation == requestGeneration else {
                ReelAudioSession.deactivate()
                return
            }
            let url = URL.temporaryDirectory.appending(path: "DayCinema-voice-\(UUID().uuidString).m4a")
            temporaryURL = url
            let recorder = try AVAudioRecorder(
                url: url,
                settings: [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: 44100,
                    AVNumberOfChannelsKey: 1,
                    AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
                ])
            self.recorder = recorder
            self.onSave = onSave
            recorder.delegate = self
            guard recorder.prepareToRecord(), recorder.record() else { throw NarrationError.cannotRecord }
            startedAt = Date()
            isRecording = true
        } catch {
            errorMessage = error.localizedDescription
            discardTemporaryRecording()
        }
    }

    func finish() {
        guard isRecording, let url = temporaryURL else { return }
        isRecording = false
        recorder?.stop()
        do { try onSave?(url) } catch { errorMessage = error.localizedDescription }
        discardTemporaryRecording()
    }

    func stopAll() {
        requestGeneration += 1
        requestingPermission = false
        finish()
        stopPreview()
    }

    func togglePreview(url: URL, scope: NarrationPreviewScope = .full, sceneDuration: TimeInterval? = nil) async {
        if isPreviewing && previewScope == scope {
            stopPreview()
            return
        }
        stopPreview()
        guard !isRecording, !requestingPermission else { return }
        requestGeneration += 1
        let generation = requestGeneration
        requestingPermission = true
        defer { if generation == requestGeneration { requestingPermission = false } }
        do {
            try await ReelAudioSession.activatePlayback()
            guard generation == requestGeneration else {
                ReelAudioSession.deactivate()
                return
            }
            let player = try AVAudioPlayer(contentsOf: url)
            preview = player
            player.delegate = self
            player.prepareToPlay()
            guard player.play() else { throw NarrationError.cannotPlay }
            isPreviewing = true
            previewScope = scope
            if scope == .scene, let sceneDuration {
                let duration = NarrationPlaybackRange(totalDuration: player.duration, sceneDuration: sceneDuration)
                    .playableDuration
                let deadline = ContinuousClock.now.advanced(by: .seconds(duration))
                previewStopTask = Task { [weak self, weak player] in
                    do { try await Task.sleep(until: deadline, clock: .continuous) } catch { return }
                    guard let self, let player, self.preview === player else { return }
                    self.stopPreview()
                }
            }
        } catch {
            errorMessage = error.localizedDescription
            stopPreview()
        }
    }

    func stopPreview() {
        previewStopTask?.cancel()
        previewStopTask = nil
        previewScope = nil
        preview?.stop()
        preview = nil
        isPreviewing = false
        if !isRecording { ReelAudioSession.deactivate() }
    }

    private func discardTemporaryRecording() {
        recorder?.delegate = nil
        recorder?.stop()
        recorder = nil
        if let temporaryURL { try? FileManager.default.removeItem(at: temporaryURL) }
        temporaryURL = nil
        onSave = nil
        startedAt = nil
        isRecording = false
        ReelAudioSession.deactivate()
    }

    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        guard recorder === self.recorder, isRecording else { return }
        if flag {
            finish()
        } else {
            errorMessage = NarrationError.cannotRecord.localizedDescription
            discardTemporaryRecording()
        }
    }

    func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: (any Error)?) {
        guard recorder === self.recorder else { return }
        errorMessage = error?.localizedDescription ?? NarrationError.cannotRecord.localizedDescription
        discardTemporaryRecording()
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player === preview else { return }
        stopPreview()
    }
}
