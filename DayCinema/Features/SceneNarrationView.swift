import SwiftUI
import AVFoundation

struct SceneNarrationView: View {
    let store: DayCinemaStore
    let diaryID: UUID
    let sceneID: UUID
    @Environment(\.scenePhase) private var scenePhase
    @State private var recorder = SceneVoiceRecorder()
    @State private var deleting = false

    private var scene: DiaryScene? { store.diary(diaryID)?.scenes.first { $0.id == sceneID } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("이 장면에 목소리를 남겨요")
                    .font(.headline)
                    .foregroundStyle(ReelStyle.ink)
                Spacer()
                ContentRightsNotice(context: .narration, showsSummary: false, compact: true)
            }
            Text("상영 중 목소리는 장면이 끝나면 멈춰요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            if let scene {
                if let narration = scene.narration {
                    let range = NarrationPlaybackRange(
                        totalDuration: narration.duration, sceneDuration: scene.content.duration)
                    Text(
                        "전체 \(range.totalDuration.formatted(.number.precision(.fractionLength(1)).locale(AppLanguage.locale)))초 · 상영 0–\(range.playableDuration.formatted(.number.precision(.fractionLength(1)).locale(AppLanguage.locale)))초"
                    )
                    .font(.subheadline)
                    .monospacedDigit()
                    if range.excludedDuration > 0 {
                        Text(
                            "\(range.playableDuration.formatted(.number.precision(.fractionLength(1)).locale(AppLanguage.locale)))–\(range.totalDuration.formatted(.number.precision(.fractionLength(1)).locale(AppLanguage.locale)))초 구간(\(range.excludedDuration.formatted(.number.precision(.fractionLength(1)).locale(AppLanguage.locale)))초)은 상영에서 제외돼요. 원본은 그대로 보관해요."
                        )
                        .font(.caption)
                        .foregroundStyle(ReelStyle.amber)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Button(
                            recorder.previewScope == .full ? "전체 듣기 중단" : "전체 녹음 듣기",
                            systemImage: recorder.previewScope == .full ? "stop.fill" : "play.fill"
                        ) {
                            Task { await recorder.togglePreview(url: store.audioURL(narration.filename)) }
                        }
                        .accessibilityIdentifier("narration-preview-full")
                        Button(
                            recorder.previewScope == .scene ? "상영 구간 듣기 중단" : "상영 구간 듣기",
                            systemImage: recorder.previewScope == .scene ? "stop.fill" : "play.rectangle"
                        ) {
                            Task {
                                await recorder.togglePreview(
                                    url: store.audioURL(narration.filename), scope: .scene,
                                    sceneDuration: scene.content.duration)
                            }
                        }
                        .accessibilityIdentifier("narration-preview-scene")
                        Button("녹음 삭제", systemImage: "trash", role: .destructive) { deleting = true }
                    }
                    .font(.subheadline)
                    .disabled(recorder.isRecording || recorder.requestingPermission)

                }
                if recorder.isRecording {
                    TimelineView(.animation(minimumInterval: 0.2)) { context in
                        let seconds = Int(max(0, context.date.timeIntervalSince(recorder.startedAt ?? context.date)))
                        Label("녹음 중 · \(seconds)초", systemImage: "record.circle.fill")
                            .foregroundStyle(.red)
                            .monospacedDigit()
                    }
                    Button("녹음 마치고 저장", systemImage: "stop.fill") { recorder.finish() }
                        .buttonStyle(ReelButtonStyle())
                        .accessibilityIdentifier("narration-stop")
                } else {
                    Button(scene.narration == nil ? "목소리 녹음하기" : "다시 녹음하기", systemImage: "mic.fill") {
                        Task {
                            await recorder.start { url in
                                do { try store.saveNarration(from: url, diaryID: diaryID, sceneID: sceneID) } catch {
                                    store.errorMessage = error.localizedDescription
                                    throw error
                                }
                            }
                        }
                    }
                    .buttonStyle(ReelButtonStyle(secondary: true))
                    .disabled(recorder.requestingPermission)
                    .accessibilityIdentifier("narration-record")
                }
                if recorder.requestingPermission { ProgressView("오디오 준비 중") }
            }
        }
        .padding(18)
        .background(ReelStyle.sceneSectionSurface, in: RoundedRectangle(cornerRadius: 18))
        .onDisappear { recorder.stopAll() }
        .onChange(of: scene?.content.duration) { _, _ in recorder.stopPreview() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background || (phase != .active && !recorder.requestingPermission) { recorder.stopAll() }
        }
        #if !os(macOS)
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.didBecomeInactiveNotification)) {
            notification in
            if let context = notification.userInfo?[AVAudioSession.deactivationContextKey]
                as? AVAudioSession.DeactivationContext,
                context.source == .system
            {
                recorder.stopAll()
            }
        }
        #endif
        .alert(
            "녹음을 완료하지 못했어요",
            isPresented: Binding(get: { recorder.errorMessage != nil }, set: { if !$0 { recorder.errorMessage = nil } })
        ) {
            Button("확인") { recorder.errorMessage = nil }
        } message: {
            Text(recorder.errorMessage ?? "")
        }
        .alert("이 장면의 녹음을 삭제할까요?", isPresented: $deleting) {
            Button("취소", role: .cancel) {}
            Button("삭제", role: .destructive) {
                recorder.stopPreview()
                store.perform { try store.removeNarration(diaryID: diaryID, sceneID: sceneID) }
            }
        }
    }
}
