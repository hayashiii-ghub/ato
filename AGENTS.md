# ato?

Keep user instructions in `README.md` and repository rules here. Ask before adding other documentation. Retain required licenses and functional `Skills/*/SKILL.md`. Keep ato? independent of cc:.

## App

- `Sources/AtoApp`: host app; `AtoCore`: models/providers/cache; `AtoWidget`: sandboxed widget; `AtoCLI` and `Skills/ato-budget`: read-only agent interface.
- Preserve consent, ring order, and original observation times. Cursor is retired from monitoring. Keep existing Cursor Agent settings intact and keep the legacy Disconnect action for previously installed tools. Unknown, failed, expired, or 20-minute-old readings are unavailable; resets do not imply restored allowance.
- The legacy Antigravity status-line helper has no observation timestamp. Retain its 256-reading replay filter and preserve custom status lines.
- Provider CLIs own sign-in and renewal. Claude uses its passive status-line cache. Grok Build and Antigravity use their official usage JSON commands only. Never read credentials directly, log raw output, start sign-in, or fall back to another account or provider. Keep CLI probes noninteractive, time-bounded, and isolated from projects and automatic updates.
- AI Tools setup belongs to the host. Bundle/sign `AtoBudgetHook`; merge only owned hooks and preserve edited skills, unrelated settings, status lines, and client trust. A settings file that is a symlink is edited at its target, and only when that target is inside the home folder; linked folders and links leaving home stay refused. Setup must not enable monitoring. The CLI must not launch the app, refresh providers, read credentials, or change settings.
- `Sources/AtoApp/Shared` (settings panel, footer, Sparkle user driver) is mirrored by hand in cc:'s `Sources/CC/Shared`. Keep both copies identical to nee.'s `Sources/Nee/Shared`; `make check` compares them when both checkouts sit side by side. Do not add a dependency between the repositories. Update progress renders inside the settings panel, not in Sparkle's standard windows.
- App name: `ato?` (`ato?.app`). Use bundle IDs `work.hayashigoto.ato` and `work.hayashigoto.ato.Widget`. Preserve the `ato` CLI, `ato-budget` skill and the `ato` folders in Caches and Application Support. Only modify owned files.

## Development

Requires Xcode. Set `app_version=x.y.z` and `app_build=1–9999`, keeping the version at least as high as installed/published and increasing its build number from 204 for subsequent releases:

```sh
make check
APP_VERSION="$app_version" APP_BUILD="$app_build" make build
```

`make run` builds/opens; `APP_VERSION="$app_version" APP_BUILD="$app_build" make install` replaces `~/Applications/ato?.app`, restarts its widget, and opens it. Source installation preserves custom Claude/Antigravity status lines. `SOURCE_REVISION` must match full HEAD; dirty builds are marked.

## Site

- Use the README's Docker Compose `dev` service from the repo root. Keep Node and Bun aligned with the shared image. Do not edit generated files in `site/.cloudflare/` or `node_modules/`.
- Vite+ renders the initial English page from `site/src/document.ts` in development and at build time. Put bilingual copy in `copy.ts`, markup in `render.ts`, language selection in `language.ts`, and demo events in `client.ts`. Keep this repository independently buildable.
- Check both languages, language changes across tabs, mobile and desktop layouts, and preview controls. Stop the server afterward. Capture `/media/ato-og.html` at 1200×630 with local fonts for `site/public/assets/ato-og.png` if its design changes. Preserve README anchors and generated icon paths. Claims must match the published release.
- `bun run cf:check` targets the domainless `ato-site-preview` and `bun run cf:check:production` targets `ato-site` on `ato.shigoto.dev` only. Both are dry runs. Keep deployment settings in `site/cloudflare.config.ts` and production workers.dev disabled.
- Once the approved main trigger is active, merging into `main` publishes the site. Workers Builds runs `bun run check && bun run test && bun run cf:build:production` in `site/`, then `node node_modules/cf/bin/cf deploy --prebuilt --mode production --worker ato-site`. Verify the build for the merged commit, DNS, HTTPS, live assets and interactions before reporting publication.
- Manual deployment needs approval. Run `docker compose run --rm dev node node_modules/cf/bin/cf` with `auth login --no-browser` if needed. Build the chosen mode explicitly. Builds overwrite `site/.cloudflare/output/v1/`. Verify `buildContext.mode` in `config.json` and `name` and `domains` in `workers/default/worker.config.json` before `deploy --prebuilt --mode <mode> --worker <name> --no-provision`. Confirm zone, DNS handover and HTTPS readiness before applying domains, including via `workers triggers deploy`. Preserve unrelated DNS, email records, app packaging and update feeds.

## Release

- Use a clean committed checkout and validated version/build. Build on the signing Mac with the login Keychain identity `nee Code Signing` pinned in `script/release-cert.sha1`. Never export its private key. Changing the certificate can reset macOS permissions and needs owner approval. Without it, development builds fall back to ad-hoc signing.
- `make package-unnotarized` requires that certificate for the app, widget, helpers and DMG. Preserve Sparkle's vendor signatures. `make package-draft` creates a local review ZIP and accepts ad-hoc builds. Packaging does not install or launch.
- Preserve bundle IDs and Sparkle's nested signatures. Sign host, widget, and helpers. Local packaging is allowed; initial GitHub releases stay drafts, and upload/publication requires explicit approval.
- Publish matching `ato-macos.{dmg,zip,json,sha256}` and `appcast.xml`; verify checksums/public responses. Keep versioned ZIP URLs immutable. Builds below 204 use a different app identity and must receive only an informational update. Packaging signs the final ZIP using `script/sparkle-config.json` and the signing Mac’s Keychain account selected by `SPARKLE_KEYCHAIN_ACCOUNT`; never export/log the private key. Key replacement requires operator approval; a missing public key permits debug builds only.
- For `make package`, build with `CODE_SIGN_IDENTITY` set to the installed Developer ID SHA-1. Require matching teams, hardened runtime, secure timestamps, accepted/stapled notarization, and Gatekeeper assessment. Never remove quarantine, disable Gatekeeper, or silently downgrade notarized distribution.
