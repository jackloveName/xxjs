import SwiftUI

/// Shared press feedback for tappable rows, cards, and controls.
/// The effect does not change layout bounds, so it cannot move the hit area.
struct AppPressableButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.985

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .animation(
                .easeOut(duration: 0.12),
                value: configuration.isPressed
            )
    }
}

extension View {
    /// Keeps compact controls at the iOS minimum 44x44pt touch target.
    func appTouchTarget(
        minWidth: CGFloat = 44,
        minHeight: CGFloat = 44
    ) -> some View {
        frame(minWidth: minWidth, minHeight: minHeight)
            .contentShape(Rectangle())
    }
}
