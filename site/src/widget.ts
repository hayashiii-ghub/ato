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

const topArc = "M 6.96 40.85 A 44 44 0 0 1 93.04 40.85";

function tone(value: number): string {
  return value <= 10 ? " is-critical" : value <= 20 ? " is-low" : "";
}

function renderArc(value: number, split: boolean): string {
  const shape = split
    ? `path d="${topArc}"`
    : 'circle cx="50" cy="50" r="44" transform="rotate(-90 50 50)"';
  const track = `<${shape} class="ring-track"/>`;
  if (value === 0) return track;
  return `${track}<${shape} class="ring-value${tone(value)}" pathLength="100" stroke-dasharray="${value} 100"/>`;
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
    .map((allowance, index) => {
      const arc = renderArc(reading(allowance, state), split);
      return index === 0 ? arc : `<g transform="translate(0 100) scale(1 -1)">${arc}</g>`;
    })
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
