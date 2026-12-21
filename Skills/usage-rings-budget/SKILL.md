---
name: usage-rings-budget
description: Use ato? on macOS to answer questions about remaining account allowance and reset times, and handle notices below 20% or 10%.
---

Below 20%, continue the authorized task while avoiding unnecessary exploration and repeated checks. Below 10%, prioritize required verification and organizing handoff information toward a safe stopping point. Preserve required checks and quality. Do not create a new document without approval. A low reading alone does not require stopping, splitting, or switching to another AI.

When the user asks for the current allowance, run the CLI once for that request, even with hooks enabled. For each main window (`isMain` in `services[].windows`), report `remainingPercent` if `state` is `ready` and the reset countdown if known. Mark unavailable windows as unknown. An empty `alerts` list can still accompany valid readings.

For automatic notices, rely on registered hooks. Without hooks, read once when starting substantial work and at natural pauses. Keep notices in working context unless delivery is affected. In that case, briefly report the allowance, reset countdown if known, and next steps. Never poll repeatedly or automatically start or configure the app or providers.

Use the task's account (`codex`, `claude`, `grok`, or `gemini` for Antigravity). Ask only if unclear. After AI Tools setup, this example checks Codex.

```sh
"$HOME/.local/bin/usage-rings" status --json --provider codex
```

Without AI Tools setup, use `Contents/Helpers/usage-rings` inside the intended `ato?.app` (`~/Applications` or `/Applications`). Select the intended app if both exist. The CLI reads the running app without refreshing providers or changing settings.
For schema `1`, use each fresh `alerts` entry even when other windows are unknown. Retain provider, window, remaining percentage, and reset countdown. A missing reset is unknown.
Use strict <20/<10% stages, choosing only the lowest crossed threshold (4% means the 10% stage). In this conversation, remember the lowest noticed stage per provider/window/reset. Do not repeat it after recovery or a hook notice.
An unchanged or older `observedAt` cannot trigger a new notice. Treat null, stale, disabled, unavailable, expired, or failed readings as unknown. After a reset or `validUntil`, require a new reading before reporting a value. Never infer a refill. Calculate countdowns from the actual read time.
Account allowance is separate from conversation context and API credits. Never convert percentages into task or token counts.
