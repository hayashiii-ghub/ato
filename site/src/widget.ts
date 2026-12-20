import type { SiteLanguage } from "./copy";

type Period = "5h" | "W";
type Allowance = { period: Period; remaining: number | Record<DemoState, number> };
type Provider = { name: string; asset: string; allowances: readonly Allowance[] };
export type DemoState = "normal" | "low" | "critical";

export const codexRemaining = { normal: 76, low: 18, critical: 9 };

function reading({ remaining }: Allowance, state: DemoState) {
  return typeof remaining === "number" ? remaining : remaining[state];
}

export const demoProviders: readonly Provider[] = [
  {
    name: "Codex",
    asset: "codex.svg",
    allowances: [
      { period: "5h", remaining: codexRemaining },
      { period: "W", remaining: 64 },
    ],
  },
  {
    name: "Claude",
    asset: "claude.svg",
    allowances: [
      { period: "5h", remaining: 82 },
      { period: "W", remaining: 58 },
    ],
  },
  { name: "Grok", asset: "grokBot.svg", allowances: [{ period: "W", remaining: 41 }] },
  {
    name: "Gemini",
    asset: "gemini.svg",
    allowances: [
      { period: "5h", remaining: 100 },
      { period: "W", remaining: 53 },
    ],
  },
];

export const ringGradients = `<svg width="0" height="0" style="position:absolute" aria-hidden="true">
  <defs>
    <linearGradient id="normal" x2="100%" y2="100%">
      <stop stop-color="var(--green-start)"/><stop offset=".5" stop-color="var(--green-mid)"/><stop offset="1" stop-color="var(--green-end)"/>
    </linearGradient>
    <linearGradient id="low" x2="100%" y2="100%">
      <stop stop-color="#ffd60a"/><stop offset="1" stop-color="#ff9500"/>
    </linearGradient>
    <linearGradient id="critical" x2="100%" y2="100%">
      <stop stop-color="#ff695e"/><stop offset=".5" stop-color="#ff453a"/><stop offset="1" stop-color="#db342d"/>
    </linearGradient>
    <linearGradient id="glint" x2="0" y2="100%">
      <stop stop-color="white" stop-opacity=".52"/><stop offset="1" stop-color="white" stop-opacity=".08"/>
    </linearGradient>
  </defs>
</svg>`;

function tone(value: number): string {
  return value <= 10 ? " is-critical" : value <= 20 ? " is-low" : "";
}

function renderArc(value: number, split: boolean, bottom: boolean): string {
  const y = bottom ? 59.15 : 40.85;
  const shape = split
    ? `path d="M 6.96 ${y} A 44 44 0 0 ${bottom ? 0 : 1} 93.04 ${y}"`
    : 'path d="M 50 6 A 44 44 0 1 1 50 94 A 44 44 0 1 1 50 6"';
  const track = `<${shape} class="ring-track"/>`;
  if (value === 0) return track;
  const length = `pathLength="100" stroke-dasharray="${value} 100"`;
  return `${track}<${shape} class="ring-value${tone(value)}" ${length}/><${shape} class="ring-glint" ${length}/>`;
}

export function describeDemoRing(
  provider: Provider,
  state: DemoState,
  language: SiteLanguage,
): string {
  const readings = provider.allowances.map((allowance) => {
    const { period } = allowance;
    const value = reading(allowance, state);
    if (language === "ja") return `${period === "5h" ? "5時間枠" : "週枠"} 残り${value}%`;
    return `${period === "5h" ? "5-hour allowance" : "weekly allowance"}: ${value}% remaining`;
  });
  return `${provider.name}: ${readings.join(language === "ja" ? "、" : "; ")}`;
}

export function renderDemoRing(
  provider: Provider,
  state: DemoState,
  language: SiteLanguage,
  showReadout = false,
): string {
  const split = provider.allowances.length === 2;
  const arcs = provider.allowances
    .map((allowance, index) => renderArc(reading(allowance, state), split, index === 1))
    .join("");
  const rows = provider.allowances
    .map((allowance) => {
      const value = reading(allowance, state);
      return `<span class="ring-period">${allowance.period}</span><span class="ring-percent${tone(value)}">${value}%</span>`;
    })
    .join("");
  const weeklyOnly = !split && provider.allowances[0]?.period === "W";
  const readout = showReadout
    ? `<div class="ring-readout${weeklyOnly ? " weekly-only" : ""}" aria-hidden="true">${rows}</div>`
    : "";

  return `<div class="ring-unit" role="img" aria-label="${describeDemoRing(provider, state, language)}">
    <div class="ring-wrap">
      <svg viewBox="0 0 100 100" aria-hidden="true">${arcs}</svg>
      <img src="/assets/${provider.asset}" alt="" width="60" height="60">
    </div>${readout}
  </div>`;
}
