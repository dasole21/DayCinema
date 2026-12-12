import SwiftUI

enum ReelStyle {
    static let paper = Color(red: 0.055, green: 0.047, blue: 0.055)
    static let surface = Color(red: 0.12, green: 0.11, blue: 0.12)
    static let ivory = Color(red: 0.98, green: 0.96, blue: 0.92)
    static let ink = Color(red: 0.96, green: 0.94, blue: 0.92)
    static let accent = Color(red: 1, green: 0.38, blue: 0.40)
    static let action = Color(red: 0.75, green: 0.02, blue: 0.07)
    static let soft = Color(red: 0.18, green: 0.18, blue: 0.19)
    static let amber = Color(red: 1, green: 0.75, blue: 0.35)
    static let theater = Color(red: 0.086, green: 0.075, blue: 0.086)
    static let theaterAccent = accent
    static let theaterRed = theaterAccent
    static let gold = Color(red: 0.94, green: 0.78, blue: 0.48)
    static let sceneSectionSurface = Color(red: 0.14, green: 0.14, blue: 0.15)
}

struct ReelGlassSurface: ViewModifier {
    var cornerRadius: CGFloat
    var flat = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(flat || reduceTransparency ? AnyShapeStyle(ReelStyle.sceneSectionSurface) : AnyShapeStyle(.ultraThinMaterial))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .fill(ReelStyle.sceneSectionSurface.opacity(flat || reduceTransparency ? 1 : 0.92))
                    }
                    .overlay {
                        if !flat {
                            RoundedRectangle(cornerRadius: cornerRadius)
                                .fill(
                                    LinearGradient(
                                        colors: [ReelStyle.ivory.opacity(0.07), ReelStyle.accent.opacity(0.035)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .strokeBorder(ReelStyle.ivory.opacity(0.14), lineWidth: 1)
                    }
            }
    }
}

struct ReelButtonStyle: ButtonStyle {
    var secondary = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(secondary ? ReelStyle.ink : .white)
            .background {
                if secondary {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(reduceTransparency ? AnyShapeStyle(ReelStyle.soft) : AnyShapeStyle(.ultraThinMaterial))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(ReelStyle.ivory.opacity(0.055))
                        }
                } else {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(
                            LinearGradient(
                                colors: [ReelStyle.action, Color(red: 0.53, green: 0.02, blue: 0.07)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(
                        secondary ? ReelStyle.ivory.opacity(0.13) : ReelStyle.accent.opacity(0.4),
                        lineWidth: 1
                    )
            }
            .contentShape(Rectangle())
            .saturation(isEnabled ? 1 : 0)
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
    }
}

struct ReelImage: View {
    let url: URL?
    var fill = false
    @State private var image: Image?

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [ReelStyle.soft, ReelStyle.paper], startPoint: .topLeading,
                endPoint: .bottomTrailing)
            if let image {
                if fill {
                    image
                        .resizable()
                        .scaledToFill()
                } else {
                    image
                        .resizable()
                        .scaledToFit()
                }
            } else {
                Image(systemName: "film.stack")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(ReelStyle.accent.opacity(0.65))
            }
        }
        .clipped()
        .task(id: url) { image = url.flatMap { LocalImageFiles.image(at: $0) } }
        .accessibilityLabel(image == nil ? "이미지 준비 전" : "기록 이미지")
    }
}

struct ReelSectionHeading: View {
    let eyebrow: LocalizedStringKey
    let title: LocalizedStringKey
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(eyebrow)
                .font(.caption.weight(.semibold))
                .tracking(2)
                .foregroundStyle(ReelStyle.accent)
            Text(title)
                .font(.system(.title2, design: .serif, weight: .semibold))
                .foregroundStyle(ReelStyle.ink)
        }
    }
}

struct ReelField: View {
    let title: LocalizedStringKey
    let placeholder: LocalizedStringKey
    @Binding var text: String
    var multiline = false
    var identifier = ""
    var fieldBackground = ReelStyle.soft
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(ReelStyle.ink)
            TextField(placeholder, text: $text, axis: multiline ? .vertical : .horizontal)
                .lineLimit(multiline ? 3...6 : 1...1)
                .padding(15)
                .background(fieldBackground, in: RoundedRectangle(cornerRadius: 14))
                .overlay {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(ReelStyle.ivory.opacity(0.08), lineWidth: 1)
                }
                .accessibilityLabel(Text(title))
                .accessibilityIdentifier(identifier)
        }
    }
}

struct GenerationUnavailableNotice: View {
    var fillsWidth = false

    var body: some View {
        Label("현재 기기 환경에서는 이미지 생성을 지원하지 않아 사용할 수 없어요. 글로 하루를 기록하거나 이미지를 직접 선택해 사용할 수 있어요.", systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(14)
            .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
            .background(ReelStyle.soft, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct SceneStatusLabel: View {
    let scene: DiaryScene
    let needsUpdate: Bool
    var body: some View {
        Text(
            scene.candidate != nil
                ? "새 이미지 확인"
                : needsUpdate
                    ? "이미지 업데이트 필요" : scene.image != nil ? "상영 준비 완료" : scene.content.isReady ? "장면 설명 입력됨" : "작성 중"
        )
        .font(.caption.weight(.medium))
        .foregroundStyle(needsUpdate ? ReelStyle.amber : ReelStyle.accent)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            needsUpdate
                ? Color.orange
                    .opacity(0.09) : ReelStyle.soft, in: Capsule())
    }
}

extension View {
    @ViewBuilder func reelTheater<Item: Identifiable, Theater: View>(
        item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> Theater
    ) -> some View {
        #if os(macOS)
        sheet(item: item) { item in content(item).appToast() }
        #else
        fullScreenCover(item: item) { item in content(item).appToast() }
        #endif
    }
}

struct ReelErrorBanner: View {
    let store: DayCinemaStore
    var body: some View {
        if let message = store.errorMessage {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.circle")
                Text(message)
                    .font(.footnote)
                Spacer(minLength: 0)
                Button("닫기", systemImage: "xmark") { store.errorMessage = nil }
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
            }
            .foregroundStyle(ReelStyle.ink)
            .padding(14)
            .background(
                Color.orange
                    .opacity(0.16), in: RoundedRectangle(cornerRadius: 14)
            )
            .padding(.horizontal)
        }
    }
}
