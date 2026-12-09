import SwiftUI

// 극장 배경은 정적 에셋이다. 장면 전환 시간축과 분리해 반복 디코딩·장식 애니메이션을 피한다.
struct TheaterAuditorium: View {
    var body: some View {
        GeometryReader { geometry in
            // 원본은 1024px 너비다. 가로 비율로만 축소하고 세로로 반복해 타공 모양을 유지한다.
            Rectangle()
                .fill(
                    ImagePaint(
                        image: Image("FilmFrameBackdropV2"),
                        scale: geometry.size.width / 1024
                    )
                )
        }
        .background(.black)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct TheaterScreenFrame<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .background(.black)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .padding(1.5)
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(.white.opacity(0.12))
            }
            .padding(.bottom, 4)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("theater-cinema-screen")
    }
}
