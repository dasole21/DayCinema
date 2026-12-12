import SwiftUI

struct TheaterAuditorium: View {
    var body: some View {
        Color.black
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct TheaterFilmEdge: View {
    var body: some View {
        GeometryReader { geometry in
            let count = max(1, Int(geometry.size.width / 32))
            HStack {
                ForEach(0..<count, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(ReelStyle.ivory.opacity(0.72))
                        .frame(width: 10, height: 13)
                    if index < count - 1 {
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .frame(height: 24)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct TheaterScreenFrame<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            TheaterFilmEdge()
            content
                .background(.black)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .overlay {
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 1)
                        .allowsHitTesting(false)
            }
            TheaterFilmEdge()
        }
        .padding(.horizontal, 6)
        .background(ReelStyle.theater.opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("theater-cinema-screen")
    }
}
