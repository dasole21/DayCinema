#if os(iOS)
import GoogleMobileAds
import OSLog
import SwiftUI

struct ArchiveBannerView: View {
    private let advertising = AdvertisingManager.shared
    @State private var width: CGFloat = 0
    @State private var loadFailed = false

    var body: some View {
        if advertising.canRequestAds, let unitID = AdvertisingConfiguration.bannerUnitID {
            GeometryReader { geometry in
                if width > 0 {
                    let adSize = largeAnchoredAdaptiveBanner(width: width)
                    ArchiveBannerContainer(adSize: adSize, unitID: unitID, loadFailed: $loadFailed)
                        .frame(width: adSize.size.width, height: adSize.size.height)
                        .frame(maxWidth: .infinity)
                        .id("\(width)-\(advertising.adRequestRevision)")
                }
            }
            .frame(height: width > 0 && !loadFailed ? largeAnchoredAdaptiveBanner(width: width).size.height : 0)
            .onGeometryChange(for: CGFloat.self) { geometry in
                floor(geometry.size.width)
            } action: { value in
                if value != width {
                    loadFailed = false
                    width = value
                }
            }
            .clipped()
            .accessibilityIdentifier("archive-ad-banner")
        }
    }
}

private struct ArchiveBannerContainer: UIViewRepresentable {
    let adSize: AdSize
    let unitID: String
    @Binding var loadFailed: Bool

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: adSize)
        banner.adUnitID = unitID
        banner.delegate = context.coordinator
        // Diary text, images and character information are never used as advertising targeting data.
        if AdvertisingManager.shared.canRequestAds {
            banner.load(Request())
        }
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(loadFailed: $loadFailed)
    }

    final class Coordinator: NSObject, BannerViewDelegate {
        private let loadFailed: Binding<Bool>

        init(loadFailed: Binding<Bool>) {
            self.loadFailed = loadFailed
        }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            loadFailed.wrappedValue = false
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            loadFailed.wrappedValue = true
            Logger(subsystem: "com.kangdasol.daycinema", category: "Advertising")
                .error("Banner load failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
#endif
