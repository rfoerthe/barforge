// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

extension DiskAnalyzerFeatureStrings {
    static let ca = DiskAnalyzerFeatureStrings(
        title: "Analitzador de disc",
        hubDescription: "Mira en anells o mosaics què omple els discos i trasllada a la paperera el que ja no necessites",
        panelCaption: "Mira què omple els discos",
        openButton: "Obre l’Analitzador de disc",
        settingsCaption: "Analitza discos i carpetes i en mostra el contingut en anells o mosaics. Els resultats es queden a la memòria fins que es tanca la finestra.",
        disks: "Discos", folders: "Carpetes", scan: "Analitza", show: "Mostra", scanFolder: "Analitza una carpeta…",
        usageFormat: "%1$@ en ús · %2$@ lliures · %3$@ en total", keepFolder: "Mantén a la llista", forgetFolder: "Elimina de la llista",
        discardResult: "Descarta el resultat", scanningFormat: "S’està analitzant %@…", filesFormat: "Arxius: %@", stop: "Atura", evaluating: "S’està preparant el resultat…",
        back: "Enrere", forward: "Endavant", up: "Carpeta superior", home: "Discos i carpetes",
        rescan: "Torna a analitzar", rescanFolder: "Torna a analitzar aquesta carpeta", rings: "Anells", tiles: "Mosaics",
        smallerItemsFormat: "Ítems més petits: %d", hiddenSpace: "Espai ocult", purgeableSpace: "Espai per depurar",
        freeSpace: "Espai lliure", hiddenHelp: "Espai en ús que l’anàlisi no ha pogut llegir",
        purgeableHelp: "Espai que el macOS pot alliberar tot sol, com ara memòries cau i instantànies locals",
        emptyFolder: "Aquesta carpeta és buida", showInFinder: "Mostra al Finder", openInTerminal: "Obre al terminal",
        quickLook: "Vista ràpida", addToCollector: "Afegeix al recull", removeFromCollector: "Elimina del recull",
        showPackageContents: "Mostra el contingut del paquet", collector: "Recull",
        collectorHint: "Arrossega ítems aquí o prem ⌘⌫", moveToTrash: "Trasllada a la paperera",
        countdownFormat: "Trasllat a la paperera d’aquí a %d s", itemsFormat: "Ítems: %1$d · %2$@", removeAll: "Elimina-ho tot",
        refuseSpace: "Aquest espai no es pot traslladar a la paperera", refuseSystemFormat: "El macOS necessita “%@”",
        refuseTimeMachine: "Elimina les còpies de seguretat del Time Machine des del Time Machine", refuseLockedFormat: "“%@” està bloquejat",
        refuseFolderFormat: "La carpeta “%@” és només de lectura", refuseVolumeFormat: "El disc “%@” és només de lectura",
        trashFailedFormat: "No traslladats a la paperera: %d", fullDiskAccessTitle: "No s’han pogut llegir algunes carpetes",
        fullDiskAccessMessage: "Permet “Accés complet al disc” per incloure-les. Fins llavors, el seu espai apareix com a ocult.",
        openSettings: "Obre la configuració")
}

extension FanSpeedStrings {
    static let ca = FanSpeedStrings(
        title: "Velocitat dels ventiladors",
        fanNameFormat: "Ventilador %d",
        rpmFormat: "%d RPM"
    )
}

