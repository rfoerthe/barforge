// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

extension PowerManagementFeatureStrings {
    static let ca = PowerManagementFeatureStrings(
        title: "Repòs i activació",
        hubDescription: "Consulta quan el Mac ha estat actiu, en repòs o en Power Nap, i quines apps i dispositius n’impedeixen el repòs",
        recordToggle: "Registra l’historial de repòs",
        recordCaption: "El Barforge anota el repòs, l’activació, la pantalla i el bloqueig en aquest Mac i ho conserva 30 dies. No surt res del Mac.",
        betaNote: "“Repòs i activació” està en fase beta. L’historial també llegeix el registre d’energia del sistema, que pot canviar de format amb una actualització del macOS."
    )
}

extension PowerManagementPanelStrings {
    static let ca = PowerManagementPanelStrings(
        panelDescription: "Què impedeix ara que el Mac entri en repòs",
        canSleep: "Aquest Mac pot entrar en repòs",
        blockedFormat: "Repòs bloquejat (%d)",
        displayOnly: "Només es manté encesa la pantalla",
        canSleepCaption: "Res no el manté actiu quan no es fa servir.",
        impactPreventsSleep: "Impedeix el repòs",
        impactKeepsDisplayOn: "Manté la pantalla encesa",
        impactTransient: "Tasca breu del sistema",
        impactNormal: "Comportament normal",
        viaFormat: "via %@",
        sinceFormat: "des de fa %@",
        quit: "Surt",
        quitting: "S’està tancant…",
        quitWaiting: "L’app encara no s’ha tancat. Potser pregunta si vols desar els canvis.",
        showAllFormat: "Mostra-ho tot (%d més)",
        showLess: "Mostra’n menys",
        keepAwakeBadge: "Mantenir actiu",
        settingSleepDisabled: "El repòs està desactivat en aquest Mac",
        settingNeverSleeps: "El Mac està configurat per no entrar mai en repòs tot sol",
        settingRemoteSessionsFormat: "Les sessions de terminal remotes el poden mantenir actiu (%d)",
        deviceCPU: "Un controlador manté el processador en marxa",
        deviceIdleSleep: "Un controlador impedeix el repòs per inactivitat",
        deviceExternalMedia: "Hi ha un disc extern muntat",
        deviceDisplay: "Un controlador manté la pantalla encesa",
        deviceUSB: "Dispositiu USB amb alimentació",
        deviceThunderbolt: "Controlador Thunderbolt",
        deviceBluetooth: "Dispositiu Bluetooth enllaçat",
        deviceNetworkKeepAlive: "Connexió de xarxa activa durant el repòs",
        deviceNetworkWake: "Activació a través de la xarxa",
        deviceWake: "Sol·licita una activació",
        deviceOther: "Controlador del nucli",
        unitMinute: "min",
        unitHour: "h",
        unitDay: "d",
        lessThanMinute: "<1 min",
        logFormatUnknown: "No s’ha pogut llegir el registre d’energia del sistema en aquesta versió del macOS. L’historial només mostra el que ha registrat el Barforge mateix; hi falten els DarkWake i el temps anterior a l’inici del Barforge.",
        stripTitle: "Últimes 24 hores",
        stripAsleepFormat: "En repòs: %@",
        stripNoHistory: "Activa el registre a Configuració per veure quan aquest Mac ha estat actiu i en repòs.",
        stripBlocked: "Repòs bloquejat",
        stripNow: "ara",
        stateActive: "Actiu",
        stateLocked: "Bloquejat",
        stateDisplayOff: "Pantalla apagada",
        stateDarkWake: "DarkWake",
        stateSleep: "En repòs",
        stateOff: "Apagat",
        stateUnknown: "Sense dades",
        darkWakeHelp: "Durant el repòs, el Mac s’activa breument sense encendre la pantalla per fer tasques en segon pla, com ara Power Nap, sol·licituds de xarxa o Bluetooth, i després torna al repòs."
    )
}

