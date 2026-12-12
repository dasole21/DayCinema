import AVFoundation
import CoreGraphics
import CoreText
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import DayCinema

@Suite("극장 영상 내보내기")
struct TheaterVideoExporterTests {
    @Test("필름 날짜는 연도 두 자리와 두 자리 월·일을 사용한다")
    func filmDateFormat() {
        let day = DiaryDay(year: 2026, month: 12, day: 13)
        #expect(TheaterVideoExporter.filmDate(day, isMonth: false) == "’26 12 13")
        #expect(TheaterVideoExporter.filmDate(day, isMonth: true) == "’26 12")
        #expect(TheaterVideoExporter.filmDate(DiaryDay(year: 2003, month: 1, day: 2), isMonth: false) == "’03 01 02")
    }
    @Test("앱 이름은 영상 영역의 위쪽과 오른쪽에 같은 여백을 둔다")
    func appNameHasEqualTopAndTrailingInsets() {
        let font = CTFontCreateWithName("HelveticaNeue-Medium" as CFString, 38, nil)
        let text = NSAttributedString(string: "DayCinema", attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font
        ])
        let line = CTLineCreateWithAttributedString(text)
        let stage = CGRect(x: 20, y: 90, width: 1040, height: 1740)
        let origin = TheaterVideoExporter.appNameOrigin(in: stage, line: line)
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let rightInset = stage.maxX - origin.x - bounds.maxX
        let topInset = stage.maxY - origin.y - bounds.maxY
        #expect(abs(rightInset - topInset) < 0.001)
        #expect(abs(topInset - 20) < 0.001)
        let dateOrigin = TheaterVideoExporter.dateOrigin(in: stage, line: line)
        #expect(abs(dateOrigin.x + bounds.minX - stage.minX - 20) < 0.001)
        #expect(abs(stage.maxY - dateOrigin.y - bounds.maxY - 20) < 0.001)
    }
    @Test("이미지가 없는 기록은 내보내지 않는다")
    func emptyScenesFail() async {
        do {
            _ = try await TheaterVideoExporter.export(scenes: [DiaryScene()], directory: .temporaryDirectory,
                                                       captions: true, captionSize: .medium, dateText: "2026. 12. 13.")
            Issue.record("이미지가 없는 기록을 내보냈어요")
        } catch {
            #expect(error is TheaterVideoExportError)
        }
    }

    @Test("이미지 없는 글도 검정 배경 장면으로 내보낸다")
    func exportsTextOnlyScene() async throws {
        var scene = DiaryScene()
        scene.content.duration = 1
        scene.content.action = "오늘의 이야기"
        let result = try await TheaterVideoExporter.export(scenes: [scene], directory: .temporaryDirectory,
                                                            captions: true, captionSize: .medium, dateText: "2026. 12. 13.")
        defer { try? FileManager.default.removeItem(at: result.deletingLastPathComponent()) }
        let asset = AVURLAsset(url: result)
        #expect(try await asset.loadTracks(withMediaType: .video).count == 1)
        #expect(abs(try await asset.load(.duration).seconds - 1) < 0.1)
        let generator = AVAssetImageGenerator(asset: asset)
        let (frame, _) = try await generator.image(at: CMTime(seconds: 0.5, preferredTimescale: 600))
        var pixels = [UInt8](repeating: 0, count: 108 * 192 * 4)
        let orangeSides = pixels.withUnsafeMutableBytes { buffer -> (Bool, Bool) in
            guard let context = CGContext(data: buffer.baseAddress, width: 108, height: 192, bitsPerComponent: 8,
                                          bytesPerRow: 108 * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return (false, false) }
            context.draw(frame, in: CGRect(x: 0, y: 0, width: 108, height: 192))
            var left = false
            var right = false
            for index in stride(from: 0, to: buffer.count, by: 4) {
                if buffer[index] > 130 && buffer[index + 1] > 65 && buffer[index + 1] < buffer[index] && buffer[index + 2] < 100 {
                    if (index / 4) % 108 < 54 {
                        left = true
                    } else {
                        right = true
                    }
                }
            }
            return (left, right)
        }
        #expect(orangeSides.0)
        #expect(orangeSides.1)
    }

    @Test("12초 장면 영상 생성")
    func exportsTwelveSecondScene() async throws {
        var scene = DiaryScene()
        scene.content.duration = 12
        scene.content.caption = "오늘을 기억하는 장면"
        let result = try await TheaterVideoExporter.export(scenes: [scene], directory: .temporaryDirectory,
                                                            captions: true, captionSize: .medium, dateText: "2026. 12. 13.")
        defer { try? FileManager.default.removeItem(at: result.deletingLastPathComponent()) }
        let asset = AVURLAsset(url: result)
        #expect(abs(try await asset.load(.duration).seconds - 12) < 0.1)
    }

    @Test("장면의 길이와 영상 트랙을 보존한다")
    func exportsPlayableVideo() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "DayCinema-ExportTest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let imageDirectory = root.appending(path: "Images")
        try FileManager.default.createDirectory(at: imageDirectory, withIntermediateDirectories: true)
        let context = try #require(CGContext(data: nil, width: 20, height: 20, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 20, height: 20))
        let image = try #require(context.makeImage())
        let imageURL = imageDirectory.appending(path: "scene.png")
        let destination = try #require(CGImageDestinationCreateWithURL(imageURL as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        var scene = DiaryScene()
        scene.content.duration = 1
        scene.content.caption = "A scene"
        scene.image = GeneratedSceneImage(filename: "scene.png", input: ImageGenerationInput(concepts: [], sourceFile: nil))
        let result = try await TheaterVideoExporter.export(scenes: [scene], directory: imageDirectory, captions: true, captionSize: .medium, dateText: "2026. 12. 13.")
        defer { try? FileManager.default.removeItem(at: result.deletingLastPathComponent()) }
        let asset = AVURLAsset(url: result)
        #expect(try await asset.loadTracks(withMediaType: .video).count == 1)
        #expect(abs(try await asset.load(.duration).seconds - 1) < 0.1)

        let audioDirectory = root.appending(path: "Audio")
        try FileManager.default.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
        let audioURL = audioDirectory.appending(path: "export-test-\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: audioURL) }
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1))
        let audioFile = try AVAudioFile(forWriting: audioURL, settings: format.settings)
        let samples = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44100))
        samples.frameLength = 44100
        try audioFile.write(from: samples)
        scene.narration = SceneNarration(filename: audioURL.lastPathComponent, duration: 1)
        let narrated = try await TheaterVideoExporter.export(scenes: [scene], directory: imageDirectory, captions: true, captionSize: .medium, dateText: "2026. 12. 13.")
        defer { try? FileManager.default.removeItem(at: narrated.deletingLastPathComponent()) }
        let narratedAsset = AVURLAsset(url: narrated)
        #expect(try await narratedAsset.loadTracks(withMediaType: .audio).count == 1)
    }

}
