import Testing
@testable import DayCinema

@Suite("광고 초기화 설정")
struct AdvertisingConfigurationTests {
    @Test("배포 설정의 누락·잘못된 ID와 테스트 앱 ID로는 초기화하지 않음")
    func invalidProductionConfiguration() {
        for appID in [nil, "", "$(ADMOB_APP_ID)", "ca-app-pub-7771687908708101/7038746017", AdvertisingConfiguration.sampleAppID] {
            #expect(!AdvertisingConfiguration.permitsInitialization(
                appID: appID, allowsSampleID: false, isTesting: false))
        }
    }

    @Test("개발용 ID는 Debug에서만 허용하고 자동 테스트에서는 네트워크 초기화를 막음")
    func developmentAndTesting() {
        #expect(AdvertisingConfiguration.permitsInitialization(
            appID: AdvertisingConfiguration.sampleAppID, allowsSampleID: true, isTesting: false))
        #expect(!AdvertisingConfiguration.permitsInitialization(
            appID: AdvertisingConfiguration.sampleAppID, allowsSampleID: true, isTesting: true))
        #expect(AdvertisingConfiguration.permitsInitialization(
            appID: "ca-app-pub-1234567890123456~1234567890", allowsSampleID: false, isTesting: false))
    }
}
