// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Texts of the Power Management feature: the power history and what keeps
/// the Mac from sleeping.
struct PowerManagementFeatureStrings {
    let title: String
    let hubDescription: String
    let recordToggle: String
    let recordCaption: String
    /// Shown while the feature is in beta: why it still is.
    let betaNote: String
}

extension FeatureStrings {
    static func powerManagement(_ language: AppLanguage) -> PowerManagementFeatureStrings {
        switch language {
        case .enUS: return .enUS
        case .nl: return .nl
        case .ptBR: return .ptBR
        case .tr: return .tr
        case .ru: return .ru
        case .es: return .es
        case .ca: return .ca
        case .sk: return .sk
        case .cs: return .cs
        case .de: return .de
        case .fr: return .fr
        case .it: return .it
        case .ja: return .ja
        case .ko: return .ko
        case .uk: return .uk
        case .zhHans: return .zhHans
        case .zhTW: return .zhTW
        case .zhHK: return .zhHK
        }
    }
}

extension PowerManagementFeatureStrings {
    static let enUS = PowerManagementFeatureStrings(
        title: "Sleep & Wake",
        hubDescription: "See when your Mac was awake, asleep or in Power Nap, and which apps and devices keep it from sleeping",
        recordToggle: "Record sleep history",
        recordCaption: "Barforge notes sleep, wake, display and lock changes on this Mac and keeps them for 30 days. Nothing leaves your Mac.",
        betaNote: "Sleep & Wake is in beta. The history also reads the system’s power log, whose format can change with a macOS update."
    )

    static let de = PowerManagementFeatureStrings(
        title: "Ruhezustand & Aufwachen",
        hubDescription: "Zeigt, wann der Mac wach war, schlief oder im Power Nap war, und welche Apps und Geräte den Ruhezustand verhindern",
        recordToggle: "Ruhezustandsverlauf aufzeichnen",
        recordCaption: "Barforge notiert Ruhezustand, Aufwachen, Display und Sperre auf diesem Mac und behält sie 30 Tage. Nichts verlässt den Mac.",
        betaNote: "Ruhezustand & Aufwachen ist eine Beta. Der Verlauf liest auch das Energieprotokoll des Systems, dessen Format sich mit einem macOS-Update ändern kann."
    )

    static let ptBR = PowerManagementFeatureStrings(
        title: "Repouso e despertar",
        hubDescription: "Veja quando o Mac esteve ativo, em repouso ou em Power Nap, e quais apps e dispositivos impedem o repouso",
        recordToggle: "Registrar o histórico de repouso",
        recordCaption: "O Barforge anota repouso, despertar, tela e bloqueio neste Mac e os guarda por 30 dias. Nada sai do seu Mac.",
        betaNote: "Repouso e despertar está em beta. O histórico também lê o registro de energia do sistema, cujo formato pode mudar com uma atualização do macOS."
    )

    static let tr = PowerManagementFeatureStrings(
        title: "Uyku ve Uyanma",
        hubDescription: "Mac’inizin ne zaman uyanık, uykuda veya Power Nap’te olduğunu ve hangi uygulama ve aygıtların uykuyu engellediğini görün",
        recordToggle: "Uyku geçmişini kaydet",
        recordCaption: "Barforge bu Mac’teki uyku, uyanma, ekran ve kilit değişikliklerini kaydeder ve 30 gün saklar. Hiçbir veri Mac’inizden çıkmaz.",
        betaNote: "Uyku ve Uyanma beta aşamasındadır. Geçmiş, biçimi bir macOS güncellemesiyle değişebilen sistem güç günlüğünü de okur."
    )

    static let ru = PowerManagementFeatureStrings(
        title: "Сон и пробуждение",
        hubDescription: "Показывает, когда Mac работал, спал или был в режиме Power Nap, и какие приложения и устройства мешают сну",
        recordToggle: "Записывать историю сна",
        recordCaption: "Barforge отмечает сон, пробуждение, состояние дисплея и блокировку на этом Mac и хранит их 30 дней. Ничего не покидает ваш Mac.",
        betaNote: "«Сон и пробуждение» находится в бета-версии. История также читает системный журнал питания, формат которого может измениться с обновлением macOS."
    )

