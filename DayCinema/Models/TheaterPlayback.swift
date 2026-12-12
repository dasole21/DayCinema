import Foundation

struct TheaterPlayback {
    let scenes: [DiaryScene]
    private(set) var index = 0
    private(set) var elapsed: Double = 0
    private(set) var isPlaying = false
    private(set) var hasEnded = false

    init(scenes: [DiaryScene]) { self.scenes = scenes.filter { $0.image != nil } }
    var current: DiaryScene? { scenes.indices.contains(index) ? scenes[index] : nil }
    var next: DiaryScene? { scenes.indices.contains(index + 1) ? scenes[index + 1] : nil }
    var duration: Double { max(1, current?.content.duration ?? 5) }
    var progress: Double { min(1, max(0, elapsed / duration)) }
    var blend: Double { next == nil ? 0 : min(1, max(0, (elapsed - (duration - 0.8)) / 0.8)) }
    var outgoingOpacity: Double { max(0, 1 - blend * 2) }
    var incomingOpacity: Double { max(0, blend * 2 - 1) }

    mutating func play() {
        guard !scenes.isEmpty else { return }
        if hasEnded {
            index = 0
            elapsed = 0
            hasEnded = false
        }
        isPlaying = true
    }
    mutating func pause() { isPlaying = false }
    mutating func seek(to index: Int) {
        guard scenes.indices.contains(index) else { return }
        self.index = index
        elapsed = 0
        hasEnded = false
    }
    mutating func advance(by delta: Double) {
        guard isPlaying, delta.isFinite, delta > 0 else { return }
        elapsed += delta
        while elapsed >= duration {
            if index + 1 < scenes.count {
                elapsed -= duration
                index += 1
            } else {
                elapsed = duration
                hasEnded = true
                isPlaying = false
                break
            }
        }
    }
}
