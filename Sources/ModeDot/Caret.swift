import AppKit
import ApplicationServices

/// 文字を打つ位置（点滅している縦棒＝キャレット）の場所を、アクセシビリティの機能で取る。
/// アクセシビリティの許可が要る。取れないアプリ（独自の描き方をしているもの）では nil になる。
@MainActor
enum Caret {
    /// 許可があるか（prompt が true なら、ないときに許可を求める案内を出す）
    static func isTrusted(prompt: Bool = false) -> Bool {
        let key = "AXTrustedCheckOptionPrompt"  // kAXTrustedCheckOptionPrompt の中身
        return AXIsProcessTrustedWithOptions([key: prompt] as CFDictionary)
    }

    /// Chrome・Electron 系のアプリは、頼まないと中の文字欄を見せてくれないので、アプリごとに頼む。値は最後に頼んだ時刻。
    /// アプリの起動中など、早すぎると頼みが通らないことがあるので、入力欄が取れない間は間をあけて頼み直す
    private static var asked: [pid_t: Date] = [:]
    private static let askAgainAfter: TimeInterval = 3

    /// 最後に取れなかったわけ（試しの記録用）
    static var why = ""
    /// 最後に取れたときの取り方と、アプリが返した場所（試しの記録用）
    static var how = ""

    /// キャレットの場所（画面の左下が原点の座標）。取れなければ nil
    static func frame() -> NSRect? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.1)

        let app = NSWorkspace.shared.frontmostApplication
        if let app, asked[app.processIdentifier] == nil { ask(app) }

        why = "許可:\(AXIsProcessTrusted()) 入力欄なし"
        guard let f = copy(system, kAXFocusedUIElementAttribute), CFGetTypeID(f) == AXUIElementGetTypeID() else {
            if let app, let last = asked[app.processIdentifier], Date().timeIntervalSince(last) >= askAgainAfter { ask(app) }
            return nil
        }
        let focused = f as! AXUIElement
        AXUIElementSetMessagingTimeout(focused, 0.1)
        why = "役割:\(copy(focused, kAXRoleAttribute) as? String ?? "?") 選択範囲なし"
        guard let rv = copy(focused, kAXSelectedTextRangeAttribute), CFGetTypeID(rv) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        guard AXValueGetValue(rv as! AXValue, .cfRange, &range) else { return nil }

        // 長さ 0 の範囲（キャレットそのもの）を聞くと、CotEditor や Safari のアドレス欄などは
        // 縦の位置がずれた場所（1 行上など）を返すので、文字の場所から求めるのを先にする：
        // 1. 前の 1 文字の右端（前の字が改行でなければ）
        // 2. 次の 1 文字の左端
        // 3. 長さ 0 の範囲
        let loc = range.location + range.length
        var rect: CGRect?
        if loc > 0, !(string(focused, CFRange(location: loc - 1, length: 1))?.allSatisfy(\.isNewline) ?? false),
           let r = bounds(focused, CFRange(location: loc - 1, length: 1)), r.height > 0 {
            rect = CGRect(x: r.maxX, y: r.minY, width: 1, height: r.height); how = "前の字 \(r)"
        } else if let r = bounds(focused, CFRange(location: loc, length: 1)), r.height > 0, r.width > 0 {
            rect = CGRect(x: r.minX, y: r.minY, width: 1, height: r.height); how = "次の字 \(r)"
        } else if var r = bounds(focused, CFRange(location: loc, length: 0)), r.height > 0 {
            // CotEditor・Safari のアドレス欄などは、ここで 1 行ぶん上の場所を返す。
            // 欄より上にはみ出していたら、または改行の直後なのに改行と同じ行にいたら、1 行ぶん下げる
            if let f = elementFrame(focused), r.minY < f.minY - 1 {
                r.origin.y += r.height
            } else if loc > 0, let p = bounds(focused, CFRange(location: loc - 1, length: 1)), p.height > 0, r.minY < p.maxY - 1 {
                r.origin.y = p.maxY
            }
            rect = CGRect(x: r.minX, y: r.minY, width: 1, height: r.height); how = "0字 \(r)"
        }
        // Chrome・Electron 系（Claude など）の文字欄は、文字の番号では場所を教えてくれないので、
        // 「テキストマーカー」（WebKit・Chromium の、文字の位置を表す印）で聞き直す
        if rect == nil, let marker = copy(focused, "AXSelectedTextMarkerRange"),
           let r = parameterizedRect(focused, "AXBoundsForTextMarkerRange", marker), r.height > 0 {
            rect = CGRect(x: r.minX, y: r.minY, width: 1, height: r.height); how = "マーカー \(r)"
        }
        // それでも取れない 1 行の欄（Chrome のアドレス欄など）は、欄の左端の下に出す
        if rect == nil, let f = elementFrame(focused), f.height > 0, f.height <= 40 {
            rect = CGRect(x: f.minX + 2, y: f.minY, width: 1, height: f.height); how = "欄の左 \(f)"
        }
        why = "範囲:\(range.location),\(range.length) 場所が取れない"
        guard let r = rect, r.origin != .zero else { return nil }

        // アクセシビリティの座標は「主画面の左上が原点・下向きが +」なので、Cocoa の座標に直す
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        return NSRect(x: r.minX, y: primaryHeight - r.maxY, width: r.width, height: r.height)
    }

    /// 中の文字欄を見せてくれるように、アプリに頼む
    private static func ask(_ app: NSRunningApplication) {
        let el = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(el, 0.1)  // 返事の遅いアプリで、点が止まらないようにする
        var r = AXUIElementSetAttributeValue(el, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        // Chrome は AXManualAccessibility では中を見せてくれないので、AXEnhancedUserInterface で頼む（試し）
        if app.bundleIdentifier?.hasPrefix("com.google.Chrome") == true {
            r = AXUIElementSetAttributeValue(el, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        }
        // 許可がまだで頼めなかったときは、次にまた頼む
        if r != .apiDisabled { asked[app.processIdentifier] = Date() }
    }

    private static func copy(_ el: AXUIElement, _ attr: String) -> CFTypeRef? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success else { return nil }
        return v
    }

    private static func parameterizedRect(_ el: AXUIElement, _ attr: String, _ arg: CFTypeRef) -> CGRect? {
        var v: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(el, attr as CFString, arg, &v) == .success,
              let v, CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(v as! AXValue, .cgRect, &rect) else { return nil }
        return rect
    }

    private static func elementFrame(_ el: AXUIElement) -> CGRect? {
        guard let p = copy(el, kAXPositionAttribute), CFGetTypeID(p) == AXValueGetTypeID(),
              let s = copy(el, kAXSizeAttribute), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero, size = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &point), AXValueGetValue(s as! AXValue, .cgSize, &size) else { return nil }
        return CGRect(origin: point, size: size)
    }

    private static func string(_ el: AXUIElement, _ range: CFRange) -> String? {
        var range = range
        guard let arg = AXValueCreate(.cfRange, &range) else { return nil }
        var v: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(el, kAXStringForRangeParameterizedAttribute as CFString, arg, &v) == .success else { return nil }
        return v as? String
    }

    private static func bounds(_ el: AXUIElement, _ range: CFRange) -> CGRect? {
        var range = range
        guard let arg = AXValueCreate(.cfRange, &range) else { return nil }
        var v: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(el, kAXBoundsForRangeParameterizedAttribute as CFString, arg, &v) == .success,
              let v, CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(v as! AXValue, .cgRect, &rect) else { return nil }
        return rect
    }
}
