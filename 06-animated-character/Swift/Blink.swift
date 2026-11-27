// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

import SwiftUI

/// A timer rendered with `Blink-Regular`: solid for one second, empty for the next.
struct FrameBlink: View {
    let referenceDate: Date
    let offset: TimeInterval

    var body: some View {
        GeometryReader { geometry in
            let size = max(geometry.size.width, geometry.size.height)
            Text(referenceDate - offset, style: .timer)
                .font(.custom("Blink-Regular", size: size))
                .frameLastCharacter(size: size)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}
