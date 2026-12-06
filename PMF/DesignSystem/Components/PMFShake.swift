//
//  PMFShake.swift
//  PMF
//

import SwiftUI
import UIKit

extension Notification.Name {
    /// Posted when the user shakes the phone.
    static let deviceDidShake = Notification.Name("PMF.deviceDidShake")
}

extension UIWindow {
    /// SwiftUI has no shake event, so the window reports it.
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake {
            NotificationCenter.default.post(name: .deviceDidShake, object: nil)
        }
        super.motionEnded(motion, with: event)
    }
}

extension View {
    /// Runs `action` when the user shakes the phone. The system's own "Undo Typing" shake alert
    /// is turned off, so a shake in a text field only reaches the app.
    func onShake(perform action: @escaping () -> Void) -> some View {
        onAppear { UIApplication.shared.applicationSupportsShakeToEdit = false }
            .onReceive(NotificationCenter.default.publisher(for: .deviceDidShake)) { _ in action() }
    }
}
