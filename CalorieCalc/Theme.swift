import SwiftUI

extension Color {
    /// 0xRRGGBB hex color.
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

/// Warm editorial palette — mirrors the Android Palette in Theme.kt.
struct Palette {
    let bg: Color
    let card: Color
    let sand: Color
    let primary: Color
    let onPrimary: Color
    let ink: Color
    let muted: Color
    let border: Color
    let softPrimary: Color
    let track: Color

    static let light = Palette(
        bg: Color(hex: 0xFBF7F2),
        card: Color(hex: 0xFFFFFF),
        sand: Color(hex: 0xF3ECE3),
        primary: Color(hex: 0xB93822),
        onPrimary: Color(hex: 0xFFFFFF),
        ink: Color(hex: 0x1F1A17),
        muted: Color(hex: 0x6E655E),
        border: Color(hex: 0xE9DFD3),
        softPrimary: Color(hex: 0xFBEAE5),
        track: Color(hex: 0xEFE6DC)
    )

    static let dark = Palette(
        bg: Color(hex: 0x15110E),
        card: Color(hex: 0x211B17),
        sand: Color(hex: 0x2A221D),
        primary: Color(hex: 0xD9533A),
        onPrimary: Color(hex: 0xFFFFFF),
        ink: Color(hex: 0xF5EEE6),
        muted: Color(hex: 0xA79B90),
        border: Color(hex: 0x3A302A),
        softPrimary: Color(hex: 0x3A231D),
        track: Color(hex: 0x2E2621)
    )
}
