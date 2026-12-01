import SwiftUI
import UIKit

/// Prevents a horizontal map pan near the screen edge from triggering the
/// navigation controller's interactive back gesture.
struct NavigationPopGestureDisabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller {
        Controller()
    }

    func updateUIViewController(_ uiViewController: Controller, context: Context) {}

    final class Controller: UIViewController {
        private var previousValue: Bool?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let recognizer = navigationController?.interactivePopGestureRecognizer else {
                return
            }
            previousValue = recognizer.isEnabled
            recognizer.isEnabled = false
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if let previousValue {
                navigationController?.interactivePopGestureRecognizer?.isEnabled = previousValue
            }
        }
    }
}