extension LogitechMXStrings {
    static let ca = LogitechMXStrings(
        title: "Ratolins Logitech MX",
        caption: "Assigna cada botó i cada roda d’un MX Master 3, 3S o 4, com al Logi Options+.",
        noDevice: "No s’ha trobat cap MX Master 3, 3S o 4. Encén el ratolí i connecta’l amb el receptor o per Bluetooth.",
        optionsPlusWarning: "El Logi Options+ està obert i assigna els mateixos botons, de manera que cada premuda faria dues coses. Surt del Logi Options+ mentre facis servir aquesta configuració.",
        inputMonitoringName: "Monitoratge dels dispositius d’entrada",
        inputMonitoringExplain: "Permet que el Barforge accedeixi a un ratolí Logitech MX per Bluetooth. El permís d’Accessibilitat sol incloure’l; un receptor no el necessita.",
        bluetoothBlocked: "Hi ha un ratolí Logitech connectat per Bluetooth, però el macOS impedeix que el Barforge hi accedeixi. Concedeix el permís d’Accessibilitat. Si ja està concedit, activa el Barforge a “Monitoratge dels dispositius d’entrada”.",
        viaReceiver: "Amb receptor",
        viaBluetooth: "Per Bluetooth",
        buttonsSection: "Botons",
        pointScrollSection: "Punter i desplaçament",
        thumbWheelSection: "Roda del polze",
        hapticsSection: "Vibració hàptica",
        gesturePreset: "Joc de gestos",
        gestureCaption: "Mantén premut el botó i mou el ratolí. Si el deixes anar sense moure’l, és un clic.",
        panCaption: "Mantén premut el botó i mou el ratolí per desplaçar-te en qualsevol direcció.",
        chooseApp: "Tria…",
        noAppChosen: "Cap app triada",
        recordShortcut: "Enregistra una drecera",
        pointerSpeed: "Velocitat del punter",
        alternateSpeed: "Segona velocitat del punter",
        alternateCaption: "“Canvia la velocitat del punter” alterna entre totes dues velocitats.",
        wheelMode: "Mode de la roda",
        ratchet: "Pas a pas",
        freeSpin: "Gir lliure",
        smartShift: "SmartShift",
        smartShiftCaption: "Passa la roda a gir lliure quan et desplaces ràpid.",
        sensitivity: "Sensibilitat",
        scrollForce: "Força de desplaçament",
        scrollForceCaption: "Amb quina fermesa es noten els passos de la roda en el mode pas a pas.",
        wheelInverted: "Inverteix el sentit de la roda en aquest ratolí",
        thumbAction: "Acció",
        thumbSpeed: "Velocitat",
        thumbInverted: "Inverteix el sentit",
        thumbForward: "Endavant",
        thumbBackward: "Enrere",
        hapticEnable: "Vibració hàptica",
        hapticIntensity: "Intensitat",
        hapticOnGestures: "Vibra en fer un gest o canviar la velocitat",
        hapticTry: "Prova",
        panelForce: "Punt de pressió",
        panelForceCaption: "Amb quina força cal prémer el tauler hàptic perquè respongui.",
        panelForceLight: "Suau",
        panelForceFirm: "Ferm",
        panelForceDefault: "Per omissió",
        battery: "Bateria",
        charging: "S’està carregant",
        thumbButton: "Botó del polze",
        radialMenuOffNote: "El menú radial està desactivat. Activa’l per obrir-lo amb el ratolí.",
        controls: [.middleButton: "Botó central", .backButton: "Botó enrere", .forwardButton: "Botó endavant",
                   .gestureButton: "Botó de gestos", .modeShiftButton: "Botó de mode",
                   .hapticPanel: "Tauler hàptic"],
        actions: [.native: "Per omissió", .none: "No facis res", .middleClick: "Clic central", .back: "Enrere",
                  .forward: "Endavant", .gestures: "Gestos", .modeShift: "Canvia el mode de la roda",
                  .cyclePointerSpeed: "Canvia la velocitat del punter", .missionControl: "Mission Control",
                  .appExpose: "App Exposé", .showDesktop: "Mostra l’escriptori", .launchpad: "Launchpad",
                  .desktopLeft: "Escriptori de l’esquerra", .desktopRight: "Escriptori de la dreta",
                  .spotlight: "Spotlight", .playPause: "Reprodueix/Pausa", .nextTrack: "Pista següent",
                  .previousTrack: "Pista anterior", .volumeUp: "Apuja el volum", .volumeDown: "Abaixa el volum",
                  .mute: "Silencia", .brightnessUp: "Apuja la brillantor", .brightnessDown: "Abaixa la brillantor",
                  .copy: "Copia", .cut: "Retalla", .paste: "Enganxa", .undo: "Desfés", .redo: "Refés",
                  .newTab: "Nova pestanya", .closeTab: "Tanca la pestanya", .zoomIn: "Amplia", .zoomOut: "Redueix",
                  .zoomReset: "Mida real", .emoji: "Emojis i símbols", .lockScreen: "Bloqueja la pantalla",
                  .radialMenu: "Menú radial", .tool: "Eina del Barforge", .shortcut: "Drecera de teclat",
                  .openApp: "Obre una app"],
        presets: [.windows: "Navegació per finestres", .media: "Control multimèdia", .zoom: "Zoom",
                  .pan: "Desplaçament lliure", .custom: "Personalitzat"],
        directions: [.click: "Clic", .up: "Amunt", .down: "Avall", .left: "Esquerra", .right: "Dreta"],
        thumbActions: [.horizontalScroll: "Desplaçament horitzontal", .volume: "Volum", .zoom: "Zoom",
                       .tabs: "Canvia de pestanya", .desktops: "Canvia d’escriptori", .brightness: "Brillantor",
                       .pages: "Enrere i endavant", .shortcuts: "Dreceres de teclat", .none: "No facis res"]
    )
}

extension SpeedTestStrings {
    static let ca = SpeedTestStrings(
        stop: "Atura la prova",
        rateLimited: "El servidor de prova està ocupat. Torna-ho a provar d’aquí a uns minuts.",
        server: "Servidor de prova"
    )
}
