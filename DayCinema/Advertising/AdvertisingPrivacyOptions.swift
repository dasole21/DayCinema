#if os(iOS)
import SwiftUI

struct AdvertisingPrivacyOptions: View {
    private let advertising = AdvertisingManager.shared

    var body: some View {
        if advertising.isPrivacyOptionsRequired {
            Button("광고 개인정보 설정") {
                Task { await advertising.presentPrivacyOptions() }
            }
            .disabled(advertising.isPresentingPrivacyOptions)
            .accessibilityIdentifier("advertising-privacy-options")
            .alert("광고 설정을 열 수 없어요", isPresented: Binding(
                get: { advertising.privacyError != nil },
                set: { if !$0 { advertising.dismissPrivacyError() } })) {
                    Button("확인", role: .cancel) { advertising.dismissPrivacyError() }
                } message: {
                    Text("잠시 후 다시 시도해 주세요.")
                }
        }
    }
}
#endif
