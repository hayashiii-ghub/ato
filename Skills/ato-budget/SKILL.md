---
name: ato-budget
description: Use ato? on macOS only when the user asks about remaining account allowance or reset times.
---

When the user asks about allowance or reset times, read the running app once for that question, even if a hook previously supplied a reading. Use the requested account or the current task's account (`codex`, `claude`, `grok`, or `gemini` for Antigravity). Ask only if unclear.

```sh
"$HOME/.local/bin/ato" status --json --provider codex
```

If the CLI link is missing, use `Contents/Helpers/ato` inside the intended `ato?.app` in `~/Applications` or `/Applications`. Do not start or configure apps or providers, refresh them or poll for readings.

For schema `1`, answer with each main window (`isMain` in `services[].windows`), its fresh `remainingPercent` when `state` is `ready`, and its reset countdown if known. Mark unavailable values and missing resets as unknown. An empty `alerts` list can accompany valid readings.

Calculate countdowns from the actual read time. Treat stale, expired or failed readings as unknown. After a reset or `validUntil`, require a new reading before reporting a value. Never infer a refill.

Account allowance is separate from conversation context and API credits. Never convert percentages into task or token counts.
