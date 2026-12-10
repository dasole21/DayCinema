import SwiftUI

struct DiaryCompletionReview: View {
    let store: DayCinemaStore
    let diaryID: UUID
    let editScene: (UUID) -> Void
    let complete: () throws -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                if let diary = store.diary(diaryID) {
                    let report = DiaryReadinessReport(diary: diary)
                    VStack(alignment: .leading, spacing: 22) {
                        ReelSectionHeading(eyebrow: "BEFORE THE CURTAIN RISES", title: "완료하기 전에 확인해 주세요")
                        VStack(alignment: .leading, spacing: 12) {
                            Text("\(report.scenes.count)개 중 \(report.playableCount)개 장면 상영")
                                .font(
                                    .title3
                                        .bold())
                            Text("상영 제외 \(report.excludedCount)개 · 제외되는 녹음 \(report.excludedNarrationCount)개")
                            Text(
                                "이미지 업데이트 필요 \(report.imageUpdateCount)개 · 새 이미지 확인 필요 \(report.unconfirmedImageCount)개"
                            )
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        }
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(ReelStyle.soft, in: RoundedRectangle(cornerRadius: 18))
                        .accessibilityIdentifier("readiness-summary")
                        if report.playableCount == 0 {
                            Text("지금은 글로만 기록돼요. 녹음 원본은 보관되며, 이미지를 확정하면 극장에서 함께 재생할 수 있어요.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("이미지 없는 장면과 그 장면의 녹음은 상영에서 제외돼요. 업데이트하지 않은 장면은 기존 이미지로 상영돼요.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        ForEach(report.scenes) { scene in
                            Button {
                                editScene(scene.id)
                                dismiss()
                            } label: {
                                ReadinessSceneRow(scene: scene)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("readiness-scene-\(scene.number)")
                        }
                        Button(report.playableCount == 0 ? "글로만 기록 완료" : "현재 상태로 기록 완료", systemImage: "checkmark") {
                            store.perform {
                                try complete()
                                dismiss()
                            }
                        }
                        .buttonStyle(ReelButtonStyle())
                        .disabled(!diary.hasEntryContent)
                        .accessibilityIdentifier("complete-diary")
                        Text("완료해도 나중에 장면과 이미지를 수정할 수 있어요.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(24)
                    .frame(maxWidth: 720)
                }
            }
            .frame(maxWidth: .infinity)
            .background(ReelStyle.paper)
            .navigationTitle("상영 준비 확인")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("계속 편집") { dismiss() } } }
            .safeAreaInset(edge: .top) { ReelErrorBanner(store: store) }
        }
    }
}

private struct ReadinessSceneRow: View {
    let scene: DiaryReadinessReport.Scene
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: scene.included ? "play.circle" : "minus.circle")
                .font(.title2)
                .foregroundStyle(scene.included ? ReelStyle.accent : ReelStyle.amber)
            VStack(alignment: .leading, spacing: 6) {
                Text("\(scene.number). \(scene.title)")
                    .font(.headline)
                Text(scene.included ? "상영 포함" : "이미지 없음 · 상영 제외")
                    .font(.caption)
                if scene.excludedNarration {
                    Text("이 장면의 녹음도 상영에서 제외돼요")
                        .font(.caption)
                        .foregroundStyle(ReelStyle.amber)
                }
                if scene.imageNeedsUpdate {
                    Text("이미지 업데이트 필요 · 기존 이미지로 재생돼요")
                        .font(.caption)
                        .foregroundStyle(ReelStyle.amber)
                }
                if scene.unconfirmedImage {
                    Text("새 이미지 후보를 확인해 주세요")
                        .font(.caption)
                        .foregroundStyle(ReelStyle.amber)
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
        }
        .padding(16)
        .background(ReelStyle.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}
