import SwiftUI
import AVFoundation
#if os(macOS)
import AppKit
#else
import Photos
#endif

enum TheaterCaptionSize: String, CaseIterable {
    case small
    case medium
    case large

    static let storageKey = "theaterCaptionSize"

    var font: Font {
        switch self {
        case .small: .system(.footnote, design: .serif)
        case .medium: .system(.subheadline, design: .serif)
        case .large: .system(.body, design: .serif)
        }
    }
}

struct TheaterView: View {
    let diary: DiaryRecord
    let directory: URL
    let isMonth: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: TheaterPlaybackSession
    @State private var images: [UUID: Image] = [:]
    @State private var captions = true
    @AppStorage(TheaterCaptionSize.storageKey) private var captionSize = TheaterCaptionSize.medium.rawValue
    @State private var missingImages = false
    @State private var loading = true
    @State private var narration = TheaterNarrationPlayer()
    @State private var showingControls = true
    @State private var controlsInteraction = 0
    @State private var exporting = false
    @State private var exportMessage: String?

    init(diary: DiaryRecord, directory: URL, isMonth: Bool = false) {
        self.diary = diary
        self.directory = directory
        self.isMonth = isMonth
        _session = State(initialValue: TheaterPlaybackSession(scenes: diary.scenes))
    }

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 500
            ZStack {
                TheaterAuditorium()
                VStack(spacing: 0) {
                    TheaterHeader(title: diary.displayTitle, date: isMonth ? nil : diary.date, compact: compact,
                                  exporting: exporting, export: exportVideo, close: { dismiss() })
                    if loading {
                        ProgressView("장면을 준비하는 중")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        TheaterScreenFrame {
                            TheaterStage(
                                session: session, images: images, captions: captions,
                                captionSize: TheaterCaptionSize(rawValue: captionSize) ?? .medium,
                                toggleControls: {
                                    showingControls.toggle()
                                    controlsInteraction += 1
                                })
                            .overlay {
                                if showingControls && !session.playback.hasEnded {
                                    TheaterCenterControls(session: session, compact: compact)
                                        .simultaneousGesture(TapGesture().onEnded { controlsInteraction += 1 })
                                }
                            }
                            .overlay(alignment: .bottom) {
                                if showingControls {
                                    TheaterOverlayInfo(session: session, captions: $captions)
                                        .frame(height: 52)
                                        .simultaneousGesture(TapGesture().onEnded { controlsInteraction += 1 })
                                }
                            }
                        }
                        .padding(.horizontal, -max(16, geometry.size.width * 0.04))
                    }
                    if missingImages {
                        Text("일부 이미지 파일을 읽을 수 없어요.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .padding(8)
                    }
                    if let warning = narration.warning {
                        Text(warning)
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .padding(8)
                    }
                    TheaterControls(session: session, compact: compact)
                        .padding(.horizontal, -max(16, geometry.size.width * 0.04))
                        .disabled(loading)
                        .opacity(showingControls ? 1 : 0)
                        .allowsHitTesting(showingControls)
                        .accessibilityHidden(!showingControls)
                        .simultaneousGesture(TapGesture().onEnded { controlsInteraction += 1 })
                }
                // 헤더와 조작부는 여백을 유지하고 필름은 좌우 안전 영역까지 확장한다.
                .padding(.horizontal, max(16, geometry.size.width * 0.04))
            }
        }
        .background {
            Color.black
                .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
        .foregroundStyle(.white)
        .tint(ReelStyle.theaterAccent)
        .alert("영상 내보내기", isPresented: Binding(
            get: { exportMessage != nil },
            set: { if !$0 { exportMessage = nil } }
        )) {
            Button("확인", role: .cancel) { exportMessage = nil }
        } message: {
            Text(exportMessage ?? "")
        }
        .task {
            let requests = session.playback.scenes.compactMap { scene -> TheaterImageRequest? in
                guard let filename = scene.image?.filename else { return nil }
                return TheaterImageRequest(id: scene.id, url: directory.appending(path: filename))
            }
            do {
                let batch = try await TheaterImageLoader().load(requests)
                try Task.checkCancellation()
                images = batch.images.mapValues { Image(decorative: $0, scale: 1) }
                missingImages = batch.missing
                narration.prepare(
                    scenes: session.playback.scenes,
                    directory: directory.deletingLastPathComponent().appending(path: "Audio"))
                loading = false
                // 전환 중 파일 읽기나 최초 디코딩이 일어나지 않도록 모두 준비 후 시작한다.
                if scenePhase == .active { session.play() }
            } catch is CancellationError {} catch {
                missingImages = true
                loading = false
            }
        }
        .task(id: session.revision) {
            guard session.playback.isPlaying else { return }
            let remaining = session.timeUntilEnd()
            do { try await Task.sleep(for: .seconds(remaining)) } catch { return }
            session.synchronize()
        }
        .task(id: session.revision) {
            await narration.run(session: session)
        }
        .task(id: "\(controlsInteraction)-\(session.revision)-\(showingControls)") {
            guard showingControls, session.playback.isPlaying else { return }
            do {
                try await Task.sleep(for: .seconds(4))
            } catch {
                return
            }
            showingControls = false
        }
        .onChange(of: session.revision) { _, _ in
            if session.playback.hasEnded {
                showingControls = false
            }
        }
        #if !os(macOS)
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.didBecomeInactiveNotification)) {
            notification in
            if let context = notification.userInfo?[AVAudioSession.deactivationContextKey]
                as? AVAudioSession.DeactivationContext,
                context.source == .system
            {
                session.pause()
                narration.stop()
            }
        }
        #endif
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                session.pause()
                narration.stop()
            }
        }
        .onDisappear {
            session.pause()
            narration.stop()
        }
        #if os(macOS)
        .frame(minWidth: 300, minHeight: 500)
        #else
        .frame(minWidth: 300)
        #endif
    }

    private func exportVideo() {
        guard !exporting else { return }
        let renderer = ImageRenderer(content: DayCinemaWordmark(height: 46))
        renderer.scale = 2
        guard let logo = renderer.cgImage else {
            exportMessage = String(localized: "영상을 만들지 못했어요. 다시 시도해 주세요.")
            return
        }
        exporting = true
        let scenes = session.playback.scenes
        let includeCaptions = captions
        let selectedSize = TheaterCaptionSize(rawValue: captionSize) ?? .medium
        Task {
            do {
                let url = try await Task.detached(priority: .userInitiated) {
                    try await TheaterVideoExporter.export(scenes: scenes, directory: directory,
                                                          captions: includeCaptions, captionSize: selectedSize, logo: logo)
                }.value
                defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
                #if os(macOS)
                let panel = NSSavePanel()
                panel.nameFieldStringValue = "DayCinema.mov"
                panel.allowedContentTypes = [.movie]
                if panel.runModal() == .OK, let destination = panel.url {
                    if FileManager.default.fileExists(atPath: destination.path) {
                        _ = try FileManager.default.replaceItemAt(destination, withItemAt: url)
                    } else {
                        try FileManager.default.copyItem(at: url, to: destination)
                    }
                    exportMessage = String(localized: "영상을 저장했어요.")
                }
                #else
                let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
                guard status == .authorized || status == .limited else {
                    exportMessage = String(localized: "사진 보관함에 저장하려면 사진 추가 권한이 필요해요.")
                    exporting = false
                    return
                }
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
                }
                exportMessage = String(localized: "사진 보관함에 영상을 저장했어요.")
                #endif
            } catch {
                exportMessage = error.localizedDescription
            }
            exporting = false
        }
    }
}

