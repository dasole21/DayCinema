import SwiftUI
import AVFoundation

struct TheaterView: View {
    let diary: DiaryRecord
    let directory: URL
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: TheaterPlaybackSession
    @State private var images: [UUID: Image] = [:]
    @State private var captions = true
    @State private var missingImages = false
    @State private var loading = true
    @State private var narration = TheaterNarrationPlayer()

    init(diary: DiaryRecord, directory: URL) {
        self.diary = diary
        self.directory = directory
        _session = State(initialValue: TheaterPlaybackSession(scenes: diary.scenes))
    }

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 500
            ZStack {
                TheaterAuditorium()
                VStack(spacing: 0) {
                    TheaterHeader(title: diary.displayTitle, date: diary.date, compact: compact, close: { dismiss() })
                    if loading {
                        ProgressView("장면을 준비하는 중")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        TheaterScreenFrame {
                            TheaterStage(
                                session: session, images: images, captions: captions, summary: diary.summary)
                        }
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
                    TheaterControls(session: session, captions: $captions, compact: compact)
                        .disabled(loading)
                }
                // 배경과 같은 안전 영역을 기준으로 헤더·스크린·조작부의 좌우선을 맞춘다.
                .padding(.horizontal, max(16, geometry.size.width * 0.065))
            }
        }
        .background {
            Color.black
                .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
        .foregroundStyle(.white)
        .tint(ReelStyle.theaterAccent)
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
}

private struct TheaterHeader: View {
    let title: String
    let date: Date
    let compact: Bool
    let close: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(date, format: .dateTime.year().month().day())
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(ReelStyle.theaterAccent)
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button(action: close) {
                Image(systemName: "xmark")
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.35), in: Circle())
                    .overlay {
                        Circle()
                            .strokeBorder(ReelStyle.theaterAccent.opacity(0.2), lineWidth: 0.5)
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
    let summary: String

    var body: some View {
        GeometryReader { geometry in
            // 수동 20Hz 타이머와 반복적인 암시적 애니메이션 대신 화면 주기에 맞춰 보간한다.
            TimelineView(.animation(paused: !session.playback.isPlaying)) { context in
                let playback = session.snapshot(at: context.date)
                ZStack {
                    if playback.scenes.isEmpty {
                        ContentUnavailableView(
                            "준비된 장면이 없어요", systemImage: "film", description: Text("장면 이미지를 만든 뒤 다시 상영해 주세요."))
                    } else {
                        // 다음 이미지가 현재 이미지가 되어도 같은 ID의 레이어를 유지한다.
                        ForEach(playback.scenes.enumerated(), id: \.element.id) { index, scene in
                            TheaterFrame(
                                image: images[scene.id], size: geometry.size
                            )
                            .opacity(index == playback.index ? 1 : index == playback.index + 1 ? playback.blend : 0)
                            // 이미지 자체는 조작 대상이 아니므로 화면 밖 원본 영역도 터치를 받지 않는다.
                            .allowsHitTesting(false)
                        }
                        if captions, let current = playback.current, !current.content.caption.isEmpty,
                            !playback.hasEnded
                        {
                            VStack {
                                Spacer()
                                Text(current.content.caption)
                                    .font(.system(.title3, design: .serif))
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
                        if playback.hasEnded { TheaterEnding(summary: summary, replay: { session.play() }) }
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
            } else {
                Image(systemName: "photo")
                    .font(.system(size: 45, weight: .ultraLight))
                    .foregroundStyle(
                        .white
                            .opacity(0.3))
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

private struct TheaterEnding: View {
    let summary: String
    let replay: () -> Void
    var body: some View {
        ZStack {
            Color.black
                .opacity(0.65)
            GeometryReader { geometry in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        Image(systemName: "film.stack")
                            .font(.system(size: 36, weight: .ultraLight))
                        Text("오늘도, 한 편의 이야기.")
                            .font(.system(.title2, design: .serif))
                            .multilineTextAlignment(.center)
                        if !summary.isEmpty {
                            Text(summary)
                                .font(.body)
                                .lineSpacing(6)
                                .multilineTextAlignment(.center)
                        }
                        Button("다시 보기", systemImage: "arrow.counterclockwise", action: replay)
                            .buttonStyle(.bordered)
                    }
                    .padding(32)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: geometry.size.height)
                }
            }
        }
    }
}

private struct TheaterControls: View {
    let session: TheaterPlaybackSession
    @Binding var captions: Bool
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
                                        .fill(ReelStyle.theaterAccent)
                                        .frame(
                                            width: geometry.size.width
                                                * (index < playback.index
                                                    ? 1 : index == playback.index ? playback.progress : 0))
                                }
                            }
                            .frame(height: 2)
                            .padding(.vertical, compact ? 10 : 20)
                        }
                        .accessibilityLabel("장면 \(index + 1), \(scene.displayTitle)")
                    }
                }
                HStack(spacing: 8) {
                    Button(
                        captions ? "자막 켜짐" : "자막 꺼짐", systemImage: captions ? "captions.bubble.fill" : "captions.bubble"
                    ) {
                        captions.toggle()
                    }
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    Spacer(minLength: 4)
                    HStack(spacing: 8) {
                        Button("이전 장면", systemImage: "backward.end") { session.seek(to: max(0, playback.index - 1)) }
                            .labelStyle(.iconOnly)
                            .frame(width: 44, height: 44)
                        Button {
                            if playback.isPlaying { session.pause() } else { session.play() }
                        } label: {
                            Image(systemName: playback.isPlaying ? "pause.fill" : "play.fill")
                                .font(.title3)
                                .frame(width: compact ? 44 : 52, height: compact ? 44 : 52)
                                .foregroundStyle(ReelStyle.ivory)
                                .background(ReelStyle.theaterRed, in: Circle())
                                .overlay {
                                    Circle()
                                        .strokeBorder(ReelStyle.theaterAccent.opacity(0.3), lineWidth: 0.5)
                                        .allowsHitTesting(false)
                                }
                        }
                        .accessibilityLabel(playback.isPlaying ? "일시 정지" : "재생")
                        .accessibilityIdentifier("theater-play-pause")
                        Button("다음 장면", systemImage: "forward.end") { session.seek(to: playback.index + 1) }
                            .labelStyle(.iconOnly)
                            .frame(width: 44, height: 44)
                            .disabled(playback.next == nil)
                    }
                    Spacer(minLength: 4)
                    Text("\(playback.scenes.isEmpty ? 0 : playback.index + 1) / \(playback.scenes.count)")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(ReelStyle.theaterAccent)
                        .frame(width: 44)
                        .accessibilityIdentifier("theater-position")
                }
            }
            .buttonStyle(.plain)
            .padding(.bottom, compact ? 4 : 8)
            .background(.black.opacity(0.75))
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(ReelStyle.theaterAccent.opacity(0.15))
                    .frame(height: 0.5)
                    .allowsHitTesting(false)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("theater-controls")
        }
    }
}
