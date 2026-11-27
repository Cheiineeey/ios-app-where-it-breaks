// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

import CoreText
import Foundation
import UIKit

/// Live Activities do not reliably register `UIAppFonts`, so the widget process does it itself.
enum FrameFonts {
    static func ready(_ name: String, ext: String = "ttf", bundle: Bundle = .main) -> Bool {
        if UIFont(name: name, size: 12) != nil { return true }
        guard let url = bundle.url(forResource: name, withExtension: ext) else { return false }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return UIFont(name: name, size: 12) != nil
    }
}
