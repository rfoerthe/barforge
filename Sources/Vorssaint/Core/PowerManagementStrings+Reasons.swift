// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// What a sleep or wake reason of the power log means, in words: "Began: %@"
/// takes them, so they are short noun phrases. Only the wakes nobody sees
/// explain themselves in a tooltip.
struct PowerReasonStrings {
    let maintenance: String
    let backgroundTask: String
    let scheduled: String
    let network: String
    let notification: String
    let usb: String
    let powerSource: String
    let input: String
    let lidOpened: String
    let powerButton: String
    let idle: String
    let lidClosed: String
    let backToSleep: String
    let requested: String
    let lowBattery: String
    let thermal: String
    let maintenanceHelp: String
    let backgroundTaskHelp: String
    let scheduledHelp: String
    let networkHelp: String
    let notificationHelp: String

    func label(_ reason: PMReason) -> String {
        switch reason {
        case .maintenance: return maintenance
        case .backgroundTask: return backgroundTask
        case .scheduled: return scheduled
        case .network: return network
        case .notification: return notification
        case .usb: return usb
        case .powerSource: return powerSource
        case .input: return input
        case .lidOpened: return lidOpened
        case .powerButton: return powerButton
        case .idle: return idle
        case .lidClosed: return lidClosed
        case .backToSleep: return backToSleep
        case .requested: return requested
        case .lowBattery: return lowBattery
        case .thermal: return thermal
        }
    }

    func help(_ reason: PMReason) -> String? {
        switch reason {
        case .maintenance: return maintenanceHelp
        case .backgroundTask: return backgroundTaskHelp
        case .scheduled: return scheduledHelp
        case .network: return networkHelp
        case .notification: return notificationHelp
        default: return nil
        }
    }

    /// The words for a raw reason, or the raw text when its meaning is not known.
    func label(of detail: String) -> String {
        PMReason.classify(detail).map(label) ?? detail
    }

    func label(_ group: PMReasonGroup) -> String {
        switch group {
        case let .known(reason): return label(reason)
        case let .other(text): return text
        }
    }
}

