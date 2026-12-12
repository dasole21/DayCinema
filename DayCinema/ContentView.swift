import SwiftUI

struct ContentView: View {
    @State private var store: DayCinemaStore
    @State private var showingSplash = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init() {
        #if DEBUG
        if let session = ProcessInfo.processInfo.environment["DAYCINEMA_TEST_SESSION"],
            UUID(
                uuidString: session
            ) != nil
        {
            // UI 테스트 데이터는 실제 사용자의 보관함과 분리한다.
            _store = State(
                initialValue: DayCinemaStore(
                    directory: URL.temporaryDirectory.appending(
                        path: "DayCinema-UITests-\(session)"
                    )
                )
            )
        } else {
            _store = State(initialValue: DayCinemaStore())
        }
        #else
        _store = State(initialValue: DayCinemaStore())
        #endif
    }

    var body: some View {
        Group {
            if showingSplash || !store.isLoaded {
                SplashView(errorMessage: store.errorMessage) {
                    store.errorMessage = nil
                    store.perform {
                        try store.load()
                    }
                }
                .transition(.opacity)
            } else if !store.library.hasSeenWelcome {
                WelcomeView(store: store)
            } else {
                DayCinemaHomeView(store: store)
            }
        }
        .tint(
            ReelStyle.accent
        )
        .foregroundStyle(
            ReelStyle.ink
        )
        .environment(\.locale, AppLanguage.locale)
        .scrollIndicators(.hidden)
        .preferredColorScheme(
            .dark
        )
        .background(
            ReelStyle.paper
        )
        .appToast()
        .task {
            guard showingSplash else {
                return
            }
            // 브랜드 인트로가 끝나면 준비된 소개/홈으로 이동하며, 앱 복귀 시에는 재생하지 않는다.
            let deadline = ContinuousClock.now.advanced(by: .milliseconds(1200))
            if !store.isLoaded {
                store.perform { try store.load() }
            }
            do {
                try await Task.sleep(
                    until: deadline,
                    clock: .continuous
                )
            } catch {
                return
            }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.35)) {
                showingSplash = false
            }
        }
    }
}

#Preview {
    ContentView()
}
