import SwiftUI

@main struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .task {
                    #if os(iOS)
                    await AdvertisingManager.shared.prepare()
                    #endif
                }
        }
    }
}
