import AppKit

/// 文字を打つ位置の下に出す小さな赤い点。クリックは下に抜ける。
final class DotWindow: NSPanel {
    /// 点の直径（pt）
    static let diameter: CGFloat = 4
    /// キャレットの下端から、点の上端までのすき間
    static let gap: CGFloat = 2
    /// キャレットから右へずらす量（点の中心）
    static let shift: CGFloat = 3
    /// 白い縁の太さ（暗い背景でも見えるように）
    static let border: CGFloat = 0.75

    private static var side: CGFloat { diameter + border * 2 }

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: Self.side, height: Self.side),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        // マウスのすぐ下の階層。メニューやフルスクリーンのアプリの上にも出る
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.cursorWindow)) - 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle, .transient]
        contentView = DotView(frame: NSRect(x: 0, y: 0, width: Self.side, height: Self.side))
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// キャレット（画面の左下が原点の座標）の真下に点を置く
    func place(below caret: NSRect) {
        let s = Self.side
        let origin = NSPoint(x: (caret.minX + Self.shift - s / 2).rounded(),
                             y: (caret.minY - Self.gap - s).rounded())
        if frame.origin != origin { setFrameOrigin(origin) }
    }
}

private final class DotView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let b = DotWindow.border
        NSColor.white.withAlphaComponent(0.9).setFill()
        NSBezierPath(ovalIn: bounds).fill()
        NSColor.systemRed.setFill()
        NSBezierPath(ovalIn: bounds.insetBy(dx: b, dy: b)).fill()
    }
}
