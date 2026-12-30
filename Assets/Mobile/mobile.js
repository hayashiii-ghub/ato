"use strict";

// Some clients use the manifest, others use the Apple touch icon.
const appearance = matchMedia("(prefers-color-scheme: dark)");
for (const link of document.querySelectorAll("link[data-dark-href]")) {
  const light = link.href;
  const update = () => {
    link.href = appearance.matches ? link.dataset.darkHref : light;
  };
  update();
  appearance.addEventListener("change", update);
}

const refresh = document.querySelector("#refresh");
const lastReading = document.createElement("span");
lastReading.id = "lastReading";
refresh.before(lastReading);
const table = document.querySelector("table");
const state = document.querySelector("#state");
const services = { codex: "Codex", claude: "Claude", grokBot: "Grok", gemini: "Gemini" };
const labels = ["", "5h", "Week"];
const time = new Intl.DateTimeFormat("en-GB", { hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
const svgNS = "http://www.w3.org/2000/svg";
const halves = ["M6.96 40.85A44 44 0 0 1 93.04 40.85", "M6.96 59.15A44 44 0 0 0 93.04 59.15"];
const circle = ["M50 6A44 44 0 1 1 50 94A44 44 0 1 1 50 6"];
const level = p => p == null ? "empty" : p <= 10 ? "critical" : p <= 20 ? "low" : "normal";

function child(parent, tag, text) {
  const element = document.createElement(tag);
  if (text != null) element.textContent = text;
  parent.append(element);
  return element;
}

function ring(parent, id, values) {
  const box = child(parent, "div");
  box.className = "ring " + id + (values.every(v => v.percent == null) ? " empty" : "");
  box.setAttribute("aria-hidden", "true");
  const svg = document.createElementNS(svgNS, "svg");
  svg.setAttribute("viewBox", "0 0 100 100");
  box.append(svg);
  (values.length === 2 ? halves : circle).forEach((shape, i) => {
    const path = document.createElementNS(svgNS, "path");
    path.setAttribute("d", shape);
    svg.append(path);
    const percent = values[i]?.percent;
    if (percent == null) return;
    const arc = path.cloneNode();
    arc.setAttribute("pathLength", "100");
    arc.setAttribute("stroke-dasharray", Math.max(.01, percent) + " 100");
    arc.setAttribute("stroke", "url(#" + level(percent) + ")");
    svg.append(arc);
    const glint = arc.cloneNode();
    glint.setAttribute("stroke", "url(#glint)");
    glint.setAttribute("stroke-width", "1.17");
    glint.setAttribute("transform", "translate(50 50) scale(1.067) translate(-50 -50)");
    svg.append(glint);
  });
  child(box, "i");
}

function countdown(seconds) {
  const mins = Math.ceil(seconds / 60);
  const hours = Math.floor(mins / 60);
  const days = Math.floor(hours / 24);
  const units = days ? [[days, "d"], [hours % 24, "h"]] : [[hours, "h"], [mins % 60, "m"]];
  return "in " + units.filter(([n]) => n).map(([n, unit]) => n + unit).join(" ");
}

function render(report, now) {
  // Compare actual minutes so equal clock labels on different days stay separate.
  const first = report.rows[0]?.observed;
  const shared = first && report.rows.every(row =>
    row.observed && Math.floor(row.observed / 60) === Math.floor(first / 60));
  lastReading.textContent = shared ? "Last reading " + time.format(first * 1000) : "";
  const inline = report.rows.some(row => row.readings.some(r => !["fiveHours", "week"].includes(r.period)));
  table.tHead.hidden = inline;
  table.tHead.querySelectorAll("th").forEach((th, i) => { th.textContent = labels[i]; });
  const body = document.createElement("tbody");
  body.setAttribute("role", "rowgroup");
  for (const row of report.rows) {
    const values = row.readings.map(reading => {
      const valid = row.observed && now - row.observed < report.maxAge &&
        (!reading.expires || reading.expires > now) && Number.isFinite(reading.percent);
      return valid ? reading : { period: reading.period };
    });
    const tr = child(body, "tr");
    tr.setAttribute("role", "row");
    const th = child(tr, "th");
    th.setAttribute("role", "rowheader");
    th.scope = "row";
    const service = child(th, "div");
    service.className = "service";
    ring(service, row.id, values);
    const name = child(service, "span", services[row.id]);
    name.className = "name";
    const observed = row.observed && time.format(row.observed * 1000);
    if (observed) name.title = "Last reading at " + observed;
    if (!shared) child(name, "small", observed || "No reading");
    const slots = inline ? values : ["fiveHours", "week"].map(p => values.find(v => v.period === p));
    for (let i = 0; i < 2; i++) {
      const reading = slots[i];
      const p = reading?.percent;
      const cell = child(tr, "td");
      cell.setAttribute("role", "cell");
      cell.className = level(p);
      // Grok has no five-hour window. The dash is for missing data in a real window.
      if (!inline && row.id === "grokBot" && i === 0 && !reading) continue;
      if (inline && reading) {
        const custom = { fiveHours: labels[1], week: labels[2], M: "Month" };
        child(cell, "small", custom[reading.period] || reading.period);
      }
      cell.append(p == null ? "–" : Math.round(p) + "%");
      if (p != null && reading.blocked) child(cell, "small", "Week limit");
      else if (p != null && reading.reset) child(cell, "small", countdown(reading.reset - now));
    }
  }
  table.tBodies[0].replaceWith(body);
  table.hidden = false;
  state.textContent = "";
}

let pending;
let clock;
function clear(message) {
  clearTimeout(clock);
  lastReading.textContent = "";
  table.hidden = true;
  table.tBodies[0].replaceChildren();
  state.textContent = message;
}

function display(report, started) {
  const now = report.now + Math.max(0, Date.now() - started) / 1000;
  render(report, now);
  const boundaries = report.rows.flatMap(r => [r.observed + report.maxAge, ...r.readings.map(x => x.expires)]);
  const next = Math.min(30, ...boundaries.filter(t => t > now).map(t => t - now));
  clearTimeout(clock);
  clock = setTimeout(() => display(report, started), next * 1000 + 10);
}

async function load() {
  if (document.hidden || pending) return;
  const request = pending = new AbortController();
  const timeout = setTimeout(() => request.abort(), 8000);
  const started = Date.now();
  refresh.disabled = true;
  if (table.hidden) clear("Connecting to Mac…");
  try {
    const response = await fetch("/usage.json", { cache: "no-store", signal: request.signal, redirect: "error" });
    if (request !== pending) return;
    if (response.status === 403) {
      clear("Access denied.\nUse the same Tailscale account as your Mac.");
      return;
    }
    if (!response.ok) throw new Error();
    const report = await response.json();
    if (request === pending) display(report, started);
  } catch {
    if (request === pending) clear("Can’t reach your Mac.\nCheck Tailscale and make sure your Mac is awake.");
  } finally {
    clearTimeout(timeout);
    if (pending === request) { pending = null; refresh.disabled = false; }
  }
}

function hide() {
  pending?.abort();
  pending = null;
  clear("");
}
document.addEventListener("visibilitychange", () => document.hidden ? hide() : load());
window.addEventListener("pagehide", hide);
window.addEventListener("pageshow", event => { if (event.persisted) load(); });
window.addEventListener("online", load);
window.addEventListener("offline", () => { hide(); load(); });
refresh.addEventListener("click", load);
setInterval(load, 30000);
load();
if ("serviceWorker" in navigator) navigator.serviceWorker.register("/sw.js").catch(() => {});
