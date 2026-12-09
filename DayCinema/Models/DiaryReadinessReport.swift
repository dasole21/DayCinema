import Foundation

struct DiaryReadinessReport {
    struct Scene: Identifiable {
        let id: UUID
        let number: Int
        let title: String
        let included: Bool
        let excludedNarration: Bool
        let imageNeedsUpdate: Bool
        let unconfirmedImage: Bool
    }
    let scenes: [Scene]
    var playableCount: Int { scenes.filter(\.included).count }
    var excludedCount: Int { scenes.count - playableCount }
    var excludedNarrationCount: Int { scenes.filter(\.excludedNarration).count }
    var imageUpdateCount: Int { scenes.filter(\.imageNeedsUpdate).count }
    var unconfirmedImageCount: Int { scenes.filter(\.unconfirmedImage).count }

    init(diary: DiaryRecord) {
        scenes = diary.scenes.enumerated()
            .map { index, scene in
                Scene(
                    id: scene.id, number: index + 1, title: scene.displayTitle,
                    included: scene.image != nil,
                    excludedNarration: scene.image == nil && scene.narration != nil,
                    imageNeedsUpdate: diary.needsImageUpdate(scene),
                    unconfirmedImage: scene.candidate != nil)
            }
    }
}
