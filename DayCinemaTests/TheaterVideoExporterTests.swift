import AVFoundation
import CoreGraphics
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import DayCinema

@Suite("극장 영상 내보내기")
struct TheaterVideoExporterTests {
    @Test("이미지가 없는 기록은 내보내지 않는다")
    func emptyScenesFail() async {
        do {
            _ = try await TheaterVideoExporter.export(scenes: [DiaryScene()], directory: .temporaryDirectory,
                                                       captions: true, captionSize: .medium, logo: try testLogo())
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
                                                            captions: true, captionSize: .medium, logo: try testLogo())
        defer { try? FileManager.default.removeItem(at: result.deletingLastPathComponent()) }
        let asset = AVURLAsset(url: result)
        #expect(try await asset.loadTracks(withMediaType: .video).count == 1)
        #expect(abs(try await asset.load(.duration).seconds - 1) < 0.1)
        let generator = AVAssetImageGenerator(asset: asset)
        let (frame, _) = try await generator.image(at: CMTime(seconds: 0.5, preferredTimescale: 600))
        var pixels = [UInt8](repeating: 0, count: 108 * 192 * 4)
        let hasLogo = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: 108, height: 192, bitsPerComponent: 8,
                                          bytesPerRow: 108 * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(frame, in: CGRect(x: 0, y: 0, width: 108, height: 192))
            return stride(from: 0, to: buffer.count, by: 4).contains {
                buffer[$0] > 150 && buffer[$0 + 1] < 80 && buffer[$0 + 2] < 80
            }
        }
        #expect(hasLogo)
    }

    @Test("12초 장면 영상 생성")
    func exportsTwelveSecondScene() async throws {
        var scene = DiaryScene()
        scene.content.duration = 12
        scene.content.caption = "오늘을 기억하는 장면"
        let result = try await TheaterVideoExporter.export(scenes: [scene], directory: .temporaryDirectory,
                                                            captions: true, captionSize: .medium, logo: try testLogo())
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
        let result = try await TheaterVideoExporter.export(scenes: [scene], directory: imageDirectory, captions: true, captionSize: .medium, logo: try testLogo())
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
        let narrated = try await TheaterVideoExporter.export(scenes: [scene], directory: imageDirectory, captions: true, captionSize: .medium, logo: try testLogo())
        defer { try? FileManager.default.removeItem(at: narrated.deletingLastPathComponent()) }
        let narratedAsset = AVURLAsset(url: narrated)
        #expect(try await narratedAsset.loadTracks(withMediaType: .audio).count == 1)
    }

    private func testLogo() throws -> CGImage {
        let context = try #require(CGContext(data: nil, width: 50, height: 10, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 50, height: 10))
        return try #require(context.makeImage())
    }
}
