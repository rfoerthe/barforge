# Barforge Changelog

Changes made only in the [rfoerthe/barforge](https://github.com/rfoerthe/barforge)
fork. Everything else comes from upstream
[vorssaint/vorssaint-utils](https://github.com/vorssaint/vorssaint-utils) and is
recorded in [CHANGELOG.md](CHANGELOG.md), which stays identical to upstream.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Barforge numbers its own releases with [semantic versioning](https://semver.org),
starting at 1.0.0. Each release names the Vorssaint release it is made from on a
line of its own, `Based on Vorssaint X.Y.Z.`, matching `BarforgeUpstreamVersion`
in `Resources/Info.plist`. The app's release notes and What's New show a
release's entries from this file first, then the notes of the Vorssaint releases
it brings: those after the previous release's base up to its own, read from
CHANGELOG.md.

## [Unreleased]

Based on Vorssaint 3.4.6.

### Added
- Settings → Features → Permissions lists Input Monitoring, which macOS asks for before Barforge can reach a Logitech MX mouse over Bluetooth. Accessibility usually covers it.
- The Time Tracking inspector says for every break whether it was recorded automatically, entered by hand or combines both, and you can change it, remove it or record all of it as work away from the Mac. When you shorten or remove an automatic break, choose what you did in the time that becomes free, such as a call. The recorded locks stay, and one undo takes back the whole change.
- Right-click a block in the week view of the Time Tracking records to add a break there, also during a meeting, or right-click a break to change, remove or record it as work. The week view can show all 24 hours.
- Encrypt the Time Tracking database and its backups in Settings → Time Tracking → Data. The key is kept in your keychain, so recording still starts without a password. Barforge shows a recovery key to write down before it encrypts, and asks for it if the keychain entry is missing, for example on a new Mac. Without both, the records can't be opened. Exports are not encrypted, and older versions of Barforge can't open an encrypted database.
- Taking over data from Tagwerk works with an encrypted Tagwerk database too. macOS asks whether Barforge may read its key, or you enter Tagwerk's recovery key.

### Changed
- Time Tracking follows Tagwerk 2.0.0. The start and end of work show when you really worked, also outside your working hours, in the panel, the records and exports. Only time within working hours counts toward the balance: with working hours from 07:00, work from 06:30 to 08:00 shows 06:30 as the start and counts one hour. Start and end can also be set outside working hours.
- Time Tracking hints on breaks, rest periods and maximum hours, and the reminders during the day, include work outside your working hours.
- A break entered in a meeting leaves the meeting as it was. Move or remove the break and that time is the meeting again.
- Importing Markdown into Time Tracking skips a day whose breaks or work away from the Mac overlap and names it, whatever the order of the entries.

### Fixed
- Time Tracking keeps the time between several meetings on a day you entered by hand with start and end of work.
- Undo and redo in the Time Tracking records keep the time recorded since, and resume or end a running break or meeting as it was.
- After working past midnight, you can set the start of work to the first unlock within working hours, so the time after midnight no longer counts for that day.
- Several imports into Time Tracking within the same second each keep their own backup.
- When macOS keeps Barforge from a Logitech MX mouse connected over Bluetooth, Settings → Mouse & Trackpad → Logitech MX mice says so and names the permission that is missing, instead of reporting that no mouse was found. The mouse connects as soon as you grant it, without turning the feature off and on.

## [1.1.0] - 2026-12-12

Based on Vorssaint 3.4.6.

### Added
- Time Tracking (beta) records your working time automatically while your Mac is unlocked, ported from Tagwerk. A lock of 15 minutes or more is a break. You can pause, keep working away from the Mac for a meeting or call, set start and end of work, and record a free day. The menu panel and an optional menu bar icon show today's time against the target, the week's balance and a running time account. Reminders before a break or the maximum hours are due follow the German working time law, and those hints can be turned off.
- The Records window lists every day with its balance and lets you correct breaks, work away from the Mac, start, end and absences, with undo. A week view shows each week like a calendar, where start and end can be dragged. Days export as Markdown, CSV or PDF, and Markdown imports again.
- Settings → Time Tracking holds the working time rules, each valid from a date, plus the time account and its carry-over, and can take over the data from Tagwerk.
- Sleep & Wake (beta) shows what keeps your Mac from sleeping right now: apps and the reasons they give, drivers, external disks and settings such as sleep being turned off. Quit an app that holds the Mac awake from the list. Short system tasks and normal behavior stay folded away behind Show all.
- Turn on recording in Settings → Sleep & Wake to keep 30 days of sleep history. The panel shows the last 24 hours, with the times sleep was blocked. Click the strip or choose Show History… to open the Sleep History window, with a day and a week view, totals and the most frequent wake reasons. Wake and sleep reasons are named in plain words, such as Maintenance (Power Nap), Network or Bluetooth, Lid opened or Not in use, and the most frequent ones are counted by what they mean. Select a stretch to see why it began and ended, with the power log's raw text in small print, and which apps kept the Mac from sleeping. Those that have kept it awake for more than a day come first, since each of them alone stops it from sleeping. Barforge also reads the system's power log, so the history reaches back a week from the first day. Everything stays on your Mac, and Clear History… deletes it.
- Mic Mute can restore the saved levels of every microphone it muted when a call app unmutes one. Turn it on in Settings → Quick panel. It starts off because an automatic gain change during a recording can also trigger it. Thanks to @Narangor.
- Create documents in Finder with the included text, Office and iWork templates or your own files. Enable the Finder extension in System Settings to use the context menu. For iCloud Drive, add New File to the Finder toolbar. The extension carries Barforge's own identifiers, so it works next to an installed Vorssaint. Thanks to @hexwarrior6 and @buylife.
- Copy text from screen has separate shortcuts for text and QR codes. Select an area to copy its text or the contents of a code, and open a web link from the confirmation. The QR shortcut defaults to ⌃⌥⌘R, since ⌃⌥⌘B pauses Time Tracking. Thanks to @vabhinavrao.
- Record Mac audio, your microphone or both without recording the screen. If you quit while recording or the save folder is unavailable, you can recover the audio in Screen Recorder settings. Thanks to @fakepooh.
- Drag a file from Command Bar search results into Finder to copy it with its original name, or into another app to attach it. Thanks to @Yeogibeom and @tevin-cole.
- Open the Command Bar emoji grid with its own shortcut, navigate with the arrow keys and choose from three tile sizes. Barforge asks before using the macOS emoji picker's shortcut. Thanks to @iva-zhu.
- The Command Bar calculator handles arithmetic with units, including rates such as `100 km / 2 h to km/h` and mixed measurements such as `5 ft 11 in in cm`. You can reuse the result in the next calculation. Thanks to @iva-zhu and @andy-kelly.
- Add a description to a clipboard history item from its menu and find the item by it in clipboard history or the Command Bar, even after you copy it again. Thanks to @victorioustr.
- Copy an image file in Finder, then open it in the Screenshot Editor from clipboard history. Thanks to @samanyudas.
- Search the Features page by name or description to find a feature and open its settings.
- Choose Install all during setup to select every feature your Mac supports. You can change individual selections before continuing. Thanks to @xandev641.
- Press Shift while dragging to open the Shelf beside the pointer. Turn this on in Shelf settings. Thanks to @cvrpierre.
- Name an external monitor in Energy → Displays to recognize it in brightness controls. This option appears for monitors your Mac can tell apart. Thanks to @Anest2009 and @asdafasgaed.
- The volume mixer groups sources such as the iOS Simulator under "Other / System audio", which you can mute, adjust or send to another output. Thanks to @KushagraIndurkhya and @btopn.
- Port Manager shows UDP ports that are waiting for traffic alongside listening TCP ports. Thanks to @bebricoOOOOOOf.
- Keep Awake can keep an automatic session active through a brief charger interruption. Choose a delay of up to 60 seconds in the Power rule; the default is zero. Thanks to @ywu73 and @Backware.

### Changed
- Barforge is based on Vorssaint 3.4.6 and brings the changes Vorssaint made since Barforge 1.0.7, listed here, except those for the Dynamic Island with its AI Agents and for Fan Control, which Barforge does not include.
- Barforge starts without loading unused Shelf, display and Command Bar services. Active shortcuts and recovery for displays previously left off still work. Thanks to @iva-zhu.
- Window move gestures and edge snapping share pointer events. Starting another drag or handing it to macOS with Option cancels a pending snap. Thanks to @iva-zhu.
- Low disk space alerts repeat at most once every six hours per volume, with an earlier alert if free space drops below half the warning threshold. Thanks to @ywu73.
- When several menu bar readings share one item, turn on “Click a metric to open its details” in Monitor settings to open a reading's details with a click. Click another to switch, or the same one again to close them. Otherwise a click opens the panel, so it stays within reach when the app icon is hidden. Thanks to @wiggly-sheets, @Memphizzz, @Valexander7 and @meng-zui.
- The Uninstaller app picker shows how much disk space each app uses. Hover over a row for the last-opened date, or sort by name, size or last use. Thanks to @anthonyonazure.
- Clipboard history cards open above the Dock with larger previews for links and colors. Click a card once to paste it into the previous app. Thanks to @muratozturkdev.
- Clipboard history and window previews reuse thumbnails and free them when your Mac is low on memory. Thanks to @iva-zhu.
- Window Layout shortcuts skip checking running apps when you have no saved window positions. A saved position stays tied to its original window even if macOS cannot tell when the app started. Thanks to @iva-zhu.
- The window switcher follows the most recently focused window, even one that has just opened. Press Esc to cancel while it checks for new windows. Thanks to @LeLocTai.
- Settings saved to the XDG file and exported backups are readable only by their owner. Use a destination that supports private files. Thanks to @whizzzkid.
- The volume mixer uses less CPU while an app with an adjusted volume plays. Thanks to @yunusornek.

### Fixed
- With finer volume steps on, the volume keys keep working on USB outputs that lack a compatible main volume control: macOS handles each press itself, still in fine steps. Thanks to @royhenengel and @Snrlx-Media.
- Mic Mute keeps its observers for input controls that did not change, and rechecks mute immediately on device notifications. Thanks to @howardyu60211 and @hash00.
- Cleaner keeps preferences, support files and caches it can match to audio plugins found in the standard plugin folders. It checks again before moving a selected item to the Trash. Thanks to @heisdanne and @imuhammadnadeem.
- Clipboard history saves copied spreadsheet cells as text and preserves the tabs and line breaks supplied by the spreadsheet. Image and file copies keep their original types. Thanks to @ego1s1.
- macOS handles app switching while an exclusive full-screen game covers the window switcher. Barforge resumes its shortcuts when the game leaves full screen. Thanks to @nh4ttruong.
- If macOS pauses the window switcher's input filter, the switcher waits until it can dismiss the interrupted session before filtering keys and clicks again. Thanks to @GeezusChrotch.
- Settings opens on Macs without a backlit keyboard and only offers keyboard light controls on supported hardware. Thanks to @13v13reddy.
- Super Key waits for a Bluetooth keyboard after login or wake and checks its existing mappings before turning on. Thanks to @iva-zhu.
- If macOS refuses to keep your Mac or display awake, Keep Awake turns off and releases any sleep protection it already requested. Thanks to @D4NH.
- If macOS is slow to recognize a monitor's brightness controls after wake, Barforge tries again so the brightness keys keep working, also with monitors that lock their brightness controls in HDR. Brightness can control two identical monitors when their connection details identify one of them. Thanks to @Narangor and @davidmessem.
- Monitor speaker volume limits still apply if you switch outputs or turn off speaker controls mid-adjustment. Barforge verifies the monitor's connection before unmuting, and the mixer shows mute only when the monitor confirms it. Thanks to @trenaryja.
- Mic Mute checks even a small positive gain and warns when silence cannot be confirmed. Adjusting an input in the mixer during a pending restoration gives you control of all its channels, and microphones stay muted if a headset reconnects while another device appears. Thanks to @JosueM1109.
- Dragging a playing app's volume through 100% in the mixer keeps its audio playing. Thanks to @Mahmutakin99.
- The window switcher keeps its search field inside the panel and readable on light backgrounds, and skips the watermark overlay in Feishu and Lark. Thanks to @iva-zhu and @musaAmir.
- Mouse Navigation and Quit Protection resume after macOS disables an input filter and the session becomes available again. Thanks to @iva-zhu.
- Copy remains available on screenshot previews, and copying again after Save and Copy reuses the saved file. Automatic copying respects a newer clipboard item. Thanks to @kieled.
- The screenshot editor allows Undo while typing a caption and asks before discarding one when it closes. Thanks to @iva-zhu.
- Extra Brightness hides its overlay while the macOS screenshot picker is open so you can select the window underneath. Thanks to @morhaf-ko.
- Shelf stays responsive while it looks up renamed files or waits for a slow drive, and a thumbnail update during a drag preserves the gesture. Thanks to @iva-zhu.
- Switching media tools clears incompatible files. Each workspace keeps its own selection and trim range. Thanks to @xandev641.
- Scroll while dragging to select text in Scratchpad. Thanks to @Bald-M.
- Disk Image Installer prompts accept clicks and keyboard input while another app is in full screen. Thanks to @erdmee.
- Camera Preview fits wide and portrait video inside the floating mirror. Thanks to @iva-zhu and @amithm7.
- The Homebrew installed-package filter fits the menu panel with long labels and package counts. Thanks to @blakster and @andrewcdelaney.
- Cleaner leaves caches and logs that only share a vendor with an installed audio plugin unchecked, and keeps a login item when it cannot confirm the executable is gone. Thanks to @heisdanne.
- The keyboard and mouse buttons keep working in every app while Barforge is busy, such as right after the display wakes. Thanks to @GeezusChrotch and @nxbeeeel.
- Barforge could stop responding for good when a setting was saved in the background at the wrong moment, such as while quitting with Super Key on. That can no longer happen. Thanks to @the1pratik.
- With the Power rule on, a Keep Awake session set to stay on until you turn it off now ends when you unplug the Mac, including after Barforge restarts. Thanks to @yunusornek, @sjcorp, @Xander-AJ and @Nikhil-Nagendra.
- Opening the menu bar panel over a full-screen app no longer switches to a desktop. Settings opens on the Space you are looking at, including over a full-screen app, and its dropdowns open there too. Thanks to @jng011.
- The menu bar panel closes when you click outside it while the Quick toggles tab is open. Thanks to @signingoff-dubey.
- With Focus follows mouse on, a window you close while the pointer is over it stays closed. Thanks to @Okungurov.
- The window switcher keeps Command-Tab while you drag a file. Thanks to @Valexander7 and @yusrmuttaqien.

## [1.1.0-beta.3] - 2026-12-08

Based on Vorssaint 3.4.6.

### Added
- Sleep & Wake (beta) shows what keeps your Mac from sleeping right now: apps and the reasons they give, drivers, external disks and settings such as sleep being turned off. Quit an app that holds the Mac awake from the list. Short system tasks and normal behavior stay folded away behind Show all.
- Turn on recording in Settings → Sleep & Wake to keep 30 days of sleep history. The panel shows the last 24 hours, with the times sleep was blocked. Click the strip or choose Show History… to open the Sleep History window, with a day and a week view, totals and the most frequent wake reasons. Select a stretch to see why it began and ended and which apps kept the Mac from sleeping. Those that have kept it awake for more than a day come first, since each of them alone stops it from sleeping. Barforge also reads the system's power log, so the history reaches back a week from the first day. Everything stays on your Mac, and Clear History… deletes it.

## [1.1.0-beta.2] - 2026-12-07

Based on Vorssaint 3.4.6.

### Added
- Create documents in Finder with the included text, Office and iWork templates or your own files. Enable the Finder extension in System Settings to use the context menu. For iCloud Drive, add New File to the Finder toolbar. The extension carries Barforge's own identifiers, so it works next to an installed Vorssaint. Thanks to @hexwarrior6 and @buylife.
- Copy text from screen has separate shortcuts for text and QR codes. Select an area to copy its text or the contents of a code, and open a web link from the confirmation. The QR shortcut defaults to ⌃⌥⌘R, since ⌃⌥⌘B pauses Time Tracking. Thanks to @vabhinavrao.
- Record Mac audio, your microphone or both without recording the screen. If you quit while recording or the save folder is unavailable, you can recover the audio in Screen Recorder settings. Thanks to @fakepooh.
- Drag a file from Command Bar search results into Finder to copy it with its original name, or into another app to attach it. Thanks to @Yeogibeom and @tevin-cole.
- Open the Command Bar emoji grid with its own shortcut, navigate with the arrow keys and choose from three tile sizes. Barforge asks before using the macOS emoji picker's shortcut. Thanks to @iva-zhu.
- The Command Bar calculator handles arithmetic with units, including rates such as `100 km / 2 h to km/h` and mixed measurements such as `5 ft 11 in in cm`. You can reuse the result in the next calculation. Thanks to @iva-zhu and @andy-kelly.
- Add a description to a clipboard history item from its menu and find the item by it in clipboard history or the Command Bar, even after you copy it again. Thanks to @victorioustr.
- Copy an image file in Finder, then open it in the Screenshot Editor from clipboard history. Thanks to @samanyudas.
- Search the Features page by name or description to find a feature and open its settings.
- Choose Install all during setup to select every feature your Mac supports. You can change individual selections before continuing. Thanks to @xandev641.
- Press Shift while dragging to open the Shelf beside the pointer. Turn this on in Shelf settings. Thanks to @cvrpierre.
- Name an external monitor in Energy → Displays to recognize it in brightness controls. This option appears for monitors your Mac can tell apart. Thanks to @Anest2009 and @asdafasgaed.
- The volume mixer groups sources such as the iOS Simulator under "Other / System audio", which you can mute, adjust or send to another output. Thanks to @KushagraIndurkhya and @btopn.
- Port Manager shows UDP ports that are waiting for traffic alongside listening TCP ports. Thanks to @bebricoOOOOOOf.
- Keep Awake can keep an automatic session active through a brief charger interruption. Choose a delay of up to 60 seconds in the Power rule; the default is zero. Thanks to @ywu73 and @Backware.

### Changed
- Barforge is based on Vorssaint 3.4.6 and brings the further changes Vorssaint made since Barforge 1.1.0-beta.1, listed here, except those for the Dynamic Island with its AI Agents and for Fan Control, which Barforge does not include.
- When several menu bar readings share one item, click a reading to see its details. Click another to switch, or the same one again to close them. Thanks to @wiggly-sheets.
- The Uninstaller app picker shows how much disk space each app uses. Hover over a row for the last-opened date, or sort by name, size or last use. Thanks to @anthonyonazure.
- Clipboard history cards open above the Dock with larger previews for links and colors. Click a card once to paste it into the previous app. Thanks to @muratozturkdev.
- Clipboard history and window previews reuse thumbnails and free them when your Mac is low on memory. Thanks to @iva-zhu.
- Window Layout shortcuts skip checking running apps when you have no saved window positions. A saved position stays tied to its original window even if macOS cannot tell when the app started. Thanks to @iva-zhu.
- The window switcher follows the most recently focused window, even one that has just opened. Press Esc to cancel while it checks for new windows. Thanks to @LeLocTai.
- Settings saved to the XDG file and exported backups are readable only by their owner. Use a destination that supports private files. Thanks to @whizzzkid.

### Fixed
- If macOS refuses to keep your Mac or display awake, Keep Awake turns off and releases any sleep protection it already requested. Thanks to @D4NH.
- If macOS is slow to recognize a monitor's brightness controls after wake, Barforge tries again so the brightness keys keep working, also with monitors that lock their brightness controls in HDR. Brightness can control two identical monitors when their connection details identify one of them. Thanks to @Narangor and @davidmessem.
- Monitor speaker volume limits still apply if you switch outputs or turn off speaker controls mid-adjustment. Barforge verifies the monitor's connection before unmuting, and the mixer shows mute only when the monitor confirms it. Thanks to @trenaryja.
- Mic Mute checks even a small positive gain and warns when silence cannot be confirmed. Adjusting an input in the mixer during a pending restoration gives you control of all its channels, and microphones stay muted if a headset reconnects while another device appears. Thanks to @JosueM1109.
- Dragging a playing app's volume through 100% in the mixer keeps its audio playing. Thanks to @Mahmutakin99.
- The window switcher keeps its search field inside the panel and readable on light backgrounds, and skips the watermark overlay in Feishu and Lark. Thanks to @iva-zhu and @musaAmir.
- Mouse Navigation and Quit Protection resume after macOS disables an input filter and the session becomes available again. Thanks to @iva-zhu.
- Copy remains available on screenshot previews, and copying again after Save and Copy reuses the saved file. Automatic copying respects a newer clipboard item. Thanks to @kieled.
- The screenshot editor allows Undo while typing a caption and asks before discarding one when it closes. Thanks to @iva-zhu.
- Extra Brightness hides its overlay while the macOS screenshot picker is open so you can select the window underneath. Thanks to @morhaf-ko.
- Shelf stays responsive while it looks up renamed files or waits for a slow drive, and a thumbnail update during a drag preserves the gesture. Thanks to @iva-zhu.
- Switching media tools clears incompatible files. Each workspace keeps its own selection and trim range. Thanks to @xandev641.
- Scroll while dragging to select text in Scratchpad. Thanks to @Bald-M.
- Disk Image Installer prompts accept clicks and keyboard input while another app is in full screen. Thanks to @erdmee.
- Camera Preview fits wide and portrait video inside the floating mirror. Thanks to @iva-zhu and @amithm7.
- The Homebrew installed-package filter fits the menu panel with long labels and package counts. Thanks to @blakster and @andrewcdelaney.
- Cleaner leaves caches and logs that only share a vendor with an installed audio plugin unchecked, and keeps a login item when it cannot confirm the executable is gone. Thanks to @heisdanne.

## [1.1.0-beta.1] - 2026-11-22

Based on Vorssaint 3.4.4.

### Added
- Time Tracking records your working time automatically while your Mac is unlocked, ported from Tagwerk. A lock of 15 minutes or more is a break. You can pause, keep working away from the Mac for a meeting or call, set start and end of work, and record a free day. The menu panel and an optional menu bar icon show today's time against the target, the week's balance and a running time account. Reminders before a break or the maximum hours are due follow the German working time law, and those hints can be turned off.
- The Records window lists every day with its balance and lets you correct breaks, work away from the Mac, start, end and absences, with undo. A week view shows each week like a calendar, where start and end can be dragged. Days export as Markdown, CSV or PDF, and Markdown imports again.
- Settings → Time Tracking holds the working time rules, each valid from a date, plus the time account and its carry-over, and can take over the data from Tagwerk.
- Mic Mute can restore the saved levels of every microphone it muted when a call app unmutes one. Turn it on in Settings → Quick panel. It starts off because an automatic gain change during a recording can also trigger it. Thanks to @Narangor.

### Changed
- Barforge brings the further changes Vorssaint made since Barforge 1.0.7, listed here, except those for the Dynamic Island with its AI Agents and for Fan Control, which Barforge does not include.
- Barforge starts without loading unused Shelf, display and Command Bar services. Active shortcuts and recovery for displays previously left off still work. Thanks to @iva-zhu.
- Window move gestures and edge snapping share pointer events. Starting another drag or handing it to macOS with Option cancels a pending snap. Thanks to @iva-zhu.
- Low disk space alerts repeat at most once every six hours per volume, with an earlier alert if free space drops below half the warning threshold. Thanks to @ywu73.

### Fixed
- With finer volume steps on, the volume keys keep working on USB outputs that lack a compatible main volume control: macOS handles each press itself, still in fine steps. Thanks to @royhenengel and @Snrlx-Media.
- Mic Mute keeps its observers for input controls that did not change, and rechecks mute immediately on device notifications. Thanks to @howardyu60211 and @hash00.
- Cleaner keeps preferences, support files and caches it can match to audio plugins found in the standard plugin folders. It checks again before moving a selected item to the Trash. Thanks to @heisdanne and @imuhammadnadeem.
- Clipboard history saves copied spreadsheet cells as text and preserves the tabs and line breaks supplied by the spreadsheet. Image and file copies keep their original types. Thanks to @ego1s1.
- macOS handles app switching while an exclusive full-screen game covers the window switcher. Barforge resumes its shortcuts when the game leaves full screen. Thanks to @nh4ttruong.
- If macOS pauses the window switcher's input filter, the switcher waits until it can dismiss the interrupted session before filtering keys and clicks again. Thanks to @GeezusChrotch.
- Settings opens on Macs without a backlit keyboard and only offers keyboard light controls on supported hardware. Thanks to @13v13reddy.
- Super Key waits for a Bluetooth keyboard after login or wake and checks its existing mappings before turning on. Thanks to @iva-zhu.

## [1.0.7] - 2026-11-19

Based on Vorssaint 3.4.4.

### Added
- Your current settings can be saved to the XDG settings file from Settings → Advanced → Backup. The confirmation shows where the file is saved. Barforge applies the file at each launch, so save again after changing settings in the app. Thanks to @whizzzkid.
- The volume and mute of a monitor's built-in speakers can be controlled from Displays settings and the menu panel's mixer when macOS cannot set that output's volume itself. The volume keys work on them too, with a step size and lower and upper limits you choose, and the brightness overlay shows the new level. Thanks to @jairuspace, @sambet1997, @morhaf-ko, @ruvelro and @Wahab417.
- A scrolling screenshot has its own shortcut. You can scroll manually or let Barforge scroll the selected window. Thanks to @EugeneCarldotme.
- The uninstaller can offer to review leftover files when you move the last copy of an app from an Applications folder to the Trash in Finder. The offer starts off and needs Full Disk Access; cleanup still asks for confirmation. Thanks to @zamai and @ilim-cell.
- Holding a modifier key scrolls a mouse wheel faster, from 2× to 15×. Settings → Mouse → Scroll faster while holding a key. Thanks to @VlodekH.

### Changed
- Barforge is based on Vorssaint 3.4.4 and brings the changes Vorssaint made since Barforge 1.0.6, listed here, except those for the Dynamic Island with its AI Agents and for Fan Control, which Barforge does not include.
- Clipboard history searches index the start of long entries and search the remaining text in the background. Searches in different panels keep their own results. Thanks to @iva-zhu.
- The window switcher keeps a list of windows in the background so repeated shortcuts can open it sooner. Current Space filtering and windowless Finder selections are preserved. Thanks to @LeLocTai.
- Keep Awake resumes a manual session after Barforge restarts, with its original end time. Thanks to @stieludv.
- Edge snapping restores a window's previous size only after a real drag of its title bar; a click leaves it snapped.
- Canceling Copy as GIF while it is being prepared leaves the clipboard as it was. Thanks to @oskarsss.

### Fixed
- Monitor speakers that stay silent at zero volume can play again when you turn the volume up. Restoring sound respects the configured volume limit, and the volume keys play the macOS volume click on them. Thanks to @trenaryja.
- Brightness and speaker controls can reach compatible monitors connected through the built-in HDMI converter on certain Macs. Thanks to @davidmessem.
- The uninstaller and cleaner count files next to symbolic links. Nested app components are detected, and wallpaper scans still skip packages. Thanks to @retomi and @salvatoremiceli.
- The disk image installer skips hidden mounts, temporary build images and folders marked with `.vorssaint-no-install`. For images outside Downloads that have no quarantine flag, the option to move the image to the Trash starts unchecked. Thanks to @Zekuath.
- Mic Mute limits repeated writes to unresponsive virtual inputs, including the Teams loopback driver. Bursts of device notifications still trigger an immediate mute check, and a failed manual unmute is reported. Thanks to @JosueM1109.
- The volume mixer gives regular apps launched by another app their own controls and saved levels, including Steam games. Thanks to @binjamshid.
- Clicking a control in the menu bar panel from another app activates the control and keeps the panel open. Thanks to @nodegan.
- Window Layout still snaps a normal drag when macOS Option-drag tiling is enabled. Holding Option hands that drag to macOS. Thanks to @iva-zhu.
- Shelf stays responsive while it prepares a file drag from iCloud or another slow volume. Files inside a package remain protected from moves. Thanks to @iva-zhu.
- Click a window in the frozen screenshot picker to capture its current contents, including visible video, without capturing overlapping apps. Dragging a region still uses the frozen image. Thanks to @iva-zhu.
- The screenshot editor limits image memory across undo and redo, preserves history after a canceled drawing, and avoids keeping a full capture for a small crop. Thanks to @iva-zhu.
- Audio device priority recognizes a returning AirPlay receiver when its session identifier changes and merges its existing duplicates. Other audio devices keep their saved priorities, including devices with the same name. Unavailable entries can be removed from either list. Thanks to @EugeneCarldotme and @TC-Virtuoso.
- If a disabled MacBook display wakes at the lock screen, Barforge waits until you unlock and an external display is active before turning the built-in display off again. Thanks to @jankorbay.
- When a closed-lid Keep Awake session ends, Barforge skips the sleep request while the Mac is plugged in and using an external display. On battery it requests sleep if macOS allows it. Thanks to @ruvelro.
- Tapping Caps Lock toggles capitals when that is its Super Key solo action. Super Key no longer crashes when it reapplies the keyboard mapping at startup, and shortcut recording recognizes Super Key combinations while the mapping starts. Thanks to @iva-zhu and @roypadina.
- Mic Mute remembers each channel's level across upgrades and reconnects. Thanks to @samueljim.
- Routine mixer checks keep per-app volume levels. Thanks to @meowvan666.
- Settings search finds more of the controls Settings shows, including low disk space alerts, scrolling screenshots and Trash cleanup, and opens the section that holds them. Thanks to @MaximilianMauroner.
- Smooth scrolling keeps the normal wheel distance in Barforge's own panels. Thanks to @iva-zhu.
- The last Homebrew log can be reopened from App Updates, even with the Homebrew page off. It stays until you clear it, run another command or quit. Thanks to @iva-zhu.
- Command Bar converts mixed feet and inches, such as `5ft 11 in cm`. Thanks to @andy-kelly.
- The uninstaller's setup controls stay reachable in small windows.
- A partial settings file in `~/.config/barforge` leaves the local preferences it does not declare untouched.
- Switching a DDC monitor to software dimming cancels its pending hardware brightness writes.

## [1.0.7-beta.2] - 2026-11-18

Based on Vorssaint 3.4.4.

### Added
- Your current settings can be saved to the XDG settings file from Settings → Advanced → Backup. The confirmation shows where the file is saved. Barforge applies the file at each launch, so save again after changing settings in the app. Thanks to @whizzzkid.

### Changed
- Barforge brings the further changes Vorssaint made since 1.0.7-beta.1, listed here, except those for the Dynamic Island and Fan Control, which Barforge does not include.
- Clipboard history searches index the start of long entries and search the remaining text in the background. Searches in different panels keep their own results. Thanks to @iva-zhu.
- The window switcher keeps a list of windows in the background so repeated shortcuts can open it sooner. Current Space filtering and windowless Finder selections are preserved. Thanks to @LeLocTai.

### Fixed
- Monitor speakers that stay silent at zero volume can play again when you turn the volume up. Restoring sound respects the configured volume limit, and the volume keys play the macOS volume click on them. Thanks to @trenaryja.
- Brightness and speaker controls can reach compatible monitors connected through the built-in HDMI converter on certain Macs. Thanks to @davidmessem.
- The uninstaller and cleaner count files next to symbolic links. Nested app components are detected, and wallpaper scans still skip packages. Thanks to @retomi and @salvatoremiceli.
- The disk image installer skips hidden mounts, temporary build images and folders marked with `.vorssaint-no-install`. For images outside Downloads that have no quarantine flag, the option to move the image to the Trash starts unchecked. Thanks to @Zekuath.
- Mic Mute limits repeated writes to unresponsive virtual inputs, including the Teams loopback driver. Bursts of device notifications still trigger an immediate mute check, and a failed manual unmute is reported. Thanks to @JosueM1109.
- The volume mixer gives regular apps launched by another app their own controls and saved levels, including Steam games. Thanks to @binjamshid.
- Clicking a control in the menu bar panel from another app activates the control and keeps the panel open. Thanks to @nodegan.
- Window Layout still snaps a normal drag when macOS Option-drag tiling is enabled. Holding Option hands that drag to macOS. Thanks to @iva-zhu.
- Shelf stays responsive while it prepares a file drag from iCloud or another slow volume. Files inside a package remain protected from moves. Thanks to @iva-zhu.
- Click a window in the frozen screenshot picker to capture its current contents, including visible video, without capturing overlapping apps. Dragging a region still uses the frozen image. Thanks to @iva-zhu.
- The screenshot editor limits image memory across undo and redo, preserves history after a canceled drawing, and avoids keeping a full capture for a small crop. Thanks to @iva-zhu.
- Audio device priority recognizes a returning AirPlay receiver when its session identifier changes and merges its existing duplicates. Other audio devices keep their saved priorities, including devices with the same name. Unavailable entries can be removed from either list. Thanks to @EugeneCarldotme and @TC-Virtuoso.

## [1.0.7-beta.1] - 2026-11-15

Based on Vorssaint 3.4.4.

### Added
- The volume and mute of a monitor's built-in speakers can be controlled from Displays settings and the menu panel's mixer when macOS cannot set that output's volume itself. The volume keys work on them too, with a step size and lower and upper limits you choose, and the brightness overlay shows the new level. Thanks to @jairuspace, @sambet1997, @morhaf-ko, @ruvelro and @Wahab417.
- A scrolling screenshot has its own shortcut. You can scroll manually or let Barforge scroll the selected window. Thanks to @EugeneCarldotme.
- The uninstaller can offer to review leftover files when you move the last copy of an app from an Applications folder to the Trash in Finder. The offer starts off and needs Full Disk Access; cleanup still asks for confirmation. Thanks to @zamai and @ilim-cell.
- Holding a modifier key scrolls a mouse wheel faster, from 2× to 15×. Settings → Mouse → Scroll faster while holding a key. Thanks to @VlodekH.

### Changed
- Barforge is based on Vorssaint 3.4.4 and brings the changes Vorssaint made since Barforge 1.0.6, listed here, except those for the Dynamic Island with its AI Agents, which Barforge does not include.
- Keep Awake resumes a manual session after Barforge restarts, with its original end time. Thanks to @stieludv.
- Edge snapping restores a window's previous size only after a real drag of its title bar; a click leaves it snapped.
- Canceling Copy as GIF while it is being prepared leaves the clipboard as it was. Thanks to @oskarsss.

### Fixed
- If a disabled MacBook display wakes at the lock screen, Barforge waits until you unlock and an external display is active before turning the built-in display off again. Thanks to @jankorbay.
- When a closed-lid Keep Awake session ends, Barforge skips the sleep request while the Mac is plugged in and using an external display. On battery it requests sleep if macOS allows it. Thanks to @ruvelro.
- Tapping Caps Lock toggles capitals when that is its Super Key solo action. Super Key no longer crashes when it reapplies the keyboard mapping at startup, and shortcut recording recognizes Super Key combinations while the mapping starts. Thanks to @iva-zhu and @roypadina.
- Mic Mute remembers each channel's level across upgrades and reconnects. Thanks to @samueljim.
- Routine mixer checks keep per-app volume levels. Thanks to @meowvan666.
- Settings search finds more of the controls Settings shows, including low disk space alerts, scrolling screenshots and Trash cleanup, and opens the section that holds them. Thanks to @MaximilianMauroner.
- Smooth scrolling keeps the normal wheel distance in Barforge's own panels. Thanks to @iva-zhu.
- The last Homebrew log can be reopened from App Updates, even with the Homebrew page off. It stays until you clear it, run another command or quit. Thanks to @iva-zhu.
- Command Bar converts mixed feet and inches, such as `5ft 11 in cm`. Thanks to @andy-kelly.
- The uninstaller's setup controls stay reachable in small windows.
- A partial settings file in `~/.config/barforge` leaves the local preferences it does not declare untouched.
- Switching a DDC monitor to software dimming cancels its pending hardware brightness writes.

## [1.0.6] - 2026-11-09

Based on Vorssaint 3.4.3.

### Added
- An optional Disk Analyzer shows what fills a disk or folder as rings or tiles. Hard links and APFS clones count once, apps and other packages count as one item until you open them, and a disk scan also shows hidden, purgeable and free space. Collect files and folders, then move them to the Trash together after a 5-second countdown you can stop. Open it from the Utilities section of the panel, a disk's tools, the quick panel, the Command Bar or the menu bar icon's right-click menu. Install it under Settings → Features. Without Full Disk Access, protected folders count as hidden space.
- `Barforge --disk-usage PATH` prints what the Disk Analyzer counts for a folder, without opening a window.
- The window switcher can ignore hover selection while preserving clicks, keyboard navigation and hovered-window closing. Overflowing icon rows still slide at their edges. The option starts off. Thanks to @victorioustr.
- Edge snapping can restore a window's previous size when it is dragged by its title bar, preserving manual resizing and using the size confirmed by the app. The option starts off and respects ignored apps. Thanks to @nisayera.
- Both uninstaller result views offer a Select all checkbox with a mixed state, including optional rows when explicitly selected and preserving removal safeguards. Thanks to @heyseere.
- Settings can live in your dotfiles: at each normal launch Barforge reads an optional `~/.config/barforge/settings.plist`, or the `barforge` folder under an absolute `XDG_CONFIG_HOME`, and applies only the settings it declares. Other preferences and snippets stay local, and the file is only read. See [Keeping settings in your dotfiles](docs/TROUBLESHOOTING.md#keeping-settings-in-your-dotfiles).

### Changed
- Barforge brings the further changes Vorssaint made after 3.4.3 since Barforge 1.0.5, listed here, except those for the Dynamic Island with its AI Agents, which Barforge does not include.
- The menu bar network rates keep their arrows in a fixed column at the left, with the values right-aligned beside them. The block keeps its width.
- GIF exports can retain the full edited resolution and offer scale and frame-rate controls, with captions kept proportional at smaller sizes. Thanks to @COMEBACKISREAL.
- Large clipboard images can be resized before opening in the screenshot editor, preserving native image formats, the primary HEIC image and its orientation. Thanks to @kit101.
- Supported DDC monitors can use software picture dimming instead of hardware brightness commands, with pending brightness changes cancelled when switching modes. Thanks to @yavuzmeteafsar.
- Keep Awake and Quick Snippet Menu shortcuts can be cleared without disabling their features, remain cleared after restarts and backup imports, and check conflicts when reset. Thanks to @maxmeis.
- Clipboard history remembers the list window's position after moves and resizes, keeping it visible when displays change. Thanks to @maxmeis.

### Fixed
- The per-core CPU bars on M5 Pro and M5 Max show Super and Performance cores as separate groups instead of one undivided CPU group. These chips tag their Super clusters "P" and their Performance clusters "M" in the device tree.
- Save as GIF and Copy as GIF export faster and use less memory, decoding the recording in order and encoding on the GPU when supported, with the existing encoder as a fallback.
- The window switcher opens and switches more efficiently, reduces flashes when restoring minimized windows and cancels outdated activation requests after a newer selection. Thanks to @zhanghao87.
- The window switcher keeps its opening shortcuts working during secure input, including All windows and quick modifier releases. Q/W remain unavailable in this mode and are blocked while the switcher owns the selection. Thanks to @phatina.
- Focus follows mouse recovers keyboard focus when the usual no-raise activation fails, while preserving window order when Bring the window to the front is off. Thanks to @jerome-queck.
- Window dragging and resizing find the target when an app's child controls cannot be identified through Accessibility, with bounded queries to limit delays from unresponsive apps. Thanks to @carlhuareforge.
- Mic Mute also uses input volume and reapplies supported mute controls when another app changes them, while preserving each microphone's previous channel settings for restoration. Device and app limitations still apply. Thanks to @samueljim.
- Volume mixer smooths volume changes and applies mute immediately across interruptions in captured audio. Thanks to @Chubi01.
- Brightness controls correctly validate DDC replies and refresh previously cached monitor ranges. Thanks to @nikigan.
- Recording previews and exports reuse GPU rendering resources to reduce memory growth, while preserving the orientation of imported videos. Thanks to @Zekuath and @zepeng-jin.
- Picking a clipboard entry in Windows App or Microsoft Remote Desktop leaves it copied for manual paste, avoiding a stray "v" in the remote session. Thanks to @mevichitra.
- Compact media workspaces use one scroll region, keeping controls reachable and allowing floating panels to grow again when more space becomes available. Thanks to @kit101.
- Command Bar outlines selected results and actions so the selection remains visible on dark surfaces, preserving red for destructive actions. Thanks to @heyseere.
- The Cleaner leaves an Application Support folder named after a vendor's domain alone while an app of that vendor is installed.
- The menu panel's Controls section lists Smooth scrolling with the other scrolling switches.

## [1.0.6-beta.1] - 2026-11-03

Based on Vorssaint 3.4.3.

### Changed
- The menu bar network rates keep their arrows in a fixed column at the left, with the values right-aligned beside them. The block keeps its width.

### Fixed
- The per-core CPU bars on M5 Pro and M5 Max show Super and Performance cores as separate groups instead of one undivided CPU group. These chips tag their Super clusters "P" and their Performance clusters "M" in the device tree.

## [1.0.5] - 2026-11-02

Based on Vorssaint 3.4.3.

### Added
- The CPU apps list in the menu panel and the CPU detail view has an All users switch that also lists other users' processes, such as root and system daemons, by CPU load. It starts off. The GPU list already includes every user.

### Changed
- Barforge is based on Vorssaint 3.4.3. Barforge 1.0.4 already brought nearly all of its changes; the one still missing is the Zoom change below. Those for the Dynamic Island with its AI Agents and for Fan Control stay out, as Barforge does not include them.
- Zoom keeps only Pinch Zoom, which turns a modifier and mouse-wheel movement into pinch gestures in supported apps. The keyboard Zoom option, which zoomed the window under the pointer through the app's own zoom, is gone. Settings → Mouse → Zoom.

## [1.0.4] - 2026-10-29

Based on Vorssaint 3.4.2.

### Added
- The window switcher has an optional All windows shortcut that cycles through individual windows across apps in every layout, including Large icons. Settings → Window switcher → All windows. Thanks to BrainAPP for the suggestion.
- The menu panel's mixer sliders can be adjusted with a mouse wheel or trackpad. Thanks to @JB-OD.
- An optional Zoom feature turns a modifier and mouse-wheel movement into app zoom or pinch gestures, with separate controls and scroll exceptions. Thanks to @ahmadhatahet.
- An optional Quit apps panel can request normal quits for one app, all apps or all except the current app, with a saved list of apps to keep running. Thanks to @thedankest.
- Command Bar converts days, weeks and fixed 365-day years, with English and Portuguese unit names. Thanks to @asim-sde.
- Settings backups can be exported or imported with `--export-settings FILE` and `--import-settings FILE`; importing requires the app to be closed. Thanks to @DrakeEvans.
- Clipboard history can show source app icons in list view. The option starts off and preserves file icons and selection controls. Settings → Clipboard history → Show source app icons in list view. Thanks to @ywu73.
- Screenshots can copy only image data, without a file URL, for apps that otherwise paste the file instead of its image. Settings → Screenshot → Copy as image only.
- Quit on close can handle selected menu bar apps that keep a Dock icon after their last window closes. The list starts empty, and existing exceptions still apply. Settings → Quit on close → Menu bar apps to quit.
- Window layout can reserve space for Stage Manager when maximizing or arranging windows, including the green-button override. Settings → Window layout → Reserve space for Stage Manager.
- Switch Spaces by dragging a button now accepts the middle mouse button, including upward drags for Mission Control and downward drags for App Exposé. A short click keeps its normal behavior. Settings → Mouse → Mouse button shortcuts.
- Volume mixer has its own slider for the alert volume under System sounds, the level macOS uses for alerts and sound effects.

### Changed
- Barforge brings the further changes Vorssaint made after 3.4.2 since Barforge 1.0.3, listed here, except those for the Dynamic Island with its AI Agents and for Fan Control, which Barforge does not include.
- The menu bar icon's right-click menu is grouped more clearly. Keep awake stays at the top, followed by Settings…, About Barforge and Check for updates…, then the tools from Homebrew to Open shelf, and Quit Barforge at the bottom, each group set apart by a separator.
- The right-click menu's Kill Process entry reads Kill Process…, since it opens a list to pick from.
- Homebrew opens installer, setup and password-required commands in the default app for Unix executables, without Terminal Automation consent. Barforge no longer asks for Automation access to Terminal. Thanks to @hertza-haeon.
- Snippet lists in Settings and the library use alphabetical order. Thanks to @Zekuath.
- The window switcher allows up to 10 columns while preserving Auto and screen-width limits. Settings → Window switcher → Options → Maximum columns. Thanks to @EugeneCarldotme.
- Clipboard history uses a smaller decoded-thumbnail cache while keeping the window preview cache unchanged.
- Shelf's Remove items after dropping explains that holding ⌥ Option while dragging always copies files instead of moving them.

### Fixed
- Display controls restore manually disabled monitors to their off state after wake while keeping the last usable display on. Explicit restoration remains available. Thanks to @Fenrir200678.
- Network readings avoid counting mirrored virtual interfaces twice, keep routed bridges counted and start a fresh baseline when switching connections to prevent false traffic spikes. Thanks to @Zekuath.
- Super key modifiers reach session-based hotkey tools regardless of startup order, including after login. Shortcut recording still owns the source key and its solo actions. Thanks to @complicat9d for the diagnosis.
- The uninstaller checks Homebrew again for each app and pauses removal when its package status cannot be verified, with a refresh action to retry. Thanks to @tzimpel.
- URL Cleaner cleans Safari links that carry rich previews, preserving supported previews and removing tracking from their navigation addresses. Thanks to @anschmieg for the diagnosis.
- Shelf copies files dragged from inside app packages or libraries, preserving the originals. Ordinary files and whole packages can still move. Thanks to @Dexist-hub.
- Image exports and newly saved profiles preserve a zero watermark margin. Thanks to @JeanBaeez.
- URL Cleaner rules added from links with login details or ports now match the intended site. Previously saved rules containing login details or ports need to be added again. Thanks to @g1obalworlds.
- Quit Protection follows changes to macOS app-switcher shortcuts and respects required Fn, preventing unprotected quits after Barforge's switcher closes. Thanks to @ruvelro.
- The radial menu's action editor keeps its file picker over the editor window, avoiding an invisible panel on multi-display setups. Thanks to @saiganeshreddy7.
- Mic Mute describes its device-control limits and reports known failures even when no microphone could be changed. Siri and some apps may still hear audio. Thanks to @sarat03 for the diagnosis.
- The onboarding feature picker stays responsive when scrolling. Thanks to @yousefhamza.
- Ultra-wide wallpaper previews stay within their own grid cells. Thanks to @ozanuslan.
- Command Bar finds English built-in commands and system answers when the interface uses another language. Thanks to @ywu73.
- Extra Brightness keeps app windows visible in Mission Control's desktop thumbnails. Thanks to @othmanehousni.
- Features keeps its rows and scroll position stable when restart and unused-feature notices change.
- The window switcher can travel directly to fullscreen and hidden-Space windows, recover their titles and observe closing without repeating a delivered close request.
- Opening the window switcher uses fewer Accessibility requests when many windows are open.
- The window switcher's search field stays within its panel and remains readable on light backgrounds and Liquid Glass.
- Focus follows mouse preserves window order when Bring the window to the front is off.
- Quit on close ignores confirmed stale surfaces left by closed windows while preserving minimized windows and windows on other Spaces.
- The menu bar panel recovers from interrupted closes so later clicks can open it again.
- Recent captures keeps its Clear history confirmation open and removes a pending confirmation when the palette closes.
- The screenshot editor copies the latest edits when an earlier automatic copy is still pending.
- Volume mixer preserves gain on supported multichannel outputs and rebuilds its audio capture when device formats or sample rates change.
- Disk-space alerts refresh capacity readings and avoid treating a smaller capacity estimate as the only available free space.
- System monitor recognizes the alternate M1 CPU sensor layout and the measured 14-core M4 Max configuration while preserving readings on other Max models.
- Power can use desktop DC input when the adapter reading is unavailable, without presenting it as system-only consumption.
- Scrolling screenshots preserve the selected width, keep sparse Terminal output aligned and continue through smaller overlaps on long pages, including blank spacing and low-contrast content.
- Volume mixer leaves Discord and Teams audio untouched by default to prevent call echo when sharing audio. Their app menus can re-enable volume control, with a reminder to turn it off before sharing; saved levels and outputs are preserved.
- Volume mixer no longer cuts off buffered sound or replays it late after short gaps in captured audio.
- Screen recordings avoid loud noise from 16-bit USB microphones.

## [1.0.4-beta.3] - 2026-10-28

Based on Vorssaint 3.4.2.

### Added
- The menu panel's mixer sliders can be adjusted with a mouse wheel or trackpad. Thanks to @JB-OD.
- An optional Zoom feature turns a modifier and mouse-wheel movement into app zoom or pinch gestures, with separate controls and scroll exceptions. Thanks to @ahmadhatahet.
- An optional Quit apps panel can request normal quits for one app, all apps or all except the current app, with a saved list of apps to keep running. Thanks to @thedankest.
- Command Bar converts days, weeks and fixed 365-day years, with English and Portuguese unit names. Thanks to @asim-sde.
- Settings backups can be exported or imported with `--export-settings FILE` and `--import-settings FILE`; importing requires the app to be closed. Thanks to @DrakeEvans.
- Clipboard history can show source app icons in list view. The option starts off and preserves file icons and selection controls. Settings → Clipboard history → Show source app icons in list view. Thanks to @ywu73.

### Changed
- Barforge brings the further changes Vorssaint made since 1.0.4-beta.2, listed here, except those for the Dynamic Island, which Barforge does not include.
- Homebrew opens installer, setup and password-required commands in the default app for Unix executables, without Terminal Automation consent. Barforge no longer asks for Automation access to Terminal. Thanks to @hertza-haeon.
- Snippet lists in Settings and the library use alphabetical order. Thanks to @Zekuath.
- The window switcher allows up to 10 columns while preserving Auto and screen-width limits. Settings → Window switcher → Options → Maximum columns. Thanks to @EugeneCarldotme.

### Fixed
- The radial menu's action editor keeps its file picker over the editor window, avoiding an invisible panel on multi-display setups. Thanks to @saiganeshreddy7.
- Mic Mute describes its device-control limits and reports known failures even when no microphone could be changed. Siri and some apps may still hear audio. Thanks to @sarat03 for the diagnosis.
- The onboarding feature picker stays responsive when scrolling. Thanks to @yousefhamza.
- Ultra-wide wallpaper previews stay within their own grid cells. Thanks to @ozanuslan.
- Command Bar finds English built-in commands and system answers when the interface uses another language. Thanks to @ywu73.
- Extra Brightness keeps app windows visible in Mission Control's desktop thumbnails. Thanks to @othmanehousni.

## [1.0.4-beta.2] - 2026-10-25

Based on Vorssaint 3.4.2.

### Added
- Screenshots can copy only image data, without a file URL, for apps that otherwise paste the file instead of its image. Settings → Screenshot → Copy as image only.
- Quit on close can handle selected menu bar apps that keep a Dock icon after their last window closes. The list starts empty, and existing exceptions still apply. Settings → Quit on close → Menu bar apps to quit.
- Window layout can reserve space for Stage Manager when maximizing or arranging windows, including the green-button override. Settings → Window layout → Reserve space for Stage Manager.
- Switch Spaces by dragging a button now accepts the middle mouse button, including upward drags for Mission Control and downward drags for App Exposé. A short click keeps its normal behavior. Settings → Mouse → Mouse button shortcuts.
- Volume mixer has its own slider for the alert volume under System sounds, the level macOS uses for alerts and sound effects.

### Changed
- Barforge brings the further changes Vorssaint made after 3.4.2, listed here, except those for the Dynamic Island and Fan Control, which Barforge does not include.
- Clipboard history uses a smaller decoded-thumbnail cache while keeping the window preview cache unchanged.
- Shelf's Remove items after dropping explains that holding ⌥ Option while dragging always copies files instead of moving them.

### Fixed
- Features keeps its rows and scroll position stable when restart and unused-feature notices change.
- The window switcher can travel directly to fullscreen and hidden-Space windows, recover their titles and observe closing without repeating a delivered close request.
- Opening the window switcher uses fewer Accessibility requests when many windows are open.
- The window switcher's search field stays within its panel and remains readable on light backgrounds and Liquid Glass.
- Focus follows mouse preserves window order when Bring the window to the front is off.
- Quit on close ignores confirmed stale surfaces left by closed windows while preserving minimized windows and windows on other Spaces.
- The menu bar panel recovers from interrupted closes so later clicks can open it again.
- Recent captures keeps its Clear history confirmation open and removes a pending confirmation when the palette closes.
- The screenshot editor copies the latest edits when an earlier automatic copy is still pending.
- Volume mixer preserves gain on supported multichannel outputs and rebuilds its audio capture when device formats or sample rates change.
- Disk-space alerts refresh capacity readings and avoid treating a smaller capacity estimate as the only available free space.
- System monitor recognizes the alternate M1 CPU sensor layout and the measured 14-core M4 Max configuration while preserving readings on other Max models.
- Power can use desktop DC input when the adapter reading is unavailable, without presenting it as system-only consumption.
- Scrolling screenshots preserve the selected width, keep sparse Terminal output aligned and continue through smaller overlaps on long pages, including blank spacing and low-contrast content.
- Volume mixer leaves Discord and Teams audio untouched by default to prevent call echo when sharing audio. Their app menus can re-enable volume control, with a reminder to turn it off before sharing; saved levels and outputs are preserved.
- Volume mixer no longer cuts off buffered sound or replays it late after short gaps in captured audio.
- Screen recordings avoid loud noise from 16-bit USB microphones.

## [1.0.4-beta.1] - 2026-10-24

Based on Vorssaint 3.4.2.

### Changed
- The menu bar icon's right-click menu is grouped more clearly. Keep awake stays at the top, followed by Settings…, About Barforge and Check for updates…, then the tools from Homebrew to Open shelf, and Quit Barforge at the bottom, each group set apart by a separator.
- The right-click menu's Kill Process entry reads Kill Process…, since it opens a list to pick from.

## [1.0.3] - 2026-10-24

Based on Vorssaint 3.4.2.

### Added
- The menu bar icon's right-click menu has Homebrew, Kill Process and Port Manager entries above Uninstall an app…, each opening Settings on its page. Each appears only while its feature is installed.

### Changed
- Barforge is based on Vorssaint 3.4.2 and also brings the changes Vorssaint made after it so far. Both are listed here, except those for the Dynamic Island, which Barforge does not include.
- Barforge has beta versions. They are offered only with Settings → About → Updates → Receive beta updates switched on, which a beta turns on by itself; Barforge 1.0.3 and other stable versions do not receive them otherwise.
- Command Bar accepts British unit spellings and spaced fluid-ounce names.
- The window switcher's icon row, previews and hints use Liquid Glass when available and enabled.
- An available update no longer turns the menu bar icon blue, which barely stood out on a blue menu bar. The banner in the menu bar panel still announces it, and the icon stays shown while one is waiting even when it is set to hide beside the menu bar metrics.
- Feedback goes to Barforge instead of the Vorssaint project. Continue on GitHub in the feedback window opens the bug report or feature request form of rfoerthe/barforge in the browser, filled in with the text and, if selected, the technical details, and the issue is filed only once it is submitted there. Issues are public and can be answered. A text too long for the link is put on the clipboard to paste into the form.
- Check for updates… in the menu bar icon's right-click menu opens Settings on About, where the Updates section shows the check and its result.

### Fixed
- After the menu bar icon was clicked several times in a row, a click on an entry in the menu bar panel could close the panel instead of opening the entry.
- The cleaner leaves system log files out of app leftovers.
- Command Bar handles extreme date offsets without crashing and keeps tiny non-temperature unit conversions from reading as zero.
- Clipboard history ignores marked temporary content and restores the previous copy without another notice, while preserving ordinary copies and sensitive-text filtering.
- Pinned GPU, temperature and fan menu bar readings follow the selected System monitor update interval.
- Volume mixer recognizes headphones from their Core Audio device information, including models whose names do not say headphones.
- Screenshot area selection keeps its crosshair over other apps, and card shadows follow the captured window's own rounded corners.
- Looking for updates with beta updates switched on no longer reports "Check failed: -" when GitHub briefly answers with an empty list of releases; Barforge asks again a few seconds later. A check that does fail names the reason, such as the HTTP status.

## [1.0.3-beta.2] - 2026-10-23

Based on Vorssaint 3.4.2.

### Changed
- Barforge brings the changes Vorssaint made after 3.4.2 so far, listed below, except the one for the Dynamic Island, which Barforge does not include.
- Command Bar accepts British unit spellings and spaced fluid-ounce names.
- The window switcher's icon row, previews and hints use Liquid Glass when available and enabled.
- An available update no longer turns the menu bar icon blue, which barely stood out on a blue menu bar. The banner in the menu bar panel still announces it, and the icon stays shown while one is waiting even when it is set to hide beside the menu bar metrics.
- Feedback goes to Barforge instead of the Vorssaint project. Continue on GitHub in the feedback window opens the bug report or feature request form of rfoerthe/barforge in the browser, filled in with the text and, if selected, the technical details, and the issue is filed only once it is submitted there. Issues are public and can be answered. A text too long for the link is put on the clipboard to paste into the form.
- Check for updates… in the menu bar icon's right-click menu opens Settings on About, where the Updates section shows the check and its result.

### Fixed
- The cleaner leaves system log files out of app leftovers.
- Command Bar handles extreme date offsets without crashing and keeps tiny non-temperature unit conversions from reading as zero.
- Clipboard history ignores marked temporary content and restores the previous copy without another notice, while preserving ordinary copies and sensitive-text filtering.
- Pinned GPU, temperature and fan menu bar readings follow the selected System monitor update interval.
- Volume mixer recognizes headphones from their Core Audio device information, including models whose names do not say headphones.
- Screenshot area selection keeps its crosshair over other apps, and card shadows follow the captured window's own rounded corners.
- Looking for updates with beta updates switched on no longer reports "Check failed: -" when GitHub briefly answers with an empty list of releases; Barforge asks again a few seconds later. A check that does fail names the reason, such as the HTTP status.

## [1.0.3-beta.1] - 2026-10-21

Based on Vorssaint 3.4.2.

### Changed
- Barforge is based on Vorssaint 3.4.2 and brings its changes listed below, except those for the Dynamic Island, which Barforge does not include.
- Barforge has beta versions. They are offered only with Settings → About → Updates → Receive beta updates switched on, which a beta turns on by itself; Barforge 1.0.2 and other stable versions do not receive them otherwise.

## [1.0.2] - 2026-10-20

Based on Vorssaint 3.4.1.

### Changed
- Barforge updates itself again, from the releases of rfoerthe/barforge. It looks for a new version after launch and then hourly, and installs one only when the disk image and the app inside are signed with the same Developer ID as the running Barforge and notarized by Apple, so a Vorssaint release never replaces it. Settings → About → Updates switches the check off, includes betas and shows the release notes first, as in Vorssaint, and the menu bar icon's right-click menu offers Check for updates… again. Barforge 1.0.1 and earlier do not update themselves: install 1.0.2 once from the releases page, and later versions arrive on their own.
- A build that is not signed with a Developer ID says in Settings → About → Updates that it cannot update itself.
- Settings in the menu bar panel, and every other way to open Settings, closes the panel, so only the Settings window stays on screen. The panel can still be opened again beside it.

## [1.0.1] - 2026-10-20

Based on Vorssaint 3.4.1.

### Changed
- The menu bar icon and the in-app mark show the anvil with a window through its waist, so the one-color mark no longer reads as a solid blot. The app icon stays as it is.
- The About tab, onboarding and What's New show the full-resolution app icon, the same picture as the README logo, instead of the one-color mark on a dark tile.
- The menu bar panel no longer shows the mark above its tabs, so the panel starts right with the tab bar.

## [1.0.0] - 2026-10-20

Based on Vorssaint 3.4.1.

### Added
- Logitech MX Master 3, 3S and 4 mice can give every button, the gesture or thumb button and the thumb wheel an action, with gesture sets for windows, media, zoom and panning, over a Bolt or Unifying receiver or Bluetooth. Settings → Mouse & Trackpad → Logitech MX mice.
- The same panel sets pointer speed and a second speed to switch to, SmartShift and its sensitivity, scrolling force and wheel direction, and on the MX Master 4 haptic feedback and the haptic sense panel's pressure point. Each connected mouse shows its battery charge.
- The System card lists each fan and its current speed. Settings → Monitor → System → Fan speed.

### Changed
- Barforge needs macOS 26 Tahoe or later.
- The fork is called Barforge, with its own anvil icon and the bundle identifier `de.foerther.barforge`, as Vorssaint's trademark policy asks of forks. It installs as Barforge.app and shares no settings or permissions with Vorssaint or an earlier build of the fork: export your settings there under Settings → Advanced → Backup, remove an earlier fork build with its fan helper (Settings → Advanced → Uninstall completely), then install Barforge, import the settings and grant its permissions again.
- A new app icon: a lit, bevelled anvil on a light tile. The Dock icon on macOS 26 shows the anvil in two tones, its lit top and bevels lighter than the body, and keeps its light, dark and tinted looks, and the menu bar icon and the in-app mark take the new anvil outline.
- Barforge has its own version numbers, starting with 1.0.0, based on Vorssaint 3.4.1. Settings → About shows both. Release notes and What's New list Barforge's changes first, then those of the Vorssaint releases a version brings.
- Settings → About names Vorssaint as the original project, says Barforge is an unofficial version it does not endorse, and links the GPL. GitHub links lead to rfoerthe/barforge.
- Barforge does not update itself, so no Vorssaint release replaces it: new versions come from its releases page, and the menu bar icon's right-click menu offers no Check for updates….
- Settings no longer offers donations, Discord or X for the original project, and no support note follows an update.
- The speed test in the Network card measures latency, download and upload one after the other, each as a bar with its value in ms or Mbps, updated four times a second while it runs; download and upload take about ten seconds each, and their result is the mean of the readings after the first 2.5 seconds of ramp-up. Results on fast fibre lines now match breitbandmessung.de: about 6 ms, 1000 to 1060 and 545 Mbps on a 1000/500 line, where the test showed 65 ms, 394 and 198 Mbps before. It measures against Apple's networkQuality servers and falls back to Cloudflare when they do not answer, and a running test can be stopped.
- The Network card's apps using network list starts folded behind an arrow, like the CPU apps list. Per-app traffic is measured only while the list is open.

### Removed
- Fan Control. Barforge no longer sets fan speeds or temperature curves and ships no privileged fan helper, so it never asks to add a background item for one and never writes to the SMC. Fan speeds stay visible, read-only, in the System card and the menu bar; outside the System card they follow the CPU monitor in Settings → Features. Leftover Fan Control settings are deleted on first launch.
- The Dynamic Island, with all its extensions: music, lyrics, queue and live equalizer, notifications, calendar, timers, accessories, downloads and file tools, gestures, the mascot and the AI agents readout for Claude, Codex, OpenCode and GitHub Copilot. Its Settings pages, the features-hub card, the island tour after updates and the brightness prompt go with it. Barforge no longer asks for calendar access, ships no Now Playing adapter and no AI price list, and opens no connection for lyrics, covers, AI prices or agent limits. Command Bar, Shelf, Screenshot, Camera preview, Scratchpad, Quick Launcher, the mixer and brightness keys keep working in their own windows.
- The radial menu's Now Playing item. The Media preset starts with play/pause, next and previous track; a Now Playing item in a saved wheel is dropped.
- The orange and red low-battery color of the menu bar's battery reading, which the island's battery thresholds set.
- Leftover Dynamic Island settings are deleted on first launch.
