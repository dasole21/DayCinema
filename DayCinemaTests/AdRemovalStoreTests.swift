#if os(iOS)
import Foundation
import StoreKit
import StoreKitTest
import Testing
@testable import DayCinema

private final class PurchaseTestBundle: NSObject {}

@Suite("광고 제거 구매와 권한", .serialized,
       .enabled(if: ProcessInfo.processInfo.environment["DAYCINEMA_VERIFY_PURCHASES"] == "1"))
@MainActor
struct AdRemovalStoreTests {
    private func session() throws -> SKTestSession {
        let url = try #require(Bundle(for: PurchaseTestBundle.self).url(forResource: "DayCinema", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        return session
    }

    @Test("구매 확인 전에는 광고를 보류하고 미구매 확인 후에만 허용")
    func startupAndPurchase() async throws {
        let session = try session()
        defer { session.clearTransactions() }
        let store = AdRemovalStore()
        #expect(!store.entitlement.permitsAdvertising)
        await store.start()
        #expect(store.entitlement == .free)
        #expect(store.entitlement.permitsAdvertising)
        #expect(try #require(store.product).type == .nonConsumable)
        #expect(store.canPurchase)
        await store.purchase()
        #expect(store.entitlement == .purchased)
        #expect(!store.entitlement.permitsAdvertising)
        #expect(!store.canPurchase)
        // A newly created store must discover the purchase without a local Boolean or a server.
        let relaunched = AdRemovalStore()
        await relaunched.refreshEntitlement()
        #expect(relaunched.entitlement == .purchased)
        await relaunched.restore()
        #expect(relaunched.entitlement == .purchased)
        #expect(relaunched.notice == .restored)
    }

    @Test("취소와 실패는 광고 제거 권한을 부여하지 않음")
    func cancellationAndFailure() async throws {
        let session = try session()
        defer { session.clearTransactions() }
        let store = AdRemovalStore()
        await store.start()
        _ = try #require(store.product)
        try await session.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        await store.purchase()
        #expect(store.entitlement == .free)
        #expect(!store.isProcessing)
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        await store.purchase()
        #expect(store.entitlement == .free)
        #expect(store.notice == .failed)
    }

    @Test("환불 후 현재 구매 내역을 다시 확인하면 광고 제거 해제")
    func refund() async throws {
        let session = try session()
        defer { session.clearTransactions() }
        let transaction = try await session.buyProduct(identifier: AdRemovalStore.productID)
        let store = AdRemovalStore()
        await store.start()
        #expect(store.entitlement == .purchased)
        try session.refundTransaction(identifier: UInt(transaction.id))
        // StoreKit delivers revocation asynchronously after the test service accepts the refund.
        let deadline = ContinuousClock.now.advanced(by: .seconds(3))
        while store.entitlement != .free && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(store.entitlement == .free)
        #expect(store.entitlement.permitsAdvertising)
    }

    @Test("복원할 구매가 없으면 무료 상태를 유지하고 안내")
    func emptyRestore() async throws {
        let session = try session()
        defer { session.clearTransactions() }
        let store = AdRemovalStore()
        await store.loadProduct()
        _ = try #require(store.product)
        await store.restore()
        #expect(store.entitlement == .free)
        #expect(store.notice == .nothingToRestore)
    }
}
#endif
