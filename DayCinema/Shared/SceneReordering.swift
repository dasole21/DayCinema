import SwiftUI

extension DynamicViewContent {
    @ViewBuilder func sceneReorderable() -> some View {
        if #available(iOS 27.0, macOS 27.0, visionOS 27.0, *) {
            reorderable()
        } else {
            self
        }
    }
}

struct SceneReorderContainer: ViewModifier {
    let store: DayCinemaStore
    let diaryID: UUID

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 27.0, macOS 27.0, visionOS 27.0, *) {
            content.reorderContainer(for: DiaryScene.self) { difference in
                let beforeID: UUID?
                switch difference.destination.position {
                case .before(let id): beforeID = id
                case .end: beforeID = nil
                }
                store.perform {
                    try store.reorderScenes(diaryID: diaryID, movingIDs: difference.sources, before: beforeID)
                }
            }
        } else {
            // 기존 macOS 대상에서는 순서 편집 화면을 계속 사용할 수 있다.
            content
        }
    }
}
