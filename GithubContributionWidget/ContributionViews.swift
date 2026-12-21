import SwiftUI
import WidgetKit

struct ContributionCell: View {
    let contribution: ContributionDay
    let size: CGFloat
    let palette: ThemePalette
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground

    var body: some View {
        let intensity = contribution.intensity
        let isMonochrome = renderingMode != .fullColor || !showsBackground
        let level = Double(max(0, intensity.rawValue))
        let brightness = 0.25 + 0.1875 * level
        let color =
            isMonochrome && intensity != .transparent
            ? Color(white: brightness)
            : palette.color(for: intensity)

        RoundedRectangle(cornerRadius: size * 0.2)
            .fill(color)
            .frame(width: size, height: size)
            .opacity(isMonochrome ? brightness : 1)
    }
}

struct ContributionGrid: View {
    let contributions: [ContributionDay]
    let family: WidgetFamily
    let palette: ThemePalette

    private var spacing: CGFloat { 3.0 }

    var body: some View {
        GeometryReader { geometry in
            let verticalPadding = geometry.size.height * 0.08
            let horizontalPadding = verticalPadding

            let availableHeight = geometry.size.height - (verticalPadding * 2)
            let availableWidth = geometry.size.width - (horizontalPadding * 2)

            let totalSpacing = spacing * 6
            let cellSize = (availableHeight - totalSpacing) / 7
            let weekWidth = cellSize + spacing
            let maxWeeks = Int(availableWidth / weekWidth)
            let weeksToShow = min(maxWeeks, 52)

            let calendar = Calendar.current
            let today = contributions.last?.date ?? Date()
            let weekday = calendar.component(.weekday, from: today)
            let totalDaysNeeded = (weeksToShow * 7) + weekday

            let contributionsToShow = Array(
                contributions.suffix(totalDaysNeeded)
            )
            let weeksArray = weeks(from: contributionsToShow)

            let actualGridWidth =
                CGFloat(weeksArray.count) * cellSize + CGFloat(
                    weeksArray.count - 1
                ) * spacing

            HStack(spacing: spacing) {
                ForEach(weeksArray.indices, id: \.self) { weekIndex in
                    VStack(spacing: spacing) {
                        ForEach(0..<7) { dayIndex in
                            ContributionCell(
                                contribution: weeksArray[weekIndex][dayIndex],
                                size: cellSize,
                                palette: palette
                            )
                        }
                    }
                }
            }
            .frame(width: actualGridWidth, height: availableHeight)
            .frame(
                width: geometry.size.width,
                height: geometry.size.height,
                alignment: .center
            )
        }
    }

    private func weeks(from contributions: [ContributionDay])
        -> [[ContributionDay]]
    {
        guard !contributions.isEmpty else { return [] }

        var weeks: [[ContributionDay]] = []
        var currentWeek: [ContributionDay] = []

        for day in contributions {
            currentWeek.append(day)
            if currentWeek.count == 7 {
                weeks.append(currentWeek)
                currentWeek = []
            }
        }

        if !currentWeek.isEmpty {

            while currentWeek.count < 7 {
                currentWeek.append(
                    ContributionDay(date: Date(), contributionCount: nil)
                )
            }
            weeks.append(currentWeek)
        }

        return weeks
    }
}
