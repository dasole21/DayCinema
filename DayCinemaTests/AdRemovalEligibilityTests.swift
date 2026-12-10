import Testing
@testable import DayCinema

@Suite("광고 제거 상태의 광고 허용 정책")
struct AdRemovalEligibilityTests {
    @Test("미확인·검증 실패·구매 상태에서는 광고를 허용하지 않음")
    func advertisementEligibility() {
        #expect(!AdRemovalEntitlement.checking.permitsAdvertising)
        #expect(!AdRemovalEntitlement.unverified.permitsAdvertising)
        #expect(!AdRemovalEntitlement.purchased.permitsAdvertising)
        #expect(AdRemovalEntitlement.free.permitsAdvertising)
    }
}
