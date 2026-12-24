import SwiftUI
import TrackHitCore
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.openURL) private var openURL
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

    @State private var activeColorPicker: ColorPickerTarget?
    @Namespace private var themeTrackNamespace
    @Namespace private var unitTrackNamespace

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "2.0.0"
        let build = info?["CFBundleVersion"] as? String ?? "22"
        return "Version \(short) (\(build))"
    }

    private enum ColorPickerTarget: Identifiable {
        case accent
        case chart
        var id: String { self == .accent ? "accent" : "chart" }
    }

    private let restOptions = [30, 45, 60, 90, 120, 150, 180, 240, 300]
    private let legalBase = "https://emayan08.github.io/workout-tracker"

    // Unified alignment constants: 14pt card inset + 30pt icon badge + 12pt gap = 56pt vertical text spine
    private let rowHorizontalPadding: CGFloat = 14
    private let iconBadgeSize: CGFloat = 30
    private let iconTextGap: CGFloat = 12
    private var dividerLeadingInset: CGFloat {
        rowHorizontalPadding + iconBadgeSize + iconTextGap
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        Color.clear.frame(height: 1).id("settings.top")

                        if let msg = statusMessage {
                            statusBanner(message: msg, palette: palette, isDark: isDark)
                        }

                        // 1. TRAINING — Units, Rest Timer, Sound & Haptics
                        settingsGroup(title: "TRAINING", palette: palette, isDark: isDark) {
                            VStack(spacing: 0) {
                                // Weight Units
                                settingsRow(
                                    icon: "scalemass",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Weight Units",
                                    subtitle: "Pounds or kilograms",
                                    palette: palette,
                                    isDark: isDark
                                ) {
                                    segmentedTrack(palette: palette, isDark: isDark) {
                                        trackOptionPill(
                                            title: "LB",
                                            selected: workoutStore.unit == .lbs,
                                            id: "settings.unit.lbs",
                                            matchId: "unitTrackPill",
                                            namespace: unitTrackNamespace,
                                            palette: palette,
                                            minWidth: 44
                                        ) {
                                            HapticEngine.selection()
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                                workoutStore.setUnit(.lbs)
                                            }
                                        }
                                        trackOptionPill(
                                            title: "KG",
                                            selected: workoutStore.unit == .kgs,
                                            id: "settings.unit.kgs",
                                            matchId: "unitTrackPill",
                                            namespace: unitTrackNamespace,
                                            palette: palette,
                                            minWidth: 44
                                        ) {
                                            HapticEngine.selection()
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                                workoutStore.setUnit(.kgs)
                                            }
                                        }
                                    }
                                }

                                insetDivider(palette: palette, isDark: isDark)

                                // Default Rest Timer (Dropdown Menu)
                                settingsRow(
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
                                        HStack(spacing: 6) {
                                            Text(formatRestLabel(workoutStore.restTargetSec))
                                                .font(TrackHitTypography.ui(size: 13, weight: .bold))
                                                .monospacedDigit()
                                            Image(systemName: "chevron.up.chevron.down")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundStyle(palette.textSubtleColor)
                                        }
                                        .foregroundStyle(palette.textColor)
                                        .padding(.horizontal, 12)
                                        .frame(height: 34)
                                        .background(Capsule(style: .continuous).fill(palette.surface2Color))
                                        .overlay(
                                            Capsule(style: .continuous)
                                                .strokeBorder(palette.borderColor.opacity(isDark ? 0.55 : 0.8), lineWidth: 0.75)
                                        )
                                        .contentShape(Capsule())
                                    }
                                    .accessibilityIdentifier("settings.restMenu")
                                }

                                insetDivider(palette: palette, isDark: isDark)

                                // Plate Sound Effects
                                settingsToggleRow(
                                    icon: "speaker.wave.2",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Plate Sound Effects",
                                    subtitle: "Cast-iron ticks & clinks — mixes with music",
                                    isOn: Binding(
                                        get: { workoutStore.plateSoundEnabled },
                                        set: { workoutStore.setPlateSoundEnabled($0) }
                                    ),
                                    id: "settings.plateSoundToggle",
                                    palette: palette,
                                    isDark: isDark
                                )

                                insetDivider(palette: palette, isDark: isDark)

                                // Haptic Feedback
                                settingsToggleRow(
                                    icon: "iphone.radiowaves.left.and.right",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Haptic Feedback",
                                    subtitle: "Precision clicks on vernier dial & sets",
                                    isOn: Binding(
                                        get: { workoutStore.hapticsEnabled },
                                        set: { workoutStore.setHapticsEnabled($0) }
                                    ),
                                    id: "settings.hapticsToggle",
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
                                                Text("Weight Plate")
                                                    .font(TrackHitTypography.ui(size: 12.5, weight: .bold))
                                                    .lineLimit(1)
                                            }
                                            .foregroundStyle(palette.textColor)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 36)
                                            .background(Capsule(style: .continuous).fill(palette.surface2Color))
                                            .overlay(
                                                Capsule(style: .continuous)
                                                    .strokeBorder(palette.borderColor.opacity(isDark ? 0.65 : 0.85), lineWidth: 0.75)
                                            )
                                            .frame(minHeight: 42)
                                            .contentShape(Capsule())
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
                                                Text("Bench Reps")
                                                    .font(TrackHitTypography.ui(size: 12.5, weight: .bold))
                                                    .lineLimit(1)
                                            }
                                            .foregroundStyle(palette.textColor)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 36)
                                            .background(Capsule(style: .continuous).fill(palette.surface2Color))
                                            .overlay(
                                                Capsule(style: .continuous)
                                                    .strokeBorder(palette.borderColor.opacity(isDark ? 0.65 : 0.85), lineWidth: 0.75)
                                            )
                                            .frame(minHeight: 42)
                                            .contentShape(Capsule())
                                        }
                                        .buttonStyle(PressScaleButtonStyle())
                                        .accessibilityIdentifier("settings.testRepClink")
                                    }
                                }
                                .padding(.horizontal, rowHorizontalPadding)
                                .padding(.top, 2)
                                .padding(.bottom, 12)
                            }
                        }

                        // 2. APPEARANCE — Theme, Accent Color, Graph Color unified
                        settingsGroup(title: "APPEARANCE", palette: palette, isDark: isDark) {
                            VStack(spacing: 0) {
                                // Theme
                                settingsRow(
                                    icon: isDark ? "moon" : "sun.max",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Theme",
                                    subtitle: isDark ? "Obsidian dark" : "Warm stone light",
                                    palette: palette,
                                    isDark: isDark
                                ) {
                                    segmentedTrack(palette: palette, isDark: isDark) {
                                        trackOptionPill(
                                            title: "Dark",
                                            selected: themeStore.isDark,
                                            id: "settings.theme.dark",
                                            matchId: "themeTrackPill",
                                            namespace: themeTrackNamespace,
                                            palette: palette,
                                            minWidth: 54
                                        ) {
                                            HapticEngine.selection()
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                                themeStore.setScheme(.dark)
                                            }
                                        }
                                        trackOptionPill(
                                            title: "Light",
                                            selected: !themeStore.isDark,
                                            id: "settings.theme.light",
                                            matchId: "themeTrackPill",
                                            namespace: themeTrackNamespace,
                                            palette: palette,
                                            minWidth: 54
                                        ) {
                                            HapticEngine.selection()
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                                themeStore.setScheme(.light)
                                            }
                                        }
                                    }
                                }

                                insetDivider(palette: palette, isDark: isDark)

                                // High Contrast Mode
                                settingsToggleRow(
                                    icon: "eye",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "High Contrast",
                                    subtitle: "Sharper text, borders & card clarity",
                                    isOn: Binding(
                                        get: { themeStore.isHighContrast },
                                        set: { enabled in
                                            HapticEngine.selection()
                                            withAnimation(.easeInOut(duration: 0.22)) {
                                                themeStore.setHighContrast(enabled)
                                            }
                                        }
                                    ),
                                    id: "settings.highContrastToggle",
                                    palette: palette,
                                    isDark: isDark
                                )

                                insetDivider(palette: palette, isDark: isDark)

                                // Accent Color
                                colorSwatchSection(
                                    icon: "paintpalette",
                                    title: "Accent Color",
                                    currentLabel: themeStore.currentAccentLabel,
                                    selectedId: themeStore.settings.accentId,
                                    currentColor: palette.accentColor,
                                    swatches: ThemeTokens.accentSwatches,
                                    isDark: isDark,
                                    palette: palette,
                                    onSelectSwatch: { id in
                                        HapticEngine.selection()
                                        themeStore.setAccent(id: id)
                                    },
                                    onOpenPicker: {
                                        HapticEngine.light()
                                        activeColorPicker = .accent
                                    }
                                )

                                insetDivider(palette: palette, isDark: isDark)

                                // Graph Color
                                colorSwatchSection(
                                    icon: "chart.xyaxis.line",
                                    title: "Graph Color",
                                    currentLabel: themeStore.currentChartLabel,
                                    selectedId: themeStore.settings.chartId,
                                    currentColor: palette.chartAccentColor,
                                    swatches: ThemeTokens.chartSwatches,
                                    isDark: isDark,
                                    palette: palette,
                                    onSelectSwatch: { id in
                                        HapticEngine.selection()
                                        themeStore.setChart(id: id)
                                    },
                                    onOpenPicker: {
                                        HapticEngine.light()
                                        activeColorPicker = .chart
                                    }
                                )
                            }
                        }

                        // 3. DATA & BACKUP — Export, Import, Sample Data
                        settingsGroup(title: "DATA & BACKUP", palette: palette, isDark: isDark) {
                            VStack(spacing: 0) {
                                settingsActionRow(
                                    icon: "square.and.arrow.up",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Export Backup",
                                    subtitle: "Save workouts & routines as JSON",
                                    trailingIcon: "chevron.right",
                                    id: "settings.export",
                                    palette: palette,
                                    isDark: isDark
                                ) {
                                    prepareExport()
                                }

                                insetDivider(palette: palette, isDark: isDark)

                                settingsActionRow(
                                    icon: "square.and.arrow.down",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Import Backup",
                                    subtitle: "Merge or replace from a JSON file",
                                    trailingIcon: "chevron.right",
                                    id: "settings.import",
                                    palette: palette,
                                    isDark: isDark
                                ) {
                                    HapticEngine.light()
                                    showImporter = true
                                }

                                insetDivider(palette: palette, isDark: isDark)

                                settingsToggleRow(
                                    icon: "sparkles",
                                    iconColor: palette.textColor,
                                    iconBackground: palette.surface2Color,
                                    title: "Sample Data",
                                    subtitle: "Preview charts with 130 days of demo logs",
                                    isOn: Binding(
                                        get: { workoutStore.useMock },
                                        set: {
                                            HapticEngine.selection()
                                            workoutStore.toggleMock($0)
                                        }
                                    ),
                                    id: "settings.mockToggle",
                                    palette: palette,
                                    isDark: isDark
                                )
                            }
                        }

                        // 4. SUPPORT & LEGAL
                        settingsGroup(title: "SUPPORT & LEGAL", palette: palette, isDark: isDark) {
                            VStack(spacing: 0) {
                                legalRow(
                                    title: "Privacy Policy",
                                    icon: "shield",
                                    path: "/privacy/",
                                    palette: palette,
                                    isDark: isDark
                                )
                                insetDivider(palette: palette, isDark: isDark)
                                legalRow(
                                    title: "Support",
                                    icon: "lifepreserver",
                                    path: "/support/",
                                    palette: palette,
                                    isDark: isDark
                                )
                                insetDivider(palette: palette, isDark: isDark)
                                legalRow(
                                    title: "Send Feedback",
                                    icon: "bubble.left.and.bubble.right",
                                    path: "/feedback/",
                                    palette: palette,
                                    isDark: isDark
                                )
                            }
                        }

                        // 5. DANGER ZONE
                        settingsGroup(title: "DANGER ZONE", palette: palette, isDark: isDark) {
                            Button(role: .destructive) {
                                HapticEngine.warning()
                                showWipeConfirm = true
                            } label: {
                                HStack(spacing: iconTextGap) {
                                    iconBadge(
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
                                    trailingAccessoryIcon("chevron.right", color: palette.dangerColor.opacity(0.65))
                                }
                                .padding(.horizontal, rowHorizontalPadding)
                                .padding(.vertical, 12)
                                .frame(minHeight: 54)
                                .contentShape(Rectangle())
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
                if let data = try? Data(contentsOf: url) {
                    pendingImportData = data
                    showImportModeDialog = true
                } else {
                    statusMessage = "Could not read selected file."
                }
            case .failure(let error):
                statusMessage = "Import failed: \(error.localizedDescription)"
            }
        }
        .confirmationDialog(
            "Import Backup",
            isPresented: $showImportModeDialog,
            titleVisibility: .visible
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
        .confirmationDialog(
            "Delete All Data?",
            isPresented: $showWipeConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Everything", role: .destructive) {
                workoutStore.wipeAllData()
                statusMessage = "All local data deleted."
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently clears workouts, routines, and custom exercises from this device.")
        }
        .sheet(item: $activeColorPicker) { target in
            ColorPickerSheet(
                title: target == .accent ? "Custom Accent Color" : "Custom Graph Color",
                initialHex: target == .accent ? themeStore.palette.accent : themeStore.palette.chartAccent,
                palette: themeStore.palette,
                isDark: themeStore.isDark
            ) { hex in
                if target == .accent {
                    themeStore.setAccentCustom(hex: hex)
                } else {
                    themeStore.setChartCustom(hex: hex)
                }
            }
            .preferredColorScheme(themeStore.colorScheme)
        }
    }

    // MARK: - Unified Building Blocks (Strict 56pt Text Spine Alignment)

    private func statusBanner(message: String, palette: ResolvedPalette, isDark: Bool) -> some View {
        HStack(spacing: 10) {
            iconBadge(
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
                withAnimation(.easeOut(duration: 0.2)) {
                    statusMessage = nil
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textSubtleColor)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(palette.surface2Color))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, rowHorizontalPadding)
        .padding(.vertical, 10)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 16)
    }

    private func settingsGroup<Content: View>(
        title: String,
        palette: ResolvedPalette,
        isDark: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(TrackHitTypography.label())
                .kerning(1.2)
                .foregroundStyle(palette.textSubtleColor)
                .padding(.leading, 14)

            content()
                .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
        }
    }

    private func iconBadge(
        systemName: String,
        foreground: Color,
        background: Color,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                .fill(background)
                .overlay(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .strokeBorder(
                            palette.borderColor.opacity(isDark ? 0.55 : 0.78),
                            lineWidth: 0.6
                        )
                )
            Image(systemName: systemName)
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(foreground)
                .imageScale(.medium)
        }
        .frame(width: iconBadgeSize, height: iconBadgeSize)
        .accessibilityHidden(true)
    }

    private func insetDivider(palette: ResolvedPalette, isDark: Bool) -> some View {
        Rectangle()
            .fill(palette.borderColor.opacity(isDark ? 0.65 : 0.78))
            .frame(height: 0.6)
            .padding(.leading, dividerLeadingInset)
            .padding(.trailing, rowHorizontalPadding)
    }

    private func trailingAccessoryIcon(_ systemName: String, color: Color) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 16, alignment: .trailing)
    }

    private func settingsRow<Trailing: View>(
        icon: String,
        iconColor: Color,
        iconBackground: Color,
        title: String,
        subtitle: String? = nil,
        palette: ResolvedPalette,
        isDark: Bool,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: iconTextGap) {
            iconBadge(systemName: icon, foreground: iconColor, background: iconBackground, palette: palette, isDark: isDark)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(TrackHitTypography.ui(size: 15.5, weight: .semibold))
                    .foregroundStyle(palette.textColor)
                    .lineLimit(1)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(TrackHitTypography.ui(size: 12))
                        .foregroundStyle(palette.textMutedColor)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, rowHorizontalPadding)
        .padding(.vertical, 11)
        .frame(minHeight: 54)
    }

    private func settingsToggleRow(
        icon: String,
        iconColor: Color,
        iconBackground: Color,
        title: String,
        subtitle: String,
        isOn: Binding<Bool>,
        id: String,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        settingsRow(
            icon: icon,
            iconColor: iconColor,
            iconBackground: iconBackground,
            title: title,
            subtitle: subtitle,
            palette: palette,
            isDark: isDark
        ) {
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .tint(palette.accentColor)
                .accessibilityIdentifier(id)
        }
    }

    private func settingsActionRow(
        icon: String,
        iconColor: Color,
        iconBackground: Color,
        title: String,
        subtitle: String? = nil,
        trailingIcon: String,
        id: String? = nil,
        palette: ResolvedPalette,
        isDark: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            settingsRow(
                icon: icon,
                iconColor: iconColor,
                iconBackground: iconBackground,
                title: title,
                subtitle: subtitle,
                palette: palette,
                isDark: isDark
            ) {
                trailingAccessoryIcon(trailingIcon, color: palette.textSubtleColor)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(OptionalAccessibilityId(id: id))
    }

    private func segmentedTrack<Content: View>(
        palette: ResolvedPalette,
        isDark: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(spacing: 3) {
            content()
        }
        .padding(3)
        .background(
            Capsule(style: .continuous)
                .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.08))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(palette.borderColor.opacity(isDark ? 0.55 : 0.85), lineWidth: isDark ? 0.6 : 0.8)
        )
    }

    private func trackOptionPill(
        title: String,
        selected: Bool,
        id: String,
        matchId: String,
        namespace: Namespace.ID,
        palette: ResolvedPalette,
        expand: Bool = false,
        minWidth: CGFloat? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(TrackHitTypography.ui(size: 12.5, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(selected ? palette.accentFgColor : palette.textMutedColor)
                .padding(.horizontal, expand ? 8 : 12)
                .frame(minWidth: minWidth, maxWidth: expand ? .infinity : nil)
                .frame(height: 30)
                .background {
                    if selected {
                        Capsule(style: .continuous)
                            .fill(palette.accentColor)
                            .matchedGeometryEffect(id: matchId, in: namespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func colorSwatchSection(
        icon: String,
        title: String,
        currentLabel: String,
        selectedId: String,
        currentColor: Color,
        swatches: [ColorSwatch],
        isDark: Bool,
        palette: ResolvedPalette,
        onSelectSwatch: @escaping (String) -> Void,
        onOpenPicker: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: iconTextGap) {
                iconBadge(
                    systemName: icon,
                    foreground: palette.textColor,
                    background: palette.surface2Color,
                    palette: palette,
                    isDark: isDark
                )

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(title)
                        .font(TrackHitTypography.ui(size: 15.5, weight: .semibold))
                        .foregroundStyle(palette.textColor)
                    Text(currentLabel)
                        .font(TrackHitTypography.ui(size: 12, weight: .medium))
                        .foregroundStyle(palette.textMutedColor)
                }

                Spacer(minLength: 8)

                Button(action: onOpenPicker) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(currentColor)
                            .frame(width: 12, height: 12)
                            .overlay(
                                Circle()
                                    .strokeBorder(palette.textColor.opacity(0.18), lineWidth: 0.6)
                            )
                        Text("Custom")
                            .font(TrackHitTypography.ui(size: 12, weight: .bold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(palette.textSubtleColor)
                    }
                    .foregroundStyle(palette.textColor)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(Capsule(style: .continuous).fill(palette.surface2Color))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(palette.borderColor.opacity(isDark ? 0.55 : 0.8), lineWidth: 0.75)
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, rowHorizontalPadding)
            .padding(.top, 11)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(swatches) { swatch in
                        let hex = isDark ? swatch.dark : swatch.light
                        let selected = selectedId == swatch.id
                        Button {
                            onSelectSwatch(swatch.id)
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            selected ? palette.textColor : palette.textColor.opacity(isDark ? 0.14 : 0.12),
                                            lineWidth: selected ? 2.25 : 0.6
                                        )
                                        .padding(selected ? -4 : 0)
                                )
                                .frame(width: 36, height: 42)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(title) \(swatch.label)")
                    }
                }
                .padding(.vertical, 4)
            }
            .contentMargins(.horizontal, rowHorizontalPadding, for: .scrollContent)
            .scrollIndicators(.hidden)
            .padding(.bottom, 10)
        }
    }

    private func legalRow(
        title: String,
        icon: String,
        path: String,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        settingsActionRow(
            icon: icon,
            iconColor: palette.textColor,
            iconBackground: palette.surface2Color,
            title: title,
            subtitle: nil,
            trailingIcon: "arrow.up.right",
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
                Image(isDark ? "BrandIconDark" : "BrandIconLight")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(
                                isDark ? Color.white.opacity(0.14) : palette.borderColor.opacity(0.85),
                                lineWidth: 0.75
                            )
                    )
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
                VStack(spacing: 3) {
                    Text(versionText)
                        .font(TrackHitTypography.ui(size: 12))
                        .foregroundStyle(palette.textSubtleColor)
                    Text("Tap to replay intro")
                        .font(TrackHitTypography.ui(size: 11, weight: .medium))
                        .foregroundStyle(palette.textSubtleColor.opacity(0.82))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.96))
        .accessibilityIdentifier("settings.replayIntro")
        .accessibilityLabel("Replay TrackHit launch intro")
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

private struct OptionalAccessibilityId: ViewModifier {
    let id: String?
    @ViewBuilder
    func body(content: Content) -> some View {
        if let id = id {
            content.accessibilityIdentifier(id)
        } else {
            content
        }
    }
}
