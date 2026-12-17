// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

extension PowerManagementFeatureStrings {
    static let nl = PowerManagementFeatureStrings(
        title: "Sluimeren en ontwaken",
        hubDescription: "Bekijk wanneer je Mac wakker was, sluimerde of in Power Nap was en welke apps en apparaten de sluimerstand tegenhouden",
        recordToggle: "Registreer sluimergeschiedenis",
        recordCaption: "Barforge noteert op deze Mac wanneer de sluimerstand, het beeldscherm en de vergrendeling veranderen en bewaart dit 30 dagen. Niets verlaat je Mac.",
        betaNote: "‘Sluimeren en ontwaken’ is nog een bètafunctie. De geschiedenis leest ook het energielogboek van het systeem, waarvan de structuur met een macOS-update kan veranderen."
    )
}

extension PowerManagementPanelStrings {
    static let nl = PowerManagementPanelStrings(
        panelDescription: "Wat de Mac nu uit de sluimerstand houdt",
        canSleep: "Deze Mac kan sluimeren",
        blockedFormat: "Sluimerstand geblokkeerd (%d)",
        displayOnly: "Alleen het beeldscherm blijft aan",
        canSleepCaption: "Niets houdt de Mac wakker zodra deze niet wordt gebruikt.",
        impactPreventsSleep: "Voorkomt sluimerstand",
        impactKeepsDisplayOn: "Houdt het beeldscherm aan",
        impactTransient: "Korte systeemtaak",
        impactNormal: "Normaal gedrag",
        viaFormat: "via %@",
        sinceFormat: "al %@",
        quit: "Stop",
        quitting: "Stoppen…",
        quitWaiting: "De app is nog niet gestopt. Misschien vraagt de app of je wijzigingen wilt bewaren.",
        showAllFormat: "Toon alles (nog %d)",
        showLess: "Toon minder",
        keepAwakeBadge: "Wakker houden",
        settingSleepDisabled: "De sluimerstand is uitgeschakeld voor deze Mac",
        settingNeverSleeps: "De Mac is zo ingesteld dat deze nooit vanzelf gaat sluimeren",
        settingRemoteSessionsFormat: "Externe terminalsessies kunnen de Mac wakker houden (%d)",
        deviceCPU: "Driver houdt de processor actief",
        deviceIdleSleep: "Driver voorkomt sluimerstand bij inactiviteit",
        deviceExternalMedia: "Externe schijf is gekoppeld",
        deviceDisplay: "Driver houdt het beeldscherm aan",
        deviceUSB: "USB-apparaat blijft van stroom voorzien",
        deviceThunderbolt: "Thunderbolt-controller",
        deviceBluetooth: "Bluetooth-apparaat gekoppeld",
        deviceNetworkKeepAlive: "Netwerkverbinding actief tijdens sluimerstand",
        deviceNetworkWake: "Wekken via het netwerk",
        deviceWake: "Vraagt om de Mac te wekken",
        deviceOther: "Kerneldriver",
        unitMinute: "min",
        unitHour: "u",
        unitDay: "d",
        lessThanMinute: "<1 min",
        logFormatUnknown: "Het energielogboek van het systeem kon in deze macOS-versie niet worden gelezen. De geschiedenis toont alleen wat Barforge zelf heeft geregistreerd; DarkWake en de tijd voordat Barforge startte, ontbreken.",
        stripTitle: "Afgelopen 24 uur",
        stripAsleepFormat: "Gesluimerd: %@",
        stripNoHistory: "Schakel de registratie in bij Instellingen om te zien wanneer deze Mac wakker was en wanneer deze sluimerde.",
        stripBlocked: "Sluimerstand geblokkeerd",
        stripNow: "nu",
        stateActive: "Actief",
        stateLocked: "Vergrendeld",
        stateDisplayOff: "Beeldscherm uit",
        stateDarkWake: "DarkWake",
        stateSleep: "Sluimerstand",
        stateOff: "Uit",
        stateUnknown: "Geen gegevens",
        darkWakeHelp: "De Mac ontwaakt tijdens de sluimerstand even, met het beeldscherm uit, voor achtergrondtaken zoals Power Nap, netwerkverzoeken of Bluetooth en gaat daarna weer sluimeren."
    )
}

