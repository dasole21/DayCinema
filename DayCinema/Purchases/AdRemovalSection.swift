#if os(iOS)
import StoreKit
import SwiftUI

struct AdRemovalSection: View {
    private let purchases = AdRemovalStore.shared

    var body: some View {
        Section {
            if purchases.entitlement == .purchased {
                Label {
                    Text("광고 없이 이용 중", tableName: "Purchases")
                } icon: {
                    Image(systemName: "checkmark.seal.fill")
                }
                .accessibilityIdentifier("ad-removal-purchased")
            } else if purchases.entitlement == .checking {
                HStack {
                    ProgressView()
                    Text("구매 내역 확인 중…", tableName: "Purchases")
                }
            } else {
                Text("한 번 구매하고 광고 없이 하루를 기록하세요.", tableName: "Purchases")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if purchases.entitlement == .unverified {
                    Text(AdRemovalNotice.unverified.message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Button {
                    Task { await purchases.purchase() }
                } label: {
                    HStack {
                        Text("광고 제거", tableName: "Purchases")
                        Spacer()
                        if let product = purchases.product {
                            Text(verbatim: product.displayPrice)
                        } else if purchases.isLoadingProduct {
                            ProgressView()
                        }
                    }
                }
                .disabled(!purchases.canPurchase)
                .accessibilityIdentifier("purchase-ad-removal")
                if purchases.product == nil && !purchases.isLoadingProduct {
                    Text("현재 상품을 불러올 수 없어요. 잠시 후 다시 시도해 주세요.", tableName: "Purchases")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button {
                        Task {
                            await purchases.refreshEntitlement()
                            await purchases.loadProduct()
                        }
                    } label: {
                        Text("다시 시도", tableName: "Purchases")
                    }
                    .disabled(purchases.isProcessing)
                    .accessibilityIdentifier("retry-ad-removal")
                }
            }
            Button {
                Task { await purchases.restore() }
            } label: {
                Text("구매 복원", tableName: "Purchases")
            }
            .disabled(purchases.isProcessing || purchases.entitlement == .checking)
            .accessibilityIdentifier("restore-ad-removal")
            if purchases.isProcessing { ProgressView() }
        } header: {
            Text("광고 제거", tableName: "Purchases")
        }
        .alert(Text("구매 안내", tableName: "Purchases"), isPresented: Binding(
            get: { purchases.notice != nil },
            set: { if !$0 { purchases.dismissNotice() } })) {
                Button { purchases.dismissNotice() } label: { Text("확인", tableName: "Purchases") }
            } message: {
                if let notice = purchases.notice { Text(notice.message) }
            }
    }
}
#endif
