# Privacy

Barforge is built to be local-first. Core features run on your Mac, and the app has no account or cloud dashboard. Barforge operates no servers of its own: temporary screenshot and recording links you explicitly choose to create go to services operated by the Vorssaint project, and feedback opens an issue form on GitHub in your browser.

## The short version

- **No account.** There is nothing to sign up for and nobody to log in as.
- **No subscription.** The app is free and stays free, with nothing held back behind a paid tier.
- **No automatic telemetry.** Barforge gathers no usage stats, crash reports or device identifiers. Feedback fills technical details into its GitHub form only when you select them after seeing the complete list.
- **No Barforge analytics or tracking.** There are no analytics kits, no ad networks and no third party tracking anywhere in the app.
- **No data selling.** Barforge never sells personal information or shared screenshots and recordings.
- **Your settings stay put.** Preferences and saved state live in the app's own local storage on your Mac and are never uploaded. You can also supply a settings file in your XDG config folder; the app reads it at launch and writes it only when you choose Save to settings file. A settings export includes your text snippets. Barforge saves these files only where it can enforce owner-only access, including when replacing an existing file.

## What it reads, and where that stays

Everything Barforge shows you, from the CPU and memory load to the temperatures, the battery details, the network rates, the window list, per app volume and the files on the Shelf, is read locally through native macOS APIs and shown to you right there. Those readings are not uploaded automatically.

Clipboard history, including the images and files you copy, lives in the app's local storage on your Mac and never leaves it. Content marked as confidential by its source app is never recorded. Guessing sensitive content from the text is optional and off by default; unmarked passwords can be saved when it is off. Copy text from screen recognizes the text entirely on device with Apple's Vision framework, and the temporary capture is deleted as soon as the text is read. Automatic clearing, when you switch it on, only empties the system clipboard on this Mac: nothing is sent anywhere, and items already saved to your history are left as they are.

Command Bar saves how often you choose an item and a limited set of associations between typed search prefixes and the items you chose, so app and emoji ranking survives a restart. It stores keyed digests of those prefixes locally, not the search text itself, and excludes this learning and its local key from settings backups. You can clear it with Forget learned ranking in Command Bar settings.

Recent Captures keeps up to 12 screenshots, within a 256 MB limit, in the app's private local cache so you can reopen them. Recordings are not duplicated: only their existing path and a small thumbnail are kept. Clear removes that history and its cached images. When a screenshot is copied as a file, its private local PNG is kept temporarily so other apps can finish reading it, then cleaned on later copies once it is older than 24 hours or earlier when the bounded cache fills. None of these local caches is uploaded automatically.

When a feature needs a macOS permission such as Accessibility, Screen Recording or Microphone, that access is used only for the feature it belongs to. Captured content leaves the Mac only when you explicitly share it, from the Share menu or with a temporary link, and the audio of apps you route to AirPlay goes only to the speaker you pick on your local network. The [permissions guide](PERMISSIONS.md) breaks down each permission.

Time Tracking, when you install and turn it on, records when the Mac is locked and unlocked, goes to sleep or sits idle, and nothing about what you do while it is unlocked. Those times, your corrections and your working time rules live in a local SQLite database in the app's private storage, with daily backups next to it. Nothing of it is uploaded; exports are written only where you save them. You can encrypt the database and its backups with SQLCipher (AES-256); it is off by default. The random key is then kept in your login keychain, and Barforge shows it as a recovery key. Copying that key marks it as confidential for clipboard histories. Exports are never encrypted, and copies made before, such as in Time Machine, stay as they were. Taking over Tagwerk's data reads Tagwerk's local database on this Mac and, when that one is encrypted, its key from the keychain after macOS has asked you.

Sleep & Wake reads which apps, drivers and settings keep the Mac from sleeping from macOS itself, and asks for no permission. When you turn on recording, it notes sleep and wake, display sleep, locks, switches between user sessions, shutdowns and the power source with its charge, and once a day reads the system's power log (`pmset -g log`) for the past week. It keeps the times, the reasons macOS gives for sleeping and waking, and the names of the processes that kept the Mac awake together with the names of their requests. Those names can hint at what you were doing, such as a file being downloaded, so they are cut to 120 characters. All of it lives in a local SQLite database in the app's private storage that only your user can read, is kept for 30 days, and is never uploaded or included in a settings backup. Clear History… in Sleep & Wake settings deletes it; uninstalling the feature keeps it for a later reinstall, and uninstalling Barforge removes it.

Manual audio recording uses only the sound sources you select. Microphone-only recording asks for microphone access and does not start screen capture or input tracking. Recording Mac sound uses ScreenCaptureKit and the recorder's existing Core Audio tap selection, with the corresponding macOS recording permissions. Audio-only files are saved locally, with one AAC track per selected source: `.m4a` for one source, or audio-only `.mov` with labelled tracks for both sources. If a selected source supplies no audio buffers, any audio received from the other source is saved with a warning; a take with no audio at all fails. Audio recordings bypass the video editor and do not upload automatically. The recording indicator provides Pause, Resume and Stop; stopping releases the capture sources. Recent captures stores the saved path rather than a second audio copy. Audio that could not be saved remains in the app’s private local recording folder across relaunches and ordinary cleanup. In Screen Recorder settings, you can save or delete these recordings. If an audio device changes during audio-only recording, recording stops with a notification and preserves the recorded part; start another recording to use the new device.

The camera mirror starts only after an explicit action. Its frames go to the local preview and are not saved or uploaded by that feature. Closing the preview, disabling it or locking the Mac stops capture.

## Network connections

Barforge opens only a few kinds of connection, and each one belongs to a visible feature.

