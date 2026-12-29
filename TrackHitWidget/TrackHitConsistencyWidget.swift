import SwiftUI
import WidgetKit

// MARK: - Views

private struct ConsistencyGrid: View {
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    let model: ConsistencyModel
    let weeks: Int
    var showWeekdays: Bool = false
    var showMonths: Bool = false
    var endingWeeksAgo: Int = 0

    private let weekdayLabels = ["M", "T", "W", "T", "F", "S", "S"]

    var body: some View {
        let todayStroke = model.textColor.opacity(0.65)
        let cueColor = model.textColor.opacity(0.75)

        GeometryReader { geo in
            let cols = model.weeks(weeks, endingWeeksAgo: endingWeeksAgo)
            let labelW: CGFloat = showWeekdays ? 12 : 0
            let monthH: CGFloat = showMonths ? 14 : 0
            let gap: CGFloat = weeks > 20 ? 3 : 4
            let byW = (geo.size.width - labelW - (showWeekdays ? 4 : 0) - gap * CGFloat(max(weeks - 1, 0))) / CGFloat(max(weeks, 1))
            let byH = (geo.size.height - monthH - gap * 6) / 7
            let cell = max(4, floor(min(byW, byH)))
            let radius = max(2, (cell * 0.28).rounded())
            let gridW = cell * CGFloat(weeks) + gap * CGFloat(max(weeks - 1, 0)) + labelW + (showWeekdays ? 4 : 0)

            VStack(alignment: .leading, spacing: 0) {
                if showMonths {
                    HStack(spacing: gap) {
                        if showWeekdays {
                            Color.clear.frame(width: max(0, labelW + 4 - gap), height: monthH)
                        }
                        ForEach(0..<cols.count, id: \.self) { i in
                            Text(monthLabel(cols, i))
                                .font(WidgetFonts.ui(size: 9, weight: .semibold))
                                .foregroundStyle(model.textMutedColor)
                                .fixedSize()
                                .frame(width: cell, height: monthH, alignment: .leading)
                        }
                    }
                }
                HStack(alignment: .top, spacing: gap) {
                    if showWeekdays {
                        VStack(spacing: gap) {
                            ForEach(0..<7, id: \.self) { r in
                                Text(weekdayLabels[r])
                                    .font(WidgetFonts.ui(size: 8, weight: .semibold))
                                    .foregroundStyle(model.textSubtleColor)
                                    .frame(width: labelW, height: cell)
                            }
                        }
                        .padding(.trailing, max(0, 4 - gap))
                    }
                    ForEach(0..<cols.count, id: \.self) { c in
                        VStack(spacing: gap) {
                            ForEach(0..<7, id: \.self) { r in
                                let date = cols[c][r]
                                let state = model.day(date)
                                let isToday = model.calendar.isDate(date, inSameDayAs: model.today)
                                RoundedRectangle(cornerRadius: radius, style: .continuous)
                                    .fill(model.color(state))
                                    .overlay {
                                        if differentiateWithoutColor {
                                            if state == .work {
                                                Circle()
                                                    .fill(model.backgroundColor.opacity(0.85))
                                                    .frame(width: max(2, cell * 0.3), height: max(2, cell * 0.3))
                                            } else if state == .rest {
                                                Capsule()
                                                    .fill(cueColor)
                                                    .frame(width: max(3, cell * 0.5), height: max(1, cell * 0.14))
                                            }
                                        }
                                    }
                                    .overlay {
                                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                                            .strokeBorder(isToday ? todayStroke : Color.clear, lineWidth: 1)
                                    }
                                    .widgetAccentable(state == .work)
                                    .frame(width: cell, height: cell)
                            }
                        }
                    }
                }
            }
            .frame(width: gridW)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Consistency map covering \(weeks) weeks")
    }

    private func monthLabel(_ cols: [[Date]], _ i: Int) -> String {
        let cal = model.calendar
        let m = cal.component(.month, from: cols[i][0])
        if i > 0 && cal.component(.month, from: cols[i - 1][0]) == m { return "" }
        if i == 0 && cal.component(.day, from: cols[i][0]) > 7 { return "" }
        return cols[i][0].formatted(.dateTime.month(.abbreviated))
    }
}

private struct ConsistencyStat: View {
    let value: String
    let label: String
    let model: ConsistencyModel
    var big: Bool = false
    var accented: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(WidgetFonts.display(size: big ? 22 : 17))
                .monospacedDigit()
                .foregroundStyle(model.textColor)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .widgetAccentable(accented)
            Text(label.uppercased())
                .font(WidgetFonts.ui(size: 8, weight: .semibold))
                .kerning(0.7)
                .foregroundStyle(model.textSubtleColor)
        }
    }
}

private struct ConsistencyTitle: View {
    let model: ConsistencyModel

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(model.workColor)
                .widgetAccentable()
                .accessibilityHidden(true)
            Text("CONSISTENCY")
                .font(WidgetFonts.ui(size: 10, weight: .semibold))
                .kerning(0.9)
                .foregroundStyle(model.textSubtleColor)
        }
    }
}

