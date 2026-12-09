import SwiftUI
#if canImport(UIKit)
import UIKit

// 인터랙티브 시트 닫기는 기록 이탈이다. 작성 내부의 장면 이동에는 적용하지 않는다.
private struct DismissAttemptObserver: UIViewControllerRepresentable {
    let onAttempt: () -> Void
    func makeUIViewController(context: Context) -> ObserverController {
        let controller = ObserverController()
        controller.onAttempt = onAttempt
        return controller
    }
    func updateUIViewController(_ controller: ObserverController, context: Context) {
        controller.onAttempt = onAttempt
        controller.attach()
    }

    final class ObserverController: UIViewController, UIAdaptivePresentationControllerDelegate {
        var onAttempt: (() -> Void)?
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            attach()
        }
        func attach() {
            var current: UIViewController? = self
            while let controller = current {
                if let presentation = controller.presentationController,
                    presentation.presentingViewController != controller
                {
                    presentation.delegate = self
                }
                current = controller.parent
            }
        }
        func presentationControllerShouldDismiss(_ presentationController: UIPresentationController) -> Bool { false }
        func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
            onAttempt?()
        }
    }
}
#endif

extension View {
    @ViewBuilder func confirmInteractiveExit(_ onAttempt: @escaping () -> Void) -> some View {
        #if canImport(UIKit)
        interactiveDismissDisabled()
            .background(
                DismissAttemptObserver(onAttempt: onAttempt)
                    .frame(width: 0, height: 0))
        #else
        interactiveDismissDisabled()
        #endif
    }
}
