# Implementation plan: Power Management

As of 08 Dec 2026 · Target: the next feature release after Barforge 1.1.0 (Swift 6.2, macOS 26)

> **Status (08 Dec 2026):** M0 to M6 are done on the branch `claude/power-management-feature-999c16`.
> - M0: the shared SQLite wrapper, the catalog entry, the Settings page with the recording switch, strings in all
>   15 languages and the `power-management` test suite.
> - M1: the live blocker list in the menu panel with a summary line, "Show all" for short tasks and normal behavior,
>   and "Quit" for regular apps. The classification was checked against the live data of a Mac with `caffeinate -i`
>   and audio playback; it matches the "sleep prevented by" list of `pmset -g`. Panel texts are English and German;
>   the other languages use English until M6.
> - M2: `PowerEventRecorder` writes sleep, wake, display sleep, lock and session switches, shutdown, the power source
>   and a heartbeat into `PowerHistoryStore` (`powerhistory.db`, owner-only, WAL); `PMTimeline` turns the events into
>   the state and power lanes. Deviations from the plan, all deliberate:
>   - No `IORegisterForSystemPower`: `NSWorkspace` `willSleep` / `didWake` carry the same moments for the recorder,
>     and DarkWake, which only the IOKit messages would add, comes from the log in M3.
>   - The heartbeat is compacted: a heartbeat right after a heartbeat moves that row instead of adding one, so a
>     month costs a few thousand rows, not tens of thousands.
>   - A restart of the Mac is found with `kern.boottime`: the boot is written, and if the Mac was last seen awake an
>     inferred shutdown at that moment ends the awake time. `willPowerOff` also comes for a logout, so shutdowns
>     after the current boot are removed at launch, and a heartbeat after a shutdown ends the off time.
>   - The battery charge is written when it moved by 5 points, reached 100 % or the source changed.
>   - The decisions sit in `PMRecording` (pure, tested); the timeline is replayed from the latest anchor (`appStart`,
>     `appStop`, `boot`, `shutdown`) before the range asked for.
> - M3: `PMLogParser` reads `pmset -g log` (27,195 lines of a real week in 0.5 s, all but the trailing listing
>   understood), `PMMerge` keeps a moment seen by both sources once with the log's reason, and
>   `PowerHistoryStore.importLog` stores events and assertion spans. `PowerLogImporter` runs 20 s after the recording
>   starts, 2 min after a full wake and at least daily (checked with the heartbeat), never on battery below 10 %; the
>   `pmset` run sits on its own queue so the recorder's rows do not wait. A real import put the last 7 days into the
>   database at once (171 spans, 150 events). Settings show a note when the format could not be read. Deviations and
>   findings, all deliberate:
>   - Incremental by replacement: everything from the last imported line on is deleted and rebuilt. Every span can be
>     rebuilt from the log (a closing line carries the duration), so no row is matched by hand.
>   - `PID … Summary` lines list, every 15 minutes while awake, the assertions held **in that interval** with their
>     age, not only those still held. A span known only from summaries ends at its last report when it is missing from
>     the latest round.
>   - Assertions without a name exist (`runningboardd`); they are read with an empty name.
>   - Spans are kept only for types that keep the Mac or its display awake, from **60 s** (not 30 s: the address
>     book holds one for exactly 30 s every hour), and spans of one holder that overlap or nearly touch become one
>     (audio opens one assertion per playback context). About 170 spans a week remain.
>   - The log lets the state lane know the display and sleep without a heartbeat: only the recorder's own silence
>     makes a stretch unknown. Spans still open from before the current boot end at the boot.
>   - Not used yet: `Summary-` lines (the "Blocked" lane, M5) and `Wake Requests` (the inspector, M5).
>   - Not verified: the `Start`, `Shutdown` and `Restart` lines, as no restart happened within the log window. They
>     count as unknown lines; restarts come from `kern.boottime` (M2).
> - M4: `PowerTimelineStrip` in the panel section shows the last 24 hours as the state lane (height and color per
>   state, hatching for "locked" and "no data") above a thin "Sleep blocked" lane, with hour marks at 0, 6, 12 and
>   18 o'clock, the time asleep, a legend of the states shown, and on hover the state, its times and its length. The
>   layout is pure (`PMStrip`, tested). It reads the history when the panel opens, every minute while it is shown and
>   after each log import, so it is current after sleep and wake without a relaunch. Rendered offscreen from the real
>   log in light and dark mode, English and German. Deviations:
>   - The "Sleep blocked" lane is the union of the stored assertion spans that prevent sleep, not the `Summary-`
>     lines: it needs no second source and matches the spans the window will list.
>   - A click does not open the window yet: the window comes with M5 (done there).
> - M5: the Power History window (`PowerHistoryWindowController`, Dock icon while open) with a day view in Swift
>   Charts (state, power source and "Sleep blocked" lanes, hover caption, click to select, the selection highlighted,
>   a VoiceOver label and value per interval), a week view with seven rows from 0 to 24 h and each day's DarkWakes and
>   time asleep beside it (a click opens that day at that time), navigation across 30 days, the "Show DarkWake"
>   filter, totals per day and week (time per state, DarkWakes, wakes, the most frequent wake reasons) and the
>   inspector: the reasons the interval began and ended, then "Why didn't it sleep?" with the sleep-preventing
>   assertions sorted by how long they overlapped, then those that only kept the display on. Entry points: a button
>   in the panel strip's header, a click on the strip (opens the window at that moment), "Show History…" and
>   "Clear History…" (with a confirmation) in Settings; uninstalling the feature closes the window. The logic is pure
>   (`PMHistory`, tested). Rendered offscreen from a real week in light and dark mode, English and German.
>   Deviations:
>   - The controls sit in the window's own header, not in an `NSToolbar`: the content is one view, and a segmented
>     picker with arrows reads better there than in a toolbar of a window without a document.
>   - The 30 days are read at once (a few thousand rows) and day, week, totals and inspector are cut from them, so
>     navigating never waits for the database. The window reads again every minute and after each import.
>   - Wake reasons are grouped by their first two words without register values (`smc.sysState.Wake wifibt`), as
>     the rest differs from wake to wake.
>   - `Wake Requests` lines are still not used: the inspector names the reasons from the `Wake` / `DarkWake` /
>     `Sleep` lines at the edges of the interval, which already say what woke the Mac.
>   - Swift Charts puts the names of categorical lanes at the edge of the lane, not its middle; the window keeps the
>     axis room and draws the names itself at the middle (`PowerHistoryLaneLabels`).
> - M6: the panel and the window speak all 15 languages, one file per language
>   (`PowerManagementStrings+<Language>.swift`, as Time Tracking does); the `power-management` suite checks every
>   language for its own texts, the placeholders of English, typographic apostrophes, the ellipsis character, no em
>   dash and each language's quotation marks. Rendered offscreen in Russian and Japanese. README ("Know what your Mac
>   is doing"), `CHANGELOG-BARFORGE.md` (`[Unreleased]`), `docs/PRIVACY.md` and `docs/TROUBLESHOOTING.md` describe the
>   feature. Decisions and open points:
>   - `isBeta` stays for this release: the feature has not been used by hand in the running app yet, and the log
>     format can change with a macOS update. The beta note in Settings now says exactly that, in all languages.
>   - The "Keep Awake" badge in the blocker list uses the Keep Awake feature's own name in each language (German
>     "Wachhalten").
>   - README images are still to be made by hand.
> - After M6, from the first hand check: the feature is called **Sleep & Wake** ("Ruhezustand & Aufwachen") and its
>   window **Sleep History**, as "Power Management" promised settings it does not change and sat next to Keep Awake and
>   the Energy settings. Only the visible names changed; `AppFeature.powerManagement`, the files, the defaults keys and
>   the database keep their names, so nothing recorded is lost. The inspector also shows since when each assertion is
>   held and puts those held for more than a day first, and DarkWake is explained in tooltips.
> - Not yet checked by hand in the running app: the Feature Hub, the Settings page, the panel section with the strip,
>   the window with hover and clicks, a recorded day and the import (the reads, the import, the strip and the window
>   were checked in probes and offscreen renders).
> - Next: a hand check in the running app, README images, then dropping `isBeta` when it holds up.

