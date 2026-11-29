import AppKit
import ServiceManagement

/// どちらのときに点を出すか（選んだものは覚えておく）
enum ShowWhen: String {
    case japanese, roman
    static let key = "showWhen"
    static var current: ShowWhen {
        get { ShowWhen(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .japanese }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let dot = DotWindow()
    private var statusItem: NSStatusItem!
    private var japaneseItem: NSMenuItem!, romanItem: NSMenuItem!, loginItem: NSMenuItem!, permissionItem: NSMenuItem!

    private var isJapanese = InputMode.isJapanese()
    private var caret: NSRect?
    private var soon: [Timer] = []
    private var lastLogged = ""
    /// 起動引数 -Log で、キャレットと入力の変化をターミナルに出す（試し用）
    private let log = UserDefaults.standard.bool(forKey: "Log")

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpMenu()
        // キャレットの場所を取るにはアクセシビリティの許可が要る。ないときは案内を出す
        _ = Caret.isTrusted(prompt: true)

        // 文字を打った・クリックした・スクロールしたら、少し待ってキャレットを読み直す（アプリが動かし終わるのを待つ）
        let mask: NSEvent.EventTypeMask = [.keyDown, .leftMouseUp, .scrollWheel, .flagsChanged]
        NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshSoon() }
        }

        // 入力の切り替え
        DistributedNotificationCenter.default().addObserver(
            forName: InputMode.changedNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }

        // 取りこぼしに備えて、ゆっくり読み直す（ウインドウを動かしたときなども、ここで拾う）
        let t = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        RunLoop.main.add(t, forMode: .common)

        refresh()
    }

    // MARK: - 点を出す・消す

    private func refreshSoon() {
        soon.forEach { $0.invalidate() }
        soon = [0.03, 0.12].map { delay in
            Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
    }

    private func refresh() {
        let nowJapanese = InputMode.isJapanese()
        if nowJapanese != isJapanese {
            isJapanese = nowJapanese
            if log { print("入力:", nowJapanese ? "日本語" : "英数", InputMode.currentID()) }
        }
        let wanted = ShowWhen.current == .japanese ? isJapanese : !isJapanese
        // 出さないほうのモードのときは、キャレットを読みにいかない（負担を減らす）
        caret = wanted && AXIsProcessTrusted() ? Caret.frame() : nil
        if log {
            let app = NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"
            let s = "\(app) キャレット:" + (caret == nil ? "なし " + Caret.why : "あり " + Caret.how)
            if s != lastLogged { lastLogged = s; print(s) }
        }
        if let caret {
            dot.place(below: caret)
            if !dot.isVisible { dot.orderFrontRegardless() }
        } else if dot.isVisible {
            dot.orderOut(nil)
        }
    }

    // MARK: - メニュー

    private func setUpMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let image = NSImage(systemSymbolName: "character.cursor.ibeam", accessibilityDescription: "ModeDot")
            ?? NSImage(systemSymbolName: "circle.fill", accessibilityDescription: "ModeDot")
        image?.isTemplate = true
        statusItem.button?.image = image

        let menu = NSMenu()
        japaneseItem = NSMenuItem(title: "日本語のときに出す", action: #selector(chooseJapanese), keyEquivalent: "")
        romanItem = NSMenuItem(title: "英数のときに出す", action: #selector(chooseRoman), keyEquivalent: "")
        loginItem = NSMenuItem(title: "ログイン時に起動", action: #selector(toggleLogin), keyEquivalent: "")
        permissionItem = NSMenuItem(title: "アクセシビリティを許可する…", action: #selector(openPermission), keyEquivalent: "")
        for item in [japaneseItem!, romanItem!, loginItem!, permissionItem!] { item.target = self }
        // 許可がないときだけ出す（許可がないと点を出せないため）
        menu.addItem(permissionItem)
        menu.addItem(japaneseItem)
        menu.addItem(romanItem)
        menu.addItem(.separator())
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "ModeDot を終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        menu.delegate = self
        statusItem.menu = menu
        refreshMenu()
    }

    private func refreshMenu() {
        japaneseItem.state = ShowWhen.current == .japanese ? .on : .off
        romanItem.state = ShowWhen.current == .roman ? .on : .off
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        permissionItem.isHidden = AXIsProcessTrusted()
    }

    @objc private func openPermission() {
        _ = Caret.isTrusted(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func chooseJapanese() { ShowWhen.current = .japanese; refreshMenu(); refresh() }
    @objc private func chooseRoman() { ShowWhen.current = .roman; refreshMenu(); refresh() }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "ログイン時に起動の設定を変えられませんでした"
            alert.informativeText = error.localizedDescription
            NSApp.activate()
            alert.runModal()
        }
        refreshMenu()
    }
}

extension AppDelegate: NSMenuDelegate {
    nonisolated func menuWillOpen(_ menu: NSMenu) {
        MainActor.assumeIsolated { refreshMenu() }
    }
}

setvbuf(stdout, nil, _IOLBF, 0)  // 記録（-Log）をすぐ書き出す
let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
