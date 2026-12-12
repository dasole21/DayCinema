import SwiftUI

// 안내 확인은 이 기기의 버전별 표시 상태다. 권리자의 허락이나 법적 면책을 뜻하지 않는다.
enum ContentRightsPolicy {
    static let generationNoticeKey = "contentRights.generation.v1.acknowledged"
}

enum ContentRightsContext {
    case image, narration

    var detailsIdentifier: String {
        switch self {
        case .image: "image-content-rights-details"
        case .narration: "narration-content-rights-details"
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .image: "직접 촬영했거나 사용 권한이 있는 이미지를 선택해 주세요. 다른 사람이 등장한다면 이용 목적에 필요한 동의를 확인해 주세요."
        case .narration: "다른 사람의 음성·음악·방송이 담긴 녹음은 이용에 필요한 권리와 동의를 확인해 주세요."
        }
    }
}

struct ContentRightsNotice: View {
    let context: ContentRightsContext
    var showsSummary = true
    var compact = false
    @State private var showingGuide = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showsSummary {
                Text(context.summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Button {
                showingGuide = true
            } label: {
                if compact {
                    Image(systemName: "info.circle")
                        .font(.body)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                } else {
                    Label("권리 및 이용 안내 보기", systemImage: "info.circle")
                        .font(.footnote)
                        .frame(minHeight: 44)
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .accessibilityLabel("권리 및 이용 안내 보기")
            .accessibilityIdentifier(context.detailsIdentifier)
        }
        .sheet(isPresented: $showingGuide) {
            NavigationStack {
                ContentRightsGuide()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("완료") { showingGuide = false }
                        }
                    }
            }
            .appToast()
        }
    }
}

struct ContentRightsGuide: View {
    var body: some View {
        List {
            Section("AI 이미지 생성") {
                Text(
                    "DayCinema은 Apple의 이미지 생성 기능을 이용합니다. 생성 결과는 기존 저작물과 유사할 수 있으며, 독창성·제3자 권리의 비침해 또는 독점적 권리의 취득을 보장하지 않습니다. 공개·배포하거나 상업적으로 이용하기 전에 필요한 권리와 이용 조건을 확인해 주세요."
                )
            }
            Section("사진·이미지 사용") {
                Text(
                    "직접 촬영했거나 해당 용도로 사용할 권한이 있는 이미지를 선택해 주세요. 다른 사람이 등장하는 경우, AI 이미지 생성·변형 및 공개 등 이용 목적에 필요한 동의를 확인해 주세요. 사진을 보유하고 있다는 사실만으로 모든 이용 권한이 인정되는 것은 아닙니다."
                )
            }
            Section("생성 결과·녹음 이용") {
                Text(
                    "타인의 저작권·상표권·초상권 등 권리를 침해하는 이미지나 녹음을 사용하거나, 그러한 결과물의 생성을 요청해서는 안 됩니다. 공개·배포·상업적 이용 시 필요한 허락을 확인해 주세요. 이용자는 자신의 위법행위에 대하여 관련 법령에 따른 책임을 부담합니다."
                )
                Text("AI 생성 이미지에 독점적 저작권이 자동으로 생기는 것은 아닙니다. 인간의 창작적 기여 여부와 관련 법령에 따라 보호 범위가 달라질 수 있습니다.")
            }
            Section("법령에 따른 권리와 책임") {
                Text("위 안내는 관련 법령에 따라 인정되는 이용자의 권리나, 서비스 제공자가 부담하는 법적 책임을 배제하거나 제한하지 않습니다.")
                Text("안내를 확인하더라도 권리자의 허락이나 동의를 대신하지 않습니다.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .scrollIndicators(.hidden)
        .navigationTitle("권리 및 이용 안내")
        .accessibilityIdentifier("content-rights-guide")
    }
}