## 1. Goal and scope

Barforge gets a new installable feature, **Power Management**. It answers two questions:

1. **When was the Mac in which state?** A chart covering the last 30 days shows when the Mac was active, when only the
   display was off and when it was locked. It also shows sleep, DarkWake (Power Nap and maintenance) and times when the
   Mac was off. On top of that it shows the power source and the periods in which something prevented sleep. For each
   wake it shows the reason, such as "HID Activity" or "Notification".
2. **What is preventing sleep right now?** A live list shows the processes and devices that block system sleep or
   display sleep. It explains why and records since when. Regular apps can be quit directly from the list.

**Not** part of the feature:

| Topic | Reason |
|---|---|
| Controlling sleep itself (keeping awake, closed-lid mode) | That is **Keep Awake**. Power Management only observes and links to it. |
| Power draw, battery and temperature | Shown by the **System Monitor** (Power section). |
| Quitting system processes or other users' processes | Too risky. That is what **Kill Process** (beta) is for. |
| Detecting whether the user is currently idle (HID idle time) | Barforge would have to poll constantly. See §10 "Later". |

## 2. Decisions

The maintainer decided E1 to E4 on 08 Dec 2026. The remaining items are proposals.

| # | Question | Decision or proposal | Rationale |
|---|---|---|---|
| E1 | **How far back the history goes** | **30 days.** Barforge records on its own and enriches the data from `pmset -g log` (hybrid). | The macOS log only reaches back about 7 days (§3). Only Barforge's own recording can keep more. |
| E2 | **Actions on blockers** | **Show and quit app.** Quitting is soft, via `NSRunningApplication.terminate()`, and only when `activationPolicy == .regular`. Never system processes, never Barforge itself, no SIGKILL, no administrator rights. | The app itself handles questions about unsaved documents. Harder interventions stay with Kill Process. |
| E3 | **Placement** | **Own feature** `AppFeature.powerManagement` in group `.energyDisplay`, `installedByDefault = false`, `isBeta = true` until M6 | Keep Awake intervenes, Power Management observes. Each links to the other. |
| E4 | **Presentation** | **Panel and window.** The panel shows a 24-hour strip and the blockers. A separate window shows day and week as a Gantt chart with details on hover. | The panel is too small for 30 days but enough for a quick look. |
| E5 | **Storage** | SQLite in `PrivateFileStore.containerURL/PowerManagement/powerhistory.db`, readable by the owner only. The wrapper from Time Tracking is reused (§4.3). | Events and intervals over 30 days do not fit in UserDefaults. CONTRIBUTING forbids recorded data in UserDefaults. |
| E6 | **Time model** | Timestamps are stored as UTC (`Date` or `Int64` milliseconds since 1970) and converted to the local time zone only for display. | Unlike Time Tracking there is no per-day arithmetic that daylight saving time would disturb. The chart should render clock changes and travel correctly. |
| E7 | **Refreshing the blockers** | Poll only while the panel section or the window is visible: every 2 s in the panel, every 5 s in the window. No polling in the background. | No Darwin notification reliably reports changes (§3). The blocker history comes from the log anyway. |
| E8 | **Charts** | In the panel a custom `Canvas` in the style of `Sparkline`. In the window **Swift Charts** (`BarMark(xStart:xEnd:y:)`). | Swift Charts is a system framework, so it is not an external dependency. This feature is the first in Barforge to use it. The panel stays lightweight. |
| E9 | **Permissions** | None. `permissions = []`. | All sources can be read without root and without TCC (§3). |
| E10 | **Naming** | Domain logic types carry the prefix `PM` (`PMEvent`, `PMInterval`, `PMBlocker` …). | Like `TT` in Time Tracking. |
| E11 | **Symbol** | `powersleep` for the catalog and the panel. Check in M0 that it exists on macOS 26, otherwise `moon.haze`. | Distinguishes it from Keep Awake (`moon.zzz.fill`). |

