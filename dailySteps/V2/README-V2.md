# The Daily Steps v2: round 1

This folder holds the new v2 code. Nothing in v1 was changed, and v2 is not wired into the app yet, so the app still launches into v1.

Because `dailySteps/` is a synchronized folder in Xcode, these files join the **dailySteps** target automatically, fonts included.

## What's here

| Folder | What it holds |
| --- | --- |
| `App/` | `RootTabView.swift`: the v2 shell, paper-drop animation, 4-tab bar, placeholders |
| `Views/` | One subfolder per section, starting in round 2 |
| `ViewModels/` | One view model per screen, starting in round 2 |
| `Services/` | `DataContracts.swift` (the protocols you implement + `AppModel`), `SoundService.swift` (sounds and haptics), `Mocks/MockData.swift` (fake data with the mockup's numbers) |
| `Models/` | `Models.swift`: DaySummary, GoalChangeRecord, WorkoutKind, WorkoutEntry |
| `DesignSystem/` | `Paper.swift` (colors, fonts, spacing, font registration), `Components.swift` (masthead, dateline, rules, kicker, section header, type-column progress, stamp, button styles), `PipView.swift` (Pip, drawn in code), `DesignGallery.swift` |
| `Resources/Fonts/` | UnifrakturMaguntia, Fraunces, Nunito, Patrick Hand (SIL Open Font License) |

## How to try it

1. Open the project in Xcode and build (⌘B).
2. Open `DesignSystem/DesignGallery.swift` and show the canvas (⌥⌘↩). Check the fonts and colors.
3. Open `App/RootTabView.swift` and look at the **v2 app** preview. Tap the tabs.
4. To hear the sounds and feel the haptics, run on your iPhone with a temporary change in `dailyStepsApp.swift`: replace `HomeView()…` with `V2RootView()`. Undo it afterwards.

Send me any build errors (copy the error text) and screenshots of the gallery and the app preview.

## Your side: the data hooks

`Services/DataContracts.swift` defines four protocols. Each is backed by a fake today. When you build the real ones, pass them into `AppModel(...)` instead of `.preview()`.

| Protocol | Wraps | Notes |
| --- | --- | --- |
| `StepDataProviding` | `HealthManager` | `todaySteps` live; `recentDays(count:)` with steps, flights, late-night steps, longest still stretch |
| `GoalStoring` | App Group `stepGoal` + a Core Data `GoalChange` entity | Rest days as weekdays (1 = Sunday). Import the old `graceDays` and the `UserDefaults` goal history once |
| `ProfileStoring` | App Group username and `hasCompletedOnboarding` | Plus `lastSeenWhatsNewVersion` for the update welcome |
| `WorkoutStoring` | HealthKit `HKWorkout` | Read the last N days; write a new workout |

Make each real class `@Observable` and update its properties on the main actor.
