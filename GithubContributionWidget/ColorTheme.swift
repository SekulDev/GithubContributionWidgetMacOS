import SwiftUI

struct ColorTheme: Theme, Equatable {
    let light: ThemePalette
    let dark: ThemePalette

    func palette(for colorScheme: ColorScheme, on date: Date) -> ThemePalette {
        colorScheme == .dark ? dark : light
    }
}

extension ColorTheme {
    static let github = ColorTheme(
        light: ThemePalette(
            background: .white,
            none: Color(hex: "eff2f5"),
            low: Color(hex: "aceebb"),
            medium: Color(hex: "4ac26b"),
            high: Color(hex: "2da44e"),
            veryHigh: Color(hex: "116329")
        ),
        dark: ThemePalette(
            background: Color(hex: "0d1117"),
            none: Color(hex: "161b22"),
            low: Color(hex: "07351a"),
            medium: Color(hex: "074e24"),
            high: Color(hex: "187a33"),
            veryHigh: Color(hex: "2da44e")
        )
    )

    static let gitlab = ColorTheme(
        light: ThemePalette(
            background: .white,
            none: Color(hex: "ededed"),
            low: Color(hex: "acd5f2"),
            medium: Color(hex: "7fa8c9"),
            high: Color(hex: "527ba0"),
            veryHigh: Color(hex: "254e77")
        ),
        dark: ThemePalette(
            background: .black,
            none: Color(hex: "2b2b2b"),
            low: Color(hex: "254e77"),
            medium: Color(hex: "527ba0"),
            high: Color(hex: "7fa8c9"),
            veryHigh: Color(hex: "acd5f2")
        )
    )

    static let halloween = ColorTheme(
        light: ThemePalette(
            background: .white,
            none: Color(hex: "eff2f5"),
            low: Color(hex: "f0db3d"),
            medium: Color(hex: "ffd642"),
            high: Color(hex: "f68c41"),
            veryHigh: Color(hex: "1f2328")
        ),
        dark: ThemePalette(
            background: Color(hex: "0d1117"),
            none: Color(hex: "151b23"),
            low: Color(hex: "fac68f"),
            medium: Color(hex: "c46212"),
            high: Color(hex: "984b10"),
            veryHigh: Color(hex: "e3d04f")
        )
    )

    static let winter = ColorTheme(
        light: ThemePalette(
            background: .white,
            none: Color(hex: "eff2f5"),
            low: Color(hex: "b6e3ff"),
            medium: Color(hex: "54aeff"),
            high: Color(hex: "0969da"),
            veryHigh: Color(hex: "0a3069")
        ),
        dark: ThemePalette(
            background: Color(hex: "0d1117"),
            none: Color(hex: "151b23"),
            low: Color(hex: "0c2d6b"),
            medium: Color(hex: "1158c7"),
            high: Color(hex: "58a6ff"),
            veryHigh: Color(hex: "cae8ff")
        )
    )

    static let monochrome = ColorTheme(
        light: ThemePalette(
            background: .white,
            none: Color(hex: "ededed"),
            low: Color(hex: "bfbfbf"),
            medium: Color(hex: "8f8f8f"),
            high: Color(hex: "5c5c5c"),
            veryHigh: Color(hex: "262626")
        ),
        dark: ThemePalette(
            background: Color(hex: "141414"),
            none: Color(hex: "292929"),
            low: Color(hex: "555555"),
            medium: Color(hex: "858585"),
            high: Color(hex: "b5b5b5"),
            veryHigh: Color(hex: "ededed")
        )
    )
}