## 3. Findings on the data sources

Measured on 08 Dec 2026 on an Apple silicon Mac, macOS 27.2 (Darwin 27.2), process running without administrator
rights.

### 3.1 Live: blockers from processes

`IOPMCopyAssertionsByProcess()` (public, `IOKit/pwr_mgt/IOPMLib.h`) returns a list of dictionaries per PID. Barforge
already uses it in `KeepAwakeManager.lidSleepIsAllowed()`. Observed keys:

| Key | Meaning |
|---|---|
| `AssertType` | Type as the app created it, e.g. `NoIdleSleepAssertion` |
| `AssertionTrueType` | **The effective type**, e.g. `NoIdleSleepAssertion` (Electron) becomes `PreventUserIdleSystemSleep`. Always classify by this one. |
| `AssertName` | Name the app gave it ("Electron", "UIIntelligenceSupport" …) |
| `AssertPID`, `Process Name` | Process holding the assertion |
| **`AssertionOnBehalfOfPID`** | **The actual app** when a daemon acts on an app's behalf. Tested with `afplay`: `coreaudiod` holds the assertion, but `AssertionOnBehalfOfPID` names the PID of `afplay`. |
| `ResourcesUsed` | e.g. `["audio-out", "AppleUSBAudioEngine:…Studio Display XDR…"]` |
| `AssertStartWhen` | When the assertion was created. This gives "blocking since". |
| `TimeoutSeconds`, `AssertTimeoutTimeLeft`, `TimeoutAction` | Assertions that expire on their own, e.g. `UserIsActive` after 600 s |
| `AssertLevel` | 255 means active |

Typical entries at the time of measurement:
- `Siri AI` had held `PreventUserIdleSystemSleep` for 231 h ("UIIntelligenceSupport").
- `Claude` (Electron) had held `NoIdleSleepAssertion` for 33 h.
- `powerd` holds "Prevent sleep while display is on", which is normal behavior.
- `WindowServer` holds `UserIsActive` while the keyboard or mouse is in use.

### 3.2 Live: blockers from hardware and the kernel

