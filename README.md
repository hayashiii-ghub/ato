# ato?

AIサービスの利用枠があとどれだけ残っているかを、Macのアプリやウィジェットで確認できます。

**macOS 26以降・Apple Silicon** · [サイトで試す](https://ato.shigoto.dev) · [最新版をダウンロード（DMG）](https://github.com/hayashiii-ghub/ato/releases/latest/download/ato-macos.dmg) · [更新履歴](https://github.com/hayashiii-ghub/ato/releases)

<a name="install-and-use"></a>

## セットアップ

ダウンロードしたDMGを開き、中の `ato?.app` を開きます。「Install & Open」で「アプリケーション」にコピーし、そこから起動します。Finderで先にアプリを「アプリケーション」に移してから開くこともできます。すでにあるアプリは上書きしません。

Appleの公証は受けていません。[初回起動がブロックされたら](https://support.apple.com/102445)、配布元を確認したうえで、システム設定の「プライバシーとセキュリティ」から「このまま開く」を選びます。

使うサービスに下記の方法でログインし、ato? を開きます。初回は取得の説明を読み、「Enable」で利用状況の取得を始めます。リングの読み方とウィジェットの追加方法を確認すると残量一覧が開きます。「Not Now」で見送った場合は一覧の「Set Up」から再開できます。

<a name="accounts"></a>

### サービスごとの準備

ログインは各サービスで行います。APIキーの従量課金には対応していません。

| サービス | ログイン方法 |
| --- | --- |
| Codex | Codex CLI 0.160.1以降でChatGPTにログインします。デスクトップアプリだけでは利用できません。 |
| Claude | Claude Code 2.1.251以降でProまたはMaxにログインし、下記のヘルパーを設定します。 |
| Grok | Grok Build CLI 2系以降で `grok login` を実行し、`grok usage --json` で利用枠を確認します。 |
| Gemini | Antigravity CLI（`agy`）1.5.22以降でGoogleアカウントにログインします。Gemini CLIとApplication Default Credentialsは対象外です。 |

<a name="claude-helper"></a>

### Claudeの設定

`~/.claude/settings.json`（保存先を変更した場合は `$CLAUDE_CONFIG_DIR/settings.json`）に次の設定を追加します。既存の設定や独自のステータスラインは残してください。

```json
{"statusLine":{"type":"command","command":"\"/Applications/ato?.app/Contents/Helpers/ato-statusline\""}}
```

「Waiting for helper」はヘルパーの記録待ち、「Waiting for reply」は次の応答待ちです。どちらもログイン状態は判定できません。ターミナルでClaude Codeの応答を受け取ったら、ato? を更新します。更新時はヘルパーの保存値を読み直すだけです。起動時の記録がない場合は、最初の応答を基準にして、次の応答から残量を表示します。Claudeデスクトップ版のCodeタブでは[ヘルパーが動かないとの報告](https://github.com/hayashiii-ghub/ato/issues/29)があります。

<a name="gemini-helper"></a>

### Geminiの設定

`agy usage --json` で利用枠を確認します。ログインが必要な場合は `agy` でログインしてから、ato? で更新します。既存のステータスラインはそのまま使えます。

## 使い方

残量一覧でサービスを選ぶか ↑↓ を押すと、隣にリセット時刻や追加の利用枠が開きます。Esc で詳細を閉じます。Geminiのリングは標準枠を示し、ほかのモデル群の情報があれば詳細に表示します。リセット時刻を過ぎても、全量が回復したとは限りません。

**⌥A** で残量一覧を開閉します。「Shortcuts」で変更できます。赤い点は残り0%、色のない枠は有効な値がない状態です。利用枠が1つなら円全体、2つなら上下に分けて表示します。中サイズのウィジェットでは上半分の「5h」が5時間枠、下半分の「W」が週間枠です。月間枠は「M」、固定日数は「30d」など、期間が不明なら「?」です。取得に失敗すると直前の形を保ち、取得できなかった値を隠します。

- **ウィジェット**　「ウィジェットを編集 → ato? → AI Usage」から追加します。更新はmacOSのスケジュールに従います。未取得、取得失敗、期限切れ、取得から20分以上経った値は表示しません。
- **メニューバー**　「Settings → General → Show in menu bar」をオンにします（初期設定はオフ）。「?」をクリックすると、アイコンの下に本体と同じ残量一覧が開きます。サービスを選ぶと隣に詳細が開きます。もう一度「?」をクリックするか、外側をクリックすると閉じます。右クリックで「Settings」「Help」「Quit ato?」を選べます。

## 設定と更新

残量一覧の右上の歯車か ⌘, で設定を開きます。メニューバーの表示とログイン時の起動を切り替えられます。下の項目をクリックするか ↑↓ で選ぶと、詳細が隣に開きます。右端では左に開きます。Esc で詳細を閉じ、もう一度押すと残量一覧に戻ります。左上の矢印で直接一覧に戻り、右上の × でウインドウを閉じます。

- 「Monitoring」で取得を開始・停止します。「Integrations」の設定は取得の同意とは別です。
- 「Ring order」でリングや行をドラッグするか、上下の矢印でサービスを並べ替え、ウィジェットの表示を確認します。
- 「Open at login」でログイン時の起動を切り替えます。ウインドウを閉じても取得は続きます。メニューバー表示、ログイン時の起動、ヘルプ、ライセンス、終了は「General」にあります。
- 「Version」で更新を確認します。「Install」でダウンロードし、「Relaunch」で再起動します。更新後は古い表示が残らないよう、ato? のウィジェットを一度再起動します。
- 「Check automatically」がオンなら約6時間ごとに確認します。「Install automatically」でバックグラウンド取得と終了時の更新を有効にできます。「Relaunch when locked」を追加でオンにすると、Macがロックされ、アプリの作業が終わっているときにアプリだけを再起動して更新します。初期設定はオフです。

更新後に「Open at login」で「Operation not permitted」と出たら、システム設定の「一般 → ログイン項目と機能拡張 → ログイン時に開く」を確認します。以前の「ato?」が残っていれば、その項目だけを「−」で外し、ato? で「Open at login」をオンにし直してください。

### 残量の通知

「Settings → Notifications」の上段で、MacとAIに通知する残量を1%刻みで調整します。初期値は「First alert」が20%、「Second alert」が10%です。2回目は1回目より小さい値にします。リングの色は変わりません。

- **Mac notifications** は初期設定ではオフです。オンにしてmacOSで通知を許可します。以前拒否した場合は「Open Settings…」から変更できます。「Alert sound」で音も鳴らせます。
- **AI alerts** は初期設定ではオンです。[接続したAI](#cli-and-ai-skill)に残量を伝えます。各残量の「Add message」または「Edit message」を押すと、設定一覧がそのメッセージの編集欄に切り替わります。

メッセージはAIだけに届きます。改行を含めて60文字まで入力できます。秘密情報は含めないでください。「Save」（⌘S）で保存、「Cancel」（Esc）で取り消すと、設定一覧に戻ります。削除するには空欄にして保存します。

残量の変更は、メッセージを編集する前に「Save」で保存するか「Cancel」で取り消します。「Reset」は両方の残量を初期値に戻し、メッセージを空欄にします。各スイッチの変更はすぐに反映されます。

MacとAIの通知は個別にオン・オフできます。Macには、ato? が起動中で監視が有効な間、10分ごとの更新時に主な利用枠ごとに各段階で一度だけ通知します。設定を変更したり再起動したりしても、次のリセットまで同じ段階の通知は送りません。古い値や取得できない値は対象外です。通知をクリックするとato? が開きます。

<a name="cli-and-ai-skill"></a>

### AIツールとの連携

「Settings → Integrations」でCodex、Claude Code、Grok Build、Antigravityの「Connect」または「Update」を選びます。既存の設定や編集済みファイルを保ちながら、読み取り専用CLI、[スキル](Skills/ato-budget/SKILL.md)、残量を伝えるフックを導入します。監視の有効化とステータスラインの接続は別途行います。「Connected」（更新がある場合や以前のCursor Agent連携は「…」）から「Disconnect…」を選ぶと、確認後に解除します。

Codex CLIでは `/hooks` で承認して新しいセッションを開始します。Grok Buildでは信頼済みのフォルダ（`/hooks-trust`）でのみ動きます。

```sh
"/Applications/ato?.app/Contents/Helpers/ato" status --json --provider codex
```

**フック**は、初期設定では残り20%以下と10%以下の段階で、AIにサービス名、利用枠、残量、リセットまでの時間を伝えます。メッセージを空欄にしておくと、次のように残量の情報だけが届きます。

> ato? / Codex / 5h · 9% remaining, reset in 42m.

「Settings → Notifications」で通知する残量と追加メッセージを変更すると、次回のフックの確認から反映されます。再接続は不要です。

同じ会話では、主な利用枠ごとに次のリセットまで各段階を一度だけ伝えます。初期設定で最初から残り9%なら2回目の分だけが届きます。設定を変更しても、通知済みの段階は繰り返しません。残量が不明な枠は通知しません。

**スキル**は「今の残量は？」と聞かれたときに使います。フックが有効でも、その都度CLIで1回確認します。CLIは起動中のアプリから値を読み、サービスの更新や設定変更は行いません。オプションは `--help` で確認できます。

CLIの `state` は、初回の取得中は `refreshing`、Claudeのヘルパーの記録待ちは `waitingForHelper`、次の応答待ちは `waitingForResponse` です。待機中の残量は不明です。`signInRequired` はログイン操作が必要な場合に返します。

<a name="security-and-data-faq"></a>

## データの扱い

同意するまでは各サービスの利用状況を取得しません。会話、利用状況、分析データを開発者に送ることはありません。更新の確認先はGitHubです。

- Codexは認証とキャッシュを管理するCLIを使い、ClaudeはヘルパーがMacに保存した値を読みます。
- Grok Buildは `grok --no-auto-update usage --json`、Geminiは `agy usage --json` で利用枠とリセット時刻を取得します。ログインと認証の更新は各CLIが管理し、ato? は認証ファイルやキーチェーンを読みません。

ヘルパーとウィジェットのキャッシュは所有者だけが読めます。同じMac上のほかのプロセスは `127.0.0.1:52388/v1/usage` から認証なしで利用状況、時刻、表示設定を読めます。CLIの出力をAIに渡すと、そのサービスにも値が共有されます。

<a name="build-from-source"></a>

## ソースから実行する

Xcodeを用意し、リポジトリのルートで実行します。

```sh
make check
make run
```

インストール時のバージョンとビルド番号は [AGENTS.md](AGENTS.md#development) を確認してください。

<a name="website-development"></a>

## サイトを開発する

共通のDockerイメージ `dev-environment` を使い、リポジトリのルートで実行します。Node.js は [`site/.node-version`](site/.node-version)、Bun とビルドツールは [`site/package.json`](site/package.json) に固定しています。

```sh
docker compose run --rm dev bun install --frozen-lockfile
docker compose run --rm dev bun run check
docker compose run --rm dev bun run test
docker compose run --rm --service-ports dev bun run dev
```

[プレビュー](http://localhost:8796)を確認したら、Control + Cで終了します。同じサービスで `bun run cf:check` と `bun run cf:check:production` を実行すると、公開せずに検査できます。公開手順は [AGENTS.md](AGENTS.md#site) にあります。

<a name="ライセンス"></a>

## ライセンスとクレジット

Codexの利用状況を読み取る処理は[CodexIsland](https://github.com/ericjypark/codex-island)を参考にしています。独立したプロジェクトです。

[MIT](LICENSE) · [第三者ライセンス](THIRD_PARTY_NOTICES.md)