private struct TheaterHeader: View {
    let title: String
    let date: Date?
    let compact: Bool
    let exporting: Bool
    let export: () -> Void
    let close: () -> Void
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                if let date {
                    Text(date, format: .dateTime.year().month().day())
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(ReelStyle.theaterAccent)
                }
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button(action: export) {
                Group {
                    if exporting {
                        ProgressView()
                    } else {
                        Image(systemName: "square.and.arrow.down")
                    }
                }
                .frame(width: 44, height: 44)
                .background(reduceTransparency ? AnyShapeStyle(ReelStyle.soft) : AnyShapeStyle(.ultraThinMaterial), in: Circle())
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(exporting)
            .accessibilityLabel("영상 내보내기")
            .accessibilityIdentifier("theater-export")
            Button(action: close) {
                Image(systemName: "xmark")
                    .frame(width: 44, height: 44)
                    .background {
                        Circle()
                            .fill(reduceTransparency ? AnyShapeStyle(ReelStyle.soft) : AnyShapeStyle(.ultraThinMaterial))
                    }
                    .overlay {
                        Circle()
                            .strokeBorder(.white.opacity(0.15), lineWidth: 1)
                            .allowsHitTesting(false)
                    }
                    // 버튼 바깥의 장식 여백이 아니라 라벨 전체가 터치를 받도록 한다.
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("극장 닫기")
            .accessibilityIdentifier("theater-close")
        }
        .padding(.vertical, compact ? 4 : 10)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("theater-header")
    }
}

