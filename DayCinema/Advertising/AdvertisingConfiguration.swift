import Foundation

enum AdvertisingConfiguration {
    static let sampleAppID = "ca-app-pub-3940256099942544~1458002511"

    static var bannerUnitID: String? {
        #if DEBUG
        // Always use Google's dedicated adaptive banner test unit, even with a real app ID.
        return "ca-app-pub-3940256099942544/2435281174"
        #else
        guard let value = Bundle.main.object(forInfoDictionaryKey: "AdMobBannerUnitID") as? String,
              value.range(of: #"^ca-app-pub-[0-9]{16}/[0-9]{10}$"#, options: .regularExpression) != nil,
              !value.hasPrefix("ca-app-pub-3940256099942544/") else { return nil }
        return value
        #endif
    }

    static var isEnabled: Bool {
        #if os(iOS)
        #if DEBUG
        let allowsSampleID = true
        let isTestingAds = ProcessInfo.processInfo.environment["DAYCINEMA_TEST_ADS"] == "1"
        #else
        let allowsSampleID = false
        let isTestingAds = false
        #endif
        return permitsInitialization(
            appID: Bundle.main.object(forInfoDictionaryKey: "GADApplicationIdentifier") as? String,
            allowsSampleID: allowsSampleID,
            isTesting: !isTestingAds && (ProcessInfo.processInfo.environment["DAYCINEMA_TEST_SESSION"] != nil
                || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil))
        #else
        return false
        #endif
    }

    static func permitsInitialization(appID: String?, allowsSampleID: Bool, isTesting: Bool) -> Bool {
        guard !isTesting, let appID,
              appID.range(of: #"^ca-app-pub-[0-9]{16}~[0-9]{10}$"#, options: .regularExpression) != nil else {
            return false
        }
        // The SDK validates Info.plist on launch even before start(), so both build configurations
        // keep a valid sample ID by default. Release must not start or request ads with that ID.
        return allowsSampleID || appID != sampleAppID
    }
}