private struct ConsistencyEmptyView: View {
    let model: ConsistencyModel
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ConsistencyTitle(model: model)
            Spacer(minLength: 0)
            Text("No workouts yet")
                .font(WidgetFonts.display(size: compact ? 14 : 16))
                .foregroundStyle(model.textColor)
            Text("Log a workout in TrackHit to start your map.")
                .font(WidgetFonts.ui(size: 11))
                .foregroundStyle(model.textMutedColor)
                .lineLimit(3)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct ConsistencyLegend: View {
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    let model: ConsistencyModel

    var body: some View {
        HStack(spacing: 12) {
            legendItem(.work, "Workout", accented: true)
            legendItem(.rest, "Rest", accented: false)
            legendItem(.empty, "Missed", accented: false)
            Spacer(minLength: 0)
        }
    }

    private func legendItem(_ d: ConsistencyDay, _ label: String, accented: Bool) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(model.color(d))
                .overlay {
                    if differentiateWithoutColor {
                        if d == .work {
                            Circle()
                                .fill(model.backgroundColor.opacity(0.85))
                                .frame(width: 3, height: 3)
                        } else if d == .rest {
                            Capsule()
                                .fill(model.textColor.opacity(0.75))
                                .frame(width: 5, height: 1.5)
                        }
                    }
                }
                .widgetAccentable(accented)
                .frame(width: 9, height: 9)
                .accessibilityHidden(true)
            Text(label)
                .font(WidgetFonts.ui(size: 9, weight: .medium))
                .foregroundStyle(model.textMutedColor)
        }
    }
}

struct ConsistencyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.calendar) private var envCalendar
    let entry: ConsistencyEntry

    var body: some View {
        let model = ConsistencyModel(
            snapshot: entry.snapshot,
            now: entry.date,
            isLightFallback: colorScheme == .light,
            calendar: envCalendar
        )
        content(model)
            .widgetURL(URL(string: "trackit://"))
            .containerBackground(for: .widget) {
                if renderingMode == .fullColor {
                    ZStack {
                        model.backgroundColor
                        RadialGradient(
                            colors: [
                                model.workColor.opacity(colorScheme == .light ? 0.12 : 0.16),
                                Color.clear,
                            ],
                            center: .topLeading,
                            startRadius: 8,
                            endRadius: 210
                        )
                    }
                } else {
                    Color.clear
                }
            }
    }

    @ViewBuilder
    private func content(_ model: ConsistencyModel) -> some View {
        if !model.hasData {
            ConsistencyEmptyView(model: model, compact: family == .systemSmall)
        } else {
            let s = model.stats
            switch family {
            case .systemMedium:
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 7) {
                        ConsistencyTitle(model: model)
                        ConsistencyStat(value: "\(s.score)%", label: "Score", model: model, big: true, accented: true)
                        ConsistencyStat(value: "\(s.days)", label: "Days", model: model)
                        Text("LAST 2 MO")
                            .font(WidgetFonts.ui(size: 8, weight: .bold))
                            .kerning(0.7)
                            .foregroundStyle(model.textSubtleColor)
                    }
                    .frame(width: 86, alignment: .leading)
                    ConsistencyGrid(model: model, weeks: 17, showMonths: true)
                }
            case .systemLarge:
                VStack(alignment: .leading, spacing: 10) {
                    ConsistencyTitle(model: model)
                    HStack(spacing: 18) {
                        ConsistencyStat(value: "\(s.score)%", label: "Score", model: model, big: true, accented: true)
                        Rectangle().fill(model.borderColor).frame(width: 1, height: 28)
                        ConsistencyStat(value: "\(s.days)", label: "Days", model: model, big: true)
                        Rectangle().fill(model.borderColor).frame(width: 1, height: 28)
                        ConsistencyStat(value: "\(model.streak)", label: "Day streak", model: model, big: true)
                    }
                    Rectangle().fill(model.borderColor).frame(height: 1)
                    ConsistencyGrid(model: model, weeks: 13, showWeekdays: true, showMonths: true, endingWeeksAgo: 13)
                    ConsistencyGrid(model: model, weeks: 13, showWeekdays: true, showMonths: true)
                    ConsistencyLegend(model: model)
                }
            default:
                VStack(alignment: .leading, spacing: 8) {
                    ConsistencyTitle(model: model)
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text("\(s.score)%")
                            .font(WidgetFonts.display(size: 21))
                            .monospacedDigit()
                            .foregroundStyle(model.textColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .widgetAccentable()
                        Text("^[\(s.days) day](inflect: true)")
                            .font(WidgetFonts.ui(size: 10, weight: .semibold))
                            .foregroundStyle(model.textSubtleColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    ConsistencyGrid(model: model, weeks: 8)
                }
            }
        }
    }
}

struct TrackHitConsistencyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: trackHitConsistencyKind, provider: ConsistencyProvider()) { entry in
            ConsistencyWidgetView(entry: entry)
        }
        .configurationDisplayName("Consistency")
        .description("Your TrackHit workout consistency map.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
