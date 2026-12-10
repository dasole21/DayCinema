#if os(iOS)
import AppTrackingTransparency
import GoogleMobileAds
import Observation
import OSLog
import UIKit
import UserMessagingPlatform

@MainActor
@Observable
final class AdvertisingManager {
    static let shared = AdvertisingManager()

    private(set) var isPrivacyOptionsRequired = false
    private(set) var isPresentingPrivacyOptions = false
    private var consentAllowsAds = false
    private var hasUpdatedConsent = false
    private var isRequestingTracking = false
    private var appliedTrackingStatus: ATTrackingManager.AuthorizationStatus?
    private(set) var adRequestRevision = 0
    var canRequestAds: Bool {
        consentAllowsAds && !isRequestingTracking && AdRemovalStore.shared.entitlement.permitsAdvertising
    }
    private(set) var privacyError: String?
    private var didPrepare = false
    private var didStartSDK = false
    private let logger = Logger(subsystem: "com.kangdasol.daycinema", category: "Advertising")

    private init() {}

    func prepare() async {
        guard AdvertisingConfiguration.isEnabled, AdRemovalStore.shared.entitlement.permitsAdvertising else { return }
        if didStartSDK {
            await refreshTrackingAuthorization()
            consentAllowsAds = ConsentInformation.shared.canRequestAds
            return
        }
        guard !didPrepare else { return }
        didPrepare = true
        applyTrackingTreatment(ATTrackingManager.trackingAuthorizationStatus)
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
        hasUpdatedConsent = true
        // UMP may allow ads using previously valid consent even if the refresh fails.
        guard AdRemovalStore.shared.entitlement.permitsAdvertising, ConsentInformation.shared.canRequestAds, !didStartSDK else { return }
        await refreshTrackingAuthorization()
        guard AdRemovalStore.shared.entitlement.permitsAdvertising,
              ConsentInformation.shared.canRequestAds,
              !Task.isCancelled else { return }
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
        await refreshTrackingAuthorization()
        adRequestRevision += 1
        consentAllowsAds = didStartSDK && ConsentInformation.shared.canRequestAds
    }

    func refreshTrackingAuthorization() async {
        guard AdvertisingConfiguration.isEnabled,
              hasUpdatedConsent,
              AdRemovalStore.shared.entitlement.permitsAdvertising,
              ConsentInformation.shared.canRequestAds else { return }
        let status = ATTrackingManager.trackingAuthorizationStatus
        if status == .notDetermined {
            // ATT can only present while active, after UMP's own form has closed.
            // If presentation isn't possible, keep non-personalized treatment until the next active event.
            guard UIApplication.shared.applicationState == .active, !isRequestingTracking else { return }
            isRequestingTracking = true
            defer { isRequestingTracking = false }
            let requestedStatus = await ATTrackingManager.requestTrackingAuthorization()
            applyTrackingTreatment(requestedStatus)
        } else {
            applyTrackingTreatment(status)
        }
    }

    private func applyTrackingTreatment(_ status: ATTrackingManager.AuthorizationStatus) {
        guard appliedTrackingStatus != status else { return }
        appliedTrackingStatus = status
        let authorized = status == .authorized
        // ATT authorization alone does not grant consent to personalized ads.
        // .default delegates to Google's UMP/TCF and regional signals; stricter consent always wins.
        MobileAds.shared.requestConfiguration.publisherPrivacyPersonalizationState = authorized ? .default : .disabled
        MobileAds.shared.requestConfiguration.setPublisherFirstPartyIDEnabled(authorized)
        adRequestRevision += 1
    }

    func dismissPrivacyError() {
        privacyError = nil
    }
}
#endif
