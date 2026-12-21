# ato?

AIサービスの利用枠があとどれだけ残っているかを、Macのアプリやウィジェットで確認できます。

**macOS 26以降・Apple Silicon** · [サイトで試す](https://ato.shigoto.dev) · [最新版をダウンロード（DMG）](https://github.com/hayashiii-ghub/ato/releases/latest/download/usage-rings-macos.dmg) · [更新履歴](https://github.com/hayashiii-ghub/ato/releases)

<a name="install-and-use"></a>

## セットアップ

DMGまたはZIPを開き、`ato?.app` を「アプリケーション」に移します。

Appleの公証は受けていません。[初回起動がブロックされたら](https://support.apple.com/102445)、配布元を確認したうえで、システム設定の「プライバシーとセキュリティ」から「このまま開く」を選びます。

使うサービスに下記の方法でログインし、ato? を開きます。初回は設定の隣に「Usage monitoring」が開きます。接続の説明を読み、「Enable」で利用状況の取得を始めます。「Done」で残量一覧に戻ります。「Not Now」を選んだ場合は一覧の「Set Up」から再開できます。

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

ターミナルでClaude Codeの応答を受け取ったら、ato? を更新します。更新時はヘルパーの保存値を読み直すだけです。Claudeデスクトップ版のCodeタブでは[ヘルパーが動かないとの報告](https://github.com/hayashiii-ghub/ato/issues/29)があります。

<a name="gemini-helper"></a>

### Geminiの設定

`agy usage --json` で利用枠を確認します。ログインが必要な場合は `agy` でログインしてから、ato? で更新します。既存のステータスラインはそのまま使えます。

<details>
<summary>v0.3.3以前のGemini用ステータスライン</summary>

`~/.gemini/antigravity-cli/settings.json` に、既存の設定やステータスラインを残して追加します。アプリの実際の場所に合わせてパスを変更し、`agy` を実行します。

```json
{"statusLine":{"type":"command","command":"\"/Applications/ato?.app/Contents/Helpers/ato-statusline\" --provider gemini","stack_with_default":true}}
```

</details>

## 使い方

残量一覧でサービスを選ぶか ↑↓ を押すと、隣にリセット時刻や追加の利用枠が開きます。Esc で詳細を閉じます。Geminiのリングは標準枠を示し、ほかのモデル群の情報があれば詳細に表示します。リセット時刻を過ぎても、全量が回復したとは限りません。

利用枠が1つなら円全体、2つなら上下に分けて表示します。中サイズのウィジェットでは上半分の「5h」が5時間枠、下半分の「W」が週間枠です。月間枠は「M」、固定日数は「30d」など、期間が不明なら「?」です。取得に失敗すると直前の形を保ち、取得できなかった値を隠します。

- **ウィジェット**　「ウィジェットを編集 → ato? → AI Usage」から追加します。更新はmacOSのスケジュールに従います。未取得、取得失敗、期限切れ、取得から20分以上経った値は表示しません。
- **メニューバー**　「Settings → Show in menu bar」をオンにします（初期設定はオフ）。「?」をクリックすると、アイコンの下に本体と同じ残量一覧が開きます。サービスを選ぶと隣に詳細が開きます。もう一度「?」をクリックするか、外側をクリックすると閉じます。右クリックで「Settings」「Help」「Quit ato?」を選べます。

## 設定と更新

残量一覧の右上の歯車か ⌘, で設定を開きます。メニューバーの表示とログイン時の起動を切り替えられます。下の項目をクリックするか ↑↓ で選ぶと、詳細が隣に開きます。右端では左に開きます。Esc で詳細を閉じ、もう一度押すと残量一覧に戻ります。左上の矢印で直接一覧に戻り、右上の × でウインドウを閉じます。

- 「Usage monitoring」で取得を開始・停止します。「AI Tools」の設定は取得の同意とは別です。
- 「Ring order」の矢印でサービスを並べ替え、ウィジェットの表示を確認します。
- 「Open at login」でログイン時の起動を切り替えます。ウインドウを閉じても取得は続きます。左下の「?」でこの手順を開き、右下の電源マークで ato? を終了します。
- 「About ato?」を開き、ロゴ横で更新を確認します。「Install」でダウンロードし、「Relaunch」で再起動します。更新後は古い表示が残らないよう、ato? のウィジェットを一度再起動します。

旧版の `Usage Rings.app` を更新すると、初回起動時に `/Applications` または `~/Applications` 内で `ato?.app` に改名します。既存の連携が使えるよう、旧名の非表示リンクを残します。すでに同名のアプリがある場合やフォルダに書き込めない場合は、旧名のまま起動します。

更新後に「Open at login」で「Operation not permitted」と出たら、システム設定の「一般 → ログイン項目と機能拡張 → ログイン時に開く」を確認します。以前の「Usage Rings」または「ato?」が残っていれば、その項目だけを「−」で外し、ato? で「Open at login」をオンにし直してください。

### 残量の通知

「Settings → Notifications」で「Alert at 20% and 10% left」をオンにし、macOSで通知を許可します。以前拒否した場合は「Open Settings…」から変更できます。音を鳴らすには「Alert sound」もオンにします。通知と音は初期設定ではオフです。

ato? が起動中で監視が有効な間、10分ごとの更新時に主な利用枠ごとに各段階で一度だけ通知します。再起動しても次のリセットまで同じ通知は送りません。古い値や取得できない値は対象外です。表示方法はmacOSの設定に従い、通知をクリックするとato? が開きます。

<a name="cli-and-ai-skill"></a>

### AIツールとの連携

「Settings → AI Tools」でCodex、Claude Code、Grok Build、Antigravityの「Set Up」または「Update」を選びます。既存の設定や編集済みファイルを保ちながら、読み取り専用CLI、[スキル](Skills/ato-budget/SKILL.md)、残量を伝えるフックを導入します。監視の有効化とステータスラインの接続は別途行います。以前のCursor Agent連携はここで解除できます。

v0.6.3から、CLIは `ato`、スキルは `ato-budget` です。旧版をお使いの場合は、連携中のAIごとに「Update」を押してください。すべての移行が済むと旧コマンドの管理対象リンクが外れます。自作のスクリプトでは `usage-rings` を `ato` に置き換えてください。

Codex CLIでは `/hooks` で承認して新しいセッションを開始します。Grok Buildでは信頼済みのフォルダ（`/hooks-trust`）でのみ動きます。

```sh
"/Applications/ato?.app/Contents/Helpers/ato" status --json --provider codex
```

AIに「今の残量は？」と聞くと、フックが有効なときも、その都度CLIで1回確認します。CLIは起動中のアプリから値を読み、サービスの更新や設定変更は行いません。オプションは `--help` で確認できます。

残量が20%を下回るとAIに不要な調査や重複確認を減らすよう伝え、10%を下回ると必要な検証と引き継ぎの整理を優先するよう伝えます。必要な検査の省略、自動停止、別のAIへの切り替えは行いません。残量が不明なときは通知しません。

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
