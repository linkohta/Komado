# Komado

YouTube とニコニコ動画の視聴専用 Android アプリ（サイドロード前提）。
Brave の考え方（フィルターリストによる広告ブロック + バックグラウンド再生）を Android WebView 上で再現しています。

## 機能

| 機能 | 実装 |
| --- | --- |
| 対応サイト限定 | メインフレームは YouTube（`*.youtube.com` / `youtu.be`）・ニコニコ（`*.nicovideo.jp` / `nico.ms`）と Google ログイン画面のみ。それ以外のリンクは外部ブラウザで開く（`Site.kt` / `UrlPolicy.kt`） |
| ニコニコ動画・生放送 | 動画（sm/so/nm…）と生放送（lv…）をアプリ内で再生。バックグラウンド再生・PiP・通知操作は YouTube と同じ。コメントは公式プレイヤーの表示をそのまま使い、PiP 中も動画の上に残す。ランチャーアイコン長押しの「ニコニコ動画」から開ける（起動時は YouTube） |
| サイトの切り替え | 画面右下の丸いボタンで YouTube ⇄ ニコニコを切り替え。それぞれ最後に見ていたページを開き直す（アプリを閉じても覚えている）。ボタンはドラッグで移動でき、全画面・PiP 中は隠れる（`SiteSwitcher.kt`） |
| ピクチャーインピクチャー | ホームに戻ると自動で PiP（Android 12+ は自動遷移、11 以下は `onUserLeaveHint`）。PiP 中は動画だけを表示し、10秒戻る / 再生・一時停止 / 10秒進む ボタン付き |
| 広告ブロック | EasyList + EasyPrivacy（4日ごとに自動更新）のネットワーク・要素非表示ルール（`AdBlocker.kt`）と、プレイヤー応答から広告データを取り除くスクリプト（`web/src/adblock.ts`） |
| バックグラウンド再生 | 画面オフ・他アプリ使用中も再生継続。通知 / ロック画面 / Bluetooth から操作可能（`PlaybackService.kt`） |
| ログイン | Google: WebView 特有の UA と `X-Requested-With` ヘッダーを取り除いてログイン画面を通す。ニコニコ: アプリ内でそのままログインできる |
| 自動で次の動画へ（YouTube のみ） | 再生が終わって 5 秒たっても YouTube が次へ進まないとき（バックグラウンド・PiP 中など）、プレイリストの次・終了画面の次の動画・関連動画の先頭の順に開く。プレイヤーの自動再生スイッチが OFF のとき・ループ・ショート・ライブでは進めない（`web/src/autonext.ts`） |
| SponsorBlock（YouTube のみ） | スポンサー・自己宣伝・高評価のお願い区間を自動スキップ。動画 ID のハッシュ先頭 4 文字だけを送信 |
| リンク共有 | YouTube・ニコニコのアプリ等の「共有」やリンクから Komado で開ける |
| ライブチャットの弾幕（YouTube のみ） | ライブ配信・アーカイブのコメントをニコニコ動画風に動画上へ流す（全画面・PiP 中も）。プレイヤー下のバーで ON/OFF と投稿（配信中のみ）ができる（`web/src/livechat/`） |

## ビルド

Android Studio でこのフォルダを開いて実行するか、次のコマンドで APK を作成します。
ページに注入するスクリプトは TypeScript（`web/`）からビルド時に生成するため、[Node.js](https://nodejs.org/)（npm を含む）が必要です。初回ビルド時に `web/node_modules` が自動で用意されます。

```bash
./gradlew assembleRelease
```

`app/build/outputs/apk/release/app-release.apk` を端末にインストールしてください（debug 鍵で署名済み）。

## 開発

開発の手順（コマンド・構成・ルール）は [CLAUDE.md](CLAUDE.md) を参照してください。

## 注意・制限

- YouTube の利用規約上グレーな機能（広告ブロック・バックグラウンド再生）を含むため、Google Play では公開できません。
- YouTube 側の仕様変更で広告ブロックや PiP 中の再生継続が効かなくなることがあります。主に `web/src/` を修正します。
  - 例: YouTube はウィンドウ面積が画面に比べて小さいと PiP とみなし、Premium 以外では一時停止します。`window.outerWidth/outerHeight` を偽装して回避しています。
- ライブチャットは YouTube の内部 API（`/youtubei/v1/next`・`live_chat/get_live_chat`・`live_chat/get_live_chat_replay`・`live_chat/send_message`）を WebView 内から呼んで実現しているため、仕様変更で動かなくなることがあります。`web/src/livechat/` を修正します。投稿にはログインが必要です。
- ニコニコは公式プレイヤーをそのまま使っています。広告は EasyList 等のネットワーク遮断・要素非表示だけで、YouTube のような応答の書き換えはしていません。プレイヤーのクラス名に頼らず「一番大きい `<video>`」と「その近くの `<canvas>`（コメント）」を使っているので、ニコニコ側の仕様変更で PiP 中のコメントが消えた場合は `web/src/styles.ts` と `web/src/page.ts` を修正します。
- Google が WebView からのログインを検出した場合はログインできません（その場合は未ログインで利用）。
- 再生を止めて通知を閉じるまでは、バックグラウンドでもページが動き続けます（電池消費のため、使い終わったら通知の ✕ で閉じてください）。

## ライセンス

Komado は [Apache License 2.0](LICENSE) で公開しています。第三者のソフトウェア・素材の表記は [NOTICE](NOTICE) を参照してください。
アプリ内では、ランチャーアイコンを長押しして「ライセンス」を選ぶと同じ内容を確認できます。

## クレジット

| 対象 | 提供元 | ライセンス |
| --- | --- | --- |
| AndroidX / Kotlin / kotlinx.coroutines ほか依存ライブラリ | The Android Open Source Project, JetBrains ほか | Apache License 2.0 |
| 通知・PiP・ショートカットのアイコン | [Material Icons](https://github.com/google/material-design-icons) by Google | Apache License 2.0 |
| アプリアイコン | 本プロジェクトのオリジナル | Apache License 2.0 |
| EasyList / EasyPrivacy（実行時にダウンロード、同梱なし） | [The EasyList authors](https://easylist.to/) | GPL v3 / CC BY-SA 3.0 |
| SponsorBlock のスキップ区間データ | [SponsorBlock](https://sponsor.ajay.app/)（Ajay Ramachandran and contributors） | [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) |

広告ブロックの考え方は [Brave](https://brave.com/) と [uBlock Origin](https://github.com/gorhill/uBlock) を参考にしています（ソースコードは使用していません）。

## 商標

YouTube および Google は Google LLC の商標です。Brave は Brave Software, Inc. の商標です。ニコニコ動画・niconico は株式会社ドワンゴの商標です。
本プロジェクトは Google LLC、YouTube、Brave Software, Inc.、株式会社ドワンゴとは関係がなく、これらの企業による承認・推奨を受けたものではありません。
