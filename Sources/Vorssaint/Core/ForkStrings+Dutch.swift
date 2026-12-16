// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

extension DiskAnalyzerFeatureStrings {
    static let nl = DiskAnalyzerFeatureStrings(
        title: "Schijfanalyse",
        hubDescription: "Bekijk als ringen of tegels wat je schijven vult en verplaats wat je niet meer nodig hebt naar de prullenmand",
        panelCaption: "Bekijk wat je schijven vult",
        openButton: "Open Schijfanalyse",
        settingsCaption: "Scant schijven en mappen en toont de inhoud als ringen of tegels. De resultaten blijven in het geheugen totdat je het venster sluit.",
        disks: "Schijven", folders: "Mappen", scan: "Scan", show: "Toon", scanFolder: "Scan map…",
        usageFormat: "%1$@ gebruikt · %2$@ vrij · %3$@ totaal", keepFolder: "Bewaar in lijst", forgetFolder: "Verwijder uit lijst",
        discardResult: "Verwijder resultaat", scanningFormat: "%@ scannen…", filesFormat: "Bestanden: %@", stop: "Stop", evaluating: "Het resultaat voorbereiden…",
        back: "Vorige", forward: "Volgende", up: "Bovenliggende map", home: "Schijven en mappen",
        rescan: "Scan opnieuw", rescanFolder: "Scan deze map opnieuw", rings: "Ringen", tiles: "Tegels",
        smallerItemsFormat: "Kleinere onderdelen: %d", hiddenSpace: "Verborgen ruimte", purgeableSpace: "Vrij te maken ruimte",
        freeSpace: "Vrije ruimte", hiddenHelp: "Gebruikte ruimte die niet kon worden gescand",
        purgeableHelp: "Ruimte die macOS zelf kan vrijmaken, zoals caches en lokale momentopnamen",
        emptyFolder: "Deze map is leeg", showInFinder: "Toon in Finder", openInTerminal: "Open in Terminal",
        quickLook: "Geef snel weer", addToCollector: "Voeg toe aan verzamelbak", removeFromCollector: "Verwijder uit verzamelbak",
        showPackageContents: "Toon pakketinhoud", collector: "Verzamelbak",
        collectorHint: "Sleep onderdelen hierheen of druk op ⌘⌫", moveToTrash: "Verplaats naar prullenmand",
        countdownFormat: "Over %d s naar de prullenmand", itemsFormat: "Onderdelen: %1$d · %2$@", removeAll: "Verwijder alles",
        refuseSpace: "Deze ruimte kan niet naar de prullenmand worden verplaatst", refuseSystemFormat: "‘%@’ is nodig voor macOS",
        refuseTimeMachine: "Verwijder Time Machine-reservekopieën in Time Machine", refuseLockedFormat: "‘%@’ is beveiligd",
        refuseFolderFormat: "De map ‘%@’ is alleen-lezen", refuseVolumeFormat: "De schijf ‘%@’ is alleen-lezen",
        trashFailedFormat: "Niet naar de prullenmand verplaatst: %d", fullDiskAccessTitle: "Sommige mappen konden niet worden gelezen",
        fullDiskAccessMessage: "Verleen volledige schijftoegang om ze mee te nemen. Tot die tijd wordt hun ruimte als verborgen getoond.",
        openSettings: "Open Instellingen")
}

extension FanSpeedStrings {
    static let nl = FanSpeedStrings(
        title: "Ventilatorsnelheid",
        fanNameFormat: "Ventilator %d",
        rpmFormat: "%d tpm"
    )
}

