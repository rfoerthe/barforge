// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

extension PowerManagementFeatureStrings {
    static let cs = PowerManagementFeatureStrings(
        title: "Spánek a probuzení",
        hubDescription: "Ukáže, kdy byl Mac vzhůru, kdy spal nebo byl v režimu Power Nap a které aplikace a zařízení mu brání ve spánku",
        recordToggle: "Zaznamenávat historii spánku",
        recordCaption: "Barforge zaznamenává spánek, probuzení, displej a zamknutí na tomto Macu a uchovává je 30 dní. Nic neopouští váš Mac.",
        betaNote: "Spánek a probuzení je v beta verzi. Historie čte i systémový protokol napájení, jehož formát se může změnit s aktualizací macOS."
    )
}

extension PowerManagementPanelStrings {
    static let cs = PowerManagementPanelStrings(
        panelDescription: "Co právě teď brání Macu ve spánku",
        canSleep: "Tento Mac může usnout",
        blockedFormat: "Spánek blokován (%d)",
        displayOnly: "Zapnutý zůstává jen displej",
        canSleepCaption: "Když se nepoužívá, nic mu nebrání usnout.",
        impactPreventsSleep: "Brání spánku",
        impactKeepsDisplayOn: "Udržuje displej zapnutý",
        impactTransient: "Krátká systémová úloha",
        impactNormal: "Běžné chování",
        viaFormat: "přes %@",
        sinceFormat: "už %@",
        quit: "Ukončit",
        quitting: "Ukončuje se…",
        quitWaiting: "Aplikace se ještě neukončila. Možná se ptá, zda uložit změny.",
        showAllFormat: "Zobrazit vše (ještě %d)",
        showLess: "Zobrazit méně",
        keepAwakeBadge: "Bdělý režim",
        settingSleepDisabled: "Spánek je na tomto Macu vypnutý",
        settingNeverSleeps: "Mac je nastavený tak, aby sám nikdy neusnul",
        settingRemoteSessionsFormat: "Vzdálené relace terminálu mu mohou bránit ve spánku (%d)",
        deviceCPU: "Ovladač udržuje procesor v činnosti",
        deviceIdleSleep: "Ovladač brání spánku při nečinnosti",
        deviceExternalMedia: "Je připojený externí disk",
        deviceDisplay: "Ovladač udržuje displej zapnutý",
        deviceUSB: "Zařízení USB zůstává napájené",
        deviceThunderbolt: "Řadič Thunderbolt",
        deviceBluetooth: "Spárované zařízení Bluetooth",
        deviceNetworkKeepAlive: "Udržování síťového spojení ve spánku",
        deviceNetworkWake: "Probouzení přes síť",
        deviceWake: "Žádá o probuzení",
        deviceOther: "Ovladač jádra",
        unitMinute: "min",
        unitHour: "h",
        unitDay: "d",
        lessThanMinute: "<1 min",
        logFormatUnknown: "Systémový protokol napájení se v této verzi macOS nepodařilo načíst. Historie ukazuje jen to, co Barforge zaznamenal sám; chybí DarkWake a doba před spuštěním aplikace Barforge.",
        stripTitle: "Posledních 24 hodin",
        stripAsleepFormat: "Spánek: %@",
        stripNoHistory: "Zapněte zaznamenávání v Nastavení a uvidíte, kdy byl tento Mac vzhůru a kdy spal.",
        stripBlocked: "Spánek blokován",
        stripNow: "teď",
        stateActive: "Aktivní",
        stateLocked: "Zamčený",
        stateDisplayOff: "Displej vypnutý",
        stateDarkWake: "DarkWake",
        stateSleep: "Spánek",
        stateOff: "Vypnutý",
        stateUnknown: "Žádná data",
        darkWakeHelp: "Mac se během spánku krátce probudí bez zapnutí displeje kvůli práci na pozadí, jako je Power Nap, síťové požadavky nebo Bluetooth, a pak znovu usne."
    )
}