In the IORegistry, `IOPMrootDomain` has the property **`DriverPMAssertionsDetailed`**. It is an array of dictionaries
with `Owner`, `Assertions` (bit mask), `Level` (255 = active), `RegistryEntryID`, `CreatedTime` and `ModifiedTime`.
`DriverPMAssertions` is the bit mask over all of them. The values can be read without `pmset` and without root and
match the "Kernel Assertions" section of `pmset -g assertions`.

The bits are defined in `IOPM.h`:

| Bit | Name | Prevents sleep? |
|---|---|---|
| 0x01 | CPU | yes |
| 0x02 | PreventSystemIdleSleep | yes |
| 0x04 | USBExternalDevice | no, only keeps USB power on |
| 0x08 | BluetoothHIDDevicePaired | no |
| 0x10 | ExternalMediaMounted | yes, under some conditions |
| 0x20 | (Thunderbolt, not in the public header, `pmset` calls it `THNDR`) | no |
| 0x40 | PreventDisplaySleep | display only |
| 0x100 | MagicPacketWakeEnabled | no, wake over the network |
| 0x200 | NetworkKeepAliveActive | no, TCP keepalive during sleep |
| 0x400 / 0x800 | ForceWakeup / ForceFullWakeup | wakes the Mac |

The device name (e.g. "USB3 HUB") comes from `RegistryEntryID`, resolved with `IORegistryEntryIDMatching` and
`IORegistryEntryGetName` or `USB Product Name`.

Further reasons that are not assertions are read from `pmset -g` (text; Barforge already parses it in
`SudoersSupport.sleepDisabled(inPmsetOutput:)`):
- `SleepDisabled 1`, e.g. from Keep Awake's closed-lid mode
- `sleep 0` (the Mac never sleeps on its own)
- `ttyskeepawake 1` together with open TTY or SSH sessions
- `displaysleep`
- `powernap`

An external display with the lid closed is detected as in `KeepAwakeManager.hasExternalDisplay()`.

### 3.3 Change notifications

`notifyutil -1` on `com.apple.system.powermanagement.assertions` and `….assertions.anychange` did **not** fire when an
assertion was created and released with `caffeinate -i`. That is why the feature polls, and only while something is
visible (E7). One call costs less than 1 ms.

### 3.4 History: `pmset -g log`

- Runs **without root**. The raw data lives in `/var/log/powermanagement/*.asl`, one file per day, world-readable.
- **Only reaches back about 7 days** (the oldest entry was from 01 Dec 2026), about 27,000 lines, 98% of them
  assertions.
- Costs **about 0.9 s CPU** for the full output. There is no option to query only a time range.
- The format is undocumented: timestamp with time zone, type (padded to 20 characters), tab, text.

Relevant line types:

| Type | Example (shortened) | Yields |
|---|---|---|
| `Sleep` | `Entering Sleep state due to 'Maintenance Sleep':TCPKeepAlive=active Using AC (Charge:80%) 8 secs` | Start of sleep, reason, power source, charge |
| `Sleep` | `Entering DarkWake state due to 'Notification Wake Back to Sleep'…` | Transition from FullWake to DarkWake |
| `DarkWake` | `DarkWake from Deep Idle [CDNP] : due to smc.sysState.Wake(…)` | Start of a DarkWake |
| `Wake` | `DarkWake to FullWake from Deep Idle [CDNVA] : due to HID Activity Using AC` | Full wake with reason |
| `WakeDetails`, `Wake Requests` | `[*process=dasd request=SleepService … wakeAt=…]` | Which process scheduled the next wake |
| `Notification` | `Display is turned on` / `Display is turned off` | Display on or off |
| `Assertions` | `PID 567(cloudd) Created SystemIsActive "NSURLSessionTask …" 00:00:00 id:0x… [System: PrevIdle DeclUser SysAct kDisp]` | Who created or released which assertion when, with duration |
| `Assertions` | `Summary- [System: PrevIdle DeclUser kDisp] Using AC(Charge: 80)` | Overall state. `PrevIdle` means idle sleep is blocked. |
| `Start`, `Shutdown`, `Restart` | (did not occur within 7 days; check the format on a real restart in M3) | Gaps from the Mac being off |

From this, it is possible to reconstruct after the fact **who kept the Mac awake in which period**. No live API can
do that.

### 3.5 Barforge's own recording

It is documented, robust and independent of the log format, but only sees what happens while Barforge is running:

