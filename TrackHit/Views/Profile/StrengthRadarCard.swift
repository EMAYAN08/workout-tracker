import SwiftUI
import TrackHitCore

struct StrengthRadarCard: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    @State private var metric: RadarMetric = .volume
    @State private var range: ChartRange = .m3
    @State private var selectedSectorId: String?

    private enum RadarMetric: String, CaseIterable, Identifiable {
        case frequency
        case load
        case volume

        var id: String { rawValue }
        var label: String {
            switch self {
            case .frequency: return "Frequency"
            case .load: return "Muscular Load"
            case .volume: return "Total Volume"
            }
        }
    }

    private struct SectorMeta: Identifiable {
        let id: String
        let label: String
    }

    private let sectors: [SectorMeta] = [
        SectorMeta(id: "chest", label: "Chest"),
        SectorMeta(id: "back", label: "Back"),
        SectorMeta(id: "legs", label: "Legs"),
        SectorMeta(id: "shoulders", label: "Shoulders"),
        SectorMeta(id: "core", label: "Core"),
        SectorMeta(id: "arms", label: "Arms"),
    ]

    private func mapMuscleGroup(_ raw: String) -> String? {
        let g = raw.lowercased()
        if g.contains("chest") { return "chest" }
        if g.contains("back") { return "back" }
        if g.contains("leg") || g.contains("calf") || g.contains("glute") { return "legs" }
        if g.contains("shoulder") || g.contains("deltoid") { return "shoulders" }
        if g.contains("waist") || g.contains("core") || g.contains("abs") { return "core" }
        if g.contains("arm") || g.contains("bicep") || g.contains("tricep") || g.contains("forearm") { return "arms" }
        return nil
    }

    private struct ComputedSector: Identifiable {
        let id: String
        let label: String
        let rawValue: Double
        let formattedValue: String
        let level: Int // 0...5
    }

    private var computedSectors: [ComputedSector] {
        let cutoff = ChartRangeUtils.rangeCutoff(range)
        let filtered = workoutStore.shownHistory.filter { wk in
            guard let d = wk.resolvedDate else { return false }
            return d >= cutoff
        }

        var volumeMap: [String: Double] = [:]
        var freqMap: [String: Set<String>] = [:]
        var totalGlobalVolume: Double = 0

        for wk in filtered {
            for ex in wk.exercises {
                guard let cat = mapMuscleGroup(ex.muscleGroup) else { continue }
                let vol = Calculations.calculateVolume(sets: ex.sets)
                let stdVol = wk.unitSaved == .kgs ? Calculations.convertWeight(vol, from: .kgs, to: .lbs) : vol
                volumeMap[cat, default: 0] += stdVol
                totalGlobalVolume += stdVol
                freqMap[cat, default: []].insert(wk.id)
            }
        }

        var loadMap: [String: Double] = [:]
        for s in sectors {
            let v = volumeMap[s.id] ?? 0
            loadMap[s.id] = totalGlobalVolume > 0 ? (v / totalGlobalVolume * 100.0).rounded() : 0
        }

        let maxMetric: Double = {
            switch metric {
            case .volume: return sectors.map { volumeMap[$0.id] ?? 0 }.max() ?? 0
            case .frequency: return Double(sectors.map { freqMap[$0.id]?.count ?? 0 }.max() ?? 0)
            case .load: return sectors.map { loadMap[$0.id] ?? 0 }.max() ?? 0
            }
        }()

        return sectors.map { s in
            let raw: Double
            let formatted: String
            switch metric {
            case .volume:
                raw = volumeMap[s.id] ?? 0
                let converted = Calculations.convertWeight(raw, from: .lbs, to: workoutStore.unit)
                formatted = converted > 1000
                    ? String(format: "%.1fK", converted / 1000.0)
                    : "\(Int(converted.rounded()))"
            case .frequency:
                let count = freqMap[s.id]?.count ?? 0
                raw = Double(count)
                formatted = "\(count)"
            case .load:
                raw = loadMap[s.id] ?? 0
                formatted = "\(Int(raw.rounded()))%"
            }

            var level = 0
            if maxMetric > 0 {
                level = Int((raw / maxMetric * 5.0).rounded())
                if level == 0 && raw > 0 { level = 1 }
                if level > 5 { level = 5 }
            }
            return ComputedSector(id: s.id, label: s.label, rawValue: raw, formattedValue: formatted, level: level)
        }
    }

    private func balanceInsight(from data: [ComputedSector]) -> String? {
        let active = data.filter { $0.rawValue > 0 }
        guard let top = active.max(by: { $0.rawValue < $1.rawValue }),
              let low = data.min(by: { $0.rawValue < $1.rawValue }),
              top.id != low.id else {
            return nil
        }
        return "Top focus: \(top.label) · Room to grow: \(low.label)"
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let data = computedSectors
        let ringColors = palette.chartRingColors

        VStack(alignment: .leading, spacing: 14) {
            // Tight Single-Row Header: Editorial Title + Info + Compact Metric Selector
            HStack(alignment: .center) {
                SectionInfoHeader(
                    title: "Strength",
                    infoText: "6-sector × 5-ring polar heatmap showing relative training focus across major muscle groups for the selected time range.",
                    palette: palette
                )

                Menu {
                    ForEach(RadarMetric.allCases) { m in
                        Button {
                            HapticEngine.selection()
                            metric = m
                        } label: {
                            if metric == m {
                                Label(m.label, systemImage: "checkmark")
                            } else {
                                Text(m.label)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(metric.label)
                            .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                            .foregroundStyle(palette.textColor)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(palette.textMutedColor)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(Capsule(style: .continuous).fill(palette.surfaceColor))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(palette.borderColor.opacity(0.65), lineWidth: 0.6)
                    )
                    .frame(minHeight: 40)
                    .contentShape(Capsule())
                }
            }

            VStack(spacing: 12) {
                RangePillsControl(selection: $range, palette: palette, isDark: isDark)

                // Polar Heatmap Canvas with interactive sector labels
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let center = CGPoint(x: w / 2, y: h / 2)
                    let maxR = min(w - 136, h - 68) / 2
                    let innerBase = max(16, maxR * 0.16)
                    let ringStep = (max(maxR, innerBase + 10) - innerBase) / 5.0
                    let gapDeg = 3.5

                    ZStack {
                        Canvas { ctx, _ in
                            for (si, sector) in data.enumerated() {
                                let startDeg = Double(si) * 60.0 + gapDeg / 2.0
                                let endDeg = Double(si + 1) * 60.0 - gapDeg / 2.0
                                let isSelected = selectedSectorId == sector.id

                                for r in 0..<5 {
                                    let rIn = innerBase + Double(r) * ringStep + 1.5
                                    let rOut = innerBase + Double(r + 1) * ringStep - 1.5
                                    let path = arcSegmentPath(
                                        center: center,
                                        innerRadius: rIn,
                                        outerRadius: rOut,
                                        startDeg: startDeg,
                                        endDeg: endDeg
                                    )
                                    let filled = r < sector.level
                                    let fillColor: Color = filled
                                        ? ringColors[min(r, max(ringColors.count - 1, 0))]
                                        : palette.chartEmptyColor
                                    ctx.fill(path, with: .color(fillColor))
                                    if isSelected {
                                        ctx.stroke(path, with: .color(palette.textColor.opacity(0.65)), lineWidth: 1.0)
                                    }
                                }
                            }
                        }

                        // Positioned interactive sector labels
                        ForEach(Array(data.enumerated()), id: \.element.id) { idx, sector in
                            Button {
                                HapticEngine.selection()
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    selectedSectorId = selectedSectorId == sector.id ? nil : sector.id
                                }
                            } label: {
                                VStack(spacing: 1) {
                                    Text(sector.label)
                                        .font(TrackHitTypography.ui(size: 11, weight: selectedSectorId == sector.id ? .bold : .semibold))
                                        .foregroundStyle(selectedSectorId == sector.id ? palette.textColor : palette.textMutedColor)
                                    Text(sector.formattedValue)
                                        .font(TrackHitTypography.ui(size: 13, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundStyle(sector.level > 0 ? palette.chartAccentColor : palette.textSubtleColor)
                                }
                                .frame(width: 82)
                            }
                            .buttonStyle(.plain)
                            .position(labelPosition(index: idx, width: w, height: h))
                        }
                    }
                }
                .frame(height: 282)

                if let sid = selectedSectorId, let match = data.first(where: { $0.id == sid }) {
                    let unitHint = metric == .frequency ? "sessions" : (metric == .volume ? workoutStore.unit.rawValue : "share of volume")
                    HStack {
                        Text(match.label)
                            .font(TrackHitTypography.cardTitle(size: 15))
                            .foregroundStyle(palette.textColor)
                        Spacer()
                        Text("\(match.formattedValue) \(unitHint)")
                            .font(TrackHitTypography.ui(size: 14, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(palette.chartAccentColor)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.surface2Color))
                } else if let insight = balanceInsight(from: data) {
                    HStack(spacing: 7) {
                        Image(systemName: "chart.pie.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.chartAccentColor)
                        Text(insight)
                            .font(TrackHitTypography.ui(size: 12, weight: .medium))
                            .foregroundStyle(palette.textMutedColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.surface2Color.opacity(0.8)))
                }
            }
            .padding(16)
            .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
        }
    }

    private func labelPosition(index: Int, width w: CGFloat, height h: CGFloat) -> CGPoint {
        switch index {
        case 0: return CGPoint(x: w / 2, y: 18)
        case 1: return CGPoint(x: w - 42, y: h * 0.30)
        case 2: return CGPoint(x: w - 42, y: h * 0.70)
        case 3: return CGPoint(x: w / 2, y: h - 18)
        case 4: return CGPoint(x: 42, y: h * 0.70)
        default: return CGPoint(x: 42, y: h * 0.30)
        }
    }

    private func arcSegmentPath(
        center: CGPoint,
        innerRadius: Double,
        outerRadius: Double,
        startDeg: Double,
        endDeg: Double
    ) -> Path {
        let startAngle = Angle.degrees(startDeg - 90)
        let endAngle = Angle.degrees(endDeg - 90)
        var path = Path()
        path.addArc(center: center, radius: outerRadius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        path.addArc(center: center, radius: innerRadius, startAngle: endAngle, endAngle: startAngle, clockwise: true)
        path.closeSubpath()
        return path
    }
}
