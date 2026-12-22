import SwiftUI
import TrackHitCore

struct CalendarView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    @State private var monthOffset = 0
    @State private var spotlightKey: String?

    private let weekdays = ["M", "T", "W", "T", "F", "S", "S"]

    private var calendar: Calendar {
        var cal = Calendar.current
        cal.firstWeekday = 2 // Monday-first
        return cal
    }

    private var currentMonthStart: Date {
        let cal = calendar
        let today = cal.startOfDay(for: Date())
        let ym = cal.dateComponents([.year, .month], from: today)
        let thisMonth = cal.date(from: ym) ?? today
        return cal.date(byAdding: .month, value: -monthOffset, to: thisMonth) ?? thisMonth
    }

    private static let monthTitleFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f
    }()

    private var monthTitle: String {
        Self.monthTitleFormatter.string(from: currentMonthStart)
    }

    private var workoutsByDay: [String: [WorkoutSession]] {
        let cal = calendar
        var dict: [String: [WorkoutSession]] = [:]
        for wk in workoutStore.shownHistory {
            guard let date = wk.resolvedDate else { continue }
            let key = WidgetSnapshotBuilder.dayKey(for: date, calendar: cal)
            dict[key, default: []].append(wk)
        }
        return dict
    }

    private var monthWorkouts: [WorkoutSession] {
        let cal = calendar
        let targetYM = cal.dateComponents([.year, .month], from: currentMonthStart)
        return workoutStore.shownHistory.filter { wk in
            guard let d = wk.resolvedDate else { return false }
            let c = cal.dateComponents([.year, .month], from: d)
            return c.year == targetYM.year && c.month == targetYM.month
        }
    }

    private var monthGridCells: [Date?] {
        let cal = calendar
        let monthStart = currentMonthStart
        let daysInMonth = cal.range(of: .day, in: .month, for: monthStart)?.count ?? 30
        let weekday = cal.component(.weekday, from: monthStart) // Sun=1 ... Sat=7
        let leadingBlanks = (weekday + 5) % 7 // Mon=0 ... Sun=6

        var cells: [Date?] = Array(repeating: nil, count: leadingBlanks)
        for day in 0..<daysInMonth {
            cells.append(cal.date(byAdding: .day, value: day, to: monthStart))
        }
        while cells.count % 7 != 0 {
            cells.append(nil)
        }
        return cells
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let cal = calendar
        let today = cal.startOfDay(for: Date())
        let resolver = RoutineColorResolver(
            routines: workoutStore.shownRoutines,
            restColor: palette.heatmapRest
        )
        let byDay = workoutsByDay
        let legend = RoutineColors.legendEntries(for: monthWorkouts, resolver: resolver)
        let cells = monthGridCells

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // Calendar Card with inline month navigation
                    VStack(spacing: 12) {
                        HStack {
                            Button {
                                HapticEngine.selection()
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                    monthOffset += 1
                                    spotlightKey = nil
                                }
                            } label: {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(palette.textColor)
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(palette.surface2Color))
                                    .frame(width: 44, height: 44)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("calendar.prevMonth")
                            .accessibilityLabel("Previous month")

                            Spacer()

                            Text(monthTitle)
                                .font(TrackHitTypography.cardTitle(size: 20))
                                .kerning(-0.2)
                                .foregroundStyle(palette.textColor)

                            Spacer()

                            Button {
                                HapticEngine.selection()
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                    monthOffset = max(0, monthOffset - 1)
                                    spotlightKey = nil
                                }
                            } label: {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(monthOffset > 0 ? palette.textColor : palette.textSubtleColor.opacity(0.4))
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(palette.surface2Color))
                                    .frame(width: 44, height: 44)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .disabled(monthOffset == 0)
                            .accessibilityIdentifier("calendar.nextMonth")
                            .accessibilityLabel("Next month")
                        }
                        .padding(.horizontal, -4)
                        .padding(.vertical, -4)

                        HStack(spacing: 6) {
                            ForEach(weekdays, id: \.self) { label in
                                Text(label)
                                    .font(TrackHitTypography.ui(size: 11, weight: .bold))
                                    .foregroundStyle(palette.textSubtleColor)
                                    .frame(maxWidth: .infinity)
                            }
                        }

                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7),
                            spacing: 6
                        ) {
                            ForEach(Array(cells.enumerated()), id: \.offset) { _, date in
                                if let date = date {
                                    dayCell(
                                        date: date,
                                        today: today,
                                        dayWorkouts: byDay[WidgetSnapshotBuilder.dayKey(for: date, calendar: cal)] ?? [],
                                        resolver: resolver,
                                        palette: palette,
                                        isDark: isDark
                                    )
                                } else {
                                    Color.clear.frame(height: 46)
                                }
                            }
                        }
                    }
                    .padding(14)
                    .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 22)
                    .gesture(
                        DragGesture(minimumDistance: 24)
                            .onEnded { value in
                                if value.translation.width > 50 {
                                    HapticEngine.selection()
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                        monthOffset += 1
                                        spotlightKey = nil
                                    }
                                } else if value.translation.width < -50 && monthOffset > 0 {
                                    HapticEngine.selection()
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                        monthOffset -= 1
                                        spotlightKey = nil
                                    }
                                }
                            }
                    )

                    // Interactive Routine Legend
                    if !legend.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("THIS MONTH")
                                    .font(TrackHitTypography.label())
                                    .kerning(1.0)
                                    .foregroundStyle(palette.textSubtleColor)
                                Spacer()
                                if spotlightKey != nil {
                                    Button("Clear filter") {
                                        spotlightKey = nil
                                    }
                                    .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.accentColor)
                                }
                            }

                            VStack(spacing: 8) {
                                ForEach(legend) { entry in
                                    let isSpotlight = spotlightKey == entry.key
                                    Button {
                                        HapticEngine.selection()
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            spotlightKey = isSpotlight ? nil : entry.key
                                        }
                                    } label: {
                                        HStack(spacing: 10) {
                                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                .fill(Color(hex: entry.color))
                                                .frame(width: 14, height: 14)
                                            Text(entry.label)
                                                .font(TrackHitTypography.ui(size: 14, weight: .semibold))
                                                .foregroundStyle(palette.textColor)
                                            Spacer()
                                            Text("\(entry.count) \(entry.count == 1 ? "day" : "days")")
                                                .font(TrackHitTypography.ui(size: 12, weight: .bold))
                                                .monospacedDigit()
                                                .foregroundStyle(palette.textMutedColor)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 9)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(isSpotlight ? palette.accentSoftFillColor : palette.surface2Color)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .strokeBorder(isSpotlight ? Color(hex: entry.color) : Color.clear, lineWidth: 1.2)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(16)
                        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
                    } else {
                        Text("No sessions logged in \(monthTitle).")
                            .font(TrackHitTypography.ui(size: 15))
                            .foregroundStyle(palette.textSubtleColor)
                            .padding(.top, 12)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 48)
            }
            .scrollIndicators(.hidden)
            .trackHitSoftSystemEdge()
        }
        .background {
            NavigationBarHider(hidden: false)
        }
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }

    @ViewBuilder
    private func dayCell(
        date: Date,
        today: Date,
        dayWorkouts: [WorkoutSession],
        resolver: RoutineColorResolver,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        let cal = calendar
        let key = WidgetSnapshotBuilder.dayKey(for: date, calendar: cal)
        let dayNum = cal.component(.day, from: date)
        let isToday = cal.isDate(date, inSameDayAs: today)
        let entries = RoutineColors.dayRoutineEntries(for: dayWorkouts, resolver: resolver, max: 3)
        let hasWorkouts = !entries.isEmpty
        let matchesSpotlight: Bool = {
            guard let spot = spotlightKey else { return true }
            return entries.contains(where: { $0.key == spot })
        }()

        let isFuture = date > today
        let isSplit = entries.count > 1
        let digitColor: Color = {
            if !hasWorkouts {
                return isFuture ? palette.textSubtleColor.opacity(0.55) : palette.textColor
            }
            if isSplit { return .white }
            let lum = ThemeTokens.hexLuminance(entries[0].color)
            return lum > 0.62 ? Color(hex: "#141414") : Color.white
        }()

        let tileContent = ZStack {
            if hasWorkouts {
                // Harmonized editorial fill bands for single or multi-routine days
                HStack(spacing: 0) {
                    ForEach(entries) { entry in
                        Color(hex: entry.color).opacity(isDark ? 0.86 : 0.90)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(isDark ? 0.14 : 0.25), lineWidth: 0.6)
                )
                .opacity(matchesSpotlight ? 1.0 : 0.20)
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        palette.surface2Color.opacity(
                            isFuture
                                ? (isDark ? 0.26 : 0.42)
                                : (isDark ? 0.68 : 0.92)
                        )
                    )
            }

            Text("\(dayNum)")
                .font(TrackHitTypography.ui(size: 14, weight: hasWorkouts ? .bold : .medium))
                .monospacedDigit()
                .foregroundStyle(digitColor)
                .padding(.horizontal, isSplit ? 5 : 0)
                .padding(.vertical, isSplit ? 2 : 0)
                .background {
                    if isSplit {
                        Capsule()
                            .fill(Color.black.opacity(0.28))
                    }
                }
                .opacity(matchesSpotlight ? 1.0 : 0.45)
        }
        .frame(height: 46)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isToday ? palette.textColor : Color.clear, lineWidth: isToday ? 2 : 0)
        )

        if hasWorkouts {
            let labelSummary = entries.map(\.label).joined(separator: ", ")
            NavigationLink(value: ProfileDestination.dayDetail(key)) {
                tileContent
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("calendar.day.\(key)")
            .accessibilityLabel("\(key), \(labelSummary). Open workout details")
        } else {
            tileContent
                .accessibilityIdentifier("calendar.day.\(key)")
                .accessibilityLabel(key)
        }
    }
}
