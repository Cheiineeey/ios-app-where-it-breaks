// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

import SwiftUI

extension Text {
    /// Keeps the timer's last glyph against the right edge even when `0:09` becomes `0:10`.
    func frameLastCharacter(size: CGFloat, clip: Bool = true) -> some View {
        self
            .multilineTextAlignment(.trailing)
            .frame(width: size * 9, height: size, alignment: .trailing)
            .frame(width: size, height: size, alignment: .trailing)
            .modifier(FrameClip(enabled: clip))
    }
}

struct FrameClip: ViewModifier {
    let enabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled { content.clipped() } else { content }
    }
}
