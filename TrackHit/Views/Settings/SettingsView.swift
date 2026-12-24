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
        let build = info?["CFBundleVersion"] as? String ?? "8"
        return "Version \(short) (\(build))"
    }

    private enum ColorPickerTarget: Identifiable {
        case accent
        case chart
        var id: String { self == .accent ? "accent" : "chart" }
    }

    private let restOptions = [60, 90, 120, 180]
    private let legalBase = "https://emayan08.github.io/workout-tracker"

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        Color.clear.frame(height: 1).id("settings.top")

                        if let msg = statusMessage {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(palette.accentColor)
                                Text(msg)
                                    .font(TrackHitTypography.ui(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.textColor)
                                Spacer()
                                Button {
                                    statusMessage = nil
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.caption.bold())
                                        .foregroundStyle(palette.textSubtleColor)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(12)
                            .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 14)
                        }

                        // Demo Data
                        settingsGroup(title: "DEMO", palette: palette, isDark: isDark) {
                            Toggle(isOn: Binding(
                                get: { workoutStore.useMock },
                                set: {
                                    HapticEngine.selection()
                                    workoutStore.toggleMock($0)
                                }
                            )) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Mock data")
                                        .font(TrackHitTypography.ui(size: 16, weight: .semibold))
                                        .foregroundStyle(palette.textColor)
                                    Text("Preview charts & history with 130 days of sample training")
                                        .font(TrackHitTypography.ui(size: 12))
                                        .foregroundStyle(palette.textMutedColor)
                                }
                            }
                            .tint(palette.accentColor)
                            .accessibilityIdentifier("settings.mockToggle")
                        }

                        // Appearance & Units
                        settingsGroup(title: "APPEARANCE", palette: palette, isDark: isDark) {
                            VStack(spacing: 14) {
                                HStack {
                                    Text("Theme")
                                        .font(TrackHitTypography.ui(size: 16, weight: .semibold))
                                        .foregroundStyle(palette.textColor)
                                    Spacer()
                                    HStack(spacing: 3) {
                                        trackOptionPill(
                                            title: "Dark",
                                            selected: themeStore.isDark,
                                            id: "settings.theme.dark",
                                            matchId: "themeTrackPill",
                                            namespace: themeTrackNamespace,
                                            palette: palette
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
                                            palette: palette
                                        ) {
                                            HapticEngine.selection()
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                                themeStore.setScheme(.light)
                                            }
                                        }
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

                                Divider().overlay(palette.borderColor)

                                HStack {
                                    Text("Units")
                                        .font(TrackHitTypography.ui(size: 16, weight: .semibold))
                                        .foregroundStyle(palette.textColor)
                                    Spacer()
                                    HStack(spacing: 3) {
                                        trackOptionPill(
                                            title: "LB",
                                            selected: workoutStore.unit == .lbs,
                                            id: "settings.unit.lbs",
                                            matchId: "unitTrackPill",
                                            namespace: unitTrackNamespace,
                                            palette: palette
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
                                            palette: palette
                                        ) {
                                            HapticEngine.selection()
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                                workoutStore.setUnit(.kgs)
                                            }
                                        }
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
                            }
                        }

                        // Accent & Graph Color Swatches
                        settingsGroup(title: "COLOR", palette: palette, isDark: isDark) {
                            VStack(alignment: .leading, spacing: 16) {
                                colorSwatchSection(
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

                                Divider().overlay(palette.borderColor)

                                colorSwatchSection(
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

                        // Workout Feedback & Rest Timer
                        settingsGroup(title: "WORKOUT FEEDBACK", palette: palette, isDark: isDark) {
                            VStack(alignment: .leading, spacing: 14) {
                                Toggle(isOn: Binding(
                                    get: { workoutStore.plateSoundEnabled },
                                    set: { workoutStore.setPlateSoundEnabled($0) }
                                )) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Plate Sound Effects")
                                            .font(TrackHitTypography.ui(size: 16, weight: .semibold))
                                            .foregroundStyle(palette.textColor)
                                        Text("Cast-iron ticks & barbell clinks — never interrupts your music")
                                            .font(TrackHitTypography.ui(size: 12))
                                            .foregroundStyle(palette.textMutedColor)
                                    }
                                }
                                .tint(palette.accentColor)
                                .accessibilityIdentifier("settings.plateSoundToggle")

                                Divider().overlay(palette.borderColor)

                                Toggle(isOn: Binding(
                                    get: { workoutStore.hapticsEnabled },
                                    set: { workoutStore.setHapticsEnabled($0) }
                                )) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Haptic Feedback")
                                            .font(TrackHitTypography.ui(size: 16, weight: .semibold))
                                            .foregroundStyle(palette.textColor)
                                        Text("Precision tactile clicks on the vernier dial & set logging")
                                            .font(TrackHitTypography.ui(size: 12))
                                            .foregroundStyle(palette.textMutedColor)
                                    }
                                }
                                .tint(palette.accentColor)
                                .accessibilityIdentifier("settings.hapticsToggle")

                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Preview tactile feel")
                                        .font(TrackHitTypography.ui(size: 13, weight: .medium))
                                        .foregroundStyle(palette.textMutedColor)
                                    HStack(spacing: 8) {
                                        Button {
                                            HapticEngine.plateClink(heavy: true)
                                            PlateAudioEngine.shared.playWeightDelta(heavy: true)
                                        } label: {
                                            HStack(spacing: 6) {
                                                Image(systemName: "scalemass.fill")
                                                    .font(.system(size: 11, weight: .bold))
                                                Text("Weight Plate")
                                                    .font(TrackHitTypography.ui(size: 12, weight: .bold))
                                                    .lineLimit(1)
                                            }
                                            .foregroundStyle(palette.accentColor)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 36)
                                            .background(Capsule().fill(palette.accentSoftFillColor))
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
                                                Image(systemName: "dumbbell.fill")
                                                    .font(.system(size: 11, weight: .bold))
                                                Text("Bench Reps")
                                                    .font(TrackHitTypography.ui(size: 12, weight: .bold))
                                                    .lineLimit(1)
                                            }
                                            .foregroundStyle(palette.textColor)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 36)
                                            .background(Capsule().fill(palette.surface2Color))
                                            .overlay(
                                                Capsule()
                                                    .strokeBorder(palette.borderColor.opacity(0.65), lineWidth: 0.6)
                                            )
                                            .frame(minHeight: 42)
                                            .contentShape(Capsule())
                                        }
                                        .buttonStyle(PressScaleButtonStyle())
                                        .accessibilityIdentifier("settings.testRepClink")
                                    }
                                }

                                Divider().overlay(palette.borderColor)

                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Default Rest Timer")
                                        .font(TrackHitTypography.ui(size: 15, weight: .semibold))
                                        .foregroundStyle(palette.textColor)
                                    HStack(spacing: 8) {
                                        ForEach(restOptions, id: \.self) { sec in
                                            let label = sec >= 120 ? "\(sec / 60)m" : "\(sec)s"
                                            optionPill(
                                                title: label,
                                                selected: workoutStore.restTargetSec == sec,
                                                id: "settings.rest.\(sec)",
                                                palette: palette,
                                                expand: true
                                            ) {
                                                HapticEngine.selection()
                                                workoutStore.setRestTargetSec(sec)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Backup
                        settingsGroup(title: "BACKUP", palette: palette, isDark: isDark) {
                            VStack(spacing: 12) {
                                Button {
                                    prepareExport()
                                } label: {
                                    HStack {
                                        Label("Export Backup (JSON)", systemImage: "square.and.arrow.up")
                                            .font(TrackHitTypography.ui(size: 15, weight: .semibold))
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.bold())
                                            .foregroundStyle(palette.textSubtleColor)
                                    }
                                    .foregroundStyle(palette.textColor)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("settings.export")

                                Divider().overlay(palette.borderColor)

                                Button {
                                    HapticEngine.light()
                                    showImporter = true
                                } label: {
                                    HStack {
                                        Label("Import Backup (JSON)", systemImage: "square.and.arrow.down")
                                            .font(TrackHitTypography.ui(size: 15, weight: .semibold))
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.bold())
                                            .foregroundStyle(palette.textSubtleColor)
                                    }
                                    .foregroundStyle(palette.textColor)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("settings.import")
                            }
                        }

                        // Legal
                        settingsGroup(title: "LEGAL", palette: palette, isDark: isDark) {
                            VStack(spacing: 12) {
                                legalRow(title: "Privacy Policy", icon: "shield.fill", path: "/privacy/", palette: palette)
                                Divider().overlay(palette.borderColor)
                                legalRow(title: "Support", icon: "lifepreserver.fill", path: "/support/", palette: palette)
                                Divider().overlay(palette.borderColor)
                                legalRow(title: "Feedback", icon: "bubble.left.and.bubble.right.fill", path: "/feedback/", palette: palette)
                            }
                        }

                        // Danger Zone
                        settingsGroup(title: "DANGER ZONE", palette: palette, isDark: isDark) {
                            Button(role: .destructive) {
                                HapticEngine.warning()
                                showWipeConfirm = true
                            } label: {
                                HStack {
                                    Label("Delete all data", systemImage: "trash.fill")
                                        .font(TrackHitTypography.ui(size: 15, weight: .semibold))
                                    Spacer()
                                }
                                .foregroundStyle(palette.dangerColor)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("settings.wipe")
                        }

                        // About Footer (Tap to Replay Launch Intro)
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
                                isDark ? Color.white.opacity(0.14) : palette.borderColor.opacity(0.7),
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
                        .foregroundStyle(palette.textSubtleColor.opacity(0.78))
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

    private func settingsGroup<Content: View>(
        title: String,
        palette: ResolvedPalette,
        isDark: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(TrackHitTypography.label())
                .kerning(1.1)
                .foregroundStyle(palette.textSubtleColor)
                .padding(.leading, 4)

            content()
                .padding(16)
                .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
        }
    }

    private func trackOptionPill(
        title: String,
        selected: Bool,
        id: String,
        matchId: String,
        namespace: Namespace.ID,
        palette: ResolvedPalette,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(TrackHitTypography.ui(size: 13, weight: .bold))
                .foregroundStyle(selected ? palette.accentFgColor : palette.textMutedColor)
                .padding(.horizontal, 16)
                .frame(minHeight: 32)
                .background {
                    if selected {
                        Capsule(style: .continuous)
                            .fill(palette.accentColor)
                            .matchedGeometryEffect(id: matchId, in: namespace)
                    }
                }
                .frame(minHeight: 38)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func optionPill(
        title: String,
        selected: Bool,
        id: String,
        palette: ResolvedPalette,
        expand: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(TrackHitTypography.ui(size: 13, weight: .bold))
                .foregroundStyle(selected ? palette.accentFgColor : palette.textMutedColor)
                .padding(.horizontal, 14)
                .frame(minHeight: 38)
                .frame(maxWidth: expand ? .infinity : nil)
                .background(
                    Capsule(style: .continuous)
                        .fill(selected ? palette.accentColor : palette.surface2Color)
                )
                .frame(minHeight: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func colorSwatchSection(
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
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(TrackHitTypography.ui(size: 16, weight: .semibold))
                        .foregroundStyle(palette.textColor)
                    Text(currentLabel)
                        .font(TrackHitTypography.ui(size: 12, weight: .medium))
                        .foregroundStyle(palette.textMutedColor)
                }
                Spacer()
                Button(action: onOpenPicker) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(currentColor)
                            .frame(width: 14, height: 14)
                        Text("Picker")
                            .font(TrackHitTypography.ui(size: 12, weight: .bold))
                    }
                    .foregroundStyle(palette.textColor)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 34)
                    .background(Capsule().fill(palette.surface2Color))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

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
                                .frame(width: 30, height: 30)
                                .overlay(
                                    Circle()
                                        .strokeBorder(selected ? palette.textColor : Color.clear, lineWidth: 2.5)
                                        .padding(-4)
                                )
                                .frame(width: 40, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(title) \(swatch.label)")
                    }
                }
                .padding(.vertical, 6)
            }
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .scrollIndicators(.hidden)
            .padding(.horizontal, -16)
        }
    }

    private func legalRow(title: String, icon: String, path: String, palette: ResolvedPalette) -> some View {
        Button {
            HapticEngine.light()
            if let url = URL(string: legalBase + path) {
                openURL(url)
            }
        } label: {
            HStack {
                Label(title, systemImage: icon)
                    .font(TrackHitTypography.ui(size: 15, weight: .semibold))
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.caption.bold())
                    .foregroundStyle(palette.textSubtleColor)
            }
            .foregroundStyle(palette.textColor)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