private struct TheaterStage: View {
    let session: TheaterPlaybackSession
    let images: [UUID: Image]
    let captions: Bool
    let captionSize: TheaterCaptionSize
    let toggleControls: () -> Void

    var body: some View {
        GeometryReader { geometry in
            // 수동 20Hz 타이머와 반복적인 암시적 애니메이션 대신 화면 주기에 맞춰 보간한다.
            TimelineView(.animation(paused: !session.playback.isPlaying)) { context in
                let playback = session.snapshot(at: context.date)
                ZStack {
                    Color.black
                        .contentShape(Rectangle())
                        .onTapGesture(perform: toggleControls)
                    if playback.scenes.isEmpty {
                        ContentUnavailableView(
                            "준비된 장면이 없어요", systemImage: "film", description: Text("장면 이미지를 만든 뒤 다시 상영해 주세요."))
                    } else {
                        // 다음 이미지가 현재 이미지가 되어도 같은 ID의 레이어를 유지한다.
                        ForEach(playback.scenes.enumerated(), id: \.element.id) { index, scene in
                            TheaterFrame(
                                image: images[scene.id], size: geometry.size
                            )
                            .opacity(index == playback.index ? playback.outgoingOpacity : index == playback.index + 1 ? playback.incomingOpacity : 0)
                            // 이미지 자체는 조작 대상이 아니므로 화면 밖 원본 영역도 터치를 받지 않는다.
                            .allowsHitTesting(false)
                        }
                        if captions, let current = playback.current, !current.playbackCaption.isEmpty,
                            !playback.hasEnded
                        {
                            VStack {
                                Spacer()
                                Text(current.playbackCaption)
                                    .font(captionSize.font)
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(.white)
                                    .padding(18)
                                    .background(
                                        .black
                                            .opacity(0.55), in: RoundedRectangle(cornerRadius: 16)
                                    )
                                    .padding(24)
                                    .opacity(1 - playback.blend)
                            }
                        }
                        if playback.hasEnded { TheaterEnding(replay: { session.play() }) }
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
                .clipped()
                // clipped는 그리기만 제한한다. 종료 화면의 스크롤·버튼도 스크린 안에서만 터치를 받는다.
                .contentShape(Rectangle())
                .transaction { $0.animation = nil }
            }
        }
    }
}

private struct TheaterFrame: View {
    let image: Image?
    let size: CGSize
    var body: some View {
        ZStack {
            if let image {
                // 원본 비율로 영역 안에 최대한 크게 맞춘다. 가로 화면에서도 잘리지 않도록 크롭하지 않는다.
                image
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.width, height: size.height)
                    .clipped()
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

private struct TheaterEnding: View {
    let replay: () -> Void
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var body: some View {
        ZStack {
            Color.black
                .opacity(0.65)
                .allowsHitTesting(false)
            Button(action: replay) {
                Image(systemName: "arrow.clockwise")
                    .font(.title2.weight(.semibold))
                    .frame(width: 64, height: 64)
                    .background(reduceTransparency ? AnyShapeStyle(ReelStyle.soft) : AnyShapeStyle(.ultraThinMaterial), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("다시 보기")
        }
        .allowsHitTesting(true)
    }
}

private struct TheaterCenterControls: View {
    let session: TheaterPlaybackSession
    let compact: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !session.playback.isPlaying)) { context in
            let playback = session.snapshot(at: context.date)
            HStack(spacing: compact ? 16 : 28) {
                Button {
                    session.seek(to: max(0, playback.index - 1))
                } label: {
                    Image(systemName: "backward.end.fill")
                        .frame(width: 44, height: 44)
                        .background(reduceTransparency ? AnyShapeStyle(ReelStyle.soft) : AnyShapeStyle(.ultraThinMaterial), in: Circle())
                        .contentShape(Circle())
                }
                .disabled(playback.index == 0)
                .accessibilityLabel("이전 장면")
                .accessibilityIdentifier("theater-previous")
                Button {
                    if playback.isPlaying {
                        session.pause()
                    } else {
                        session.play()
                    }
                } label: {
                    Image(systemName: playback.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title2)
                        .frame(width: compact ? 52 : 64, height: compact ? 52 : 64)
                        .background(reduceTransparency ? AnyShapeStyle(ReelStyle.soft) : AnyShapeStyle(.ultraThinMaterial), in: Circle())
                        .overlay {
                            Circle()
                                .strokeBorder(.white.opacity(0.2), lineWidth: 1)
                        }
                }
                .accessibilityLabel(playback.isPlaying ? "일시 정지" : "재생")
                .accessibilityIdentifier("theater-play-pause")
                Button {
                    session.seek(to: playback.index + 1)
                } label: {
                    Image(systemName: "forward.end.fill")
                        .frame(width: 44, height: 44)
                        .background(reduceTransparency ? AnyShapeStyle(ReelStyle.soft) : AnyShapeStyle(.ultraThinMaterial), in: Circle())
                        .contentShape(Circle())
                }
                .disabled(playback.next == nil)
                .accessibilityLabel("다음 장면")
                .accessibilityIdentifier("theater-next")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .accessibilityIdentifier("theater-center-controls")
        }
    }
}

private struct TheaterOverlayInfo: View {
    let session: TheaterPlaybackSession
    @Binding var captions: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !session.playback.isPlaying)) { context in
            let playback = session.snapshot(at: context.date)
            HStack {
                Button(
                    captions ? "자막 켜짐" : "자막 꺼짐", systemImage: captions ? "captions.bubble.fill" : "captions.bubble"
                ) {
                    captions.toggle()
                }
                .labelStyle(.iconOnly)
                .frame(width: 44, height: 44)
                Spacer()
                Text("\(playback.scenes.isEmpty ? 0 : playback.index + 1) / \(playback.scenes.count)")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .accessibilityIdentifier("theater-position")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background {
                LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                    .allowsHitTesting(false)
            }
        }
    }
}

private struct TheaterControls: View {
    let session: TheaterPlaybackSession
    var compact = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !session.playback.isPlaying)) { context in
            let playback = session.snapshot(at: context.date)
            VStack(spacing: 0) {
                HStack(spacing: 5) {
                    ForEach(playback.scenes.enumerated(), id: \.element.id) { index, scene in
                        Button {
                            session.seek(to: index)
                        } label: {
                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(.white.opacity(0.12))
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [ReelStyle.accent, ReelStyle.action],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(
                                            width: geometry.size.width
                                                * (index < playback.index
                                                    ? 1 : index == playback.index ? playback.progress : 0))
                                }
                            }
                            .frame(height: 3)
                            .padding(.vertical, compact ? 10 : 14)
                        }
                        .accessibilityLabel("장면 \(index + 1), \(scene.displayTitle)")
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("theater-controls")
        }
    }
}
