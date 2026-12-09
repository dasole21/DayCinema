import SwiftUI
import CoreImage
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

private enum WordmarkImages {
    static let day = transparent("LogoDay")
    static let filmC = transparent("LogoFilmC")
    static let inema = transparent("LogoInema")

    private static func transparent(_ name: String) -> Image {
        #if canImport(UIKit)
        guard let source = UIImage(named: name)?.cgImage else { return Image(name) }
        #elseif canImport(AppKit)
        guard let source = NSImage(named: name)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return Image(name)
        }
        #else
        return Image(name)
        #endif
        #if canImport(UIKit) || canImport(AppKit)
        let input = CIImage(cgImage: source)
        guard let filter = CIFilter(name: "CIColorMatrix") else { return Image(name) }
        filter.setValue(input, forKey: kCIInputImageKey)
        filter.setValue(CIVector(x: 1, y: 0, z: 0, w: 0), forKey: "inputAVector")
        guard let output = filter.outputImage,
            let result = CIContext().createCGImage(output, from: input.extent)
        else { return Image(name) }
        return Image(decorative: result, scale: 1)
        #endif
    }
}

struct DayCinemaWordmark: View {
    var height: CGFloat
    var animated = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animating = false

    var body: some View {
        HStack(spacing: 0) {
            WordmarkImages.day
                .resizable()
                .frame(width: height * 518 / 280, height: height)
            WordmarkImages.filmC
                .resizable()
                .frame(width: height * 240 / 280, height: height)
                .scaleEffect(animating && !reduceMotion ? 0.88 : 1)
            WordmarkImages.inema
                .resizable()
                .frame(width: height * 744 / 280, height: height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("DayCinema")
        .onAppear {
            guard animated && !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.48).repeatCount(2, autoreverses: true)) {
                animating = true
            }
        }
    }
}

// 정적인 벡터 장식으로 커튼과 필름을 표현한다. 스크롤·상영 중 반복 애니메이션은 사용하지 않는다.
struct CinemaCurtainBackdrop: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ReelStyle.theater))
            for index in 0..<24 {
                let width = size.width / 24
                let x = CGFloat(index) * width
                let shade = index.isMultiple(of: 2) ? ReelStyle.accent : ReelStyle.accent.opacity(0.45)
                context.fill(
                    Path(CGRect(x: x, y: 0, width: width, height: size.height)),
                    with: .linearGradient(
                        Gradient(colors: [shade, ReelStyle.theater.opacity(0.3)]),
                        startPoint: CGPoint(x: x, y: 0),
                        endPoint: CGPoint(x: x + width, y: size.height)
                    )
                )
            }
            for x in [CGFloat.zero, size.width] {
                var beam = Path()
                beam.move(to: CGPoint(x: x, y: 0))
                beam.addLine(to: CGPoint(x: size.width * 0.25, y: size.height))
                beam.addLine(to: CGPoint(x: size.width * 0.75, y: size.height))
                beam.closeSubpath()
                context.fill(
                    beam,
                    with: .linearGradient(
                        Gradient(colors: [ReelStyle.gold.opacity(0.18), .clear]),
                        startPoint: CGPoint(x: x, y: 0),
                        endPoint: CGPoint(x: size.width / 2, y: size.height)
                    )
                )
            }
        }
        .overlay {
            LinearGradient(
                colors: [.clear, ReelStyle.theater.opacity(0.8)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct CinemaFilmPerforations: View {
    var body: some View {
        HStack(spacing: 9) {
            ForEach(0..<12) { _ in
                RoundedRectangle(cornerRadius: 1)
                    .fill(ReelStyle.gold.opacity(0.65))
                    .frame(width: 7, height: 4)
            }
        }
        .accessibilityHidden(true)
    }
}

struct CinemaStageArtwork: View {
    var body: some View {
        ZStack {
            CinemaCurtainBackdrop()
            VStack(spacing: 13) {
                CinemaFilmPerforations()
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(ReelStyle.ivory)
                    VStack(spacing: 14) {
                        Image(systemName: "play.rectangle.fill")
                            .font(.system(size: 48, weight: .light))
                        Text("a day to remember")
                            .font(.system(.caption, design: .serif))
                            .tracking(1)
                    }
                    .foregroundStyle(ReelStyle.accent)
                }
                .frame(width: 205, height: 133)
                .shadow(color: ReelStyle.gold.opacity(0.15), radius: 22)
                CinemaFilmPerforations()
            }
            .padding(.vertical, 25)
        }
        .overlay(alignment: .top) {
            CinemaMarqueeLights()
                .frame(height: 10)
                .padding(.horizontal, 20)
                .padding(.top, 12)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(ReelStyle.gold.opacity(0.4), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

struct CinemaArchiveBanner: View {
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "film.stack")
                .font(.title2)
                .foregroundStyle(ReelStyle.gold)
            VStack(alignment: .leading, spacing: 5) {
                Text("NOW SHOWING")
                    .font(.caption.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(ReelStyle.gold)
                Text("기억이 장면이 되는 곳")
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(ReelStyle.ivory)
            }
            Spacer(minLength: 0)
            Image(systemName: "ticket")
                .font(.title2)
                .foregroundStyle(ReelStyle.gold.opacity(0.7))
                .accessibilityHidden(true)
        }
        .padding(18)
        .background {
            CinemaCurtainBackdrop()
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

struct CinemaMarqueeLights: View {
    var body: some View {
        Canvas { context, size in
            let count = max(2, Int(size.width / 22))
            for index in 0..<count {
                let x = 5 + CGFloat(index) * (size.width - 10) / CGFloat(count - 1)
                let halo = CGRect(x: x - 5, y: 0, width: 10, height: 10)
                context.fill(Path(ellipseIn: halo), with: .color(ReelStyle.gold.opacity(0.2)))
                context.fill(
                    Path(ellipseIn: CGRect(x: x - 2, y: 3, width: 4, height: 4)),
                    with: .color(ReelStyle.gold)
                )
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct CinemaFilmEdge: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ReelStyle.theater))
            let count = max(1, Int(size.width / 15))
            for index in 0..<count {
                let hole = CGRect(x: CGFloat(index) * 15 + 4, y: 4, width: 7, height: 5)
                context.fill(Path(roundedRect: hole, cornerRadius: 1), with: .color(ReelStyle.ivory.opacity(0.8)))
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct CinemaPopcornMark: View {
    var body: some View {
        Image(systemName: "popcorn.fill")
            .font(.system(size: 32))
            .symbolRenderingMode(.palette)
            .foregroundStyle(ReelStyle.gold, ReelStyle.accent)
            .frame(width: 68, height: 68)
            .background(ReelStyle.soft, in: Circle())
            .accessibilityHidden(true)
    }
}