extension LogitechMXStrings {
    static let nl = LogitechMXStrings(
        title: "Logitech MX-muizen",
        caption: "Wijs functies toe aan alle knoppen en wielen van een MX Master 3, 3S of 4, zoals in Logi Options+.",
        noDevice: "Geen MX Master 3, 3S of 4 gevonden. Zet de muis aan en verbind deze via de ontvanger of Bluetooth.",
        optionsPlusWarning: "Logi Options+ is actief en wijst functies toe aan dezelfde knoppen, waardoor elke druk twee dingen zou doen. Stop Logi Options+ zolang je deze instellingen gebruikt.",
        inputMonitoringName: "Invoer vastleggen",
        inputMonitoringExplain: "Laat Barforge een Logitech MX-muis via Bluetooth aansturen. Meestal is toestemming voor Toegankelijkheid al genoeg; een ontvanger heeft dit niet nodig.",
        bluetoothBlocked: "Er is een Logitech-muis verbonden via Bluetooth, maar macOS geeft Barforge er geen toegang toe. Sta Toegankelijkheid toe. Staat dat al aan, schakel Barforge dan in bij ‘Invoer vastleggen’.",
        viaReceiver: "Via ontvanger",
        viaBluetooth: "Via Bluetooth",
        buttonsSection: "Knoppen",
        pointScrollSection: "Aanwijzen en scrollen",
        thumbWheelSection: "Duimwiel",
        hapticsSection: "Haptische feedback",
        gesturePreset: "Gebarenset",
        gestureCaption: "Houd de knop ingedrukt en beweeg de muis. Loslaten zonder te bewegen is een klik.",
        panCaption: "Houd de knop ingedrukt en beweeg de muis om in elke richting te scrollen.",
        chooseApp: "Kies…",
        noAppChosen: "Geen app gekozen",
        recordShortcut: "Neem toetscombinatie op",
        pointerSpeed: "Aanwijzersnelheid",
        alternateSpeed: "Tweede aanwijzersnelheid",
        alternateCaption: "‘Wijzig aanwijzersnelheid’ wisselt tussen beide snelheden.",
        wheelMode: "Wielmodus",
        ratchet: "Ratel",
        freeSpin: "Vrij draaien",
        smartShift: "SmartShift",
        smartShiftCaption: "Laat het wiel vrij draaien wanneer je snel scrolt.",
        sensitivity: "Gevoeligheid",
        scrollForce: "Scrolkracht",
        scrollForceCaption: "Hoe stevig het wiel klikt in de ratelmodus.",
        wheelInverted: "Keer de wielrichting van deze muis om",
        thumbAction: "Actie",
        thumbSpeed: "Snelheid",
        thumbInverted: "Keer richting om",
        thumbForward: "Vooruit",
        thumbBackward: "Terug",
        hapticEnable: "Haptische feedback",
        hapticIntensity: "Intensiteit",
        hapticOnGestures: "Tril bij een gebaar of snelheidswissel",
        hapticTry: "Probeer",
        panelForce: "Drukpunt",
        panelForceCaption: "Hoe stevig je op het haptische sensorpaneel moet drukken voordat het reageert.",
        panelForceLight: "Licht",
        panelForceFirm: "Stevig",
        panelForceDefault: "Standaard",
        battery: "Batterij",
        charging: "Wordt opgeladen",
        thumbButton: "Duimknop",
        radialMenuOffNote: "Het cirkelmenu staat uit. Schakel het in om het met de muis te openen.",
        controls: [.middleButton: "Middelste knop", .backButton: "Terugknop", .forwardButton: "Vooruitknop",
                   .gestureButton: "Gebarenknop", .modeShiftButton: "Modusknop",
                   .hapticPanel: "Haptisch sensorpaneel"],
        actions: [.native: "Standaard", .none: "Doe niets", .middleClick: "Middelste klik", .back: "Terug",
                  .forward: "Vooruit", .gestures: "Gebaren", .modeShift: "Wissel wielmodus",
                  .cyclePointerSpeed: "Wijzig aanwijzersnelheid", .missionControl: "Mission Control",
                  .appExpose: "App Exposé", .showDesktop: "Toon bureaublad", .launchpad: "Launchpad",
                  .desktopLeft: "Bureaublad links", .desktopRight: "Bureaublad rechts", .spotlight: "Spotlight",
                  .playPause: "Speel af of pauzeer", .nextTrack: "Volgend nummer", .previousTrack: "Vorig nummer",
                  .volumeUp: "Volume omhoog", .volumeDown: "Volume omlaag", .mute: "Geluid uit",
                  .brightnessUp: "Helderheid omhoog", .brightnessDown: "Helderheid omlaag", .copy: "Kopieer", .cut: "Knip",
                  .paste: "Plak", .undo: "Herstel", .redo: "Opnieuw", .newTab: "Nieuw tabblad", .closeTab: "Sluit tabblad",
                  .zoomIn: "Zoom in", .zoomOut: "Zoom uit", .zoomReset: "Ware grootte", .emoji: "Emoji en symbolen",
                  .lockScreen: "Vergrendel het scherm", .radialMenu: "Cirkelmenu", .tool: "Barforge-hulpmiddel",
                  .shortcut: "Toetscombinatie", .openApp: "Open app"],
        presets: [.windows: "Vensternavigatie", .media: "Mediabediening", .zoom: "Zoom", .pan: "Pannen",
                  .custom: "Aangepast"],
        directions: [.click: "Klik", .up: "Omhoog", .down: "Omlaag", .left: "Links", .right: "Rechts"],
        thumbActions: [.horizontalScroll: "Scrol horizontaal", .volume: "Volume", .zoom: "Zoom",
                       .tabs: "Wissel van tabblad", .desktops: "Wissel van bureaublad", .brightness: "Helderheid",
                       .pages: "Terug en vooruit", .shortcuts: "Toetscombinaties", .none: "Doe niets"]
    )
}

extension SpeedTestStrings {
    static let nl = SpeedTestStrings(
        stop: "Stop test",
        rateLimited: "De testserver is bezet. Probeer het over een paar minuten opnieuw.",
        server: "Testserver"
    )
}
