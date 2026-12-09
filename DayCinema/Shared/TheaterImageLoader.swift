import Foundation
import ImageIO
import CoreGraphics

nonisolated struct TheaterImageRequest: Sendable {
    let id: UUID
    let url: URL
}

nonisolated struct TheaterImageBatch: Sendable {
    let images: [UUID: CGImage]
    let missing: Bool
}

// ImageIO 파일 읽기·축소·디코딩은 MainActor 밖에서 완료한다.
actor TheaterImageLoader {
    func load(_ requests: [TheaterImageRequest], maxPixelSize: Int = 1600) throws -> TheaterImageBatch {
        var images: [UUID: CGImage] = [:]
        var missing = false
        for request in requests {
            try Task.checkCancellation()
            let image: CGImage? = autoreleasepool {
                guard
                    let source = CGImageSourceCreateWithURL(
                        request.url as CFURL,
                        [kCGImageSourceShouldCache: false] as CFDictionary)
                else { return nil }
                return CGImageSourceCreateThumbnailAtIndex(
                    source, 0,
                    [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: max(1, maxPixelSize),
                        kCGImageSourceShouldCacheImmediately: true
                    ] as CFDictionary)
            }
            if let image { images[request.id] = image } else { missing = true }
        }
        try Task.checkCancellation()
        return TheaterImageBatch(images: images, missing: missing)
    }
}
