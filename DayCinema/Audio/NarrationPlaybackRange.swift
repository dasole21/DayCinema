import Foundation

enum NarrationPreviewScope { case full, scene }

struct NarrationPlaybackRange {
    let totalDuration: TimeInterval
    let playableDuration: TimeInterval
    var excludedDuration: TimeInterval { totalDuration - playableDuration }

    init(totalDuration: TimeInterval, sceneDuration: TimeInterval) {
        self.totalDuration = totalDuration.isFinite ? max(0, totalDuration) : 0
        let scene = sceneDuration.isFinite ? max(0, sceneDuration) : 0
        playableDuration = min(self.totalDuration, scene)
    }
}
