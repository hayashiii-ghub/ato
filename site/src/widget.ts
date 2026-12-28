// The four services in the app's order. "app" is where you talk to the AI and "label" is what the
// alert calls it (AgentBudgetHook.swift). "left" is what the pictures start from: five hours, then
// the week; Grok only has a week. "resets" goes with the same windows.
export const services = [
  {
    id: "codex",
    name: "Codex",
    app: "Codex",
    label: "Codex",
    left: [46, 64],
    resets: ["1h 30m", "4d 6h"],
  },
  {
    id: "claude",
    name: "Claude",
    app: "Claude Code",
    label: "Claude",
    left: [58, 71],
    resets: ["2h 10m", "2d 4h"],
  },
  {
    id: "grok",
    name: "Grok",
    app: "Grok Build",
    label: "Grok Build",
    left: [41],
    resets: ["3d 12h"],
  },
  {
    id: "gemini",
    name: "Gemini",
    app: "Antigravity",
    label: "Gemini (Antigravity)",
    left: [52, 83],
    resets: ["3h 40m", "5d 2h"],
  },
] as const;
export type Service = (typeof services)[number];
export const low = 18;
export const critical = 10;

export const mark = (id: string) => `<i class="agentMark ${id}"></i>`;

// The colors of the rings (UsageRingView.swift). Once on the page, for every ring to refer to.
export const ringColors = `<svg class="ringColors" aria-hidden="true"><defs>
  <linearGradient id="normal" x2="100%" y2="100%"><stop/><stop offset=".5"/><stop offset="1"/></linearGradient>
  <linearGradient id="low" x2="100%" y2="100%"><stop stop-color="#ffd60a"/><stop offset="1" stop-color="#ff9500"/></linearGradient>
  <linearGradient id="critical" x2="100%" y2="100%"><stop stop-color="#ff695e"/><stop offset=".5" stop-color="#ff453a"/><stop offset="1" stop-color="#db342d"/></linearGradient>
  <linearGradient id="glint" x2="0" y2="100%"><stop stop-color="#fff" stop-opacity=".52"/><stop offset="1" stop-color="#fff" stop-opacity=".08"/></linearGradient>
</defs></svg>`;

// "main" is the window that runs low: the five hours, or the week where there is nothing else.
function arc(shape: string, kind: "main" | "week") {
  const drawn = `pathLength="100" d="${shape}"`;
  return `<path class="track" d="${shape}"/><path class="value ${kind}" ${drawn}/><path class="glint ${kind}" ${drawn}/>`;
}
const halves =
  arc("M6.96 40.85A44 44 0 0 1 93.04 40.85", "main") +
  arc("M6.96 59.15A44 44 0 0 0 93.04 59.15", "week");
const whole = arc("M50 6A44 44 0 1 1 50 94A44 44 0 1 1 50 6", "main");

export const ring = ({ id, left }: Service) =>
  `<span class="ring"><svg viewBox="0 0 100 100">${left.length > 1 ? halves : whole}</svg>${mark(id)}</span>`;

// The styles work out what a unit shows from these two, so that they can move it.
export const unit = ({ left }: Service, isLow = false) =>
  `class="unit${isLow ? " low" : ""}" style="--from:${left[0]};--week:${left[1] ?? 0}"`;

// The main percentage moves with its ring, so the styles print it.
export const percents = ({ left }: Service) =>
  ['<b class="percent"></b>', `<b>${left[1]}%</b>`].slice(0, left.length);

export function renderWidget(size: "small" | "medium", lowOne = services[0].id as string) {
  const units = services.map((service) => {
    const [main, week] = percents(service);
    const rows = week
      ? `<small>5h</small>${main}<small>W</small>${week}`
      : `<small>W</small>${main}`;
    const readout = size === "medium" ? `<span class="readout">${rows}</span>` : "";
    return `<li ${unit(service, service.id === lowOne)}>${ring(service)}${readout}</li>`;
  });
  return `<ul class="widget ${size}">${units.join("")}</ul>`;
}