extension PowerHistoryStrings {
    static let cs = PowerHistoryStrings(
        windowTitle: "Historie spánku",
        day: "Den",
        week: "Týden",
        today: "Dnes",
        previous: "Předchozí",
        next: "Další",
        showDarkWake: "Zobrazit DarkWake",
        laneState: "Stav",
        lanePower: "Napájení",
        laneBlocked: "Blokování",
        powerAC: "Napájecí adaptér",
        powerBattery: "Baterie",
        powerUPS: "UPS",
        powerUnknown: "Neznámé",
        inspectorEmpty: "Klikněte na úsek v grafu a uvidíte, proč byl Mac vzhůru nebo spal.",
        beganFormat: "Začátek: %@",
        endedFormat: "Konec: %@",
        whyAwake: "Proč neusnul?",
        nothingBlocked: "Nic mu ve spánku nebránilo: používal se nebo nebyl dost dlouho nečinný.",
        mayHaveKeptAwake: "Co mu mohlo bránit ve spánku",
        keptDisplay: "Udržovalo displej zapnutý",
        heldFormat: "%@ z této doby",
        stillHeld: "stále aktivní",
        heldSinceFormat: "Aktivní od %1$@ (%2$@)",
        longRunning: "Už dny",
        longRunningHint: "Aktivní déle než den. Samo o sobě brání Macu usnout.",
        totalsDay: "Tento den",
        totalsWeek: "Těchto 7 dní",
        awakeFormat: "Vzhůru: %@",
        asleepFormat: "Spánek: %@",
        darkWakesFormat: "DarkWake: %d",
        wakesFormat: "Probuzení: %d",
        wakeReasons: "Nejčastější důvody probuzení",
        noData: "Pro tuto dobu není žádná historie.",
        showHistory: "Zobrazit historii…",
        clearHistory: "Smazat historii…",
        clearTitle: "Smazat historii spánku?",
        clearMessage: "Odstraní se vše, co Barforge zaznamenal a načetl ze systémového protokolu. Tuto akci nelze vrátit zpět.",
        clearButton: "Smazat",
        cancel: "Zrušit"
    )
}

extension PowerReasonStrings {
    static let cs = PowerReasonStrings(
        maintenance: "Údržba (Power Nap)",
        backgroundTask: "Systémová úloha na pozadí",
        scheduled: "Plánované probuzení",
        network: "Síť nebo Bluetooth",
        notification: "Oznámení",
        usb: "Zařízení USB",
        powerSource: "Připojení napájecího adaptéru nebo kabelu USB-C",
        input: "Klávesnice, myš nebo trackpad",
        lidOpened: "Otevření víka",
        powerButton: "Tlačítko napájení",
        idle: "Nečinnost",
        lidClosed: "Zavření víka",
        backToSleep: "Zpět do spánku po práci na pozadí",
        requested: "Z nabídky nebo aplikací",
        lowBattery: "Téměř vybitá baterie",
        thermal: "Příliš vysoká teplota",
        maintenanceHelp: "macOS krátce probudil Mac časovačem kvůli údržbě, například kvůli Power Nap, zálohám, poště a aktualizacím. Obrazovka zůstává vypnutá.",
        backgroundTaskHelp: "Systémová služba naplánovala toto krátké probuzení pro práci na pozadí, například stahování systémových dat nebo analýzu fotek.",
        scheduledHelp: "Mac probudil časovač, například čas probuzení nastavený příkazem pmset nebo aplikací.",
        networkHelp: "Mac probudil čip Wi-Fi nebo Bluetooth: přišla data pro otevřené síťové spojení, jiné zařízení ho hledalo v síti nebo bylo použito zařízení Bluetooth.",
        notificationHelp: "Přes síť dorazilo push oznámení a krátce probudilo Mac, aby ho přijal."
    )
}
