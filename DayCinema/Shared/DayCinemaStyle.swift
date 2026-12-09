import SwiftUI

enum ReelStyle {
    static let paper = Color(red: 0.98, green: 0.96, blue: 0.92)
    static let ink = Color(red: 0.086, green: 0.075, blue: 0.086)
    static let accent = Color(red: 0.898, green: 0.035, blue: 0.078)
    static let soft = Color(red: 0.96, green: 0.89, blue: 0.87)
    static let amber = Color(red: 0.57, green: 0.35, blue: 0.10)
    static let theater = Color(red: 0.086, green: 0.075, blue: 0.086)
    static let theaterAccent = accent
    static let theaterRed = theaterAccent
    static let gold = Color(red: 0.94, green: 0.78, blue: 0.48)
}

struct ReelButtonStyle: ButtonStyle {
    var secondary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(secondary ? ReelStyle.accent : .white)
            .background(secondary ? ReelStyle.soft : ReelStyle.accent, in: RoundedRectangle(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct ReelImage: View {
    let url: URL?
    var fill = false
    var showPlaceholderText = true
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
                VStack(spacing: 10) {
                    Image(systemName: "film.stack")
                        .font(.system(size: 30, weight: .light))
                    if showPlaceholderText {
                        Text("기억이 장면이 되는 곳")
                            .font(.caption)
                    }
                }
                .foregroundStyle(
                    ReelStyle.accent
                        .opacity(0.65))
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
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(ReelStyle.ink)
            TextField(placeholder, text: $text, axis: multiline ? .vertical : .horizontal)
                .lineLimit(multiline ? 3...6 : 1...1)
                .padding(15)
                .background(.white, in: RoundedRectangle(cornerRadius: 14))
                .accessibilityLabel(Text(title))
                .accessibilityIdentifier(identifier)
        }
    }
}

struct GenerationUnavailableNotice: View {
    var body: some View {
        Label("이 기기에서는 이미지 생성이 준비되지 않았어요. 글로 하루를 기록하거나 이미지를 직접 선택해 사용할 수 있어요.", systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(14)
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
                    ? "이미지 업데이트 필요" : scene.image != nil ? "상영 준비 완료" : scene.content.isReady ? "이미지 만들기" : "작성 중"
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
        sheet(item: item, content: content)
        #else
        fullScreenCover(item: item, content: content)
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