    static let es = PowerManagementFeatureStrings(
        title: "Reposo y activación",
        hubDescription: "Consulta cuándo estuvo el Mac activo, en reposo o en Power Nap, y qué apps y dispositivos impiden el reposo",
        recordToggle: "Registrar el historial de reposo",
        recordCaption: "Barforge anota el reposo, la reactivación, la pantalla y el bloqueo en este Mac y los guarda 30 días. Nada sale de tu Mac.",
        betaNote: "Reposo y activación está en beta. El historial también lee el registro de energía del sistema, cuyo formato puede cambiar con una actualización de macOS."
    )

    static let sk = PowerManagementFeatureStrings(
        title: "Spánok a prebudenie",
        hubDescription: "Ukáže, kedy bol Mac zapnutý, v režime spánku alebo v Power Nap a ktoré aplikácie a zariadenia bránia spánku",
        recordToggle: "Zaznamenávať históriu spánku",
        recordCaption: "Barforge zaznamenáva spánok, prebudenie, displej a uzamknutie na tomto Macu a uchováva ich 30 dní. Nič neopustí váš Mac.",
        betaNote: "Spánok a prebudenie je v beta verzii. História číta aj systémový záznam napájania, ktorého formát sa môže zmeniť s aktualizáciou macOS."
    )

    static let fr = PowerManagementFeatureStrings(
        title: "Veille et réveil",
        hubDescription: "Voyez quand votre Mac était actif, en veille ou en Power Nap, et quelles apps et quels appareils empêchent la veille",
        recordToggle: "Enregistrer l’historique de veille",
        recordCaption: "Barforge note la veille, le réveil, l’écran et le verrouillage sur ce Mac et les conserve 30 jours. Rien ne quitte votre Mac.",
        betaNote: "Veille et réveil est en bêta. L’historique lit aussi le journal d’énergie du système, dont le format peut changer avec une mise à jour de macOS."
    )

    static let it = PowerManagementFeatureStrings(
        title: "Stop e riattivazione",
        hubDescription: "Scopri quando il Mac era attivo, in stop o in Power Nap e quali app e dispositivi ne impediscono lo stop",
        recordToggle: "Registra la cronologia dello stop",
        recordCaption: "Barforge annota stop, riattivazione, schermo e blocco su questo Mac e li conserva per 30 giorni. Nulla lascia il Mac.",
        betaNote: "Stop e riattivazione è in beta. La cronologia legge anche il registro energetico del sistema, il cui formato può cambiare con un aggiornamento di macOS."
    )

    static let ja = PowerManagementFeatureStrings(
        title: "スリープとスリープ解除",
        hubDescription: "Mac がいつ稼働・スリープ・Power Nap 中だったか、どのアプリやデバイスがスリープを妨げているかを表示します",
        recordToggle: "スリープ履歴を記録",
        recordCaption: "Barforge はこの Mac のスリープ、スリープ解除、ディスプレイ、ロックの変化を記録し、30 日間保存します。データが Mac の外に出ることはありません。",
        betaNote: "スリープとスリープ解除はベータ版です。履歴はシステムの電源ログも読み取ります。このログの形式は macOS のアップデートで変わることがあります。"
    )

    static let ko = PowerManagementFeatureStrings(
        title: "잠자기 및 깨우기",
        hubDescription: "Mac이 언제 깨어 있었는지, 잠자기 또는 Power Nap 상태였는지, 어떤 앱과 기기가 잠자기를 막는지 확인합니다",
        recordToggle: "잠자기 기록 저장",
        recordCaption: "Barforge는 이 Mac의 잠자기, 깨우기, 디스플레이 및 잠금 변화를 기록하고 30일 동안 보관합니다. 데이터는 Mac 밖으로 나가지 않습니다.",
        betaNote: "잠자기 및 깨우기는 베타 버전입니다. 기록은 시스템 전원 로그도 읽으며, 이 로그의 형식은 macOS 업데이트로 바뀔 수 있습니다."
    )

    static let uk = PowerManagementFeatureStrings(
        title: "Сон і пробудження",
        hubDescription: "Показує, коли Mac працював, спав або був у Power Nap, і які програми та пристрої заважають сну",
        recordToggle: "Записувати історію сну",
        recordCaption: "Barforge фіксує сон, пробудження, стан дисплея та блокування на цьому Mac і зберігає їх 30 днів. Ніщо не залишає ваш Mac.",
        betaNote: "«Сон і пробудження» перебуває в бета-версії. Історія також читає системний журнал живлення, формат якого може змінитися з оновленням macOS."
    )

