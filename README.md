# ModeDot

日本語入力がオンのとき、文字を打つ位置（点滅している縦棒）の真下に、小さな赤い点を出しておく Mac のアプリです。
打ち始める前に「いま日本語か英数か」が目の端で分かります。

*English below.*

## できること

- 日本語入力のとき（ひらがな・カタカナなど）、文字を打つ位置の下に小さな赤い点を出す
- メニューバーのアイコンから「日本語のときに出す」か「英数のときに出す」かを選べる（選んだものは覚えておく）
- 「ログイン時に起動」
- それだけです。設定もこれだけ

点はクリックが下に抜けるので、操作の邪魔になりません。Dock には出ません。外への通信は一切しません。

## 入れ方

1. [Releases](../../releases) から `ModeDot.zip` をダウンロードして開き、`ModeDot.app` を「アプリケーション」フォルダに入れる
2. ModeDot を開く
3. 「システム設定」→「プライバシーとセキュリティ」→「アクセシビリティ」で **ModeDot をオン**にする
   （文字を打つ位置を知るために要ります。メニューバーのアイコンの「アクセシビリティを許可する…」からも開けます）

macOS 15 以降、Apple シリコンの Mac 専用です（Intel の Mac では動きません）。Apple の公証済みです。

## 知っておいてほしいこと

- 文字を打つ位置は、それぞれのアプリが教えてくれる場所を使っています。アプリによっては点が少しずれたり、出なかったりします
- Chrome のアドレス欄は打つ位置を教えてくれないので、欄の左端の下に出ます
- パスワード欄では Mac が自動で英数にするので、点は出ません（日本語のときに出す設定の場合）

確かめたアプリ：メモ、テキストエディット、スティッキーズ、ターミナル、Safari、Chrome（ページの中）、CotEditor、Claude

## ライセンス

MIT License

---

# ModeDot (English)

A tiny Mac menu bar app that keeps a small red dot just below the text cursor (caret) while Japanese input is on,
so you can tell at a glance whether you are about to type Japanese or English.

- Choose from the menu bar icon whether the dot appears in **Japanese** mode or in **alphanumeric** mode
- Launch at login
- That's all. The dot is click-through, the app has no Dock icon and never connects to the network

**Install:** download `ModeDot.zip` from [Releases](../../releases), move `ModeDot.app` to Applications, open it, and turn on ModeDot in
System Settings → Privacy & Security → Accessibility (needed to read the caret position). macOS 15 or later, Apple silicon only (does not run on Intel Macs). Notarized by Apple.

The caret position comes from each app's accessibility information, so the dot may be slightly off or missing in some apps.
In Chrome's address bar it appears under the left edge of the field.

MIT License
