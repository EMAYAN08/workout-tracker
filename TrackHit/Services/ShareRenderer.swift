import CoreText
import SwiftUI
import TrackHitCore
import UIKit
import UniformTypeIdentifiers

@MainActor
enum ShareRenderer {
    private static let pdfDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d, yyyy"
        return f
    }()

    private static let pdfTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f
    }()

    private static func uiFont(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        let name: String
        switch weight {
        case .bold, .heavy, .black:
            name = ThemeTokens.uiFontBold
        case .semibold:
            name = ThemeTokens.uiFontSemibold
        case .medium:
            name = ThemeTokens.uiFontMedium
        default:
            name = ThemeTokens.uiFontRegular
        }
        return UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: weight)
    }

    private static func tabularUIFont(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        let base = uiFont(size, weight)
        let featureSettings: [[UIFontDescriptor.FeatureKey: Any]] = [[
            .type: kNumberSpacingType,
            .selector: kMonospacedNumbersSelector,
        ]]
        let descriptor = base.fontDescriptor.addingAttributes([
            .featureSettings: featureSettings,
        ])
        return UIFont(descriptor: descriptor, size: size)
    }

    private static func displayFont(_ size: CGFloat) -> UIFont {
        UIFont(name: ThemeTokens.fontName, size: size) ?? .systemFont(ofSize: size, weight: .bold)
    }

    private static let pdfDecimalFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f
    }()

    static func renderPNG<V: View>(
        view: V,
        scale: CGFloat = 3.0,
        fileName: String = "TrackHit-Share.png"
    ) -> URL? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        guard let image = renderer.uiImage, let data = image.pngData() else {
            return nil
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try data.write(to: url, options: [.atomic])
            return url
        } catch {
            return nil
        }
    }

    /// Generates a crisp multi-page PDF matching the legacy `workoutDayPdf.js` layout.
    static func renderWorkoutDayPDF(
        dateKey: String,
        workouts: [WorkoutSession],
        unit: WeightUnit,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> URL? {
        let pageSize = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 36
        let innerW = pageSize.width - margin * 2

        let bg = UIColor(Color(hex: palette.background))
        let surface = UIColor(Color(hex: palette.surface))
        let surface2 = UIColor(Color(hex: palette.surface2))
        let text = UIColor(Color(hex: palette.text))
        let muted = UIColor(Color(hex: palette.textMuted))
        let subtle = UIColor(Color(hex: palette.textSubtle))
        let border = UIColor(Color(hex: palette.border))
        let accent = UIColor(Color(hex: palette.chartAccent))

        let displayDate: String = {
            if let date = DateParsing.parseDate(dateKey) {
                return Self.pdfDateFormatter.string(from: date)
            }
            return dateKey.isEmpty ? "Workout" : dateKey
        }()

        let totalDuration = workouts.reduce(0) { $0 + $1.duration }
        let totalMinutes = Int((Double(totalDuration) / 60.0).rounded())
        let totalVolume = Int(workouts.reduce(0.0) { acc, wk in
            let wkVol = wk.exercises.reduce(0.0) { $0 + Calculations.calculateVolume(sets: $1.sets) }
            return acc + Calculations.convertWeight(wkVol, from: wk.unitSaved, to: unit)
        }.rounded())
        let totalReps = Int(workouts.reduce(0.0) { acc, wk in
            acc + wk.exercises.reduce(0.0) { $0 + Calculations.calculateTotalReps(sets: $1.sets) }
        }.rounded())
        let exerciseCount = workouts.reduce(0) { $0 + $1.exercises.count }

        let volumeString = Self.pdfDecimalFormatter.string(from: NSNumber(value: totalVolume)) ?? "\(totalVolume)"
        let repsString = Self.pdfDecimalFormatter.string(from: NSNumber(value: totalReps)) ?? "\(totalReps)"

        let renderer = UIGraphicsPDFRenderer(bounds: pageSize)
        let data = renderer.pdfData { ctx in
            var y: CGFloat = margin

            func startPage() {
                ctx.beginPage()
                bg.setFill()
                ctx.fill(pageSize)
                y = margin
            }

            func ensureSpace(_ needed: CGFloat) {
                if y + needed > pageSize.height - margin - 24 {
                    startPage()
                }
            }

            func drawText(_ string: String, x: CGFloat, y: CGFloat, font: UIFont, color: UIColor, width: CGFloat = 460) {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: color,
                ]
                (string as NSString).draw(
                    with: CGRect(x: x, y: y, width: width, height: 40),
                    options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                    attributes: attrs,
                    context: nil
                )
            }

            startPage()

            // Header
            drawText("TRACKHIT", x: margin, y: y, font: displayFont(10), color: subtle, width: 180)
            let unitLabel = unit.rawValue.uppercased()
            let unitAttrs: [NSAttributedString.Key: Any] = [.font: uiFont(10, .bold), .foregroundColor: subtle]
            let unitSize = (unitLabel as NSString).size(withAttributes: unitAttrs)
            (unitLabel as NSString).draw(at: CGPoint(x: pageSize.width - margin - unitSize.width, y: y), withAttributes: unitAttrs)
            y += 22

            drawText(displayDate, x: margin, y: y, font: displayFont(23), color: text, width: innerW)
            y += 34

            let middleMetric = (totalVolume == 0 && totalReps > 0) ? "\(repsString) reps" : "\(volumeString) \(unit.rawValue)"
            let meta = "\(totalMinutes) mins    \(middleMetric)    \(exerciseCount) Exercises"
            drawText(meta, x: margin, y: y, font: uiFont(11, .medium), color: muted, width: innerW)
            y += 22

            border.setFill()
            ctx.fill(CGRect(x: margin, y: y, width: innerW, height: 0.75))
            y += 18

            for (wIdx, workout) in workouts.enumerated() {
                let isRest = workout.exercises.isEmpty
                let title = isRest ? "Rest Day" : (workout.routineName ?? "Workout \(wIdx + 1)")
                let timeText = workout.resolvedDate.map { Self.pdfTimeFormatter.string(from: $0) } ?? "Completed"

                let headerH: CGFloat = 38
                ensureSpace(isRest ? 96 : 120)

                // Session Header Banner
                let headerRect = CGRect(x: margin, y: y, width: innerW, height: headerH)
                let headerPath = UIBezierPath(roundedRect: headerRect, cornerRadius: 8)
                surface2.setFill()
                headerPath.fill()
                border.setStroke()
                headerPath.lineWidth = 0.75
                headerPath.stroke()

                drawText(title, x: margin + 14, y: y + 11, font: uiFont(13, .bold), color: text, width: innerW - 120)
                let timeAttrs: [NSAttributedString.Key: Any] = [.font: uiFont(10, .semibold), .foregroundColor: muted]
                let tSize = (timeText as NSString).size(withAttributes: timeAttrs)
                (timeText as NSString).draw(at: CGPoint(x: pageSize.width - margin - 14 - tSize.width, y: y + 13), withAttributes: timeAttrs)
                y += headerH + 8

                if isRest {
                    let restRect = CGRect(x: margin, y: y, width: innerW, height: 54)
                    let restPath = UIBezierPath(roundedRect: restRect, cornerRadius: 8)
                    surface.setFill()
                    restPath.fill()
                    border.setStroke()
                    restPath.lineWidth = 0.75
                    restPath.stroke()
                    drawText("Active Recovery Logged", x: margin + 14, y: y + 12, font: uiFont(13, .semibold), color: text, width: innerW - 28)
                    drawText("Rest day logged so your consistency map stays honest.", x: margin + 14, y: y + 30, font: uiFont(11, .regular), color: muted, width: innerW - 28)
                    y += 70
                    continue
                }

                for exercise in workout.exercises {
                    let setsCount = max(exercise.sets.count, 1)
                    let cardH: CGFloat = 68 + CGFloat(setsCount) * 19
                    ensureSpace(min(cardH + 12, 220))

                    let exCard = CGRect(x: margin, y: y, width: innerW, height: cardH)
                    let exPath = UIBezierPath(roundedRect: exCard, cornerRadius: 8)
                    surface.setFill()
                    exPath.fill()
                    border.setStroke()
                    exPath.lineWidth = 0.75
                    exPath.stroke()

                    var cy = y + 12
                    drawText(exercise.name, x: margin + 14, y: cy, font: uiFont(12, .bold), color: text, width: innerW - 140)

                    let tagStyle = MuscleTagPalette.colors(for: exercise.muscleGroup, isDark: isDark)
                    let tagLabel = MuscleTagPalette.titleCase(exercise.muscleGroup).uppercased()
                    let tagAttrs: [NSAttributedString.Key: Any] = [
                        .font: uiFont(8, .bold),
                        .foregroundColor: UIColor(Color(hex: tagStyle.foreground)),
                    ]
                    let tagTextSize = (tagLabel as NSString).size(withAttributes: tagAttrs)
                    let pillW = max(44, tagTextSize.width + 14)
                    let pillRect = CGRect(x: pageSize.width - margin - 14 - pillW, y: cy - 1, width: pillW, height: 16)
                    let pillPath = UIBezierPath(roundedRect: pillRect, cornerRadius: 8)
                    UIColor(Color(hex: tagStyle.background)).setFill()
                    pillPath.fill()
                    (tagLabel as NSString).draw(at: CGPoint(x: pillRect.midX - tagTextSize.width / 2, y: pillRect.midY - tagTextSize.height / 2), withAttributes: tagAttrs)

                    cy += 24
                    drawText("SET", x: margin + 18, y: cy, font: uiFont(9, .bold), color: muted, width: 60)
                    drawText("TYPE", x: margin + 90, y: cy, font: uiFont(9, .bold), color: muted, width: 90)
                    drawText("WEIGHT", x: margin + 210, y: cy, font: uiFont(9, .bold), color: muted, width: 120)
                    drawText("REPS", x: margin + 360, y: cy, font: uiFont(9, .bold), color: muted, width: 90)
                    cy += 14

                    border.setFill()
                    ctx.fill(CGRect(x: margin + 14, y: cy, width: innerW - 28, height: 0.5))
                    cy += 6

                    for (sIdx, set) in exercise.sets.enumerated() {
                        if cy > pageSize.height - margin - 36 {
                            startPage()
                            cy = y + 12
                        }
                        let w = Calculations.convertWeight(set.weight, from: workout.unitSaved, to: unit)
                        let wStr = w > 0 ? "\(Calculations.formatWeight(w, unit: unit)) \(unit.rawValue)" : "BW"
                        let rStr = Calculations.formatReps(set.reps)
                        drawText("\(sIdx + 1)", x: margin + 18, y: cy, font: tabularUIFont(11, .semibold), color: muted, width: 50)
                        drawText(set.type, x: margin + 90, y: cy, font: uiFont(10, .medium), color: muted, width: 90)
                        drawText(wStr, x: margin + 210, y: cy, font: tabularUIFont(11, .bold), color: w > 0 ? accent : muted, width: 120)
                        drawText(rStr, x: margin + 360, y: cy, font: tabularUIFont(11, .bold), color: text, width: 90)
                        cy += 19
                    }

                    y += cardH + 10
                }
                y += 8
            }

            // Footer on final page
            drawText("Logged on this device · TrackHit", x: margin, y: pageSize.height - margin - 10, font: uiFont(9, .medium), color: subtle, width: innerW)
        }

        let stamp = dateKey.isEmpty ? "workout" : dateKey
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("TrackHit-\(stamp).pdf")
        do {
            try data.write(to: url, options: [.atomic])
            return url
        } catch {
            return nil
        }
    }
}

struct ShareItem: Identifiable {
    let id = UUID()
    let items: [Any]
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
