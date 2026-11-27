// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

import SwiftUI

/// Lightweight one-font, one-timer animation for places where a layered set is too expensive.
struct FrameAnimation1: View {
    let family: String
    let action: String
    let size: CGFloat

    private var actionName: String { action.prefix(1).uppercased() + action.dropFirst() }
    private var fontName: String { "\(family)1\(actionName)-Regular" }

    @ViewBuilder
    var body: some View {
        if FrameFonts.ready(fontName) {
            Text(Date() - 60, style: .timer)
                .font(.custom(fontName, size: size))
                .frameLastCharacter(size: size)
                .environment(\.locale, Locale(identifier: "en_US_POSIX"))
                .frame(width: size, height: size)
                .clipped()
                .accessibilityHidden(true)
        }
    }
}