| Source | Event |
|---|---|
| ~~`IORegisterForSystemPower`~~ | Not used (see the status above): `NSWorkspace` covers sleep and wake |
| `NSWorkspace` | `willSleep`, `didWake`, `screensDidSleep`, `screensDidWake`, `willPowerOff`, `sessionDidResignActive` / `sessionDidBecomeActive` |
| `DistributedNotificationCenter` | `com.apple.screenIsLocked` / `com.apple.screenIsUnlocked`, as in Time Tracking |
| `IOPSNotificationCreateRunLoopSource` | Switching between power adapter and battery, charge level |
| App lifecycle | Launch, regular quit, heartbeat every 5 min (with tolerance) to detect crashes and "Barforge was not running" |

Barforge does not see DarkWake because apps do not run during it. The log fills that in.

## 4. Target architecture

```
Sources/Vorssaint/
  Core/
    PowerManagementStrings.swift         // PowerManagementStrings, 15 languages (extension FeatureStrings)
    PowerManagement/                     // pure logic, Foundation only → TEST_SOURCES
      PMEvent.swift                      // PMEvent (time, kind, reason, source), PMPowerSource
      PMState.swift                      // PMState: active, displayOff, locked, darkWake, sleep, off, unknown
      PMTimeline.swift                   // events → intervals per lane, gaps, clipping, merging
      PMMerge.swift                      // own events + log events, duplicates (±3 s), precedence
      PMLogParser.swift                  // `pmset -g log` → PMEvent / PMAssertionSpan, tolerant
      PMAssertion.swift                  // PMAssertion from the dictionary, PMKernelAssertion from the IORegistry
      PMBlockerClassifier.swift          // → PMBlocker (kind, cause, responsible app, since, quittable?)
      PMPmsetSettings.swift              // `pmset -g` → sleep, displaysleep, SleepDisabled, ttyskeepawake …
      PMRetention.swift                  // what is older than 30 days, compaction
  Services/PowerManagement/
    PowerManagementService.swift         // ObservableObject .shared, syncWithPreferences(), shutdown()
    PowerEventRecorder.swift             // NSWorkspace, lock, IOPS, heartbeat
    PowerHistoryStore.swift              // SQLite schema, writes, range queries, retention
    PowerLogImporter.swift               // `pmset -g log` via BoundedProcessRunner, incremental
    SleepBlockerMonitor.swift            // polling while visible: assertions, kernel, pmset -g
    SleepBlockerActions.swift            // quit app softly (E2)
  UI/PowerManagement/
    PowerManagementSection.swift         // panel: 24-hour strip + blocker list
    PowerTimelineStrip.swift             // Canvas for the panel
    SleepBlockerList.swift               // rows with app icon, type, since, "Quit" action
    PowerHistoryWindow.swift             // NSWindow + controller like RecordsWindow
    PowerHistoryChart.swift              // Swift Charts: day and week view
    PowerHistoryInspector.swift          // details for the selected interval: reasons, blockers
  UI/Settings/
    PowerManagementSettings.swift
Tests/
  PowerManagementTests.swift             // suite "power-management"
  Fixtures/PowerManagement/              // anonymized excerpts from `pmset -g log` and `pmset -g`
```

### 4.1 Data model (SQLite)

```sql
CREATE TABLE events (            -- own recording and log, after merging
  id INTEGER PRIMARY KEY,
  at_ms INTEGER NOT NULL,        -- UTC
  kind TEXT NOT NULL,            -- sleep, wake, darkWake, displayOn, displayOff, lock, unlock,
                                 -- powerSource, appStart, appStop, heartbeat, shutdown, boot
  detail TEXT,                   -- reason ("Idle Sleep", "HID Activity"), power source, charge as JSON
  source TEXT NOT NULL           -- 'recorder' | 'log'
);
CREATE INDEX events_at ON events(at_ms);

CREATE TABLE assertion_spans (   -- from the log: who held what and when
  id INTEGER PRIMARY KEY,
  start_ms INTEGER NOT NULL, end_ms INTEGER,    -- end NULL = still open at import time
  pid INTEGER, process TEXT NOT NULL, type TEXT NOT NULL, name TEXT,
  on_behalf_pid INTEGER, log_id TEXT UNIQUE     -- `id:0x…` from the log, prevents duplicates
);
CREATE INDEX assertion_spans_start ON assertion_spans(start_ms);

CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);  -- schema_version, last_log_import_ms, …
```

Intervals are **not** stored. `PMTimeline` computes them from the events on every query. That keeps them correctable
when a later log import fills gaps. Over 30 days there are only a few thousand events. Short-lived assertions (under
30 s, e.g. `BackgroundTask`, `NSURLSessionTask`) are discarded on import. Otherwise there would be about 25,000 rows per
week.

### 4.2 State model and lanes

The **State** lane shows exactly one state at any point in time. When states overlap, this precedence applies:

`off` > `sleep` > `darkWake` > `displayOff` > `locked` > `active` > `unknown`

Additional lanes:
- **Power source:** adapter or battery, with charge level.
- **Blocked:** `PrevIdle` from the `Summary` lines. Alongside it, the longest assertions in that period (for hover and
  the inspector).
