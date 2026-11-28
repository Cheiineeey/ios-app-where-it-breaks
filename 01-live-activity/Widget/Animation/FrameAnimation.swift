// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

import SwiftUI

/// Layered 4/8 fps timer-font animation. `family: "Frame"` matches this chapter's generated fonts.
struct FrameAnimation: View {
    let family: String
    let action: String
    let fps: Int
    let size: CGFloat
    var exclusive = false
    var loose = false
    var bg: Color = .clear

    /// Not device-verified yet. Set to zero if the slight overlap is more visible than an empty refresh.
    static let overlap: TimeInterval = 1.0 / 30

    private var actionName: String { action.prefix(1).uppercased() + action.dropFirst() }
    private var fontFamily: String { "\(family)\(fps)\(actionName)" }
    private var layerCount: Int { 2 * fps }
    private var fontsReady: Bool {
        (fps == 4 || fps == 8)
            && FrameFonts.ready("Blink-Regular", ext: "otf")
            && (0 ..< layerCount).allSatisfy { FrameFonts.ready("\(fontFamily)\($0)-Regular") }
    }

    @ViewBuilder
    var body: some View {
        if fontsReady {
            let referenceDate = Date() - 60
            let frameDuration = 1.0 / Double(fps)
            let maskSize = loose ? size * 1.6 : size

            Group {
                if exclusive {
                    ZStack {
                        ForEach(0 ..< layerCount, id: \.self) { index in
                            layer(index, referenceDate, frameDuration)
                                .mask(FrameBlink(
                                    referenceDate: referenceDate,
                                    offset: -Double(index) * frameDuration
                                ).frame(width: maskSize, height: maskSize))
                                .mask(FrameBlink(
                                    referenceDate: referenceDate,
                                    offset: -Double(index + 1) * frameDuration - 1 - Self.overlap
                                ).frame(width: maskSize, height: maskSize))
                        }
                    }
                } else {
                    ZStack {
                        ZStack {
                            layer(0, referenceDate, frameDuration)
                            ForEach(1 ..< (layerCount / 2), id: \.self) { index in
                                layer(index, referenceDate, frameDuration)
                                    .mask(FrameBlink(
                                        referenceDate: referenceDate,
                                        offset: -Double(index) * frameDuration
                                    ).frame(width: maskSize, height: maskSize))
                            }
                        }
                        ZStack {
                            ForEach((layerCount / 2) ..< layerCount, id: \.self) { index in
                                layer(index, referenceDate, frameDuration)
                                    .mask(FrameBlink(
                                        referenceDate: referenceDate,
                                        offset: -Double(index) * frameDuration
                                    ).frame(width: maskSize, height: maskSize))
                            }
                        }
                        .mask(FrameBlink(referenceDate: referenceDate, offset: 1)
                            .frame(width: maskSize, height: maskSize))
                    }
                }
            }
            .environment(\.locale, Locale(identifier: "en_US_POSIX"))
            .frame(width: size, height: size)
            .modifier(FrameClip(enabled: !loose))
            .accessibilityHidden(true)
        }
    }

    private func layer(_ index: Int, _ referenceDate: Date, _ frameDuration: TimeInterval) -> some View {
        Text(referenceDate.addingTimeInterval(1 + frameDuration * Double(index)), style: .timer)
            .font(.custom("\(fontFamily)\(index)-Regular", size: size))
            .frameLastCharacter(size: size, clip: !loose)
            .background(bg.frame(
                width: loose ? size * 1.6 : size,
                height: loose ? size * 1.6 : size
            ))
    }
}