extension PowerHistoryStrings {
    static let ca = PowerHistoryStrings(
        windowTitle: "Historial de repòs",
        day: "Dia",
        week: "Setmana",
        today: "Avui",
        previous: "Anterior",
        next: "Següent",
        showDarkWake: "Mostra els DarkWake",
        laneState: "Estat",
        lanePower: "Corrent",
        laneBlocked: "Bloqueig",
        powerAC: "Adaptador de corrent",
        powerBattery: "Bateria",
        powerUPS: "SAI",
        powerUnknown: "Desconegut",
        inspectorEmpty: "Fes clic a un tram del gràfic per veure per què el Mac estava actiu o en repòs.",
        beganFormat: "Inici: %@",
        endedFormat: "Final: %@",
        whyAwake: "Per què no ha entrat en repòs?",
        nothingBlocked: "Res no l’ha mantingut actiu: es feia servir o no ha estat prou estona inactiu per entrar en repòs.",
        mayHaveKeptAwake: "Què el pot haver mantingut actiu",
        keptDisplay: "Ha mantingut la pantalla encesa",
        heldFormat: "%@ d’aquest període",
        stillHeld: "encara actiu",
        heldSinceFormat: "Actiu des de %1$@ (%2$@)",
        longRunning: "Des de fa dies",
        longRunningHint: "Actiu des de fa més d’un dia. Això sol ja impedeix que el Mac entri en repòs.",
        totalsDay: "Aquest dia",
        totalsWeek: "Aquests 7 dies",
        awakeFormat: "Actiu: %@",
        asleepFormat: "En repòs: %@",
        darkWakesFormat: "DarkWake: %d",
        wakesFormat: "Activacions: %d",
        wakeReasons: "Motius d’activació més freqüents",
        noData: "No hi ha historial per a aquest període.",
        showHistory: "Mostra l’historial…",
        clearHistory: "Esborra l’historial…",
        clearTitle: "Vols eliminar l’historial de repòs?",
        clearMessage: "S’eliminarà tot el que el Barforge ha registrat i ha llegit del registre del sistema. Aquesta acció no es pot desfer.",
        clearButton: "Elimina",
        cancel: "Cancel·la"
    )
}

extension PowerReasonStrings {
    static let ca = PowerReasonStrings(
        maintenance: "Manteniment (Power Nap)",
        backgroundTask: "Tasca del sistema en segon pla",
        scheduled: "Activació programada",
        network: "Xarxa o Bluetooth",
        notification: "Notificació",
        usb: "Dispositiu USB",
        powerSource: "Connexió d’un adaptador de corrent o cable USB-C",
        input: "Teclat, ratolí o trackpad",
        lidOpened: "Tapa oberta",
        powerButton: "Botó d’engegada",
        idle: "Inactivitat",
        lidClosed: "Tapa tancada",
        backToSleep: "Retorn al repòs després de tasques en segon pla",
        requested: "Des del menú o una app",
        lowBattery: "Bateria gairebé esgotada",
        thermal: "Temperatura massa alta",
        maintenanceHelp: "El macOS ha activat el Mac breument amb un temporitzador per fer-hi manteniment, com ara Power Nap, còpies de seguretat, correu i actualitzacions. La pantalla continua apagada.",
        backgroundTaskHelp: "Un servei del sistema ha programat aquesta activació breu per fer tasques en segon pla, com ara descarregar recursos del sistema o analitzar fotos.",
        scheduledHelp: "Un temporitzador ha activat el Mac, per exemple a una hora definida amb pmset o per una app.",
        networkHelp: "El xip de Wi-Fi o Bluetooth ha activat el Mac: han arribat dades d’una connexió de xarxa oberta, un altre dispositiu l’ha buscat a la xarxa o s’ha fet servir un dispositiu Bluetooth.",
        notificationHelp: "Ha arribat una notificació push per la xarxa i ha activat el Mac breument per rebre-la."
    )
}