- Optionally the marker **Barforge was not running.**

`unknown` arises when neither the own recording nor the log says anything about a period. That happens, for example,
before the log window if Barforge was not running.

### 4.3 SQLite wrapper

`TimeTrackingSQLite` is not tied to Time Tracking. In M0 it moves to `Services/SQLite/SQLiteDatabase.swift`, and its
types become `SQLiteDatabase`, `SQLiteError` and `SQLiteValue`; Time Tracking's call sites are renamed with them. This
is a pure rename with no change in behavior, in its own commit. The Time Tracking tests must stay green.

### 4.4 Classifying blockers (`PMBlockerClassifier`)

| Effective type | Classification | Presentation |
|---|---|---|
| `PreventUserIdleSystemSleep`, `PreventSystemSleep`, `NoIdleSleepAssertion` | **prevents sleep** | at the top, highlighted |
| `PreventUserIdleDisplaySleep`, `NoDisplaySleepAssertion` | only prevents display sleep | below |
| `UserIsActive` | user active, expires | combined as "Input active (keyboard/mouse)" |
| `BackgroundTask`, `ApplePushServiceTask`, `NetworkClientActive`, `SystemIsActive`, `MaintenanceWake` | short-lived system tasks | hidden, visible via "Show all" |
| `powerd` "Prevent sleep while display is on" | normal behavior | hidden, with a note |
| Barforge's own assertion (`AssertPID == getpid()`) | **Keep Awake** | own row with a link to Keep Awake |

The **responsible app** is `AssertionOnBehalfOfPID` if present, otherwise `AssertPID`. Name and icon come from
`NSRunningApplication`, falling back to `Process Name` or `proc_name`. A blocker is **quittable** only if the
responsible app has `activationPolicy == .regular`, is not Barforge and is not located under `/System/`.

## 5. Integration into Barforge (checklist)

The model is how Time Tracking was integrated (see `docs/TIME-TRACKING-PLAN.md` §4).

- [ ] `Core/FeatureCatalog.swift`:
      - new case `AppFeature.powerManagement` (never change its raw value)
      - `group = .energyDisplay`, `symbolName` (E11)
      - `enabledKeys = [DefaultsKey.powerManagementEnabled]`, `permissions = []`
      - `installedByDefault = false`, add `.powerManagement` to `isBeta`
- [ ] `Core/FeaturePresets.swift`: `energyProfile = .periodic` (heartbeat, polling while visible). Check which bundles
      it belongs to.
- [ ] `App/FeatureRuntime.swift` (`bindings`: `PowerManagementService.shared.syncWithPreferences()`) and
      `Core/ReleaseChangeAliases.swift`.
- [ ] `AppDelegate.applicationWillTerminate`: `PowerManagementService.shared.shutdown()` writes `appStop`.
- [ ] `UI/Settings/FeatureHubSettings.swift` (`hubTitle`, `hubDescription`) and `FeatureVisibilitySupport.swift`
      (`SettingsPage.powerManagement`, `settingsDestination`, `features(for:)`).
- [ ] `UI/Settings/SettingsView.swift` and `SettingsDirectory.swift` (entry and `searchItems`).
- [ ] `UI/MenuPanel/PanelLayout.swift`: `PanelSectionID.powerManagement` with `title`, `symbolName`, `visibilityKey`
      and `featureGate`. Plus `MenuPanelView.swift` and `PanelLayoutEditor.swift`.
- [ ] `Core/Defaults.swift` with these keys and their `registeredDefaults`:
      - `powerManagementEnabled`, `panelShowPowerManagement`
      - `powerManagementShowDarkWake` (default on), `powerManagementImportSystemLog` (default on)
      - `powerManagementShowSystemBlockers` (default off)

      The database is not part of the backup (private and tied to this Mac). Add the exclusion explicitly in
      `SettingsBackupSupport`.
- [ ] Optional: `Core/GlobalShortcut.swift` with the role `powerHistoryWindow`, a Command Bar entry
      ("Open Power History").
- [ ] Cross-links: from Keep Awake's panel section to "What keeps the Mac awake?", and from Power Management to Keep
      Awake.
- [ ] `build.sh` `TEST_SOURCES`: `Core/PowerManagement/*`, `PowerManagementStrings*.swift`, `Services/SQLite/*`.
- [ ] `Tests/MetricsTests.swift`: register the `power-management` suite.
- [ ] Update the contract tests:
      - `FeatureCatalogTests` (count 70 → 71, order, groups)
      - `ReleaseDigestTests`, `UpdateFeatureTests`, `SettingsSearchCoverageTests`, `MenuPanelSectionGateTests`
      - `SettingsFeatureTests` (backup keys and exclusion)
      - `LocalizationTests`