    static let zhHans = PowerManagementFeatureStrings(
        title: "睡眠与唤醒",
        hubDescription: "查看 Mac 何时处于唤醒、睡眠或 Power Nap 状态，以及哪些 App 和设备阻止其睡眠",
        recordToggle: "记录睡眠历史",
        recordCaption: "Barforge 会记录这台 Mac 的睡眠、唤醒、显示器和锁定变化，并保留 30 天。数据不会离开你的 Mac。",
        betaNote: "睡眠与唤醒目前为测试版。历史记录也会读取系统电源日志，其格式可能随 macOS 更新而改变。"
    )

    static let zhTW = PowerManagementFeatureStrings(
        title: "睡眠與喚醒",
        hubDescription: "查看 Mac 何時處於喚醒、睡眠或 Power Nap 狀態，以及哪些 App 和裝置阻止它睡眠",
        recordToggle: "記錄睡眠歷史",
        recordCaption: "Barforge 會記錄這台 Mac 的睡眠、喚醒、顯示器和鎖定變化，並保留 30 天。資料不會離開你的 Mac。",
        betaNote: "睡眠與喚醒目前為測試版。歷史記錄也會讀取系統電源日誌，其格式可能隨 macOS 更新而改變。"
    )

    static let zhHK = PowerManagementFeatureStrings(
        title: "睡眠與喚醒",
        hubDescription: "查看 Mac 幾時處於喚醒、睡眠或 Power Nap 狀態，以及哪些 App 和裝置阻止它進入睡眠",
        recordToggle: "記錄睡眠歷史",
        recordCaption: "Barforge 會記錄這部 Mac 的睡眠、喚醒、顯示器和鎖定變化，並保留 30 日。資料不會離開你的 Mac。",
        betaNote: "睡眠與喚醒目前為測試版。歷史記錄亦會讀取系統電源日誌，其格式可能隨 macOS 更新而改變。"
    )
}

/// Texts of the panel section: the summary, the blocker list and the 24-hour
/// strip. English and German here, the other languages in
/// `PowerManagementStrings+<Language>.swift`.
struct PowerManagementPanelStrings {
    /// One line in the panel layout editor.
    let panelDescription: String
    let canSleep: String
    /// `%d`: number of blockers that keep the Mac from sleeping.
    let blockedFormat: String
    let displayOnly: String
    let canSleepCaption: String
    let impactPreventsSleep: String
    let impactKeepsDisplayOn: String
    let impactTransient: String
    let impactNormal: String
    /// `%@`: the daemon holding the assertion for the app.
    let viaFormat: String
    /// `%@`: a duration.
    let sinceFormat: String
    let quit: String
    let quitting: String
    let quitWaiting: String
    /// `%d`: number of hidden rows.
    let showAllFormat: String
    let showLess: String
    let keepAwakeBadge: String
    let settingSleepDisabled: String
    let settingNeverSleeps: String
    /// `%d`: number of sessions.
    let settingRemoteSessionsFormat: String
    let deviceCPU: String
    let deviceIdleSleep: String
    let deviceExternalMedia: String
    let deviceDisplay: String
    let deviceUSB: String
    let deviceThunderbolt: String
    let deviceBluetooth: String
    let deviceNetworkKeepAlive: String
    let deviceNetworkWake: String
    let deviceWake: String
    let deviceOther: String
    let unitMinute: String
    let unitHour: String
    let unitDay: String
    let lessThanMinute: String
    /// Settings: the system log could not be read in this macOS version.
    let logFormatUnknown: String
    let stripTitle: String
    /// `%@`: a duration.
    let stripAsleepFormat: String
    let stripNoHistory: String
    let stripBlocked: String
    let stripNow: String
    let stateActive: String
    let stateLocked: String
    let stateDisplayOff: String
    let stateDarkWake: String
    let stateSleep: String
    let stateOff: String
    let stateUnknown: String
    /// Tooltip: what a DarkWake is.
    let darkWakeHelp: String
}

extension FeatureStrings {
    static func powerManagementPanel(_ language: AppLanguage) -> PowerManagementPanelStrings {
        switch language {
        case .enUS: return .enUS
        case .nl: return .nl
        case .ptBR: return .ptBR
        case .tr: return .tr
        case .ru: return .ru
        case .es: return .es
        case .ca: return .ca
        case .sk: return .sk
        case .cs: return .cs
        case .de: return .de
        case .fr: return .fr
        case .it: return .it
        case .ja: return .ja
        case .ko: return .ko
        case .uk: return .uk
        case .zhHans: return .zhHans
        case .zhTW: return .zhTW
        case .zhHK: return .zhHK
        }
    }
}

