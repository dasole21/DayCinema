import SwiftUI
import ImageIO

// 생성기 임시 파일과 선택한 원본을 같은 방식으로 검증·복사한다.
enum LocalImageFiles {
    static func save(_ data: Data, to directory: URL) throws -> String {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            CGImageSourceCreateImageAtIndex(source, 0, nil) != nil
        else { throw DayCinemaError.invalidImage }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let filename = "\(UUID().uuidString).image"
        try data.write(to: directory.appending(path: filename), options: .atomic)
        return filename
    }

    static func image(at url: URL) -> Image? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(
                source, 0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: 1600
                ] as CFDictionary)
        else { return nil }
        let orientation =
            (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])?[kCGImagePropertyOrientation]
            as? UInt32 ?? 1
        let orientations: [UInt32: Image.Orientation] = [
            1: .up, 2: .upMirrored, 3: .down, 4: .downMirrored, 5: .leftMirrored, 6: .right, 7: .rightMirrored,
            8: .left
        ]
        return Image(decorative: image, scale: 1, orientation: orientations[orientation] ?? .up)
    }
}
