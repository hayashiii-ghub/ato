# ato?

AI account usage in a macOS app and desktop widget. **macOS 26+ / Apple silicon.**
[Website](https://ato.shigoto.dev) · [Download](https://github.com/hayashiii-ghub/ato/releases/latest)

## Install and use

Install the DMG or ZIP, open ato?, and choose **Enable** after reading the connection explanation.
Add the widget from **Edit Widgets → ato? → AI Usage**. Check the version and update through **Settings → Updates**.
The app is ad-hoc signed, not notarized; use Apple's [per-app approval](https://support.apple.com/102445) only if you trust the download.

Select a service to see its last reading, reset times and additional allowances. Turn on **Settings → Show in menu bar** to add the question mark ring. This option is off by default. Click the ring to see remaining usage in a pop-up. Select a service for details, then use the back arrow to return to the list. Click outside or press Esc to close it. Right-click the ring for **Settings**, **Help** and **Quit ato?**.
In **Settings → Ring order**, use the arrows to reorder the services and preview the widget.
Closing the window keeps polling. **Settings → Quit ato?** stops it. Turn on **Open at login** in **Settings** to keep it running after a restart.
The widget hides values that are missing, failed, expired, or 20 minutes old. Widget refresh follows macOS scheduling.
After an app update, ato? restarts its own widget once so an older running copy cannot block new readings.
The former `Usage Rings.app` name and `usage-rings` command remain for compatibility.

## Accounts

Sign in separately. ato? does not start login flows. API-key billing is unsupported.

| Service | Sign-in |
| --- | --- |
| Codex | Codex CLI 0.160.1+ with ChatGPT; desktop sign-in alone is insufficient |
| Claude | Claude Code 2.1.251+ with Pro/Max and its status-line helper below |
| Grok | A Grok Build subscription signed in with `grok login` |
| Gemini | Antigravity CLI (`agy`) with a Google account. Gemini CLI and Application Default Credentials are unsupported |

ato? uses a full circle for one allowance and splits it for two.
The medium widget labels the upper 5-hour allowance **5h** and the lower weekly allowance **W** when both are present.
A monthly allowance, such as Codex Free and Go, is **M**; other fixed lengths read like **30d**, and **?** means the length is unknown.
If a refresh temporarily fails, the ring keeps its last known shape and hides unavailable values.

### Claude helper

Merge into `~/.claude/settings.json` (or `$CLAUDE_CONFIG_DIR/settings.json`), preserving other settings and custom status lines:

```json
{"statusLine":{"type":"command","command":"\"/Applications/Usage Rings.app/Contents/Helpers/UsageRingsStatusline\""}}
```

Use Claude Code in a terminal with this helper connected. After a response, refresh ato? to read its
updated usage. Refresh only rereads saved usage; it does not request a new reading from Claude.

Sessions in the Claude desktop app's Code tab have been [reported not to run the status-line helper](https://github.com/hayashiii-ghub/ato/issues/29).
Use a terminal session to update ato?.

### Gemini helper

ato? queries Antigravity directly. If prompted in ato?, choose **Allow Access…** beside Gemini.
Use `agy` to renew an expired sign-in. The Gemini ring shows the standard Gemini allowance.
Other model groups appear in its details when available. Existing status-line commands can stay in place.

<details>
<summary>Gemini status line for version 0.3.3 and earlier</summary>

Merge into `~/.gemini/antigravity-cli/settings.json`, preserving other settings and status lines.

```json
{"statusLine":{"type":"command","command":"\"/Applications/Usage Rings.app/Contents/Helpers/UsageRingsStatusline\" --provider gemini","stack_with_default":true}}
```

Use the actual app path and run `agy` to receive a reading.

</details>

## CLI and AI skill

In **Settings → AI Tools**, choose **Set Up** or **Update** for Codex, Claude Code, Grok Build, or Antigravity.
This installs the read-only CLI, [skill](Skills/usage-rings-budget/SKILL.md), and budget hook while preserving unrelated settings and edited files.
In Codex CLI, approve the hook through `/hooks` and start a new session. Grok Build runs the hook only in folders it trusts (`/hooks-trust`). Setup does not enable monitoring or connect status-line helpers. Existing Cursor Agent integrations can be disconnected from AI Tools.

```sh
"/Applications/Usage Rings.app/Contents/Helpers/usage-rings" status --json --provider codex
```

Use `--help` for options. The CLI reads the running app without refreshing providers or changing settings.
Budget notices use below-20% and below-10% stages. At 20%, the AI continues the authorized task while avoiding unnecessary exploration and repeated checks. At 10%, it prioritizes required verification and organizing handoff information, without skipping required checks, stopping automatically, or switching assistants. Unavailable data stays quiet.

In **Settings**, enable **Alert at 20% and 10% left** for macOS notifications. Alerts and sounds start off. Turn on **Alert sound** after enabling alerts. Each stage is sent once per main allowance and reset period, including across app restarts. Old or unavailable readings do not trigger alerts. Monitoring must be enabled and ato? must be running. Alerts follow its five-minute refresh, and macOS controls their presentation. Clicking a notification opens ato?.
When macOS asks, allow notifications in its permission dialog. If access was denied before, use **Open Settings…** to change it.

## Security and data FAQ

**Reads:** Codex uses its CLI, which manages authentication/cache.
ato? requests Grok Build billing from `cli-chat-proxy.grok.com` using the CLI's saved sign-in.
Gemini reads Antigravity's unexpired access token from the CLI file or the
`gemini` / `antigravity` Keychain item. It queries Google's
`daily-cloudcode-pa.googleapis.com` and `cloudcode-pa.googleapis.com`.
Grok Build and Antigravity manage their sign-ins and renewal. ato? does not launch these CLIs,
write their credentials, or request interactive Keychain access during polling.
Redirects are rejected. Claude reads its helper's local usage cache. No conversations,
analytics, or usage go to the developer.

Other processes on the same Mac can read usage, times, and display settings at `127.0.0.1:52388/v1/usage`, without credentials.
Helper/widget caches are owner-only; sharing CLI output with an AI shares those values with its service.
Update checks contact GitHub. No provider reads occur before consent.

A reset never implies a full allowance.

## Build from source

See [AGENTS.md](AGENTS.md#development) for build, installation, website, and release commands.
[MIT](LICENSE) · [Third-party licenses](THIRD_PARTY_NOTICES.md)

## Website development

Run these commands from the repository root with Docker Compose and the shared `dev-environment` image. Versions are pinned in [`site/.node-version`](site/.node-version) and [`site/package.json`](site/package.json).

```sh
docker compose run --rm dev bun install --frozen-lockfile
docker compose run --rm dev bun run check
docker compose run --rm dev bun run test
docker compose run --rm --service-ports dev bun run dev
```

Open [the local site](http://localhost:8796) and stop it with Control + C. `bun run cf:check` and `bun run cf:check:production` in the same container are dry runs. See [AGENTS.md](AGENTS.md#site) for release procedures.
