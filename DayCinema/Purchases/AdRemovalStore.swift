import Foundation
import Observation
import OSLog
import StoreKit

enum AdRemovalEntitlement {
    case checking
    case free
    case purchased
    case unverified

    var permitsAdvertising: Bool { self == .free }
}

enum AdRemovalNotice {
    case pending
    case restored
    case nothingToRestore
    case unavailable
    case failed
    case restoreFailed
    case unverified

    var message: LocalizedStringResource {
        switch self {
        case .pending:
            LocalizedStringResource("구매 승인을 기다리고 있어요. 승인되면 광고가 제거돼요.", table: "Purchases")
        case .restored:
            LocalizedStringResource("광고 제거 구매를 복원했어요.", table: "Purchases")
        case .nothingToRestore:
            LocalizedStringResource("이 Apple 계정에서 복원할 광고 제거 구매를 찾지 못했어요.", table: "Purchases")
        case .unavailable:
            LocalizedStringResource("현재 상품을 불러올 수 없어요. 잠시 후 다시 시도해 주세요.", table: "Purchases")
        case .failed:
            LocalizedStringResource("구매를 완료하지 못했어요. 잠시 후 다시 시도해 주세요.", table: "Purchases")
        case .restoreFailed:
            LocalizedStringResource("구매를 복원하지 못했어요. 잠시 후 다시 시도해 주세요.", table: "Purchases")
        case .unverified:
            LocalizedStringResource("구매 정보를 확인하지 못했어요. 구매 복원을 시도해 주세요.", table: "Purchases")
        }
    }
}

@MainActor
@Observable
final class AdRemovalStore {
    static let shared = AdRemovalStore()
    // Must match the non-consumable product registered in App Store Connect. See docs/OWNER_FOLLOW_UPS.md.
    static let productID = "com.kangdasol.daycinema.removeads"

    private(set) var entitlement: AdRemovalEntitlement = .checking
    private(set) var product: Product?
    private(set) var isLoadingProduct = false
    private(set) var isProcessing = false
    private(set) var notice: AdRemovalNotice?
    @ObservationIgnored private var updatesTask: Task<Void, Never>?
    private var didStart = false
    private var refreshRevision = 0
    private let logger = Logger(subsystem: "com.kangdasol.daycinema", category: "Purchases")

    var canPurchase: Bool { entitlement == .free && product != nil && !isProcessing }

    deinit { updatesTask?.cancel() }

    func start() async {
        guard !didStart else { return }
        didStart = true
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard !Task.isCancelled else { return }
                await self?.receive(result)
            }
        }
        // Check Apple's locally available signed entitlements before allowing any ad request.
        // Do not call AppStore.sync() here: it may ask the user to authenticate.
        await refreshEntitlement()
        await loadProduct()
    }

    func refreshEntitlement() async {
        refreshRevision += 1
        let revision = refreshRevision
        var result: AdRemovalEntitlement = .free
        for await verification in Transaction.currentEntitlements {
            switch verification {
            case .verified(let transaction):
                if transaction.productID == Self.productID,
                   transaction.productType == .nonConsumable,
                   transaction.revocationDate == nil {
                    result = .purchased
                }
            case .unverified(let transaction, _):
                if transaction.productID == Self.productID, result != .purchased {
                    result = .unverified
                }
            }
        }
        // A refresh started before a purchase/update must not overwrite the newer entitlement.
        guard revision == refreshRevision else { return }
        entitlement = result
    }

    func loadProduct() async {
        guard !isLoadingProduct else { return }
        isLoadingProduct = true
        defer { isLoadingProduct = false }
        do {
            let products = try await Product.products(for: [Self.productID])
            product = products.first { $0.id == Self.productID && $0.type == .nonConsumable }
        } catch {
            logger.error("Product loading failed: \(error.localizedDescription, privacy: .public)")
            product = nil
        }
    }

    func purchase() async {
        guard !isProcessing else { return }
        guard entitlement != .checking, entitlement != .unverified else {
            notice = .unverified
            return
        }
        guard entitlement != .purchased else { return }
        guard let product else {
            notice = .unavailable
            return
        }
        isProcessing = true
        defer { isProcessing = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                await receive(verification)
            case .pending:
                notice = .pending
            case .userCancelled:
                break
            @unknown default:
                notice = .failed
            }
        } catch StoreKitError.userCancelled {
            // Cancelling Apple's sheet leaves the current entitlement unchanged.
        } catch {
            logger.error("Purchase failed: \(error.localizedDescription, privacy: .public)")
            notice = .failed
        }
    }

    func restore() async {
        guard !isProcessing else { return }
        isProcessing = true
        defer { isProcessing = false }
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            switch entitlement {
            case .purchased:
                notice = .restored
            case .unverified, .checking:
                notice = .unverified
            case .free:
                notice = .nothingToRestore
            }
        } catch StoreKitError.userCancelled {
            // Restore is only requested by the user and may involve Apple authentication.
        } catch {
            logger.error("Purchase restore failed: \(error.localizedDescription, privacy: .public)")
            notice = .restoreFailed
        }
    }

    func dismissNotice() { notice = nil }

    private func receive(_ verification: VerificationResult<Transaction>) async {
        switch verification {
        case .verified(let transaction):
            guard transaction.productID == Self.productID, transaction.productType == .nonConsumable else { return }
            refreshRevision += 1
            if transaction.revocationDate == nil {
                entitlement = .purchased
                notice = nil
            } else {
                // Refunds/revocations remove the benefit; recount Apple's current entitlements.
                await refreshEntitlement()
            }
            await transaction.finish()
        case .unverified(let transaction, _):
            guard transaction.productID == Self.productID else { return }
            if entitlement != .purchased { entitlement = .unverified }
            notice = .unverified
        }
    }
}