## 6. Milestones

Each milestone becomes its own commit (and, if wanted, its own PR against `develop`). It builds without warnings and
passes `./build.sh --test` and `./build/BarforgeDeveloper --selftest`. The feature stays behind `isBeta` until M6.

### M0 – Scaffolding (S)
- Move the SQLite wrapper (§4.3), in its own commit.
- Add the feature to the catalog (checklist §5, without the panel). Plus an empty `PowerManagementService` with
  `syncWithPreferences()` and `shutdown()`, an empty settings page and `PowerManagementStrings` with EN and DE. The
  other 13 languages use the English texts for now. Plus the test suite and `TEST_SOURCES`. Check the symbol (E11).
- **Done when** the feature can be installed and uninstalled in the Feature Hub and all contract tests are green.

### M1 – Live blockers (M)
- `PMAssertion`, `PMKernelAssertion`, `PMPmsetSettings`, `PMBlockerClassifier` as pure logic with tests. The test data
  are dictionaries as in §3.1 and §3.2, including `AssertionOnBehalfOfPID` and expired timeouts.
- `SleepBlockerMonitor`: reads `IOPMCopyAssertionsByProcess`, `DriverPMAssertionsDetailed` and `pmset -g` (the latter
  every 30 s instead of every 2 s). It runs only while an observer is registered.
- `SleepBlockerActions`: soft quit per E2. Brief feedback if the app does not quit, for example because a save dialog
  is open.
- Panel section with the blocker list. At the very top, a summary line: "The Mac can sleep" or "Sleep blocked by
  2 apps".
- **Done when** `caffeinate -i`, audio playback (the app appears instead of `coreaudiod`), Keep Awake and a plugged-in
  USB device are classified correctly, and "Quit" quits a regular app but is not offered for system processes.

### M2 – Own recording (M)
- `PowerEventRecorder` with all sources from §3.5. `PowerHistoryStore` with the schema from §4.1, with migration via
  `schema_version` and 30-day retention (at launch and once a day).
- `PMTimeline`: events → intervals, precedence per §4.2. Gaps come from the heartbeat and `appStop` or a restart. With
  tests: midnight, daylight saving change, crash without `appStop`, sleep spanning several days, system clock changed.
- **Done when** a day with locks, sleep, display off and a switch to battery is stored correctly in the database and
  `PMTimeline` turns it into the expected intervals.

### M3 – Importing the system log (M)
- `PMLogParser`: line types from §3.4. Unknown lines are counted and ignored, never treated as errors. Fixtures from
  anonymized real excerpts (PIDs, device and process names, UUIDs replaced). Plus a fixture for the `Start`,
  `Shutdown` and `Restart` lines after a real restart.
- `PowerLogImporter`: runs `pmset -g log` with `BoundedProcessRunner` (QoS utility, 10 s time limit). It runs at
  launch, after a full wake (no sooner than 2 min after it) and at least every 24 h. It only takes lines after
  `last_log_import_ms`.
- `PMMerge`: events from the log and the own recording that lie at most 3 s apart count as the same event. Reasons come
  from the log, locks from the own recording. DarkWake and the `Summary` lines come only from the log.
- **Self-protection:** If a run recognizes not a single Sleep or Wake line although the log contains lines, the format
  is marked "unknown". Settings then show a note, and the history relies on the own recording only.
- **Done when** the last 7 days, including DarkWakes and wake reasons, appear right after installation.

### M4 – Timeline strip in the panel (S)
- `PowerTimelineStrip` (Canvas): the last 24 h as the State lane, with a thin Blocked lane below. Hover shows state,
  time and duration; a click opens the window at that point. Colors follow `Theme` in light and dark mode. The
  presentation does not rely on color alone but also uses patterns or height.
- **Done when** the strip is correct after sleep and wake without a relaunch and is legible in both appearances.

### M5 – "Power History" window (L)
- `PowerHistoryWindow` following the `RecordsWindowController` pattern: `NSWindow` with a toolbar and a Dock icon while
  it is open. It contains:
  - a day view as a Gantt chart with the lanes from §4.2
  - a week view with seven rows from 0 to 24 h
  - navigation across 30 days
  - a "Show DarkWake" filter
- `PowerHistoryInspector`: for the selected interval it shows the reason for sleeping and waking, the duration and the
  assertions active during that period (from `assertion_spans`), sorted by duration. The answer to "Why didn't it
  sleep?" comes first.
- Below that, totals per day and week: time in each state, number of DarkWakes, most frequent wake reasons.
- VoiceOver: each interval is an element with state, start and duration.
- **Done when** a week of real data can be navigated, including hover and the inspector, and the night with the most
  DarkWakes can be understood.