extension PowerManagementPanelStrings {
    static let enUS = PowerManagementPanelStrings(
        panelDescription: "What keeps the Mac from sleeping right now",
        canSleep: "This Mac can sleep",
        blockedFormat: "Sleep blocked (%d)",
        displayOnly: "Only the display is kept on",
        canSleepCaption: "Nothing keeps it awake once it is idle.",
        impactPreventsSleep: "Prevents sleep",
        impactKeepsDisplayOn: "Keeps the display on",
        impactTransient: "Short system task",
        impactNormal: "Normal behavior",
        viaFormat: "via %@",
        sinceFormat: "for %@",
        quit: "Quit",
        quitting: "Quitting…",
        quitWaiting: "The app has not quit yet. It may be asking whether to save.",
        showAllFormat: "Show all (%d more)",
        showLess: "Show less",
        keepAwakeBadge: "Keep Awake",
        settingSleepDisabled: "Sleep is turned off for this Mac",
        settingNeverSleeps: "The Mac is set never to sleep on its own",
        settingRemoteSessionsFormat: "Remote terminal sessions can keep it awake (%d)",
        deviceCPU: "Driver keeps the processor running",
        deviceIdleSleep: "Driver prevents idle sleep",
        deviceExternalMedia: "External disk is mounted",
        deviceDisplay: "Driver keeps the display on",
        deviceUSB: "USB device kept powered",
        deviceThunderbolt: "Thunderbolt controller",
        deviceBluetooth: "Bluetooth device paired",
        deviceNetworkKeepAlive: "Network keepalive during sleep",
        deviceNetworkWake: "Wake over the network",
        deviceWake: "Requests a wake",
        deviceOther: "Kernel driver",
        unitMinute: "min",
        unitHour: "h",
        unitDay: "d",
        lessThanMinute: "<1 min",
        logFormatUnknown: "The system’s power log could not be read on this macOS version. The history shows only what Barforge recorded itself; DarkWake and the time before Barforge started are missing.",
        stripTitle: "Last 24 hours",
        stripAsleepFormat: "Asleep %@",
        stripNoHistory: "Turn on recording in Settings to see when this Mac was awake and asleep.",
        stripBlocked: "Sleep blocked",
        stripNow: "now",
        stateActive: "Active",
        stateLocked: "Locked",
        stateDisplayOff: "Display off",
        stateDarkWake: "DarkWake",
        stateSleep: "Asleep",
        stateOff: "Off",
        stateUnknown: "No data",
        darkWakeHelp: "The Mac wakes briefly while asleep, with the display off, for background work such as Power Nap, network requests or Bluetooth, then sleeps again."
    )

