import SwiftUI

struct AutoTheme: Theme {
    func palette(for colorScheme: ColorScheme, on date: Date) -> ThemePalette {
        theme(on: date).palette(for: colorScheme, on: date)
    }

    func theme(on date: Date) -> ColorTheme {
        let calendar = Calendar(identifier: .gregorian)
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)

        return switch (month, day) {
        case (10, 31): .halloween
        case (12, 24...26): .winter
        default: .github
        }
    }
}