extension FeatureStrings {
    static func powerReasons(_ language: AppLanguage) -> PowerReasonStrings {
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

extension PowerReasonStrings {
    static let enUS = PowerReasonStrings(
        maintenance: "Maintenance (Power Nap)",
        backgroundTask: "System background task",
        scheduled: "Scheduled wake",
        network: "Network or Bluetooth",
        notification: "Notification",
        usb: "USB device",
        powerSource: "Power adapter or USB-C cable connected",
        input: "Keyboard, mouse or trackpad",
        lidOpened: "Lid opened",
        powerButton: "Power button",
        idle: "Not in use",
        lidClosed: "Lid closed",
        backToSleep: "Back to sleep after background work",
        requested: "From the menu or an app",
        lowBattery: "Battery almost empty",
        thermal: "Too hot",
        maintenanceHelp: "macOS woke the Mac briefly on a timer for maintenance, such as Power Nap, backups, mail and updates. The screen stays off.",
        backgroundTaskHelp: "A system service scheduled this short wake for background work, such as downloading system assets or analyzing photos.",
        scheduledHelp: "A timer woke the Mac, for example a wake time set with pmset or by an app.",
        networkHelp: "The Wi-Fi or Bluetooth chip woke the Mac: data arrived for an open network connection, another device looked for it on the network, or a Bluetooth device was used.",
        notificationHelp: "A push notification arrived over the network and woke the Mac briefly to receive it."
    )

    static let de = PowerReasonStrings(
        maintenance: "Wartung (Power Nap)",
        backgroundTask: "Hintergrundaufgabe des Systems",
        scheduled: "Geplantes Aufwachen",
        network: "Netzwerk oder Bluetooth",
        notification: "Mitteilung",
        usb: "USB-Gerät",
        powerSource: "Netzteil oder USB-C-Kabel angeschlossen",
        input: "Tastatur, Maus oder Trackpad",
        lidOpened: "Deckel geöffnet",
        powerButton: "Ein-/Ausschalter",
        idle: "Nicht benutzt",
        lidClosed: "Deckel geschlossen",
        backToSleep: "Zurück in den Ruhezustand nach Hintergrundarbeit",
        requested: "Über das Menü oder eine App",
        lowBattery: "Batterie fast leer",
        thermal: "Zu hohe Temperatur",
        maintenanceHelp: "macOS hat den Mac per Timer kurz für Wartung geweckt, etwa für Power Nap, Backups, Mail und Updates. Der Bildschirm bleibt dabei aus.",
        backgroundTaskHelp: "Ein Systemdienst hat dieses kurze Aufwachen für Hintergrundarbeit geplant, etwa um Systemdaten zu laden oder Fotos zu analysieren.",
        scheduledHelp: "Ein Timer hat den Mac geweckt, etwa eine mit pmset oder von einer App gesetzte Weckzeit.",
        networkHelp: "Der WLAN- oder Bluetooth-Chip hat den Mac geweckt: Für eine offene Netzwerkverbindung kamen Daten an, ein anderes Gerät hat ihn im Netzwerk gesucht oder ein Bluetooth-Gerät wurde benutzt.",
        notificationHelp: "Eine Push-Mitteilung kam über das Netzwerk an und hat den Mac kurz geweckt, um sie zu empfangen."
    )

    static let ptBR = PowerReasonStrings(
        maintenance: "Manutenção (Power Nap)",
        backgroundTask: "Tarefa do sistema em segundo plano",
        scheduled: "Despertar agendado",
        network: "Rede ou Bluetooth",
        notification: "Notificação",
        usb: "Dispositivo USB",
        powerSource: "Adaptador de energia ou cabo USB-C conectado",
        input: "Teclado, mouse ou trackpad",
        lidOpened: "Tampa aberta",
        powerButton: "Botão de energia",
        idle: "Sem uso",
        lidClosed: "Tampa fechada",
        backToSleep: "De volta ao repouso após tarefas em segundo plano",
        requested: "Pelo menu ou por um app",
        lowBattery: "Bateria quase vazia",
        thermal: "Temperatura alta demais",
        maintenanceHelp: "O macOS despertou o Mac por um temporizador para manutenção, como Power Nap, backups, e-mail e atualizações. A tela continua desligada.",
        backgroundTaskHelp: "Um serviço do sistema agendou este breve despertar para tarefas em segundo plano, como baixar recursos do sistema ou analisar fotos.",
        scheduledHelp: "Um temporizador despertou o Mac, por exemplo um horário definido com pmset ou por um app.",
        networkHelp: "O chip de Wi-Fi ou Bluetooth despertou o Mac: chegaram dados de uma conexão de rede aberta, outro dispositivo o procurou na rede ou um dispositivo Bluetooth foi usado.",
        notificationHelp: "Uma notificação push chegou pela rede e despertou o Mac brevemente para recebê-la."
    )

    static let tr = PowerReasonStrings(
        maintenance: "Bakım (Power Nap)",
        backgroundTask: "Sistem arka plan görevi",
        scheduled: "Zamanlanmış uyanma",
        network: "Ağ veya Bluetooth",
        notification: "Bildirim",
        usb: "USB aygıtı",
        powerSource: "Güç adaptörü veya USB-C kablosu takıldı",
        input: "Klavye, fare veya izleme dörtgeni",
        lidOpened: "Kapak açıldı",
        powerButton: "Güç düğmesi",
        idle: "Kullanılmıyor",
        lidClosed: "Kapak kapatıldı",
        backToSleep: "Arka plan işinden sonra yeniden uyku",
        requested: "Menüden veya bir uygulamadan",
        lowBattery: "Pil neredeyse bitti",
        thermal: "Aşırı sıcaklık",
        maintenanceHelp: "macOS, Mac’i Power Nap, yedekleme, posta ve güncellemeler gibi bakım işleri için bir zamanlayıcıyla kısa süreliğine uyandırdı. Ekran kapalı kalır.",
        backgroundTaskHelp: "Bir sistem hizmeti, sistem varlıklarını indirmek veya fotoğrafları analiz etmek gibi arka plan işleri için bu kısa uyanmayı zamanladı.",
        scheduledHelp: "Bir zamanlayıcı Mac’i uyandırdı; örneğin pmset ile veya bir uygulama tarafından ayarlanan bir uyanma zamanı.",
        networkHelp: "Wi-Fi veya Bluetooth yongası Mac’i uyandırdı: açık bir ağ bağlantısına veri geldi, başka bir aygıt onu ağda aradı veya bir Bluetooth aygıtı kullanıldı.",
        notificationHelp: "Ağ üzerinden bir anlık bildirim geldi ve onu almak için Mac’i kısa süreliğine uyandırdı."
    )

    static let ru = PowerReasonStrings(
        maintenance: "Обслуживание (Power Nap)",
        backgroundTask: "Фоновая задача системы",
        scheduled: "Пробуждение по расписанию",
        network: "Сеть или Bluetooth",
        notification: "Уведомление",
        usb: "USB-устройство",
        powerSource: "Подключен адаптер питания или кабель USB-C",
        input: "Клавиатура, мышь или трекпад",
        lidOpened: "Крышка открыта",
        powerButton: "Кнопка питания",
        idle: "Бездействие",
        lidClosed: "Крышка закрыта",
        backToSleep: "Снова в сон после фоновой работы",
        requested: "Через меню или приложение",
        lowBattery: "Аккумулятор почти разряжен",
        thermal: "Перегрев",
        maintenanceHelp: "macOS ненадолго разбудила Mac по таймеру для обслуживания: Power Nap, резервных копий, почты и обновлений. Экран остается выключенным.",
        backgroundTaskHelp: "Системная служба запланировала это короткое пробуждение для фоновой работы, например загрузки системных ресурсов или анализа фото.",
        scheduledHelp: "Mac разбудил таймер, например время пробуждения, заданное через pmset или приложением.",
        networkHelp: "Mac разбудил чип Wi-Fi или Bluetooth: пришли данные по открытому сетевому соединению, другое устройство искало его в сети или использовалось Bluetooth-устройство.",
        notificationHelp: "По сети пришло push-уведомление, и Mac ненадолго проснулся, чтобы его получить."
    )

    static let es = PowerReasonStrings(
        maintenance: "Mantenimiento (Power Nap)",
        backgroundTask: "Tarea del sistema en segundo plano",
        scheduled: "Activación programada",
        network: "Red o Bluetooth",
        notification: "Notificación",
        usb: "Dispositivo USB",
        powerSource: "Adaptador de corriente o cable USB-C conectado",
        input: "Teclado, ratón o trackpad",
        lidOpened: "Tapa abierta",
        powerButton: "Botón de encendido",
        idle: "Inactividad",
        lidClosed: "Tapa cerrada",
        backToSleep: "Vuelta al reposo tras tareas en segundo plano",
        requested: "Desde el menú o una app",
        lowBattery: "Batería casi agotada",
        thermal: "Temperatura demasiado alta",
        maintenanceHelp: "macOS activó el Mac brevemente con un temporizador para mantenimiento, como Power Nap, copias de seguridad, correo y actualizaciones. La pantalla sigue apagada.",
        backgroundTaskHelp: "Un servicio del sistema programó esta breve activación para tareas en segundo plano, como descargar recursos del sistema o analizar fotos.",
        scheduledHelp: "Un temporizador activó el Mac, por ejemplo una hora de activación definida con pmset o por una app.",
        networkHelp: "El chip de Wi-Fi o Bluetooth activó el Mac: llegaron datos de una conexión de red abierta, otro dispositivo lo buscó en la red o se usó un dispositivo Bluetooth.",
        notificationHelp: "Llegó una notificación push por la red y activó el Mac brevemente para recibirla."
    )

    static let sk = PowerReasonStrings(
        maintenance: "Údržba (Power Nap)",
        backgroundTask: "Úloha systému na pozadí",
        scheduled: "Plánované prebudenie",
        network: "Sieť alebo Bluetooth",
        notification: "Hlásenie",
        usb: "Zariadenie USB",
        powerSource: "Pripojený napájací adaptér alebo kábel USB-C",
        input: "Klávesnica, myš alebo trackpad",
        lidOpened: "Otvorené veko",
        powerButton: "Tlačidlo napájania",
        idle: "Nečinnosť",
        lidClosed: "Zatvorené veko",
        backToSleep: "Späť do spánku po práci na pozadí",
        requested: "Z menu alebo aplikáciou",
        lowBattery: "Takmer vybitá batéria",
        thermal: "Príliš vysoká teplota",
        maintenanceHelp: "macOS nakrátko prebudil Mac časovačom kvôli údržbe, napríklad Power Nap, zálohám, pošte a aktualizáciám. Obrazovka zostáva vypnutá.",
        backgroundTaskHelp: "Systémová služba naplánovala toto krátke prebudenie na prácu na pozadí, napríklad sťahovanie systémových prostriedkov alebo analýzu fotiek.",
        scheduledHelp: "Mac prebudil časovač, napríklad čas prebudenia nastavený cez pmset alebo aplikáciou.",
        networkHelp: "Mac prebudil čip Wi-Fi alebo Bluetooth: prišli dáta pre otvorené sieťové pripojenie, iné zariadenie ho hľadalo v sieti alebo sa použilo zariadenie Bluetooth.",
        notificationHelp: "Cez sieť prišlo push hlásenie a nakrátko prebudilo Mac, aby ho prijal."
    )

    static let fr = PowerReasonStrings(
        maintenance: "Maintenance (Power Nap)",
        backgroundTask: "Tâche système en arrière-plan",
        scheduled: "Réveil programmé",
        network: "Réseau ou Bluetooth",
        notification: "Notification",
        usb: "Appareil USB",
        powerSource: "Adaptateur secteur ou câble USB-C branché",
        input: "Clavier, souris ou trackpad",
        lidOpened: "Couvercle ouvert",
        powerButton: "Bouton d’alimentation",
        idle: "Inactivité",
        lidClosed: "Couvercle fermé",
        backToSleep: "Retour en veille après une tâche en arrière-plan",
        requested: "Depuis le menu ou une app",
        lowBattery: "Batterie presque vide",
        thermal: "Température trop élevée",
        maintenanceHelp: "macOS a brièvement réveillé le Mac par minuterie pour la maintenance, comme Power Nap, les sauvegardes, Mail et les mises à jour. L’écran reste éteint.",
        backgroundTaskHelp: "Un service système a programmé ce bref réveil pour une tâche en arrière-plan, comme télécharger des ressources système ou analyser des photos.",
        scheduledHelp: "Une minuterie a réveillé le Mac, par exemple une heure de réveil définie avec pmset ou par une app.",
        networkHelp: "La puce Wi-Fi ou Bluetooth a réveillé le Mac\u{00A0}: des données sont arrivées pour une connexion réseau ouverte, un autre appareil l’a cherché sur le réseau ou un appareil Bluetooth a été utilisé.",
        notificationHelp: "Une notification push est arrivée par le réseau et a brièvement réveillé le Mac pour la recevoir."
    )

    static let it = PowerReasonStrings(
        maintenance: "Manutenzione (Power Nap)",
        backgroundTask: "Attività di sistema in background",
        scheduled: "Riattivazione programmata",
        network: "Rete o Bluetooth",
        notification: "Notifica",
        usb: "Dispositivo USB",
        powerSource: "Alimentatore o cavo USB-C collegato",
        input: "Tastiera, mouse o trackpad",
        lidOpened: "Coperchio aperto",
        powerButton: "Tasto di accensione",
        idle: "Inattività",
        lidClosed: "Coperchio chiuso",
        backToSleep: "Di nuovo in stop dopo attività in background",
        requested: "Dal menu o da un’app",
        lowBattery: "Batteria quasi scarica",
        thermal: "Temperatura troppo alta",
        maintenanceHelp: "macOS ha riattivato brevemente il Mac con un timer per la manutenzione, come Power Nap, backup, posta e aggiornamenti. Lo schermo resta spento.",
        backgroundTaskHelp: "Un servizio di sistema ha programmato questa breve riattivazione per attività in background, come scaricare risorse di sistema o analizzare foto.",
        scheduledHelp: "Un timer ha riattivato il Mac, ad esempio un orario impostato con pmset o da un’app.",
        networkHelp: "Il chip Wi-Fi o Bluetooth ha riattivato il Mac: sono arrivati dati per una connessione di rete aperta, un altro dispositivo lo ha cercato in rete o è stato usato un dispositivo Bluetooth.",
        notificationHelp: "Una notifica push è arrivata dalla rete e ha riattivato brevemente il Mac per riceverla."
    )

    static let ja = PowerReasonStrings(
        maintenance: "メンテナンス（Power Nap）",
        backgroundTask: "システムのバックグラウンド処理",
        scheduled: "スケジュールされたスリープ解除",
        network: "ネットワークまたはBluetooth",
        notification: "通知",
        usb: "USBデバイス",
        powerSource: "電源アダプタまたはUSB-Cケーブルの接続",
        input: "キーボード、マウス、トラックパッド",
        lidOpened: "蓋を開いた",
        powerButton: "電源ボタン",
        idle: "操作なし",
        lidClosed: "蓋を閉じた",
        backToSleep: "バックグラウンド処理後の再スリープ",
        requested: "メニューまたはAppから",
        lowBattery: "バッテリー残量わずか",
        thermal: "温度が高すぎる",
        maintenanceHelp: "macOSがタイマーでMacを短時間スリープ解除し、Power Nap、バックアップ、メール、アップデートなどのメンテナンスを行いました。画面はオフのままです。",
        backgroundTaskHelp: "システムサービスが、システムアセットのダウンロードや写真の解析などのバックグラウンド処理のためにこの短いスリープ解除を予約しました。",
        scheduledHelp: "タイマーがMacをスリープ解除しました。例えば pmset やAppで設定したスリープ解除時刻です。",
        networkHelp: "Wi-FiまたはBluetoothチップがMacをスリープ解除しました。開いているネットワーク接続にデータが届いた、別のデバイスがネットワーク上でこのMacを探した、またはBluetoothデバイスが使われた場合です。",
        notificationHelp: "ネットワーク経由でプッシュ通知が届き、受信のためにMacを短時間スリープ解除しました。"
    )

    static let ko = PowerReasonStrings(
        maintenance: "유지보수(Power Nap)",
        backgroundTask: "시스템 백그라운드 작업",
        scheduled: "예약된 깨우기",
        network: "네트워크 또는 Bluetooth",
        notification: "알림",
        usb: "USB 기기",
        powerSource: "전원 어댑터 또는 USB-C 케이블 연결",
        input: "키보드, 마우스 또는 트랙패드",
        lidOpened: "덮개 열림",
        powerButton: "전원 버튼",
        idle: "사용하지 않음",
        lidClosed: "덮개 닫힘",
        backToSleep: "백그라운드 작업 후 다시 잠자기",
        requested: "메뉴 또는 앱에서",
        lowBattery: "배터리 거의 소진",
        thermal: "온도 과다",
        maintenanceHelp: "macOS가 Power Nap, 백업, 메일, 업데이트 같은 유지보수를 위해 타이머로 Mac을 잠시 깨웠습니다. 화면은 꺼진 상태로 유지됩니다.",
        backgroundTaskHelp: "시스템 서비스가 시스템 에셋 다운로드나 사진 분석 같은 백그라운드 작업을 위해 이 짧은 깨우기를 예약했습니다.",
        scheduledHelp: "타이머가 Mac을 깨웠습니다. 예를 들어 pmset이나 앱으로 설정한 깨우기 시간입니다.",
        networkHelp: "Wi-Fi 또는 Bluetooth 칩이 Mac을 깨웠습니다. 열린 네트워크 연결로 데이터가 도착했거나, 다른 기기가 네트워크에서 이 Mac을 찾았거나, Bluetooth 기기가 사용되었습니다.",
        notificationHelp: "네트워크로 푸시 알림이 도착해 이를 받기 위해 Mac을 잠시 깨웠습니다."
    )

    static let uk = PowerReasonStrings(
        maintenance: "Обслуговування (Power Nap)",
        backgroundTask: "Фонове завдання системи",
        scheduled: "Пробудження за розкладом",
        network: "Мережа або Bluetooth",
        notification: "Сповіщення",
        usb: "USB-пристрій",
        powerSource: "Під’єднано адаптер живлення або кабель USB-C",
        input: "Клавіатура, миша або трекпед",
        lidOpened: "Кришку відкрито",
        powerButton: "Кнопка живлення",
        idle: "Бездіяльність",
        lidClosed: "Кришку закрито",
        backToSleep: "Знову в сон після фонової роботи",
        requested: "Через меню або програму",
        lowBattery: "Акумулятор майже розряджений",
        thermal: "Перегрів",
        maintenanceHelp: "macOS ненадовго розбудила Mac за таймером для обслуговування: Power Nap, резервних копій, пошти й оновлень. Екран залишається вимкненим.",
        backgroundTaskHelp: "Системна служба запланувала це коротке пробудження для фонової роботи, наприклад завантаження системних ресурсів або аналізу фото.",
        scheduledHelp: "Mac розбудив таймер, наприклад час пробудження, заданий через pmset або програмою.",
        networkHelp: "Mac розбудив чип Wi-Fi або Bluetooth: надійшли дані для відкритого мережевого з’єднання, інший пристрій шукав його в мережі або використовувався Bluetooth-пристрій.",
        notificationHelp: "Мережею надійшло push-сповіщення, і Mac ненадовго прокинувся, щоб його отримати."
    )

    static let zhHans = PowerReasonStrings(
        maintenance: "维护（Power Nap）",
        backgroundTask: "系统后台任务",
        scheduled: "定时唤醒",
        network: "网络或蓝牙",
        notification: "通知",
        usb: "USB 设备",
        powerSource: "连接了电源适配器或 USB-C 线缆",
        input: "键盘、鼠标或触控板",
        lidOpened: "打开了机盖",
        powerButton: "电源按钮",
        idle: "闲置",
        lidClosed: "合上了机盖",
        backToSleep: "后台工作后重新睡眠",
        requested: "通过菜单或 App",
        lowBattery: "电池电量即将耗尽",
        thermal: "温度过高",
        maintenanceHelp: "macOS 通过定时器短暂唤醒了 Mac，用于维护，例如 Power Nap、备份、邮件和更新。屏幕保持关闭。",
        backgroundTaskHelp: "系统服务为后台工作安排了这次短暂唤醒，例如下载系统资源或分析照片。",
        scheduledHelp: "定时器唤醒了 Mac，例如通过 pmset 或 App 设定的唤醒时间。",
        networkHelp: "Wi-Fi 或蓝牙芯片唤醒了 Mac：打开的网络连接收到了数据、其他设备在网络上查找这台 Mac，或使用了蓝牙设备。",
        notificationHelp: "推送通知通过网络到达，短暂唤醒 Mac 以接收它。"
    )

    static let zhTW = PowerReasonStrings(
        maintenance: "維護（Power Nap）",
        backgroundTask: "系統背景工作",
        scheduled: "排程喚醒",
        network: "網路或藍牙",
        notification: "通知",
        usb: "USB 裝置",
        powerSource: "已連接電源轉換器或 USB-C 線",
        input: "鍵盤、滑鼠或觸控式軌跡板",
        lidOpened: "打開了上蓋",
        powerButton: "電源按鈕",
        idle: "閒置",
        lidClosed: "闔上了上蓋",
        backToSleep: "背景工作後重新睡眠",
        requested: "透過選單或 App",
        lowBattery: "電池電量即將耗盡",
        thermal: "溫度過高",
        maintenanceHelp: "macOS 透過計時器短暫喚醒 Mac 進行維護，例如 Power Nap、備份、郵件和更新。螢幕保持關閉。",
        backgroundTaskHelp: "系統服務為背景工作排定了這次短暫喚醒，例如下載系統資源或分析照片。",
        scheduledHelp: "計時器喚醒了 Mac，例如透過 pmset 或 App 設定的喚醒時間。",
        networkHelp: "Wi-Fi 或藍牙晶片喚醒了 Mac：開啟的網路連線收到資料、其他裝置在網路上尋找這部 Mac，或使用了藍牙裝置。",
        notificationHelp: "推播通知透過網路送達，短暫喚醒 Mac 以接收。"
    )

    static let zhHK = PowerReasonStrings(
        maintenance: "維護（Power Nap）",
        backgroundTask: "系統背景工作",
        scheduled: "排程喚醒",
        network: "網絡或藍牙",
        notification: "通知",
        usb: "USB 裝置",
        powerSource: "已連接電源轉接器或 USB-C 線",
        input: "鍵盤、滑鼠或觸控板",
        lidOpened: "打開了機蓋",
        powerButton: "電源按鈕",
        idle: "閒置",
        lidClosed: "合上了機蓋",
        backToSleep: "背景工作後重新睡眠",
        requested: "透過選單或 App",
        lowBattery: "電池電量即將耗盡",
        thermal: "溫度過高",
        maintenanceHelp: "macOS 透過計時器短暫喚醒 Mac 進行維護，例如 Power Nap、備份、郵件和更新。螢幕保持關閉。",
        backgroundTaskHelp: "系統服務為背景工作安排了這次短暫喚醒，例如下載系統資源或分析相片。",
        scheduledHelp: "計時器喚醒了 Mac，例如透過 pmset 或 App 設定的喚醒時間。",
        networkHelp: "Wi-Fi 或藍牙晶片喚醒了 Mac：開啟的網絡連線收到資料、其他裝置在網絡上尋找這部 Mac，或使用了藍牙裝置。",
        notificationHelp: "推送通知經網絡送達，短暫喚醒 Mac 以接收。"
    )
}
