import SwiftUI
import TrackHitCore
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    let scrollToTopToken: Int

    @State private var showExporter = false
    @State private var exportDocument: BackupDocument?
    @State private var showImporter = false
    @State private var pendingImportData: Data?
    @State private var showImportModeDialog = false
    @State private var showWipeConfirm = false
    @State private var statusMessage: String?

    @State private var showColorPicker = false

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "2.0.0"
        let build = info?["CFBundleVersion"] as? String ?? "22"
        return "Version \(short) (\(build))"
    }

    private let restOptions = [30, 45, 60, 90, 120, 150, 180, 240, 300]
    private let legalBase = "https://emayan08.github.io/workout-tracker"

    var body: some View {
        @Bindable var themeStore = themeStore
        @Bindable var workoutStore = workoutStore
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let unitLabel = workoutStore.unit == .lbs ? "LB" : "KG"
        let restLabel = formatRestLabel(workoutStore.restTargetSec)
        let appearanceLabel = isDark ? "Dark" : "Light"
        let contrastBinding = $themeStore.highContrastSetting.animation(
            reduceMotion ? nil : .easeInOut(duration: 0.22)
        )

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Color.clear.frame(height: 1).id("settings.top")

                        if let msg = statusMessage {
                            statusBanner(message: msg, palette: palette, isDark: isDark)
                        }

                        // 1. TRAINING — Units, Rest Timer, Sound & Haptics
                        SettingsGroup(title: "TRAINING", palette: palette, isDark: isDark) {
                            VStack(spacing: 0) {
                                // Weight Units (Dropdown Menu)
                                SettingsRow(
                                    icon: "scalemass",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Weight Units",
                                    subtitle: "Pounds or kilograms",
                                    palette: palette,
                                    isDark: isDark
                                ) {
                                    Menu {
                                        Button {
                                            HapticEngine.selection()
                                            workoutStore.setUnit(.lbs)
                                        } label: {
                                            if workoutStore.unit == .lbs {
                                                Label("Pounds (LB)", systemImage: "checkmark")
                                            } else {
                                                Text("Pounds (LB)")
                                            }
                                        }
                                        .accessibilityIdentifier("settings.unit.lbs")

                                        Button {
                                            HapticEngine.selection()
                                            workoutStore.setUnit(.kgs)
                                        } label: {
                                            if workoutStore.unit == .kgs {
                                                Label("Kilograms (KG)", systemImage: "checkmark")
                                            } else {
                                                Text("Kilograms (KG)")
                                            }
                                        }
                                        .accessibilityIdentifier("settings.unit.kgs")
                                    } label: {
                                        SettingsDropdownPillLabel(
                                            value: unitLabel,
                                            palette: palette,
                                            isDark: isDark
                                        )
                                    }
                                    .accessibilityLabel("Weight units")
                                    .accessibilityValue(workoutStore.unit == .lbs ? "Pounds" : "Kilograms")
                                    .accessibilityIdentifier("settings.unitMenu")
                                }

                                SettingsInsetDivider(palette: palette, isDark: isDark)

                                // Default Rest Timer (Dropdown Menu)
                                SettingsRow(
                                    icon: "timer",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Default Rest Timer",
                                    subtitle: "Auto-starts after each logged set",
                                    palette: palette,
                                    isDark: isDark
                                ) {
                                    Menu {
                                        ForEach(restOptions, id: \.self) { sec in
                                            Button {
                                                HapticEngine.selection()
                                                workoutStore.setRestTargetSec(sec)
                                            } label: {
                                                if workoutStore.restTargetSec == sec {
                                                    Label(formatRestLabel(sec), systemImage: "checkmark")
                                                } else {
                                                    Text(formatRestLabel(sec))
                                                }
                                            }
                                            .accessibilityIdentifier("settings.rest.\(sec)")
                                        }
                                    } label: {
                                        SettingsDropdownPillLabel(
                                            value: restLabel,
                                            palette: palette,
                                            isDark: isDark
                                        )
                                    }
                                    .accessibilityLabel("Default rest timer")
                                    .accessibilityValue(restLabel)
                                    .accessibilityIdentifier("settings.restMenu")
                                }

                                SettingsInsetDivider(palette: palette, isDark: isDark)

                                // Plate Sound Effects
                                SettingsToggleRow(
                                    icon: "speaker.wave.2",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Plate Sound Effects",
                                    subtitle: "Cast-iron ticks & clinks — mixes with music",
                                    isOn: $workoutStore.plateSoundSetting,
                                    accessibilityId: "settings.plateSoundToggle",
                                    palette: palette,
                                    isDark: isDark
                                )

                                SettingsInsetDivider(palette: palette, isDark: isDark)

                                // Haptic Feedback
                                SettingsToggleRow(
                                    icon: "iphone.radiowaves.left.and.right",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Haptic Feedback",
                                    subtitle: "Precision clicks on vernier dial & sets",
                                    isOn: $workoutStore.hapticsSetting,
                                    accessibilityId: "settings.hapticsToggle",
                                    palette: palette,
                                    isDark: isDark
                                )

                                // Compact Tactile Preview Strip aligned to the text spine
                                VStack(alignment: .leading, spacing: 7) {
                                    Text("PREVIEW TACTILE FEEL")
                                        .font(TrackHitTypography.ui(size: 10, weight: .bold))
                                        .kerning(0.9)
                                        .foregroundStyle(palette.textSubtleColor)

                                    HStack(spacing: 8) {
                                        Button {
                                            HapticEngine.plateClink(heavy: true)
                                            PlateAudioEngine.shared.playWeightDelta(heavy: true)
                                        } label: {
                                            HStack(spacing: 6) {
                                                Image(systemName: "scalemass")
                                                    .font(.system(size: 12.5, weight: .medium))
                                                    .accessibilityHidden(true)
                                                Text("Weight Plate")
                                                    .font(TrackHitTypography.ui(size: 12.5, weight: .bold))
                                                    .lineLimit(1)
                                            }
                                            .foregroundStyle(palette.textColor)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 36)
                                            .background(palette.surface2Color, in: .capsule(style: .continuous))
                                            .overlay {
                                                Capsule(style: .continuous)
                                                    .strokeBorder(palette.borderColor.opacity(isDark ? 0.65 : 0.85), lineWidth: 0.75)
                                            }
                                            .frame(minHeight: 44)
                                            .contentShape(.rect)
                                        }
                                        .buttonStyle(PressScaleButtonStyle())
                                        .accessibilityIdentifier("settings.testPlateClink")

                                        Button {
                                            HapticEngine.repClink(heavy: true)
                                            PlateAudioEngine.shared.playRepDelta(heavy: true)
                                        } label: {
                                            HStack(spacing: 6) {
                                                Image(systemName: "dumbbell")
                                                    .font(.system(size: 12.5, weight: .medium))
                                                    .accessibilityHidden(true)
                                                Text("Bench Reps")
                                                    .font(TrackHitTypography.ui(size: 12.5, weight: .bold))
                                                    .lineLimit(1)
                                            }
                                            .foregroundStyle(palette.textColor)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 36)
                                            .background(palette.surface2Color, in: .capsule(style: .continuous))
                                            .overlay {
                                                Capsule(style: .continuous)
                                                    .strokeBorder(palette.borderColor.opacity(isDark ? 0.65 : 0.85), lineWidth: 0.75)
                                            }
                                            .frame(minHeight: 44)
                                            .contentShape(.rect)
                                        }
                                        .buttonStyle(PressScaleButtonStyle())
                                        .accessibilityIdentifier("settings.testRepClink")
                                    }
                                }
                                .padding(.horizontal, SettingsLayoutMetrics.rowHorizontalPadding)
                                .padding(.top, 2)
                                .padding(.bottom, 12)
                            }
                        }

                        // 2. APPEARANCE — Dark/Light, High Contrast, and Unified Theme Color
                        SettingsGroup(title: "APPEARANCE", palette: palette, isDark: isDark) {
                            VStack(spacing: 0) {
                                // Appearance (Dark / Light Dropdown Menu)
                                SettingsRow(
                                    icon: isDark ? "moon" : "sun.max",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Appearance",
                                    subtitle: isDark ? "Obsidian dark" : "Neutral light",
                                    palette: palette,
                                    isDark: isDark
                                ) {
                                    Menu {
                                        Button {
                                            setScheme(.dark)
                                        } label: {
                                            if themeStore.isDark {
                                                Label("Dark", systemImage: "checkmark")
                                            } else {
                                                Text("Dark")
                                            }
                                        }
                                        .accessibilityIdentifier("settings.theme.dark")

                                        Button {
                                            setScheme(.light)
                                        } label: {
                                            if !themeStore.isDark {
                                                Label("Light", systemImage: "checkmark")
                                            } else {
                                                Text("Light")
                                            }
                                        }
                                        .accessibilityIdentifier("settings.theme.light")
                                    } label: {
                                        SettingsDropdownPillLabel(
                                            value: appearanceLabel,
                                            palette: palette,
                                            isDark: isDark
                                        )
                                    }
                                    .accessibilityLabel("Appearance")
                                    .accessibilityValue(appearanceLabel)
                                    .accessibilityIdentifier("settings.themeMenu")
                                }

                                SettingsInsetDivider(palette: palette, isDark: isDark)

                                // High Contrast Mode
                                SettingsToggleRow(
                                    icon: "eye",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "High Contrast",
                                    subtitle: "Sharper text, borders & card clarity",
                                    isOn: contrastBinding,
                                    accessibilityId: "settings.highContrastToggle",
                                    palette: palette,
                                    isDark: isDark
                                )

                                SettingsInsetDivider(palette: palette, isDark: isDark)

                                // Graph Theme Color (Graphs Only)
                                SettingsColorSwatchSection(
                                    icon: "paintpalette",
                                    title: "Theme",
                                    currentLabel: "\(themeStore.currentThemeLabel) · Graphs only",
                                    selectedId: themeStore.settings.accentId,
                                    currentColor: palette.chartAccentColor,
                                    swatches: ThemeTokens.accentSwatches,
                                    isDark: isDark,
                                    palette: palette,
                                    onSelectSwatch: { id in
                                        HapticEngine.selection()
                                        themeStore.setThemeColor(id: id)
                                    },
                                    onOpenPicker: {
                                        HapticEngine.light()
                                        showColorPicker = true
                                    }
                                )
                            }
                        }

                        // 3. DATA & BACKUP — Export, Import, Sample Data
                        SettingsGroup(title: "DATA & BACKUP", palette: palette, isDark: isDark) {
                            VStack(spacing: 0) {
                                SettingsActionRow(
                                    icon: "square.and.arrow.up",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Export Backup",
                                    subtitle: "Save workouts & routines as JSON",
                                    trailingIcon: "chevron.right",
                                    accessibilityId: "settings.export",
                                    palette: palette,
                                    isDark: isDark
                                ) {
                                    prepareExport()
                                }

                                SettingsInsetDivider(palette: palette, isDark: isDark)

                                SettingsActionRow(
                                    icon: "square.and.arrow.down",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Import Backup",
                                    subtitle: "Merge or replace from a JSON file",
                                    trailingIcon: "chevron.right",
                                    accessibilityId: "settings.import",
                                    palette: palette,
                                    isDark: isDark
                                ) {
                                    HapticEngine.light()
                                    showImporter = true
                                }

                                SettingsInsetDivider(palette: palette, isDark: isDark)

                                SettingsToggleRow(
                                    icon: "sparkles",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Sample Data",
                                    subtitle: "Preview charts with 130 days of demo logs",
                                    isOn: $workoutStore.useMockSetting,
                                    accessibilityId: "settings.mockToggle",
                                    palette: palette,
                                    isDark: isDark
                                )
                            }
                        }

                        // 4. SUPPORT & LEGAL
                        SettingsGroup(title: "SUPPORT & LEGAL", palette: palette, isDark: isDark) {
                            VStack(spacing: 0) {
                                legalRow(
                                    title: "Privacy Policy",
                                    icon: "shield",
                                    path: "/privacy/",
                                    accessibilityId: "settings.legal.privacy",
                                    palette: palette,
                                    isDark: isDark
                                )
                                SettingsInsetDivider(palette: palette, isDark: isDark)
                                legalRow(
                                    title: "Support",
                                    icon: "lifepreserver",
                                    path: "/support/",
                                    accessibilityId: "settings.legal.support",
                                    palette: palette,
                                    isDark: isDark
                                )
                                SettingsInsetDivider(palette: palette, isDark: isDark)
                                legalRow(
                                    title: "Send Feedback",
                                    icon: "bubble.left.and.bubble.right",
                                    path: "/feedback/",
                                    accessibilityId: "settings.legal.feedback",
                                    palette: palette,
                                    isDark: isDark
                                )
                            }
                        }

                        // 5. DANGER ZONE
                        SettingsGroup(title: "DANGER ZONE", palette: palette, isDark: isDark) {
                            Button(role: .destructive) {
                                HapticEngine.warning()
                                showWipeConfirm = true
                            } label: {
                                HStack(spacing: SettingsLayoutMetrics.iconTextGap) {
                                    SettingsIconBadge(
                                        systemName: "trash",
                                        foreground: palette.dangerColor,
                                        background: palette.dangerColor.opacity(isDark ? 0.18 : 0.13),
                                        palette: palette,
                                        isDark: isDark
                                    )
                                    VStack(alignment: .leading, spacing: 1.5) {
                                        Text("Delete All Data")
                                            .font(TrackHitTypography.ui(size: 15.5, weight: .semibold))
                                            .foregroundStyle(palette.dangerColor)
                                        Text("Permanently erase workouts, routines & custom lifts")
                                            .font(TrackHitTypography.ui(size: 12))
                                            .foregroundStyle(palette.textMutedColor)
                                    }
                                    Spacer(minLength: 8)
                                    SettingsTrailingAccessoryIcon(
                                        systemName: "chevron.right",
                                        color: palette.dangerColor.opacity(0.65)
                                    )
                                }
                                .padding(.horizontal, SettingsLayoutMetrics.rowHorizontalPadding)
                                .padding(.vertical, 12)
                                .frame(minHeight: 54)
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("settings.wipe")
                        }

                        // 6. ABOUT FOOTER (Centered TrackHit Logo — Tap to Replay Launch Intro)
                        aboutFooter(palette: palette, isDark: isDark)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 64)
                    .padding(.bottom, 136)
                }
                .scrollIndicators(.hidden)
                .trackHitHideHardTopEdge()
                .trackHitSoftBottomEdge()
                .trackHitReportScrollOffset()
                .accessibilityIdentifier("settings.scroll")
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        proxy.scrollTo("settings.top", anchor: .top)
                    }
                }
            }

            SoftBottomBlur(tint: palette.backgroundColor)
        }
        .trackHitPinnedHeading("Settings", palette: palette)
        .fileExporter(
            isPresented: $showExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "TrackHit-Backup.json"
        ) { result in
            switch result {
            case .success:
                statusMessage = "Backup exported successfully."
            case .failure(let error):
                statusMessage = "Export failed: \(error.localizedDescription)"
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let secured = url.startAccessingSecurityScopedResource()
                defer { if secured { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    pendingImportData = data
                    showImportModeDialog = true
                } catch {
                    statusMessage = "Could not read selected file: \(error.localizedDescription)"
                }
            case .failure(let error):
                statusMessage = "Import failed: \(error.localizedDescription)"
            }
        }
        .alert(
            "Import Backup",
            isPresented: $showImportModeDialog
        ) {
            Button("Merge with Existing") {
                performImport(mode: .merge)
            }
            Button("Replace All Data", role: .destructive) {
                performImport(mode: .replace)
            }
            Button("Cancel", role: .cancel) {
                pendingImportData = nil
            }
        } message: {
            Text("Merge keeps existing entries and updates matching IDs. Replace overwrites everything with the backup.")
        }
        .alert(
            "Delete All Data?",
            isPresented: $showWipeConfirm
        ) {
            Button("Delete Everything", role: .destructive) {
                workoutStore.wipeAllData()
                statusMessage = "All local data deleted."
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently clears workouts, routines, and custom exercises from this device.")
        }
        .sheet(isPresented: $showColorPicker) {
            ColorPickerSheet(
                title: "Custom Graph Theme",
                initialHex: themeStore.palette.chartAccent,
                recentHexes: themeStore.recentCustomHexes,
                palette: themeStore.palette,
                isDark: themeStore.isDark,
                onApply: { hex in
                    themeStore.setThemeCustomColor(hex: hex)
                },
                onCommit: { hex in
                    themeStore.recordRecentCustomHex(hex)
                }
            )
            .preferredColorScheme(themeStore.colorScheme)
        }
    }

    private func setScheme(_ scheme: AppColorScheme) {
        HapticEngine.selection()
        if reduceMotion {
            themeStore.setScheme(scheme)
        } else {
            withAnimation(.easeInOut(duration: 0.22)) {
                themeStore.setScheme(scheme)
            }
        }
    }

    private func statusBanner(message: String, palette: ResolvedPalette, isDark: Bool) -> some View {
        HStack(spacing: 10) {
            SettingsIconBadge(
                systemName: "checkmark.circle",
                foreground: palette.textColor,
                background: palette.surface2Color,
                palette: palette,
                isDark: isDark
            )
            Text(message)
                .font(TrackHitTypography.ui(size: 13, weight: .semibold))
                .foregroundStyle(palette.textColor)
            Spacer(minLength: 8)
            Button {
                if reduceMotion {
                    statusMessage = nil
                } else {
                    withAnimation(.easeOut(duration: 0.2)) {
                        statusMessage = nil
                    }
                }
            } label: {
                Label("Dismiss message", systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textSubtleColor)
                    .frame(width: 28, height: 28)
                    .background(palette.surface2Color, in: .circle)
                    .frame(width: 44, height: 44)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, SettingsLayoutMetrics.rowHorizontalPadding)
        .padding(.trailing, 4)
        .padding(.vertical, 6)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 16)
    }

    private func legalRow(
        title: String,
        icon: String,
        path: String,
        accessibilityId: String,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        SettingsActionRow(
            icon: icon,
            iconColor: palette.textColor,
            iconBackground: palette.surface2Color,
            title: title,
            trailingIcon: "arrow.up.right",
            accessibilityId: accessibilityId,
            palette: palette,
            isDark: isDark
        ) {
            HapticEngine.light()
            if let url = URL(string: legalBase + path) {
                openURL(url)
            }
        }
    }

    private func aboutFooter(palette: ResolvedPalette, isDark: Bool) -> some View {
        Button {
            HapticEngine.selection()
            NotificationCenter.default.post(name: .trackHitReplaySplash, object: nil)
        } label: {
            VStack(spacing: 8) {
                Image("BrandIconLight")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 52, height: 52)
                    .clipShape(.rect(cornerRadius: 13, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(
                                isDark ? Color.white.opacity(0.16) : palette.borderColor.opacity(0.85),
                                lineWidth: 0.75
                            )
                    }
                    .shadow(
                        color: Color.black.opacity(isDark ? 0.45 : 0.10),
                        radius: 10,
                        x: 0,
                        y: 4
                    )
                Text("TRACKHIT")
                    .font(TrackHitTypography.brand(size: 16))
                    .kerning(3)
                    .foregroundStyle(palette.textColor)
                Text(versionText)
                    .font(TrackHitTypography.ui(size: 12))
                    .foregroundStyle(palette.textSubtleColor)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .contentShape(.rect)
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.96))
        .accessibilityIdentifier("settings.replayIntro")
        .accessibilityLabel("TrackHit \(versionText)")
    }

    private func formatRestLabel(_ sec: Int) -> String {
        if sec >= 120 {
            let minutes = sec / 60
            let rem = sec % 60
            return rem == 0 ? "\(minutes)m" : "\(minutes)m \(rem)s"
        }
        return "\(sec)s"
    }

    private func prepareExport() {
        HapticEngine.light()
        do {
            let data = try workoutStore.buildExportBackupData()
            exportDocument = BackupDocument(data: data)
            showExporter = true
        } catch {
            statusMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    private func performImport(mode: BackupImportMode) {
        guard let data = pendingImportData else { return }
        pendingImportData = nil
        do {
            let parsed = try workoutStore.importBackup(data: data, mode: mode)
            HapticEngine.success()
            statusMessage = "Imported \(parsed.workouts.count) workouts, \(parsed.routines.count) routines, \(parsed.customExercises.count) exercises."
        } catch {
            HapticEngine.error()
            statusMessage = "Import failed: \(error.localizedDescription)"
        }
    }
}
