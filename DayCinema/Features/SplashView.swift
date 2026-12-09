import SwiftUI

struct SplashView: View {
    var errorMessage: String?
    var retry: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        ZStack {
            CinemaCurtainBackdrop()
                .ignoresSafeArea()
            VStack(spacing: 30) {
                SplashFilmMark()
                    .scaleEffect(appeared || reduceMotion ? 1 : 0.94)
                    .rotationEffect(.degrees(appeared || reduceMotion ? -7 : -11))
                VStack(spacing: 12) {
                    Text("DayCinema")
                        .font(.system(.largeTitle, design: .serif, weight: .semibold))
                        .tracking(-1)
                        .foregroundStyle(ReelStyle.gold)
                    Text("오늘을 한 편으로.")
                        .font(.subheadline)
                        .foregroundStyle(
                            ReelStyle.paper
                                .opacity(0.85))
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared || reduceMotion ? 0 : 6)
            }
            .padding(28)
        }
        .safeAreaInset(edge: .bottom) {
            if let errorMessage {
                SplashLoadError(message: errorMessage, retry: retry)
            } else {
                Text("나의 하루가, 나만의 극장이 되는 순간")
                    .font(.caption)
                    .foregroundStyle(
                        ReelStyle.gold
                            .opacity(0.85)
                    )
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 28)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("splash-screen")
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.65)) { appeared = true }
        }
    }
}

private struct SplashFilmMark: View {
    var body: some View {
        HStack(spacing: 8) {
            SplashFilmPerforations()
            VStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(
                        ReelStyle.gold
                            .opacity(0.45)
                    )
                    .frame(height: 17)
                ZStack {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(ReelStyle.gold)
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 35, weight: .light))
                        .foregroundStyle(ReelStyle.gold)
                }
                .frame(height: 62)
                RoundedRectangle(cornerRadius: 3)
                    .fill(
                        ReelStyle.gold
                            .opacity(0.45)
                    )
                    .frame(height: 17)
            }
            .frame(width: 68)
            SplashFilmPerforations()
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 12)
        .background(ReelStyle.theater, in: RoundedRectangle(cornerRadius: 15))
        .shadow(
            color: ReelStyle.accent
                .opacity(0.16), radius: 16, x: 0, y: 10
        )
        .accessibilityHidden(true)
    }
}

private struct SplashFilmPerforations: View {
    var body: some View {
        VStack(spacing: 9) {
            ForEach(0..<6) { _ in
                RoundedRectangle(cornerRadius: 2)
                    .fill(ReelStyle.paper)
                    .frame(width: 6, height: 10)
            }
        }
    }
}

private struct SplashLoadError: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text("기록을 불러오지 못했어요")
                .font(.headline)
                .foregroundStyle(ReelStyle.gold)
            Text(message)
                .font(.footnote)
                .foregroundStyle(ReelStyle.paper)
            Button("다시 불러오기", action: retry)
                .buttonStyle(ReelButtonStyle())
                .accessibilityIdentifier("startup-retry")
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(maxWidth: 480)
    }
}

#Preview { SplashView() }
