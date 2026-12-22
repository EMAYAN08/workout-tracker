import XCTest

final class TrackHitSnapshotUITests: XCTestCase {

    override func setUpWithError() throws {
        // Keep running so all reachable screens still produce screenshots on CI even if a single lookup changes.
        continueAfterFailure = true
    }

    // MARK: - Screenshot & Element Helpers

    private func capture(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func settle(_ seconds: TimeInterval = 1.0) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func findElement(
        in app: XCUIApplication,
        identifier: String,
        fallbackLabels: [String] = [],
        timeout: TimeInterval = 10
    ) -> XCUIElement {
        let button = app.buttons[identifier].firstMatch
        if button.waitForExistence(timeout: min(timeout, 4)) {
            return button
        }

        let anyById = app.descendants(matching: .any)[identifier].firstMatch
        if anyById.waitForExistence(timeout: max(1, timeout - 4)) {
            return anyById
        }

        for label in fallbackLabels {
            let byButtonLabel = app.buttons[label].firstMatch
            if byButtonLabel.waitForExistence(timeout: 1.5) {
                return byButtonLabel
            }
            let byTabLabel = app.tabBars.buttons[label].firstMatch
            if byTabLabel.waitForExistence(timeout: 0.5) {
                return byTabLabel
            }
            let byAnyLabel = app.descendants(matching: .any)[label].firstMatch
            if byAnyLabel.waitForExistence(timeout: 0.5) {
                return byAnyLabel
            }
        }

        return anyById
    }

    private func tapTab(
        in app: XCUIApplication,
        identifier: String,
        fallbackLabels: [String],
        timeout: TimeInterval = 8
    ) -> Bool {
        let byIdTab = app.tabBars.buttons[identifier].firstMatch
        if byIdTab.waitForExistence(timeout: 3) {
            byIdTab.tap()
            return true
        }

        for label in fallbackLabels {
            let tabButton = app.tabBars.buttons[label].firstMatch
            if tabButton.waitForExistence(timeout: 2) {
                tabButton.tap()
                return true
            }
        }

        let fallback = findElement(
            in: app,
            identifier: identifier,
            fallbackLabels: fallbackLabels,
            timeout: max(1, timeout - 3)
        )
        if fallback.exists {
            fallback.tap()
            return true
        }
        return false
    }

    private func launchDemoApp(darkMode: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-UITesting",
            "-DemoMode",
            darkMode ? "-DarkMode" : "-LightMode",
        ]
        app.launch()
        return app
    }