    static let de = PowerManagementPanelStrings(
        panelDescription: "Was den Mac gerade am Ruhezustand hindert",
        canSleep: "Der Mac kann schlafen",
        blockedFormat: "Ruhezustand blockiert (%d)",
        displayOnly: "Nur das Display bleibt an",
        canSleepCaption: "Nichts hält ihn wach, sobald er nicht benutzt wird.",
        impactPreventsSleep: "Verhindert Ruhezustand",
        impactKeepsDisplayOn: "Hält das Display an",
        impactTransient: "Kurze Systemaufgabe",
        impactNormal: "Normales Verhalten",
        viaFormat: "über %@",
        sinceFormat: "seit %@",
        quit: "Beenden",
        quitting: "Wird beendet …",
        quitWaiting: "Die App ist noch nicht beendet. Vielleicht fragt sie, ob gesichert werden soll.",
        showAllFormat: "Alle zeigen (%d weitere)",
        showLess: "Weniger zeigen",
        keepAwakeBadge: "Wachhalten",
        settingSleepDisabled: "Der Ruhezustand ist für diesen Mac ausgeschaltet",
        settingNeverSleeps: "Der Mac ist so eingestellt, dass er nie von selbst schläft",
        settingRemoteSessionsFormat: "Entfernte Terminal-Sitzungen können ihn wach halten (%d)",
        deviceCPU: "Treiber hält den Prozessor in Betrieb",
        deviceIdleSleep: "Treiber verhindert den Ruhezustand",
        deviceExternalMedia: "Externes Laufwerk ist aktiviert",
        deviceDisplay: "Treiber hält das Display an",
        deviceUSB: "USB-Gerät wird mit Strom versorgt",
        deviceThunderbolt: "Thunderbolt-Controller",
        deviceBluetooth: "Bluetooth-Gerät gekoppelt",
        deviceNetworkKeepAlive: "Netzwerk-Keepalive im Ruhezustand",
        deviceNetworkWake: "Aufwachen über das Netzwerk",
        deviceWake: "Fordert ein Aufwachen an",
        deviceOther: "Kernel-Treiber",
        unitMinute: "min",
        unitHour: "h",
        unitDay: "T",
        lessThanMinute: "<1 min",
        logFormatUnknown: "Das Energieprotokoll des Systems ließ sich in dieser macOS-Version nicht lesen. Der Verlauf zeigt nur, was Barforge selbst aufgezeichnet hat; DarkWake und die Zeit vor dem Start von Barforge fehlen.",
        stripTitle: "Letzte 24 Stunden",
        stripAsleepFormat: "Geschlafen: %@",
        stripNoHistory: "Schalte die Aufzeichnung in den Einstellungen ein, um zu sehen, wann dieser Mac wach war und wann er geschlafen hat.",
        stripBlocked: "Ruhezustand blockiert",
        stripNow: "jetzt",
        stateActive: "Aktiv",
        stateLocked: "Gesperrt",
        stateDisplayOff: "Display aus",
        stateDarkWake: "DarkWake",
        stateSleep: "Ruhezustand",
        stateOff: "Aus",
        stateUnknown: "Keine Daten",
        darkWakeHelp: "Der Mac wacht im Ruhezustand kurz auf, ohne das Display einzuschalten, etwa für Power Nap, Netzwerkanfragen oder Bluetooth, und schläft dann weiter."
    )
}

/// The Power History window and the history settings. English and German
/// here, the other languages in `PowerManagementStrings+<Language>.swift`.
struct PowerHistoryStrings: Equatable {
    let windowTitle: String
    let day: String
    let week: String
    let today: String
    let previous: String
    let next: String
    let showDarkWake: String
    let laneState: String
    let lanePower: String
    let laneBlocked: String
    let powerAC: String
    let powerBattery: String
    let powerUPS: String
    let powerUnknown: String
    let inspectorEmpty: String
    /// `%@`: a reason ("Idle Sleep").
    let beganFormat: String
    let endedFormat: String
    let whyAwake: String
    let nothingBlocked: String
    /// Above the blockers of a stretch without data.
    let mayHaveKeptAwake: String
    let keptDisplay: String
    /// `%@`: a duration.
    let heldFormat: String
    let stillHeld: String
    /// `%1$@`: when the assertion began, `%2$@`: how long it is held in all.
    let heldSinceFormat: String
    /// Badge of an assertion held for more than a day.
    let longRunning: String
    let longRunningHint: String
    let totalsDay: String
    let totalsWeek: String
    /// `%@`: a duration.
    let awakeFormat: String
    let asleepFormat: String
    /// `%d`: a count.
    let darkWakesFormat: String
    let wakesFormat: String
    let wakeReasons: String
    let noData: String
    let showHistory: String
    let clearHistory: String
    let clearTitle: String
    let clearMessage: String
    let clearButton: String
    let cancel: String
}

extension FeatureStrings {
    static func powerHistory(_ language: AppLanguage) -> PowerHistoryStrings {
        switch language {
        case .enUS: return .enUS
        case .nl: return .nl
        case .ptBR: return .ptBR
        case .tr: return .tr
        case .ru: return .ru
        case .es: return .es
        case .ca: return .ca
        case .sk: return .sk
        case .cs: return .cs
        case .de: return .de
        case .fr: return .fr
        case .it: return .it
        case .ja: return .ja
        case .ko: return .ko
        case .uk: return .uk
        case .zhHans: return .zhHans
        case .zhTW: return .zhTW
        case .zhHK: return .zhHK
        }
    }
}

