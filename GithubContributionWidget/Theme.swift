import SwiftUI

enum WidgetAppearance: String, CaseIterable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    func colorScheme(for systemColorScheme: ColorScheme) -> ColorScheme {
        switch self {
        case .system: systemColorScheme
        case .light: .light
        case .dark: .dark
        }
    }
}

protocol Theme {
    func palette(for colorScheme: ColorScheme, on date: Date) -> ThemePalette
}

struct ThemePalette: Equatable {
    let background: Color
    let none: Color
    let low: Color
    let medium: Color
    let high: Color
    let veryHigh: Color

    func color(for intensity: ContributionIntensity) -> Color {
        switch intensity {
        case .transparent: .clear
        case .none: none
        case .low: low
        case .medium: medium
        case .high: high
        case .veryHigh: veryHigh
        }
    }
}