    /// Launches the first populated demo routine (Push Day) — never falls back to an empty workout.
    private func startFirstDemoRoutine(in app: XCUIApplication) -> Bool {
        let mockPlay = app.buttons["routines.play.mock_r_0"].firstMatch
        if mockPlay.waitForExistence(timeout: 4) {
            mockPlay.tap()
            return true
        }

        let startPushDay = app.buttons["Start Push Day"].firstMatch
        if startPushDay.waitForExistence(timeout: 3) {
            startPushDay.tap()
            return true
        }

        let anyPlayById = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "routines.play.")
        ).firstMatch
        if anyPlayById.waitForExistence(timeout: 2) {
            anyPlayById.tap()
            return true
        }

        let anyStartRoutine = app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH %@ AND NOT (label CONTAINS[c] %@)", "Start ", "Empty")
        ).firstMatch
        if anyStartRoutine.waitForExistence(timeout: 2) {
            anyStartRoutine.tap()
            return true
        }

        XCTFail("Could not locate a populated demo routine Play button (routines.play.mock_r_0 / 'Start Push Day' / 'Start <Routine>').")
        return false
    }

    private func openAndCaptureTactileDial(
        in app: XCUIApplication,
        weightCell: XCUIElement,
        weightScreenshotName: String,
        repsScreenshotName: String? = nil
    ) {
        guard weightCell.exists else {
            XCTFail("Cannot open Tactile Plate Dial: workout.set.weight.0.0 missing (\(weightScreenshotName))")
            return
        }
        weightCell.tap()

        let dialSheet = findElement(in: app, identifier: "dial.sheet", timeout: 6)
        let dialDone = findElement(in: app, identifier: "dial.done", fallbackLabels: ["Done"], timeout: 6)
        XCTAssertTrue(dialSheet.exists || dialDone.exists, "Expected Tactile Vernier Plate Dial sheet (\(weightScreenshotName))")

        let plusFive = app.buttons["dial.delta.+5"].firstMatch
        let plusTwoHalf = app.buttons["dial.delta.+2.5"].firstMatch
        if plusFive.waitForExistence(timeout: 3) {
            plusFive.tap()
        } else if plusTwoHalf.waitForExistence(timeout: 2) {
            plusTwoHalf.tap()
        } else {
            XCTFail("Expected plate delta chip dial.delta.+5 (or +2.5) in Tactile Plate Dial (\(weightScreenshotName))")
        }

        settle(0.8)
        capture(weightScreenshotName)

        if let repsShot = repsScreenshotName {
            let repsTab = findElement(in: app, identifier: "dial.field.reps", fallbackLabels: ["REPS"], timeout: 4)
            XCTAssertTrue(repsTab.exists, "Expected dial.field.reps switcher pill")
            if repsTab.exists {
                repsTab.tap()
                settle(0.5)
                let plusOne = app.buttons["dial.delta.+1"].firstMatch
                XCTAssertTrue(plusOne.waitForExistence(timeout: 3), "Expected dial.delta.+1 in REPS mode")
                if plusOne.exists {
                    plusOne.tap()
                }
                settle(0.6)
                capture(repsShot)
            }
        }

        if dialDone.exists {
            dialDone.tap()
        }
        settle(0.8)
    }

    private func findDashboardScroll(in app: XCUIApplication) -> XCUIElement {
        let scrollById = app.scrollViews["dashboard.scroll"].firstMatch
        if scrollById.waitForExistence(timeout: 6) {
            return scrollById
        }
        let anyById = app.descendants(matching: .any)["dashboard.scroll"].firstMatch
        if anyById.exists {
            return anyById
        }
        return app.scrollViews.firstMatch
    }

    private func openHistoryAndDetail(in app: XCUIApplication, dashboardScroll: XCUIElement, suffix: String) {
        if dashboardScroll.exists {
            for _ in 0..<3 {
                let candidate = app.buttons["dashboard.historyButton"].firstMatch
                if candidate.exists && candidate.isHittable { break }
                dashboardScroll.swipeDown()
                settle(0.4)
            }
        }

        var historyButton = findElement(
            in: app,
            identifier: "dashboard.historyButton",
            fallbackLabels: ["History", "View History", "Calendar"],
            timeout: 5
        )
        if !(historyButton.exists && historyButton.isHittable) {
            _ = tapTab(in: app, identifier: "tab.profile", fallbackLabels: ["Profile", "Dashboard"])
            settle(0.8)
            historyButton = findElement(
                in: app,
                identifier: "dashboard.historyButton",
                fallbackLabels: ["History", "View History", "Calendar"],
                timeout: 5
            )
        }

        XCTAssertTrue(historyButton.exists, "Expected dashboard.historyButton (\(suffix))")
        guard historyButton.exists else { return }

        historyButton.tap()
        settle(1.2)
        capture("10_history_calendar_\(suffix)")

        let detailPredicate = NSPredicate(format: "label CONTAINS[c] %@", "Open workout details")
        let loggedDayButton = app.buttons.matching(detailPredicate).firstMatch
        let loggedDayAny = app.descendants(matching: .any).matching(detailPredicate).firstMatch
        if loggedDayButton.waitForExistence(timeout: 6) {
            loggedDayButton.tap()
            settle(1.0)
            capture("11_workout_detail_\(suffix)")
        } else if loggedDayAny.waitForExistence(timeout: 3) {
            loggedDayAny.tap()
            settle(1.0)
            capture("11_workout_detail_\(suffix)")
        } else {
            XCTFail("Expected a logged day cell with 'Open workout details' in its accessibility label (\(suffix))")
        }

        // CalendarView and WorkoutDetailView hide the tab bar; pop back so subsequent tab switches succeed.
        popBackToTabBar(in: app)
    }

    private func popBackToTabBar(in app: XCUIApplication) {
        let isTabBarReachable: () -> Bool = {
            let settingsById = app.tabBars.buttons["tab.settings"].firstMatch
            let settingsByLabel = app.tabBars.buttons["Settings"].firstMatch
            let routinesById = app.tabBars.buttons["tab.routines"].firstMatch
            let routinesByLabel = app.tabBars.buttons["Routines"].firstMatch
            return (settingsById.exists && settingsById.isHittable)
                || (settingsByLabel.exists && settingsByLabel.isHittable)
                || (routinesById.exists && routinesById.isHittable)
                || (routinesByLabel.exists && routinesByLabel.isHittable)
        }

        for _ in 0..<3 {
            if isTabBarReachable() {
                return
            }
            let explicitBack = app.navigationBars.buttons["Back"].firstMatch
            let nonShareBack = app.navigationBars.buttons.matching(
                NSPredicate(format: "identifier != %@", "workoutDetail.share")
            ).firstMatch
            if explicitBack.waitForExistence(timeout: 2) && explicitBack.isHittable {
                explicitBack.tap()
                settle(0.8)
            } else if nonShareBack.waitForExistence(timeout: 1) && nonShareBack.isHittable {
                nonShareBack.tap()
                settle(0.8)
            } else {
                // Fallback edge swipe if nav bar button isn't exposed as hittable
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5))
                    .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)))
                settle(0.8)
            }
        }
    }

    private func captureSettingsAndFeedback(in app: XCUIApplication, suffix: String) {
        XCTAssertTrue(
            tapTab(in: app, identifier: "tab.settings", fallbackLabels: ["Settings"]),
            "Expected Settings tab (\(suffix))"
        )
        settle(1.0)
        capture("12_settings_\(suffix)")

        let settingsScroll = app.scrollViews["settings.scroll"].firstMatch.waitForExistence(timeout: 4)
            ? app.scrollViews["settings.scroll"].firstMatch
            : app.scrollViews.firstMatch

        for _ in 0..<3 {
            let repClink = app.buttons["settings.testRepClink"].firstMatch
            if repClink.exists && repClink.isHittable { break }
            if settingsScroll.exists {
                settingsScroll.swipeUp()
            } else {
                app.swipeUp()
            }
            settle(0.6)
        }

        let soundToggle = findElement(in: app, identifier: "settings.plateSoundToggle", timeout: 4)
        let hapticsToggle = findElement(in: app, identifier: "settings.hapticsToggle", timeout: 4)
        let plateClink = findElement(in: app, identifier: "settings.testPlateClink", fallbackLabels: ["Test Plate Clink"], timeout: 4)
        let repClink = findElement(in: app, identifier: "settings.testRepClink", fallbackLabels: ["Test Rep Click", "Test Rep Clink"], timeout: 4)
        XCTAssertTrue(soundToggle.exists, "Expected settings.plateSoundToggle (\(suffix))")
        XCTAssertTrue(hapticsToggle.exists, "Expected settings.hapticsToggle (\(suffix))")
        XCTAssertTrue(plateClink.exists, "Expected settings.testPlateClink (\(suffix))")
        XCTAssertTrue(repClink.exists, "Expected settings.testRepClink (\(suffix))")

        if plateClink.exists && plateClink.isHittable {
            plateClink.tap()
            settle(0.3)
        }
        if repClink.exists && repClink.isHittable {
            repClink.tap()
            settle(0.3)
        }

        settle(0.4)
        capture("12b_settings_feedback_\(suffix)")
    }

    // MARK: - Tests

    func testDarkModeFullFlowScreenshots() {
        let app = launchDemoApp(darkMode: true)

        // 01: Routines
        let startEmpty = findElement(
            in: app,
            identifier: "routines.startEmpty",
            fallbackLabels: ["Start Empty Workout", "Start Empty"],
            timeout: 12
        )
        XCTAssertTrue(startEmpty.exists, "Expected routines.startEmpty on launch")
        settle(1.0)
        capture("01_routines_dark")

        // 02: Routine Builder (inline circular glass + button in custom header row)
        let addRoutine = findElement(
            in: app,
            identifier: "routines.addButton",
            fallbackLabels: ["Create routine", "Add Routine", "New Routine", "Add"],
            timeout: 6
        )
        XCTAssertTrue(addRoutine.exists, "Expected routines.addButton")
        if addRoutine.exists {
            addRoutine.tap()
            let nameField = findElement(
                in: app,
                identifier: "routineBuilder.nameField",
                fallbackLabels: ["Routine Name"],
                timeout: 8
            )
            let fieldExists = nameField.exists || app.textFields.firstMatch.waitForExistence(timeout: 3)
            XCTAssertTrue(fieldExists, "Expected routineBuilder.nameField in Routine Builder")
            settle(1.0)
            capture("02_routine_builder_dark")

            let cancel = findElement(
                in: app,
                identifier: "routineBuilder.cancel",
                fallbackLabels: ["Cancel", "Close"],
                timeout: 6
            )
            if cancel.exists {
                cancel.tap()
            }
            settle(0.8)
        }

        // 03: Active Workout (populated Push Day routine — immediate load)
        XCTAssertTrue(startFirstDemoRoutine(in: app), "Expected to start populated Push Day routine")
        let finishButton = findElement(
            in: app,
            identifier: "activeWorkout.finish",
            fallbackLabels: ["Finish", "Finish Workout"],
            timeout: 10
        )
        XCTAssertTrue(finishButton.exists, "Expected activeWorkout.finish in Active Workout")

        let firstWeight = findElement(
            in: app,
            identifier: "workout.set.weight.0.0",
            timeout: 8
        )
        XCTAssertTrue(firstWeight.exists, "Expected populated Push Day set row (workout.set.weight.0.0)")
        settle(1.0)
        capture("03_active_workout_dark")

        // 04 & 04b: Tactile Vernier Plate Dial (Weight +5, then switch to REPS +1)
        openAndCaptureTactileDial(
            in: app,
            weightCell: firstWeight,
            weightScreenshotName: "04_tactile_dial_dark",
            repsScreenshotName: "04b_tactile_dial_reps_dark"
        )

        // 03b: Active Workout — Live Red IN SET HUD
        let hudStart = findElement(
            in: app,
            identifier: "workout.hud.startSet",
            fallbackLabels: ["Start Set 1", "Start set 1"],
            timeout: 6
        )
        if hudStart.exists {
            hudStart.tap()
            let inSetComplete = app.buttons["workout.hud.completeSet"].firstMatch
            let inSetCancel = app.buttons["workout.hud.cancelSet"].firstMatch
            let enteredInSet = inSetComplete.waitForExistence(timeout: 4) || inSetCancel.waitForExistence(timeout: 2)
            XCTAssertTrue(enteredInSet, "Expected live IN SET HUD (workout.hud.completeSet / workout.hud.cancelSet)")
            settle(0.8)
            capture("03b_active_workout_inset_dark")
        } else {
            print("Note: workout.hud.startSet not found; skipping 03b_active_workout_inset_dark.")
        }

        // 03c: Active Workout — Frosted Rest HUD (-15s / +15s / Skip)
        let hudComplete = findElement(
            in: app,
            identifier: "workout.hud.completeSet",
            fallbackLabels: ["Complete set 1", "Complete"],
            timeout: 4
        )
        let setCompleteFallback = hudComplete.exists
            ? hudComplete
            : findElement(in: app, identifier: "workout.set.complete.0.0", fallbackLabels: ["Complete set 1"], timeout: 5)
        if setCompleteFallback.exists {
            setCompleteFallback.tap()
            settle(1.0)

            // If completing Set 1 triggers PR Celebration, capture & dismiss it before resting shot.
            let prBanner = app.staticTexts["NEW PERSONAL RECORD"].firstMatch
            if prBanner.waitForExistence(timeout: 1.5) {
                capture("03d_pr_celebration_dark")
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
                settle(0.6)
            }

            let skipRest = app.buttons["workout.rest.skip"].firstMatch
            let minus15 = app.buttons["workout.rest.minus15"].firstMatch
            let plus15 = app.buttons["workout.rest.plus15"].firstMatch
            XCTAssertTrue(skipRest.waitForExistence(timeout: 5), "Expected workout.rest.skip on frosted Rest HUD")
            XCTAssertTrue(minus15.exists, "Expected workout.rest.minus15 on frosted Rest HUD")
            XCTAssertTrue(plus15.exists, "Expected workout.rest.plus15 on frosted Rest HUD")
            settle(0.8)
            capture("03c_active_workout_resting_dark")
        } else {
            print("Note: neither workout.hud.completeSet nor workout.set.complete.0.0 found; skipping 03c_active_workout_resting_dark.")
        }

        // 05: Mini Workout Docked
        let minimize = findElement(
            in: app,
            identifier: "activeWorkout.minimize",
            fallbackLabels: ["Minimize workout", "Minimize", "Collapse"],
            timeout: 6
        )
        XCTAssertTrue(minimize.exists, "Expected activeWorkout.minimize button")
        if minimize.exists {
            minimize.tap()
            let miniPill = findElement(
                in: app,
                identifier: "miniWorkout.pill",
                timeout: 8
            )
            XCTAssertTrue(miniPill.exists, "Expected miniWorkout.pill when minimized")
            settle(1.0)
            capture("05_mini_workout_docked_dark")

            if miniPill.exists {
                miniPill.tap()
                settle(0.8)
            }
        }

        // 06: Workout Summary
        let finishAgain = findElement(
            in: app,
            identifier: "activeWorkout.finish",
            fallbackLabels: ["Finish", "Finish Workout"],
            timeout: 8
        )
        if finishAgain.exists {
            finishAgain.tap()
            let summaryDone = findElement(
                in: app,
                identifier: "summary.done",
                fallbackLabels: ["Done"],
                timeout: 6
            )
            if !summaryDone.exists {
                let alert = app.alerts.firstMatch
                if alert.waitForExistence(timeout: 2) {
                    for label in ["Finish", "Finish Workout", "Save", "End Workout", "Confirm", "OK"] {
                        let btn = alert.buttons[label].firstMatch
                        if btn.exists {
                            btn.tap()
                            break
                        }
                    }
                }
            }
            let summaryDoneConfirmed = findElement(
                in: app,
                identifier: "summary.done",
                fallbackLabels: ["Done"],
                timeout: 8
            )
            XCTAssertTrue(summaryDoneConfirmed.exists, "Expected summary.done on Workout Summary")
            settle(1.0)
            capture("06_workout_summary_dark")

            if summaryDoneConfirmed.exists {
                summaryDoneConfirmed.tap()
                settle(0.8)
            }
        }

        // 07: Exercises (inline circular glass + button in custom header row)
        XCTAssertTrue(
            tapTab(in: app, identifier: "tab.exercises", fallbackLabels: ["Exercises"]),
            "Expected Exercises tab"
        )
        let addExercise = findElement(
            in: app,
            identifier: "exercises.addButton",
            fallbackLabels: ["Add custom exercise", "Add Exercise", "New Exercise", "Add"],
            timeout: 8
        )
        XCTAssertTrue(addExercise.exists, "Expected exercises.addButton")
        settle(1.0)
        capture("07_exercises_dark")

        // 08: Profile Dashboard (editorial VioletSans header & compact 4-month Consistency Map)
        XCTAssertTrue(
            tapTab(in: app, identifier: "tab.profile", fallbackLabels: ["Profile", "Dashboard"]),
            "Expected Profile tab"
        )
        let dashboardScroll = findDashboardScroll(in: app)
        settle(1.8)
        capture("08_profile_dashboard_dark")

        // 08b: Profile Info Popover (untruncated description on opaque background)
        let infoButton = findElement(
            in: app,
            identifier: "sectionInfo.button.consistency",
            fallbackLabels: ["About Consistency"],
            timeout: 5
        )
        XCTAssertTrue(infoButton.exists, "Expected sectionInfo.button.consistency")
        if infoButton.exists {
            infoButton.tap()
            let popover = app.descendants(matching: .any)["sectionInfo.popover"].firstMatch
            let textMatch = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "penalizing")).firstMatch
            let popoverShown = popover.waitForExistence(timeout: 4) || textMatch.waitForExistence(timeout: 2)
            XCTAssertTrue(popoverShown, "Expected Consistency info popover with untruncated description")
            settle(0.6)
            capture("08b_profile_info_popover_dark")

            // Dismiss popover cleanly by tapping outside
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.82)).tap()
            settle(0.6)
        }

        // 09 & 09b: Strength Radar -> Unified Progression -> Workout Duration
        if dashboardScroll.exists {
            dashboardScroll.swipeUp()
        } else {
            app.swipeUp()
        }
        settle(1.2)
        capture("09_profile_charts_dark")

        if dashboardScroll.exists {
            dashboardScroll.swipeUp()
        } else {
            app.swipeUp()
        }
        settle(1.2)
        capture("09b_profile_duration_dark")

        // 10 & 11: History Calendar & Workout Detail (pops back to tab bar afterward)
        openHistoryAndDetail(in: app, dashboardScroll: dashboardScroll, suffix: "dark")

        // 12 & 12b: Settings & Workout Feedback section (taps both audio preview buttons)
        captureSettingsAndFeedback(in: app, suffix: "dark")
    }

    func testLightModeScreenshots() {
        let app = launchDemoApp(darkMode: false)

        // 01: Routines (Light)
        let startEmpty = findElement(
            in: app,
            identifier: "routines.startEmpty",
            fallbackLabels: ["Start Empty Workout", "Start Empty"],
            timeout: 12
        )
        XCTAssertTrue(startEmpty.exists, "Expected routines.startEmpty in Light Mode")
        settle(1.0)
        capture("01_routines_light")

        // 08: Profile Dashboard (Light)
        XCTAssertTrue(
            tapTab(in: app, identifier: "tab.profile", fallbackLabels: ["Profile", "Dashboard"]),
            "Expected Profile tab in Light Mode"
        )
        let dashboardScroll = findDashboardScroll(in: app)
        settle(1.8)
        capture("08_profile_dashboard_light")

        // 10 & 11: History Calendar & Workout Detail (Light — pops back to tab bar afterward)
        openHistoryAndDetail(in: app, dashboardScroll: dashboardScroll, suffix: "light")

        // 12 & 12b: Settings & Workout Feedback section (Light)
        captureSettingsAndFeedback(in: app, suffix: "light")

        // 03 & 04: Active Workout & Tactile Plate Dial (Light, populated Push Day)
        XCTAssertTrue(
            tapTab(in: app, identifier: "tab.routines", fallbackLabels: ["Routines", "Workouts", "Train"]),
            "Expected Routines tab in Light Mode"
        )
        settle(0.8)
        XCTAssertTrue(startFirstDemoRoutine(in: app), "Expected to launch populated Push Day routine in Light Mode")
        let finishButton = findElement(
            in: app,
            identifier: "activeWorkout.finish",
            fallbackLabels: ["Finish", "Finish Workout"],
            timeout: 10
        )
        XCTAssertTrue(finishButton.exists, "Expected activeWorkout.finish in Light Mode")
        let firstWeight = findElement(
            in: app,
            identifier: "workout.set.weight.0.0",
            timeout: 8
        )
        XCTAssertTrue(firstWeight.exists, "Expected populated Push Day set row (workout.set.weight.0.0) in Light Mode")
        settle(1.0)
        capture("03_active_workout_light")

        openAndCaptureTactileDial(in: app, weightCell: firstWeight, weightScreenshotName: "04_tactile_dial_light")
    }
}
