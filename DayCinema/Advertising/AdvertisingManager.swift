#if os(iOS)
import GoogleMobileAds
import Observation
import OSLog
import UserMessagingPlatform

@MainActor
@Observable
final class AdvertisingManager {
    static let shared = AdvertisingManager()

    private(set) var isPrivacyOptionsRequired = false
    private(set) var isPresentingPrivacyOptions = false
    private var consentAllowsAds = false
    var canRequestAds: Bool {
        consentAllowsAds && AdRemovalStore.shared.entitlement.permitsAdvertising
    }
    private(set) var privacyError: String?
    private var didPrepare = false
    private var didStartSDK = false
    private let logger = Logger(subsystem: "com.kangdasol.daycinema", category: "Advertising")

    private init() {}

    func prepare() async {
        guard AdvertisingConfiguration.isEnabled, AdRemovalStore.shared.entitlement.permitsAdvertising else { return }
        if didStartSDK {
            consentAllowsAds = ConsentInformation.shared.canRequestAds
            return
        }
        guard !didPrepare else { return }
        didPrepare = true
        defer { if !didStartSDK { didPrepare = false } }
        do {
            // UMP refreshes consent each launch; the app does not keep a separate consent cache.
            try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
            isPrivacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
            try await ConsentForm.loadAndPresentIfRequired(from: nil)
        } catch {
            logger.error("Ad consent preparation failed: \(error.localizedDescription, privacy: .public)")
        }
        isPrivacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        // UMP may allow ads using previously valid consent even if the refresh fails.
        guard AdRemovalStore.shared.entitlement.permitsAdvertising, ConsentInformation.shared.canRequestAds, !didStartSDK else { return }
        didStartSDK = true
        await MobileAds.shared.start()
        consentAllowsAds = ConsentInformation.shared.canRequestAds
    }

    func presentPrivacyOptions() async {
        guard isPrivacyOptionsRequired, !isPresentingPrivacyOptions else { return }
        isPresentingPrivacyOptions = true
        consentAllowsAds = false
        defer { isPresentingPrivacyOptions = false }
        do {
            try await ConsentForm.presentPrivacyOptionsForm(from: nil)
        } catch {
            privacyError = error.localizedDescription
        }
        isPrivacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        consentAllowsAds = didStartSDK && ConsentInformation.shared.canRequestAds
    }

    func dismissPrivacyError() {
        privacyError = nil
    }
}
#endif