### M6 – Languages, docs, release (M)
- Translate the other 13 languages; `LocalizationTests` must be green.
- README (section "Know what your Mac is doing"), `CHANGELOG-BARFORGE.md`, `docs/PRIVACY.md` (which data is stored
  locally, §7) and `docs/TROUBLESHOOTING.md` (when the log cannot be read).
- README images by hand.
- Decide whether `isBeta` goes away.

## 7. Privacy

- All data stays local in a database only the owner can read. It is not part of the backup or the settings export.
- Stored are timestamps, reasons, power source and **process names** together with their assertion names. Assertion
  names can hint at content, such as a URL in a download name. They are therefore truncated to 120 characters, and they
  can be deleted in Settings ("Clear History").
- Uninstalling the feature keeps the database, as with Time Tracking, so a reinstall finds it again. "Clear History"
  and Barforge's uninstaller remove it.

## 8. Test strategy

1. **Pure logic** (suite `power-management`):
   - blocker classification
   - kernel bits
   - parsing `pmset -g`
   - `PMTimeline` (precedence, gaps, midnight, daylight saving change)
   - `PMMerge` (duplicates, precedence)
   - retention
   - `PMLogParser` with fixtures

   The logic never reads the clock itself; the time is always passed in.
2. **Parser robustness:** fixtures with unknown line types, truncated lines and a foreign time zone, plus output without
   any Sleep or Wake line (self-protection from M3).
3. **By hand** on a MacBook (battery) and a desktop Mac, both on macOS 26:
   - idle sleep, lid sleep and sleep via the Apple menu
   - Power Nap and DarkWake overnight
   - audio playback, `caffeinate -i` and `-d`
   - SSH session with `ttyskeepawake`
   - external display with the lid closed
   - switching between adapter and battery
   - quitting Barforge during sleep and launching it an hour later (gap)
   - restart
   - changing the time zone
4. **Cost:** with the feature on and the panel closed, Barforge must not wake measurably more often during an hour of
   idle time (Activity Monitor › Energy, `powermetrics` optional).

## 9. Risks and open points

| Risk | Mitigation |
|---|---|
| The format of `pmset -g log` changes with a macOS version. | Tolerant parser, fixtures from several versions, self-protection (M3). The history then still works from the own recording. |
| `pmset -g log` costs about 0.9 s CPU per run. | Only at launch, after wake and daily, at QoS utility. Never while the Mac is on battery below 10%. |
| The log only reaches back 7 days. If Barforge is off for longer, DarkWakes are missing. | Show gaps as `unknown` instead of guessing. The import runs at least every 24 h. |
| A soft quit can stall when the app asks whether to save. | The row shows "Quit requested …". After 10 s a note says the app is waiting for input. No force quit. |
| Overlap with Time Tracking, which also observes sleep and lock | Keep them separate for now. A shared event source is a later refactor (§10). |
| Upstream merges from Vorssaint hit changed shared files. | Keep changes to upstream files small; the logic lives in separate files. |
| Swift Charts is new to the codebase. | Check `build.sh` for autolinking. Only the window uses it, not the panel. |

## 10. Later (optional)

- A **User idle** lane (HID idle time), polled at a low rate only while the display is on.
- A notification when an app blocks sleep for more than X hours.
- A shared event source for Time Tracking and Power Management.
- Exporting the history as CSV.
- Scheduled wake times (`pmset -g sched`, `Wake Requests`) as a preview in the strip.

## 11. Rough size

| Milestone | Size | Depends on |
|---|---|---|
| M0 Scaffolding | S | – |
| M1 Live blockers | M | M0 |
| M2 Own recording | M | M0 |
| M3 Log import | M | M2 |
| M4 Panel timeline strip | S | M2 (better M3) |
| M5 Window | L | M3 |
| M6 Languages and release | M | all |

M1 and M2 can be worked on in parallel. After M1 the feature is already useful, even without history.

## 12. Implementation conventions

1. **Layout:**
   - Pure logic lives in `Core/PowerManagement/` and imports only Foundation. Every file is listed in `TEST_SOURCES`.
   - Services go to `Services/PowerManagement/`, the UI to `UI/PowerManagement/`.
2. **Header of new files:** `// SPDX-License-Identifier: GPL-3.0-or-later` and `// Copyright (C) 2026 Roland Foerther`.
   Upstream files keep Vorssaint's line and get the fork's line below it.
3. **No clock in the logic:** "now" is always passed in.
4. **Strings:** All user-visible text lives in `Core/PowerManagementStrings.swift`, English and German first. Functions
   that produce text take the strings struct as a parameter.
5. **No background polling:** Background work runs only on events and the heartbeat. When the feature is off,
   everything stops, including the heartbeat and the log import.
6. **Commits:** one commit per milestone, titled `feat(power-management): …`.