extension PowerHistoryStrings {
    static let enUS = PowerHistoryStrings(
        windowTitle: "Sleep History",
        day: "Day",
        week: "Week",
        today: "Today",
        previous: "Previous",
        next: "Next",
        showDarkWake: "Show DarkWake",
        laneState: "State",
        lanePower: "Power",
        laneBlocked: "Blocked",
        powerAC: "Power adapter",
        powerBattery: "Battery",
        powerUPS: "UPS",
        powerUnknown: "Unknown",
        inspectorEmpty: "Click a stretch in the chart to see why the Mac was awake or asleep.",
        beganFormat: "Began: %@",
        endedFormat: "Ended: %@",
        whyAwake: "Why didn’t it sleep?",
        nothingBlocked: "Nothing kept it awake: it was in use, or not idle long enough to sleep.",
        mayHaveKeptAwake: "What may have kept it awake",
        keptDisplay: "Kept the display on",
        heldFormat: "%@ of this time",
        stillHeld: "still held",
        heldSinceFormat: "Held since %1$@ (%2$@)",
        longRunning: "For days",
        longRunningHint: "Held for more than a day. On its own, this keeps the Mac from sleeping.",
        totalsDay: "This day",
        totalsWeek: "These 7 days",
        awakeFormat: "Awake %@",
        asleepFormat: "Asleep %@",
        darkWakesFormat: "%d DarkWakes",
        wakesFormat: "%d wakes",
        wakeReasons: "Most frequent wake reasons",
        noData: "No history for this time.",
        showHistory: "Show History…",
        clearHistory: "Clear History…",
        clearTitle: "Delete the sleep history?",
        clearMessage: "This removes everything Barforge recorded and read from the system log. It cannot be undone.",
        clearButton: "Delete",
        cancel: "Cancel"
    )

    static let de = PowerHistoryStrings(
        windowTitle: "Ruhezustandsverlauf",
        day: "Tag",
        week: "Woche",
        today: "Heute",
        previous: "Zurück",
        next: "Weiter",
        showDarkWake: "DarkWake zeigen",
        laneState: "Zustand",
        lanePower: "Strom",
        laneBlocked: "Blockiert",
        powerAC: "Netzteil",
        powerBattery: "Batterie",
        powerUPS: "USV",
        powerUnknown: "Unbekannt",
        inspectorEmpty: "Klicke auf einen Abschnitt im Diagramm, um zu sehen, warum der Mac wach war oder geschlafen hat.",
        beganFormat: "Begann: %@",
        endedFormat: "Endete: %@",
        whyAwake: "Warum hat er nicht geschlafen?",
        nothingBlocked: "Nichts hat ihn wach gehalten: Er wurde benutzt oder war nicht lange genug unbenutzt.",
        mayHaveKeptAwake: "Was ihn wach gehalten haben könnte",
        keptDisplay: "Hielt das Display an",
        heldFormat: "%@ dieser Zeit",
        stillHeld: "noch aktiv",
        heldSinceFormat: "Aktiv seit %1$@ (%2$@)",
        longRunning: "Seit Tagen",
        longRunningHint: "Seit mehr als einem Tag aktiv. Das allein hält den Mac wach.",
        totalsDay: "Dieser Tag",
        totalsWeek: "Diese 7 Tage",
        awakeFormat: "Wach: %@",
        asleepFormat: "Geschlafen: %@",
        darkWakesFormat: "%d DarkWakes",
        wakesFormat: "%d-mal aufgewacht",
        wakeReasons: "Häufigste Weckgründe",
        noData: "Für diese Zeit gibt es keinen Verlauf.",
        showHistory: "Verlauf zeigen …",
        clearHistory: "Verlauf löschen …",
        clearTitle: "Ruhezustandsverlauf löschen?",
        clearMessage: "Damit wird alles entfernt, was Barforge aufgezeichnet und aus dem Systemprotokoll gelesen hat. Das lässt sich nicht widerrufen.",
        clearButton: "Löschen",
        cancel: "Abbrechen"
    )
}

extension PowerManagementPanelStrings {
    /// The name of a state in the strip, the window and VoiceOver.
    func name(of state: PMState) -> String {
        switch state {
        case .active: return stateActive
        case .locked: return stateLocked
        case .displayOff: return stateDisplayOff
        case .darkWake: return stateDarkWake
        case .sleep: return stateSleep
        case .off: return stateOff
        case .unknown: return stateUnknown
        }
    }

    /// The tooltip of a state: only DarkWake needs one, as nobody sees it.
    func help(for state: PMState) -> String {
        state == .darkWake ? darkWakeHelp : ""
    }

    /// The impact of an assertion type, as the blocker list words it.
    func impactText(_ impact: PMBlockerImpact) -> String {
        switch impact {
        case .preventsSleep: return impactPreventsSleep
        case .keepsDisplayOn: return impactKeepsDisplayOn
        case .transient: return impactTransient
        case .normal: return impactNormal
        }
    }
}
