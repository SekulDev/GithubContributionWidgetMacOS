import Foundation
import Testing

struct AutoThemeTests {
    @Test(arguments: [
        (10, 30, ColorTheme.github),
        (10, 31, .halloween),
        (11, 1, .github),
        (12, 23, .github),
        (12, 24, .winter),
        (12, 26, .winter),
        (12, 27, .github),
    ])
    func changesWithTheSeason(month: Int, day: Int, theme: ColorTheme) throws {
        let calendar = Calendar(identifier: .gregorian)
        let midnight = try #require(
            calendar.date(
                from: DateComponents(year: 2026, month: month, day: day)
            )
        )
        let lastSecond = try #require(
            calendar.date(
                bySettingHour: 23,
                minute: 59,
                second: 59,
                of: midnight
            )
        )

        #expect(AutoTheme().theme(on: midnight) == theme)
        #expect(AutoTheme().theme(on: lastSecond) == theme)
    }
}
