import Testing
@testable import DayCinema

@Suite("앱 공통 토스트")
@MainActor
struct AppToastTests {
    @Test("이전 알림 종료가 새로운 알림을 지우지 않는다")
    func oldDismissalKeepsLatestMessage() throws {
        let center = AppToastCenter()
        center.show("첫 번째")
        let first = try #require(center.message)
        center.show("두 번째", isError: true)
        let second = try #require(center.message)
        center.dismiss(first.id)
        #expect(center.message?.id == second.id)
        #expect(center.message?.isError == true)
        center.dismiss(second.id)
        #expect(center.message == nil)
    }
}
