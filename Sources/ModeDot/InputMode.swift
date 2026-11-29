import Carbon
import Foundation

/// 今、日本語で打つ状態かどうか。
///
/// 言語ではなく入力モードの ID で決める。Apple の日本語入力は「英字」も日本語入力の中のモードの 1 つなので、
/// 言語を見ると英字のときも「日本語」になってしまうため。
/// - 日本語入力の中のモード（ひらがな・カタカナ・全角英字など）→ 日本語
/// - ID が `.Roman` で終わるモード（Apple・Google・ATOK などの「英字」「英数」）→ 英数
/// - ABC などのキー配列（モードがないもの）→ 英数
enum InputMode {
    static func isJapanese() -> Bool {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return false }
        let modeID = string(source, kTISPropertyInputModeID)
        let sourceID = string(source, kTISPropertyInputSourceID) ?? ""
        guard let id = modeID ?? (sourceID.contains("inputmethod") ? sourceID : nil) else { return false }
        if id.hasSuffix(".Roman") { return false }  // 全角英字（.FullWidthRoman）は日本語入力のまま
        // 日本語の入力ソースかどうかは言語の一覧で確かめる（中国語などのほかの入力の「モード」と区別する）
        return languages(source).contains("ja")
    }

    /// 今の入力ソースの ID（試しの記録用）
    static func currentID() -> String {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return "?" }
        return (string(source, kTISPropertyInputModeID) ?? "-") + " / " + (string(source, kTISPropertyInputSourceID) ?? "-")
    }

    private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let p = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
    }

    private static func languages(_ source: TISInputSource) -> [String] {
        guard let p = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages) else { return [] }
        return Unmanaged<CFArray>.fromOpaque(p).takeUnretainedValue() as? [String] ?? []
    }

    /// 入力ソースが切り替わったときに届く知らせの名前
    static let changedNotification = Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)
}
