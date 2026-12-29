import SwiftUI
import TrackHitCore

struct CalendarView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(\.calendar) private var envCalendar
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let zoomNamespace: Namespace.ID

    @State private var monthOffset = 0
    @State private var spotlightKey: String?
    @State private var cachedState = CalendarSnapshot.empty

    private let weekdays = ["M", "T", "W", "T", "F", "S", "S"]

    private struct CalendarCacheKey: Equatable {
        let historyRevision: Int
        let monthOffset: Int
        let routineSignature: String
        let restColorHex: String
        let calendarIdentifier: Calendar.Identifier
        let timeZoneIdentifier: String
    }

    private struct CalendarCellItem: Identifiable {
        let id: String
        let date: Date?
    }

    private struct CalendarSnapshot {
        let monthTitle: String
        let today: Date
        let cells: [CalendarCellItem]
        let workoutsByDay: [String: [WorkoutSession]]
        let legend: [RoutineLegendEntry]
        let resolver: RoutineColorResolver

        static let empty = CalendarSnapshot(
            monthTitle: "",
            today: .now,
            cells: [],
            workoutsByDay: [:],
            legend: [],
            resolver: RoutineColorResolver(routines: [], restColor: "#808080")
        )
    }

    private var mondayCalendar: Calendar {
        var cal = envCalendar
        cal.firstWeekday = 2 // Monday-first
        return cal
    }

    private var cacheKey: CalendarCacheKey {
        let routineSig = workoutStore.shownRoutines
            .map { "\($0.id)|\($0.name)" }
            .joined(separator: ",")
        return CalendarCacheKey(
            historyRevision: workoutStore.historyRevision,
            monthOffset: monthOffset,
            routineSignature: routineSig,
            restColorHex: themeStore.palette.heatmapRest,
            calendarIdentifier: envCalendar.identifier,
            timeZoneIdentifier: envCalendar.timeZone.identifier
        )
    }

    private func buildSnapshot(cal: Calendar, restColor: String) -> CalendarSnapshot {
        let today = cal.startOfDay(for: .now)
        let ym = cal.dateComponents([.year, .month], from: today)
        let thisMonth = cal.date(from: ym) ?? today
        let monthStart = cal.date(byAdding: .month, value: -monthOffset, to: thisMonth) ?? thisMonth
        let targetYM = cal.dateComponents([.year, .month], from: monthStart)
        let title = monthStart.formatted(.dateTime.month(.wide).year())

        var byDay: [String: [WorkoutSession]] = [:]
        var monthWorkouts: [WorkoutSession] = []
        for wk in workoutStore.shownHistory {
            guard let date = wk.resolvedDate else { continue }
            let key = WidgetSnapshotBuilder.dayKey(for: date, calendar: cal)
            byDay[key, default: []].append(wk)
            let c = cal.dateComponents([.year, .month], from: date)
            if c.year == targetYM.year && c.month == targetYM.month {
                monthWorkouts.append(wk)
            }
        }

        let daysInMonth = cal.range(of: .day, in: .month, for: monthStart)?.count ?? 30
        let weekday = cal.component(.weekday, from: monthStart) // Sun=1 ... Sat=7
        let leadingBlanks = (weekday + 5) % 7 // Mon=0 ... Sun=6

        var cells: [CalendarCellItem] = (0..<leadingBlanks).map {
            CalendarCellItem(id: "lead-\($0)", date: nil)
        }
        for day in 0..<daysInMonth {
            if let date = cal.date(byAdding: .day, value: day, to: monthStart) {
                let key = WidgetSnapshotBuilder.dayKey(for: date, calendar: cal)
                cells.append(CalendarCellItem(id: key, date: date))
            }
        }
        var trailIdx = 0
        while cells.count % 7 != 0 {
            cells.append(CalendarCellItem(id: "trail-\(trailIdx)", date: nil))
            trailIdx += 1
        }

        let resolver = RoutineColorResolver(
            routines: workoutStore.shownRoutines,
            restColor: restColor
        )
        let legend = RoutineColors.legendEntries(for: monthWorkouts, resolver: resolver)

        return CalendarSnapshot(
            monthTitle: title,
            today: today,
            cells: cells,
            workoutsByDay: byDay,
            legend: legend,
            resolver: resolver
        )
    }

    private func shiftMonth(by delta: Int) {
        let next = max(0, monthOffset + delta)
        guard next != monthOffset else { return }
        HapticEngine.selection()
        let anim: Animation = reduceMotion
            ? .easeInOut(duration: 0.15)
            : .spring(response: 0.3, dampingFraction: 0.85)
        withAnimation(anim) {
            monthOffset = next
            spotlightKey = nil
        }
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let cal = mondayCalendar
        let snapshot = cachedState.cells.isEmpty
            ? buildSnapshot(cal: cal, restColor: palette.heatmapRest)
            : cachedState

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollView {
                VStack(spacing: 16) {
                    // Calendar Card with inline month navigation
                    VStack(spacing: 12) {
                        HStack {
                            Button {
                                shiftMonth(by: 1)
                            } label: {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(palette.textColor)
                                    .frame(width: 34, height: 34)
                                    .background(palette.surface2Color, in: .circle)
                                    .frame(width: 44, height: 44)
                                    .contentShape(.circle)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("calendar.prevMonth")
                            .accessibilityLabel("Previous month")

                            Spacer()

                            Text(snapshot.monthTitle)
                                .font(TrackHitTypography.cardTitle(size: 20))
                                .kerning(-0.2)
                                .foregroundStyle(palette.textColor)

                            Spacer()

                            Button {
                                shiftMonth(by: -1)
                            } label: {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(monthOffset > 0 ? palette.textColor : palette.textSubtleColor.opacity(0.4))
                                    .frame(width: 34, height: 34)
                                    .background(palette.surface2Color, in: .circle)
                                    .frame(width: 44, height: 44)
                                    .contentShape(.circle)
                            }
                            .buttonStyle(.plain)
                            .disabled(monthOffset == 0)
                            .accessibilityIdentifier("calendar.nextMonth")
                            .accessibilityLabel("Next month")
                        }
                        .padding(.horizontal, -4)
                        .padding(.vertical, -4)

                        HStack(spacing: 6) {
                            ForEach(0..<weekdays.count, id: \.self) { idx in
                                Text(weekdays[idx])
                                    .font(TrackHitTypography.ui(size: 11, weight: .bold))
                                    .foregroundStyle(palette.textSubtleColor)
                                    .frame(maxWidth: .infinity)
                            }
                        }

                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7),
                            spacing: 6
                        ) {
                            ForEach(snapshot.cells) { cell in
                                if let date = cell.date {
                                    CalendarDayCell(
                                        date: date,
                                        today: snapshot.today,
                                        dayKey: cell.id,
                                        dayWorkouts: snapshot.workoutsByDay[cell.id] ?? [],
                                        resolver: snapshot.resolver,
                                        spotlightKey: spotlightKey,
                                        calendar: cal,
                                        palette: palette,
                                        isDark: isDark,
                                        differentiateWithoutColor: differentiateWithoutColor,
                                        zoomNamespace: zoomNamespace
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
                                    shiftMonth(by: 1)
                                } else if value.translation.width < -50 && monthOffset > 0 {
                                    shiftMonth(by: -1)
                                }
                            }
                    )

                    // Interactive Routine Legend
                    if !snapshot.legend.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("THIS MONTH")
                                    .font(TrackHitTypography.label())
                                    .kerning(1.0)
                                    .foregroundStyle(palette.textSubtleColor)
                                Spacer()
                                if spotlightKey != nil {
                                    Button {
                                        let anim: Animation = reduceMotion
                                            ? .easeInOut(duration: 0.15)
                                            : .easeInOut(duration: 0.2)
                                        withAnimation(anim) {
                                            spotlightKey = nil
                                        }
                                    } label: {
                                        Text("Clear filter")
                                            .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                                            .foregroundStyle(palette.accentColor)
                                            .frame(minHeight: 44)
                                            .contentShape(.rect)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            VStack(spacing: 8) {
                                ForEach(snapshot.legend) { entry in
                                    let isSpotlight = spotlightKey == entry.key
                                    Button {
                                        HapticEngine.selection()
                                        let anim: Animation = reduceMotion
                                            ? .easeInOut(duration: 0.15)
                                            : .easeInOut(duration: 0.2)
                                        withAnimation(anim) {
                                            spotlightKey = isSpotlight ? nil : entry.key
                                        }
                                    } label: {
                                        HStack(spacing: 10) {
                                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                .fill(Color(hex: entry.color))
                                                .frame(width: 14, height: 14)
                                                .overlay {
                                                    if differentiateWithoutColor && isSpotlight {
                                                        Image(systemName: "checkmark")
                                                            .font(.caption2.weight(.bold))
                                                            .foregroundStyle(ThemeTokens.hexLuminance(entry.color) > 0.62 ? Color(hex: "#141414") : .white)
                                                    }
                                                }
                                                .accessibilityHidden(true)
                                            Text(entry.label)
                                                .font(TrackHitTypography.ui(size: 14, weight: .semibold))
                                                .foregroundStyle(palette.textColor)
                                            Spacer()
                                            Text("^[\(entry.count) day](inflect: true)")
                                                .font(TrackHitTypography.ui(size: 12, weight: .bold))
                                                .monospacedDigit()
                                                .foregroundStyle(palette.textMutedColor)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 9)
                                        .frame(minHeight: 44)
                                        .background(
                                            isSpotlight ? palette.accentSoftFillColor : palette.surface2Color,
                                            in: .rect(cornerRadius: 12, style: .continuous)
                                        )
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .strokeBorder(isSpotlight ? Color(hex: entry.color) : Color.clear, lineWidth: 1.2)
                                        }
                                        .contentShape(.rect)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityAddTraits(isSpotlight ? .isSelected : [])
                                }
                            }
                        }
                        .padding(16)
                        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
                    } else {
                        ContentUnavailableView {
                            Label("No sessions logged", systemImage: "calendar")
                                .font(TrackHitTypography.cardTitle(size: 18))
                                .foregroundStyle(palette.textColor)
                        } description: {
                            Text("Nothing recorded in \(snapshot.monthTitle).")
                                .font(TrackHitTypography.ui(size: 14))
                                .foregroundStyle(palette.textMutedColor)
                        }
                        .padding(.vertical, 12)
                        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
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
        .toolbarVisibility(.visible, for: .navigationBar)
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        .toolbarVisibility(.hidden, for: .tabBar)
        .task(id: cacheKey) {
            cachedState = buildSnapshot(cal: mondayCalendar, restColor: themeStore.palette.heatmapRest)
        }
    }
}

private struct CalendarDayCell: View {
    let date: Date
    let today: Date
    let dayKey: String
    let dayWorkouts: [WorkoutSession]
    let resolver: RoutineColorResolver
    let spotlightKey: String?
    let calendar: Calendar
    let palette: ResolvedPalette
    let isDark: Bool
    let differentiateWithoutColor: Bool
    let zoomNamespace: Namespace.ID

    var body: some View {
        let dayNum = calendar.component(.day, from: date)
        let isToday = calendar.isDate(date, inSameDayAs: today)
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
        let spokenDate = date.formatted(.dateTime.weekday(.wide).month(.wide).day().year())

        let tileContent = ZStack {
            if hasWorkouts {
                // Harmonized editorial fill bands for single or multi-routine days
                HStack(spacing: 0) {
                    ForEach(entries) { entry in
                        Color(hex: entry.color).opacity(isDark ? 0.86 : 0.90)
                    }
                }
                .clipShape(.rect(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(
                            Color.white.opacity(isDark ? 0.14 : 0.25),
                            lineWidth: differentiateWithoutColor ? 1.2 : 0.6
                        )
                }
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

            VStack(spacing: 2) {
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

                if differentiateWithoutColor && hasWorkouts {
                    Circle()
                        .fill(digitColor.opacity(0.85))
                        .frame(width: 4, height: 4)
                        .accessibilityHidden(true)
                }
            }
            .opacity(matchesSpotlight ? 1.0 : 0.45)
        }
        .frame(height: 46)
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isToday ? palette.textColor : Color.clear, lineWidth: isToday ? 2 : 0)
        }

        if hasWorkouts {
            let labelSummary = entries.map(\.label).formatted(.list(type: .and))
            NavigationLink(value: ProfileDestination.dayDetail(dayKey)) {
                tileContent
            }
            .buttonStyle(.plain)
            .matchedTransitionSource(id: dayKey, in: zoomNamespace)
            .accessibilityIdentifier("calendar.day.\(dayKey)")
            .accessibilityLabel("\(spokenDate), \(labelSummary)")
            .accessibilityHint("Opens workout details")
        } else {
            tileContent
                .accessibilityIdentifier("calendar.day.\(dayKey)")
                .accessibilityLabel(spokenDate)
        }
    }
}
