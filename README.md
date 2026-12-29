# ato?

Codex・Claude・Grok・Geminiの利用枠をMacでまとめて確認できます。**Option + A** で残りの割合とリセット時刻が分かります。

**[ato? をダウンロード](https://github.com/hayashiii-ghub/ato/releases/latest/download/ato-macos.dmg)** · [デモ](https://ato.shigoto.dev/) · [更新履歴](https://github.com/hayashiii-ghub/ato/releases)

macOS 26以降 · Apple Silicon

<a href="https://ato.shigoto.dev/?lang=ja">
  <picture>
    <source media="(max-width: 600px) and (prefers-color-scheme: dark)" srcset="./.github/readme/compact-dark.png">
    <source media="(max-width: 600px)" srcset="./.github/readme/compact-light.png">
    <source media="(prefers-color-scheme: dark)" srcset="./.github/readme/wide-dark.png">
    <img src="./.github/readme/wide-light.png" width="640" alt="ato? のデモを見る。4つのAIサービスの利用枠がリングと残りの割合で分かるウィジェット">
  </picture>
</a>

<a name="install-and-use"></a>

## セットアップ

1. DMGを開き、「ato?」を「Applications」にドラッグします。コピーした「ato?」をアプリケーションフォルダから開きます。
2. 下の表から、使いたいサービスだけ準備します。
3. ato? で取得内容を確認し、「Enable」を押します。後から始める場合は「Set Up」を選びます。

Appleの公証は受けていません。開けないときは配布元を確認し、[Appleの案内](https://support.apple.com/ja-jp/102445)に従ってください。

<a name="accounts"></a>

### サービスごとの準備

| サービス | 必要なもの |
| --- | --- |
| Codex | Codex CLI 0.160.1以降でChatGPTにログイン。デスクトップアプリだけでは使えません。 |
| Claude | Claude Code 2.1.251以降でProかMaxにログインし、下のヘルパーを設定します。 |
| Grok | Grok Build CLI 2系以降で `grok login` を実行します。 |
| Gemini | Antigravity CLI 1.5.22以降の `agy` でGoogleアカウントにログインします。 |

APIキーによる従量課金は対象外です。

<a name="claude-helper"></a>

<details>
<summary>Claudeのヘルパーを設定する</summary>

`~/.claude/settings.json` に次の項目を追加します。`CLAUDE_CONFIG_DIR` を設定している場合はその中の `settings.json` を使います。既存の設定や独自の `statusLine` は上書きしないでください。

```json
{"statusLine":{"type":"command","command":"\"/Applications/ato?.app/Contents/Helpers/ato-statusline\""}}
```

ターミナルでClaude Codeの応答を受け取ったら、ato? を更新します。「Waiting for helper」は最初の記録待ち、「Waiting for reply」は次の応答待ちです。

</details>

## 使い方

**Option + A** で一覧を開き、サービスを選ぶとリセット時刻が分かります。デスクトップに常に表示するには「ウィジェットを編集 → ato? → AI Usage」でサイズを選びます。小はリング、中はリングと残量、大はサービスごとの残量とリセットまでの時間を一覧で表示します。

- リングの **5h** は5時間枠、**W** は週間枠の残量です。
- **赤い点**は残り0％。**色のない枠**は残量を確認できない状態です。

<a name="gemini-helper"></a>

<details>
<summary>残量が表示されないとき</summary>

一覧に「Set Up」が表示されていたら、そこから取得内容を確認し「Enable」を押します。ウィジェットでは取得から20分以上経った値や期限切れの値を表示しません。

Grokは `grok usage --json`、Geminiは `agy usage --json` で取得できるか確認します。Geminiのリングは標準枠を示します。ほかのモデル群は詳細で確認できます。

</details>

<details>
<summary>スマホで残量を見る</summary>

1. Macとスマホの[Tailscale](https://tailscale.com/download)を同じアカウントで接続します。Mac版は「アプリケーション」に入れます。
2. ato? の「Settings → Mobile」でアカウントと端末名を確認し、「Mobile access」をオンにします。初期設定はオフです。
3. スマホでQRコードを読み取ります。iPhoneではSafariの「共有 → ホーム画面に追加」からアプリとして開けます。

Macが起きていてato? が動作中のときに、同じアカウントの端末から残量・取得時刻・リセットまでの時間を確認できます。再読み込みはMacの取得済みの値を読みます。通信が切れると残量を隠し、画面の部品だけをブラウザに保存します。

[Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve)のHTTPS（TCP 52389）を使います。MagicDNSとHTTPSが必要で、証明書を発行すると[端末のDNS名が公開ログに記録されます](https://tailscale.com/docs/how-to/set-up-https-certificates)。タグ付き端末には対応していません。QRコードに含まれるのは接続先URLだけです。

「Mobile access」をオフにすると配信が止まります。オンのまま終了した場合は、次回起動時に同じアカウントと端末を確認して再開します。別のサービスがポートを使用中の場合は、既存の設定を変更せずに配信を見送ります。

</details>

<a name="cli-and-ai-skill"></a>

<details>
<summary>残りが少なくなったらMacやAIに知らせる</summary>

「Settings → Notifications」で通知する残量を変更できます。初期値は20％と10％です。Macへの通知は初期設定でオフ、接続したAIへの通知はオンです。AIへの追加メッセージに秘密情報は書かないでください。

「Integrations → Connect」で読み取り専用CLI、[スキル](Skills/ato-budget/SKILL.md)、通知用フックが入ります。Codex CLIでは `/hooks` で承認して新しい会話を始めます。Grok Buildでは `/hooks-trust` で信頼したフォルダだけで動きます。

```sh
"/Applications/ato?.app/Contents/Helpers/ato" status --json --provider codex
```

CLIは起動中のato? から現在の値を読みます。取得の開始やClaudeのヘルパー設定は別途必要です。

</details>

<a name="security-and-data-faq"></a>

<details>
<summary>データの扱いと設定</summary>

同意するまで利用状況を取得しません。同意後はato? の起動中に約10分ごとに取得します。取得を止めるには「General → Quit ato?」で終了します。次回起動時に取得を再開します。

ログインは各サービスが管理し、会話や利用状況を開発者に送ることはありません。更新の確認先はGitHubです。

同じMacのほかのプロセスは `127.0.0.1:52388/v1/usage` から認証なしで利用状況、時刻、表示設定を読めます。AIに渡した値はそのサービスにも共有されます。

一覧の歯車から「Ring order」で並び順、「Shortcuts」でキー、「General」でメニューバー表示とログイン時の起動を変更できます。更新は「Version」で確認します。

</details>

<details>
<summary>開発者向けの手順</summary>

<a name="build-from-source"></a>

### ソースから実行する

Xcodeを用意し、リポジトリのルートで実行します。

```sh
make check
make run
```

インストール時のバージョンとビルド番号は [AGENTS.md](AGENTS.md#development) を確認してください。

<a name="website-development"></a>

### サイトを開発する

共通のDockerイメージ `dev-environment` を使います。

```sh
docker compose run --rm dev bun install --frozen-lockfile
docker compose run --rm dev bun run check
docker compose run --rm dev bun run test
docker compose run --rm --service-ports dev bun run dev
```

[プレビュー](http://localhost:8796)は Control + C で終了します。[公開手順](AGENTS.md#site)

</details>

<a name="ライセンス"></a>

[MIT](LICENSE) · [第三者ライセンス](THIRD_PARTY_NOTICES.md) · Codex連携の参考 [CodexIsland](https://github.com/ericjypark/codex-island)
