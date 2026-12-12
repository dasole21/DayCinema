import AVFoundation
import CoreGraphics
import CoreText
import ImageIO

enum TheaterVideoExportError: LocalizedError {
    case noScenes, imageUnavailable, audioUnavailable, encodingFailed

    var errorDescription: String? {
        switch self {
        case .noScenes: String(localized: "내보낼 장면이 없어요.")
        case .imageUnavailable: String(localized: "장면 이미지를 읽을 수 없어요.")
        case .audioUnavailable: String(localized: "장면의 녹음을 읽을 수 없어요.")
        case .encodingFailed: String(localized: "영상을 만들지 못했어요. 다시 시도해 주세요.")
        }
    }
}

nonisolated enum TheaterVideoExporter {
    private static let width = 1080
    private static let height = 1920
    private static let frameRate: Int32 = 30
    private static let stage = CGRect(x: 20, y: 90, width: width - 40, height: height - 180)

    static func filmDate(_ day: DiaryDay, isMonth: Bool) -> String {
        let yearMonth = String(format: "’%02d %02d", day.year % 100, day.month)
        return isMonth ? yearMonth : yearMonth + String(format: " %02d", day.day)
    }

    private struct Header {
        let appName: CTLine
        let appNamePosition: CGPoint
        let date: CTLine
        let datePosition: CGPoint

        init(dateText: String) {
            let attributes: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("HelveticaNeue-Medium" as CFString, 38, nil),
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 0.96, green: 0.62, blue: 0.22, alpha: 0.95)
            ]
            let nameLine = CTLineCreateWithAttributedString(NSAttributedString(string: "DayCinema", attributes: attributes))
            let dateLine = CTLineCreateWithAttributedString(NSAttributedString(string: dateText, attributes: attributes))
            appName = nameLine
            date = dateLine
            appNamePosition = TheaterVideoExporter.appNameOrigin(in: TheaterVideoExporter.stage, line: nameLine)
            datePosition = TheaterVideoExporter.dateOrigin(in: TheaterVideoExporter.stage, line: dateLine)
        }
    }

    static func export(scenes: [DiaryScene], directory: URL, captions: Bool, captionSize: TheaterCaptionSize, dateText: String) async throws -> URL {
        let scenes = scenes.filter(\.isPlayable)
        guard !scenes.isEmpty else { throw TheaterVideoExportError.noScenes }
        let folder = FileManager.default.temporaryDirectory.appending(path: "DayCinema-Export-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            let video = folder.appending(path: "silent.mov")
            let output = folder.appending(path: "DayCinema.mov")
            try await render(scenes: scenes, directory: directory, captions: captions, captionSize: captionSize, dateText: dateText, to: video)
            try Task.checkCancellation()
            try await addNarration(scenes: scenes, directory: directory, video: video, output: output)
            try Task.checkCancellation()
            try? FileManager.default.removeItem(at: video)
            return output
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    private static func render(scenes: [DiaryScene], directory: URL, captions: Bool, captionSize: TheaterCaptionSize, dateText: String, to url: URL) async throws {
        let images: [CGImage?] = try scenes.map { scene in
            guard let filename = scene.image?.filename else { return nil }
            guard let source = CGImageSourceCreateWithURL(directory.appending(path: filename) as CFURL, nil),
                let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: max(width, height)
                ] as CFDictionary)
            else { throw TheaterVideoExportError.imageUnavailable }
            return image
        }
        let header = Header(dateText: dateText)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ])
        guard writer.canAdd(input) else { throw TheaterVideoExportError.encodingFailed }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? TheaterVideoExportError.encodingFailed }
        writer.startSession(atSourceTime: .zero)
        var frame: Int64 = 0
        for (index, scene) in scenes.enumerated() {
            let duration = max(1, scene.content.duration)
            let count = Int((duration * Double(frameRate)).rounded())
            for number in 0..<count {
                try Task.checkCancellation()
                while !input.isReadyForMoreMediaData {
                    if writer.status == .failed { throw writer.error ?? TheaterVideoExportError.encodingFailed }
                    try await Task.sleep(for: .milliseconds(10))
                }
                guard let pool = adaptor.pixelBufferPool else { throw TheaterVideoExportError.encodingFailed }
                var buffer: CVPixelBuffer?
                guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess, let buffer else {
                    throw TheaterVideoExportError.encodingFailed
                }
                let elapsed = Double(number) / Double(frameRate)
                let blend = index + 1 < scenes.count ? min(1, max(0, (elapsed - (duration - 0.8)) / 0.8)) : 0
                draw(buffer: buffer, image: images[index], next: index + 1 < images.count ? images[index + 1] : nil,
                     blend: blend, caption: captions ? scene.playbackCaption : "", captionSize: captionSize, header: header)
                guard adaptor.append(buffer, withPresentationTime: CMTime(value: frame, timescale: frameRate)) else {
                    throw writer.error ?? TheaterVideoExportError.encodingFailed
                }
                frame += 1
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? TheaterVideoExportError.encodingFailed }
    }

    private static func draw(buffer: CVPixelBuffer, image: CGImage?, next: CGImage?, blend: Double, caption: String, captionSize: TheaterCaptionSize, header: Header) {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let base = CVPixelBufferGetBaseAddress(buffer),
            let context = CGContext(data: base, width: width, height: height, bitsPerComponent: 8,
                                    bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)
        else { return }
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        func drawImage(_ image: CGImage, opacity: Double) {
            let scale = min(stage.width / CGFloat(image.width), stage.height / CGFloat(image.height))
            let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
            context.saveGState()
            context.setAlpha(opacity)
            context.draw(image, in: CGRect(x: stage.midX - size.width / 2, y: stage.midY - size.height / 2, width: size.width, height: size.height))
            context.restoreGState()
        }
        if let image { drawImage(image, opacity: max(0, 1 - blend * 2)) }
        if let next { drawImage(next, opacity: max(0, blend * 2 - 1)) }
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -1), blur: 5, color: CGColor(gray: 0, alpha: 0.7))
        context.textPosition = header.appNamePosition
        CTLineDraw(header.appName, context)
        context.textPosition = header.datePosition
        CTLineDraw(header.date, context)
        context.restoreGState()
        context.setFillColor(CGColor(gray: 0.75, alpha: 1))
        for index in 0..<12 {
            let x = 22 + CGFloat(index) * 94
            for y: CGFloat in [35, 1840] {
                context.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: 28, height: 40), cornerWidth: 5, cornerHeight: 5, transform: nil))
                context.fillPath()
            }
        }
        guard !caption.isEmpty, blend < 1 else { return }
        let size: CGFloat = captionSize == .small ? 36 : captionSize == .large ? 52 : 44
        let font = CTFontCreateWithName("Georgia" as CFString, size, nil)
        let text = NSAttributedString(string: caption, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1 - blend)
        ])
        let framesetter = CTFramesetterCreateWithAttributedString(text)
        let maxSize = CGSize(width: 860, height: 380)
        let textSize = CTFramesetterSuggestFrameSizeWithConstraints(framesetter, CFRange(), nil, maxSize, nil)
        let rect = CGRect(x: (CGFloat(width) - textSize.width) / 2, y: 180, width: textSize.width + 2, height: textSize.height + 2)
        context.setFillColor(CGColor(gray: 0, alpha: 0.65 * (1 - blend)))
        context.addPath(CGPath(roundedRect: rect.insetBy(dx: -24, dy: -18), cornerWidth: 18, cornerHeight: 18, transform: nil))
        context.fillPath()
        let frame = CTFramesetterCreateFrame(framesetter, CFRange(), CGPath(rect: rect, transform: nil), nil)
        CTFrameDraw(frame, context)
    }

    static func appNameOrigin(in stage: CGRect, line: CTLine) -> CGPoint {
        let padding: CGFloat = 20
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        return CGPoint(x: stage.maxX - padding - bounds.maxX, y: stage.maxY - padding - bounds.maxY)
    }

    static func dateOrigin(in stage: CGRect, line: CTLine) -> CGPoint {
        let padding: CGFloat = 20
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        return CGPoint(x: stage.minX + padding - bounds.minX, y: stage.maxY - padding - bounds.maxY)
    }

    private static func addNarration(scenes: [DiaryScene], directory: URL, video: URL, output: URL) async throws {
        if !scenes.contains(where: { $0.narration != nil }) {
            try FileManager.default.copyItem(at: video, to: output)
            return
        }
        let composition = AVMutableComposition()
        let asset = AVURLAsset(url: video)
        guard let sourceVideo = try await asset.loadTracks(withMediaType: .video).first,
            let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw TheaterVideoExportError.encodingFailed }
        let duration = try await asset.load(.duration)
        try videoTrack.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: sourceVideo, at: .zero)
        let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
        var offset = CMTime.zero
        for scene in scenes {
            let sceneDuration = CMTime(seconds: max(1, scene.content.duration), preferredTimescale: 600)
            if let narration = scene.narration {
                let audioURL = directory.deletingLastPathComponent().appending(path: "Audio").appending(path: narration.filename)
                let audio = AVURLAsset(url: audioURL)
                guard let source = try await audio.loadTracks(withMediaType: .audio).first, let audioTrack else {
                    throw TheaterVideoExportError.audioUnavailable
                }
                let audioDuration = try await audio.load(.duration)
                let length = min(sceneDuration, audioDuration, CMTime(seconds: narration.duration, preferredTimescale: 600))
                if length > .zero { try audioTrack.insertTimeRange(CMTimeRange(start: .zero, duration: length), of: source, at: offset) }
            }
            offset = offset + sceneDuration
        }
        guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw TheaterVideoExportError.encodingFailed
        }
        try await exporter.export(to: output, as: .mov)
    }
}
