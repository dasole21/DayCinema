import SwiftUI
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#else
import Photos
import UIKit
#endif

@MainActor @Observable
final class VideoExportCoordinator {
    static let shared = VideoExportCoordinator()
    private(set) var isExporting = false
    private var task: Task<Void, Never>?
    #if !os(macOS)
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    #endif

    func start(scenes: [DiaryScene], directory: URL, captions: Bool, captionSize: TheaterCaptionSize, dateText: String) {
        guard !isExporting else { return }
        isExporting = true
        #if !os(macOS)
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "DayCinema video export") { [weak self] in
            self?.task?.cancel()
            self?.endBackgroundTask()
        }
        #endif
        task = Task {
            defer {
                isExporting = false
                task = nil
                #if !os(macOS)
                endBackgroundTask()
                #endif
            }
            do {
                #if os(macOS)
                let panel = NSSavePanel()
                panel.nameFieldStringValue = "DayCinema.mov"
                panel.allowedContentTypes = [.movie]
                guard panel.runModal() == .OK, let destination = panel.url else { return }
                #else
                let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
                try Task.checkCancellation()
                guard status == .authorized || status == .limited else {
                    AppToastCenter.shared.show(String(localized: "사진 보관함에 저장하려면 사진 추가 권한이 필요해요."), isError: true)
                    return
                }
                #endif
                let exportTask = Task.detached(priority: .userInitiated) {
                    try await TheaterVideoExporter.export(scenes: scenes, directory: directory,
                                                          captions: captions, captionSize: captionSize, dateText: dateText)
                }
                let url = try await withTaskCancellationHandler {
                    try await exportTask.value
                } onCancel: {
                    exportTask.cancel()
                }
                defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
                try Task.checkCancellation()
                #if os(macOS)
                if FileManager.default.fileExists(atPath: destination.path) {
                    _ = try FileManager.default.replaceItemAt(destination, withItemAt: url)
                } else {
                    try FileManager.default.copyItem(at: url, to: destination)
                }
                AppToastCenter.shared.show(String(localized: "영상을 저장했어요."))
                #else
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
                }
                AppToastCenter.shared.show(String(localized: "사진 보관함에 영상을 저장했어요."))
                #endif
            } catch is CancellationError {
                AppToastCenter.shared.show(String(localized: "영상 저장이 중단됐어요. 다시 시도해 주세요."), isError: true)
            } catch {
                AppToastCenter.shared.show(error.localizedDescription, isError: true)
            }
        }
    }

    #if !os(macOS)
    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }
    #endif
}
