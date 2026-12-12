import SwiftUI
#if !os(macOS)
import UIKit
#endif

@MainActor @Observable
final class AppToastCenter {
    struct Message: Identifiable {
        let id = UUID()
        let text: String
        let isError: Bool
    }

    static let shared = AppToastCenter()
    private(set) var message: Message?
    #if !os(macOS)
    private var window: UIWindow?
    private var dismissal: Task<Void, Never>?
    #endif

    func show(_ text: String, isError: Bool = false) {
        message = Message(text: text, isError: isError)
        #if !os(macOS)
        presentIfActive()
        #endif
    }

    func dismiss(_ id: UUID) {
        if message?.id == id {
            message = nil
            #if !os(macOS)
            window?.isHidden = true
            window = nil
            #endif
        }
    }

    #if !os(macOS)
    func updateScenePhase(_ phase: ScenePhase) {
        if phase == .active {
            presentIfActive()
        } else if phase == .background {
            dismissal?.cancel()
            window?.isHidden = true
            window = nil
        }
    }

    private func presentIfActive() {
        guard let message, UIApplication.shared.applicationState == .active,
            let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive })
        else { return }
        dismissal?.cancel()
        window?.isHidden = true
        let overlay = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: AppToastView(message: message))
        host.view.backgroundColor = .clear
        host.view.isUserInteractionEnabled = false
        overlay.rootViewController = host
        overlay.backgroundColor = .clear
        overlay.isUserInteractionEnabled = false
        overlay.windowLevel = .alert + 1
        overlay.isHidden = false
        window = overlay
        dismissal = Task {
            do {
                try await Task.sleep(for: .seconds(4))
            } catch {
                return
            }
            dismiss(message.id)
        }
    }
    #endif
}

private struct AppToastView: View {
    let message: AppToastCenter.Message

    var body: some View {
        Label(message.text, systemImage: message.isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(.white.opacity(0.15), lineWidth: 1)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
            .accessibilityIdentifier("app-toast")
            .accessibilityLabel(message.text)
    }
}

private struct AppToastModifier: ViewModifier {
    @State private var center = AppToastCenter.shared
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .overlay(alignment: .top) {
                if let message = center.message, scenePhase == .active {
                    AppToastView(message: message)
                }
            }
            .task(id: "\(center.message?.id.uuidString ?? "")-\(scenePhase)") {
                guard scenePhase == .active, let message = center.message else { return }
                do {
                    try await Task.sleep(for: .seconds(4))
                } catch {
                    return
                }
                center.dismiss(message.id)
            }
        #else
        content
            .onAppear { center.updateScenePhase(scenePhase) }
            .onChange(of: scenePhase) { _, phase in center.updateScenePhase(phase) }
        #endif
    }
}

extension View {
    func appToast() -> some View {
        modifier(AppToastModifier())
    }
}