extension PowerHistoryStrings {
    static let nl = PowerHistoryStrings(
        windowTitle: "Sluimergeschiedenis",
        day: "Dag",
        week: "Week",
        today: "Vandaag",
        previous: "Vorige",
        next: "Volgende",
        showDarkWake: "Toon DarkWake",
        laneState: "Status",
        lanePower: "Voeding",
        laneBlocked: "Geblokkeerd",
        powerAC: "Lichtnetadapter",
        powerBattery: "Batterij",
        powerUPS: "UPS",
        powerUnknown: "Onbekend",
        inspectorEmpty: "Klik op een periode in de grafiek om te zien waarom de Mac wakker was of sluimerde.",
        beganFormat: "Begin: %@",
        endedFormat: "Einde: %@",
        whyAwake: "Waarom ging de Mac niet sluimeren?",
        nothingBlocked: "Niets hield de Mac wakker: deze was in gebruik of niet lang genoeg inactief om te gaan sluimeren.",
        mayHaveKeptAwake: "Wat de Mac misschien wakker hield",
        keptDisplay: "Hield het beeldscherm aan",
        heldFormat: "%@ van deze tijd",
        stillHeld: "nog actief",
        heldSinceFormat: "Actief sinds %1$@ (%2$@)",
        longRunning: "Al dagen",
        longRunningHint: "Al langer dan een dag actief. Dit alleen al houdt de Mac uit de sluimerstand.",
        totalsDay: "Deze dag",
        totalsWeek: "Deze 7 dagen",
        awakeFormat: "Wakker: %@",
        asleepFormat: "Gesluimerd: %@",
        darkWakesFormat: "%d keer DarkWake",
        wakesFormat: "%d keer ontwaakt",
        wakeReasons: "Meest voorkomende wekredenen",
        noData: "Geen geschiedenis voor deze periode.",
        showHistory: "Toon geschiedenis…",
        clearHistory: "Wis geschiedenis…",
        clearTitle: "De sluimergeschiedenis wissen?",
        clearMessage: "Hiermee wordt alles gewist wat Barforge heeft geregistreerd en uit het systeemlogboek heeft gelezen. Dit kan niet ongedaan worden gemaakt.",
        clearButton: "Wis",
        cancel: "Annuleer"
    )
}

extension PowerReasonStrings {
    static let nl = PowerReasonStrings(
        maintenance: "Onderhoud (Power Nap)",
        backgroundTask: "Achtergrondtaak van het systeem",
        scheduled: "Gepland wektijdstip",
        network: "Netwerk of Bluetooth",
        notification: "Melding",
        usb: "USB-apparaat",
        powerSource: "Lichtnetadapter of USB-C-kabel aangesloten",
        input: "Toetsenbord, muis of trackpad",
        lidOpened: "Beeldscherm opengeklapt",
        powerButton: "Aan/uit-knop",
        idle: "Niet in gebruik",
        lidClosed: "Beeldscherm dichtgeklapt",
        backToSleep: "Terug naar sluimerstand na achtergrondtaken",
        requested: "Via het menu of een app",
        lowBattery: "Batterij bijna leeg",
        thermal: "Te warm",
        maintenanceHelp: "macOS heeft de Mac met een timer even gewekt voor onderhoud, zoals Power Nap, reservekopieën, e-mail en updates. Het scherm blijft uit.",
        backgroundTaskHelp: "Een systeemvoorziening heeft dit korte ontwaken gepland voor achtergrondtaken, zoals het downloaden van systeemonderdelen of het analyseren van foto’s.",
        scheduledHelp: "Een timer heeft de Mac gewekt, bijvoorbeeld op een tijdstip dat met pmset of door een app is ingesteld.",
        networkHelp: "De wifi- of bluetoothchip heeft de Mac gewekt: er kwamen gegevens binnen voor een open netwerkverbinding, een ander apparaat zocht de Mac op het netwerk of er werd een Bluetooth-apparaat gebruikt.",
        notificationHelp: "Er kwam een pushmelding binnen via het netwerk, die de Mac even wekte om deze te ontvangen."
    )
}
