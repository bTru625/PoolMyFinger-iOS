

import SwiftUI
import UIKit

// Helpers for mixing UIKit (storyboard / view controllers) and SwiftUI in the same app.
//
// UIKit -> SwiftUI: call `embedSwiftUI(_:in:)` from any view controller to show a SwiftUI view
//   inside it, or push/present `UIHostingController(rootView: MyView())` directly.
// SwiftUI -> UIKit: wrap a view controller with `UIKitViewController { MyViewController() }`.

extension UIViewController {

    /// Embeds a SwiftUI view as a child of this view controller, pinned to the edges of
    /// `container` (defaults to this controller's main view).
    @discardableResult
    func embedSwiftUI<Content: View>(_ rootView: Content, in container: UIView? = nil) -> UIHostingController<Content> {
        let host = UIHostingController(rootView: rootView)
        let target: UIView = container ?? view
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        target.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: target.topAnchor),
            host.view.leadingAnchor.constraint(equalTo: target.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: target.trailingAnchor),
            host.view.bottomAnchor.constraint(equalTo: target.bottomAnchor)
        ])
        host.didMove(toParent: self)
        return host
    }
}

/// Shows an existing UIKit view controller inside a SwiftUI view hierarchy.
struct UIKitViewController<Controller: UIViewController>: UIViewControllerRepresentable {
    let make: () -> Controller

    func makeUIViewController(context: Context) -> Controller { make() }
    func updateUIViewController(_ uiViewController: Controller, context: Context) {}
}