1. **The update check, automatic and easy to switch off.** So it can tell you when a newer version exists, Barforge asks GitHub's public releases API at `api.github.com` for the latest release of the fork, [rfoerthe/barforge](https://github.com/rfoerthe/barforge/releases), never of the original project. The request carries only a standard user agent with the app name and its version, and no account, identifier or usage data go along with it. It runs a short while after launch and now and then while the app is open. You can turn it off in Settings under About, and once it is off no update requests are made. If you choose to install an offered update, the disk image comes from GitHub.

2. **The internet speed test, only when you ask.** The optional speed test in the Network section measures latency and your download and upload throughput against Apple's servers at `mensura.cdn-apple.com`, the ones macOS's own `networkQuality` tool uses. If they cannot be reached, it falls back to Cloudflare's public speed endpoints at `speed.cloudflare.com`. This happens only when you start a test yourself, and never on its own. Download and upload run for about ten seconds each, so on a fast line a test moves a gigabyte or more; keep that in mind on a metered connection. The upload is zeros, never your data.

3. **Homebrew actions, only when you use the Homebrew manager.** Search, install and uninstall actions run the local `brew` command, which may contact Homebrew, GitHub and package vendor hosts to search metadata or download files. Popularity badges use Homebrew's public aggregate analytics JSON from `formulae.brew.sh`. Barforge does not send its own analytics, capture passwords or run `brew` as root.

4. **The app update check, only with App updates switched on.** Finding out which apps are behind uses the sources you leave enabled. The Homebrew source runs the local `brew` command, exactly as above. The App Store source sends store identifiers to `uclient-api.itunes.apple.com`, falling back to bundle identifiers at `itunes.apple.com`, along with your Mac's region, to find the current Mac version.

The Online source checks supported public update addresses declared inside installed apps. These requests go to the app developer's server or its release hosting service, including `github.com` and redirected download hosts. The server receives your public IP address and the requested URL, which can reveal which app is being checked. Barforge does not add your app inventory, local paths, account details or device identifiers to these requests, and does not use stored cookies or credentials. The declared URL, including any query parameters it already contains, is sent as provided by the app. These services may process ordinary request data under their own privacy policies.

The Online source also downloads the complete public app catalog from `formulae.brew.sh` as a fallback. That catalog request does not send the names, paths or bundle identifiers of apps on your Mac. Version comparisons happen locally; updates from developer feeds are installed by the app's own updater after you open it.

The check runs when you open the list or press Check now, and on a schedule only if you set one. The three source switches under App updates control these connections independently. Turning off the App Store source stops its store and bundle identifier lookups. Turning off the Online source stops both developer feed requests and public catalog requests on subsequent checks.

5. **Temporary screenshot links, only when you choose to create one.** Creating a link sends the rendered PNG and your chosen expiration of 1, 6 or 24 hours to the Vorssaint service over HTTPS. It does not send your name, account, device identifier or MAC address. On your Mac, the feature keeps only the link, expiration and private deletion token while the link is active, so you can copy it or delete it early. The service holds your public IP address in memory for no more than 24 hours to prevent abuse, while network providers may process normal HTTPS request data under their own policies.

The uploaded PNG is decoded and rebuilt without embedded metadata. The image and its link metadata are permanently deleted when the link expires or you delete it, and the service does not create screenshot backups. Private moderation stores the active link, not another uploaded image, and removes that message when the link ends. Anyone with the link can view, download, save or redistribute the image, and active links are available to the service operator for abuse moderation. Share only with people you trust.

6. **Temporary recording links, only when you choose to create one.** The finished video is compressed on your Mac and sent over HTTPS with the audio you kept and your chosen expiration of 1 or 6 hours. It does not send your name, account or device identifier. On your Mac, the feature keeps only the link, expiration and private deletion token while the link is active. The service temporarily processes your public IP address to prevent abuse, while network providers may process normal HTTPS request data under their own policies.

The service validates and rebuilds the MP4 without its original metadata. The video and link metadata are permanently deleted when the link expires or you delete it, and the service does not create backups. Anyone with the link can view, download, save or redistribute the video, and active links are available to the service operator for abuse moderation. Share only with people you trust.

7. **Feedback, only when you continue to GitHub.** Barforge itself sends nothing. Continue on GitHub opens the bug report or feature request form of [rfoerthe/barforge](https://github.com/rfoerthe/barforge/issues) in your browser, filled in through the link with the category you choose and the text you type. The optional technical details switch adds only the app version and build, update channel, macOS version, Mac model and app language shown in the window. It never includes your name, account, email address, device identifier, logs, screenshots, files or clipboard content. If the text is too long for the link, Barforge puts it on your clipboard for you to paste into the form.

Nothing is filed until you submit the form on GitHub, which needs a GitHub account and happens under GitHub's own privacy policy. The issue is public, and the maintainer can reply to it there. Check the text before you submit it. You can edit the issue on GitHub later, and the maintainer can delete it on request.

8. **Per-app AirPlay, only while you route an app to AirPlay.** The audio of the apps you set to AirPlay in the Volume Mixer is streamed, from memory, to the AirPlay speaker you pick on your local network. Barforge hands it to macOS's own AirPlay stack, which finds the speaker and makes the connection; Barforge does not contact the speaker or any other address itself, and nothing leaves your local network through this feature. Only the routed apps' audio is sent. It is not saved or recorded, and streaming stops as soon as no app is routed to AirPlay or the speaker is disconnected.

That is the entire list. There are no hidden beacons or background uploads.

## Changes to this document

This page describes how the current version of Barforge behaves. If the app's behavior around privacy ever changes, this page changes with it.

## Questions

If anything here is unclear, open a question in [GitHub issues](https://github.com/rfoerthe/barforge/issues), or have a look at [support](../SUPPORT.md).
