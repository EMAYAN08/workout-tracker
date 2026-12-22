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

    private func startFirstDemoRoutine(in app: XCUIApplication) -> Bool {
        let mockPlay = app.buttons["routines.play.mock_r_0"].firstMatch
        if mockPlay.waitForExistence(timeout: 4) {
            mockPlay.tap()
            return true
        }

        let anyMockPlay = app.descendants(matching: .any)["routines.play.mock_r_0"].firstMatch
        if anyMockPlay.waitForExistence(timeout: 2) {
            anyMockPlay.tap()
            return true
        }

        let playPredicate = NSPredicate(format: "identifier BEGINSWITH %@", "routines.play.")
        let firstPlay = app.buttons.matching(playPredicate).firstMatch
        if firstPlay.waitForExistence(timeout: 2) {
            firstPlay.tap()
            return true
        }

        let startEmpty = findElement(
            in: app,
            identifier: "routines.startEmpty",
            fallbackLabels: ["Start Empty Workout", "Start Empty"],
            timeout: 4
        )
        if startEmpty.exists {
            startEmpty.tap()
            return true
        }
        return false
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

        // 02: Routine Builder
        let addRoutine = findElement(
            in: app,
            identifier: "routines.addButton",
            fallbackLabels: ["Add Routine", "New Routine", "Add"],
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

        // 03: Active Workout (populated from demo routine)
        XCTAssertTrue(startFirstDemoRoutine(in: app), "Expected to start demo routine or empty workout")
        let finishButton = findElement(
            in: app,
            identifier: "activeWorkout.finish",
            fallbackLabels: ["Finish", "Finish Workout"],
            timeout: 10
        )
        XCTAssertTrue(finishButton.exists, "Expected activeWorkout.finish in Active Workout")
        settle(1.0)
        capture("03_active_workout_dark")

        // 04: Custom Numpad
        let weightCell = findElement(
            in: app,
            identifier: "activeWorkout.weight.0.0",
            timeout: 6
        )
        if weightCell.exists {
            weightCell.tap()
            let numpadOverlay = findElement(
                in: app,
                identifier: "numpad.overlay",
                timeout: 6
            )
            let dismissKey = findElement(
                in: app,
                identifier: "numpad.key.dismiss",
                fallbackLabels: ["Done", "Dismiss", "Hide"],
                timeout: 6
            )
            XCTAssertTrue(numpadOverlay.exists || dismissKey.exists, "Expected custom numpad overlay")
            settle(0.8)
            capture("04_custom_numpad_dark")

            if dismissKey.exists {
                dismissKey.tap()
            }
            settle(0.8)
        }

        // 05: Mini Workout Docked
        let minimize = findElement(
            in: app,
            identifier: "activeWorkout.minimize",
            fallbackLabels: ["Minimize", "Collapse"],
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

        // 07: Exercises
        XCTAssertTrue(
            tapTab(in: app, identifier: "tab.exercises", fallbackLabels: ["Exercises"]),
            "Expected Exercises tab"
        )
        let addExercise = findElement(
            in: app,
            identifier: "exercises.addButton",
            fallbackLabels: ["Add Exercise", "New Exercise", "Add"],
            timeout: 8
        )
        XCTAssertTrue(addExercise.exists, "Expected exercises.addButton")
        settle(1.0)
        capture("07_exercises_dark")

        // 08: Profile Dashboard
        XCTAssertTrue(
            tapTab(in: app, identifier: "tab.profile", fallbackLabels: ["Profile", "Dashboard"]),
            "Expected Profile tab"
        )
        let dashboardScroll = app.scrollViews["dashboard.scroll"].firstMatch.waitForExistence(timeout: 6)
            ? app.scrollViews["dashboard.scroll"].firstMatch
            : (app.descendants(matching: .any)["dashboard.scroll"].firstMatch.exists
                ? app.descendants(matching: .any)["dashboard.scroll"].firstMatch
                : app.scrollViews.firstMatch)
        settle(1.8)
        capture("08_profile_dashboard_dark")

        // 09 & 09b: Profile Charts & Duration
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

        // 10: History Calendar
        // Scroll back to top (and tap Profile tab as a fast scroll-to-top fallback)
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
            timeout: 4
        )
        if !(historyButton.exists && historyButton.isHittable) {
            _ = tapTab(in: app, identifier: "tab.profile", fallbackLabels: ["Profile", "Dashboard"])
            settle(0.8)
            historyButton = findElement(
                in: app,
                identifier: "dashboard.historyButton",
                fallbackLabels: ["History", "View History", "Calendar"],
                timeout: 4
            )
        }
        XCTAssertTrue(historyButton.exists, "Expected dashboard.historyButton")
        if historyButton.exists {
            historyButton.tap()
            settle(1.2)
            capture("10_history_calendar_dark")

            // 11: Workout Detail from a logged day cell
            let detailPredicate = NSPredicate(format: "label CONTAINS[c] %@", "Open workout details")
            let loggedDayButton = app.buttons.matching(detailPredicate).firstMatch
            let loggedDayAny = app.descendants(matching: .any).matching(detailPredicate).firstMatch
            if loggedDayButton.waitForExistence(timeout: 6) {
                loggedDayButton.tap()
                settle(1.0)
                capture("11_workout_detail_dark")
            } else if loggedDayAny.waitForExistence(timeout: 3) {
                loggedDayAny.tap()
                settle(1.0)
                capture("11_workout_detail_dark")
            } else {
                XCTFail("Expected a logged day cell with 'Open workout details' in its accessibility label")
            }
        }

        // 12: Settings
        XCTAssertTrue(
            tapTab(in: app, identifier: "tab.settings", fallbackLabels: ["Settings"]),
            "Expected Settings tab"
        )
        settle(1.0)
        capture("12_settings_dark")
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
        settle(1.8)
        capture("08_profile_dashboard_light")

        // 12: Settings (Light)
        XCTAssertTrue(
            tapTab(in: app, identifier: "tab.settings", fallbackLabels: ["Settings"]),
            "Expected Settings tab in Light Mode"
        )
        settle(1.0)
        capture("12_settings_light")

        // 03: Active Workout (Light)
        XCTAssertTrue(
            tapTab(in: app, identifier: "tab.routines", fallbackLabels: ["Routines", "Workouts", "Train"]),
            "Expected Routines tab in Light Mode"
        )
        settle(0.8)
        XCTAssertTrue(startFirstDemoRoutine(in: app), "Expected to launch demo routine in Light Mode")
        let finishButton = findElement(
            in: app,
            identifier: "activeWorkout.finish",
            fallbackLabels: ["Finish", "Finish Workout"],
            timeout: 10
        )
        XCTAssertTrue(finishButton.exists, "Expected activeWorkout.finish in Light Mode")
        settle(1.0)
        capture("03_active_workout_light")
    }
}
