import SwiftUI

@main struct MyApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let purchases = AdRemovalStore.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .task {
                    #if os(iOS)
                    await purchases.start()
                    #endif
                }
                .task(id: purchases.entitlement) {
                    #if os(iOS)
                    if purchases.entitlement.permitsAdvertising {
                        await AdvertisingManager.shared.prepare()
                    }
                    #endif
                }
                .onChange(of: scenePhase) { _, phase in
                    #if os(iOS)
                    if phase == .active {
                        Task {
                            await purchases.refreshEntitlement()
                            await AdvertisingManager.shared.refreshTrackingAuthorization()
                        }
                    }
                    #endif
                }
        }
    }
}
