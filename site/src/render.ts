import { installRelease, repositoryUrl, siteCopy, type SiteLanguage } from "./copy";
import {
  critical,
  low,
  mark,
  percents,
  renderWidget,
  ring,
  ringColors,
  type Service,
  services,
  unit,
} from "./widget";

const downloadUrl = `${repositoryUrl}/releases/latest/download/ato-macos.dmg`;
const htmlEntities: Record<string, string> = {
  "&": "&amp;",
  "<": "&lt;",
  ">": "&gt;",
  '"': "&quot;",
  "'": "&#x27;",
};

// Text and quoted HTML attributes share the same escaping boundary.
export function escapeHtml(value: string): string {
  return value.replace(/[&<>"']/g, (character) => htmlEntities[character]!);
}

const icons = {
  document: "M6 2h8l5 5v15H6Z M14 2v6h5M9 12h7M9 16h5",
  duplicate: "M8 8h12v13H8ZM4 16V3h12",
  external: "M5 19 19 5M6 5h13v13",
  controls:
    "M3 7h5m4 0h9M3 17h11m4 0h3M12 7a2 2 0 1 1-4 0 2 2 0 1 1 4 0M18 17a2 2 0 1 1-4 0 2 2 0 1 1 4 0",
  shield: "M12 2 4 5v6c0 5 3 8 8 11 5-3 8-6 8-11V5L12 2Zm-3 10 2 2 4-5",
  person: "M14 5a2 2 0 1 1-4 0 2 2 0 1 1 4 0M4 9l8 1 8-1m-8 1v4m-4 7 4-7 4 7",
  forward: "M9 5l7 7-7 7",
  back: "M15 5l-7 7 7 7",
  download: "M12 3v12m-5-5 5 5 5-5M4 15v5h16v-5",
  wifi: "M2.5 9.5a14 14 0 0 1 19 0M5.9 13a9 9 0 0 1 12.2 0M9.3 16.5a4 4 0 0 1 5.4 0M12 20h.01",
  close: "M5 5l14 14M19 5 5 19",
  gear: "M10.1 5 10.4 2.5h3.2l.3 2.5 1.7.6 1.9-1.4 2.3 2.3-1.4 1.9.6 1.7 2.5.3v3.2l-2.5.3-.6 1.7 1.4 1.9-2.3 2.3-1.9-1.4-1.7.6-.3 2.5h-3.2l-.3-2.5-1.7-.6-1.9 1.4-2.3-2.3 1.4-1.9-.6-1.7-2.5-.3v-3.2l2.5-.3.6-1.7-1.4-1.9 2.3-2.3 1.9 1.4ZM15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z",
  refresh: "M20 12a8 8 0 1 1-2.3-5.6M18 2.4v4.4h-4.4",
};
type Icon = keyof typeof icons;
function icon(name: Icon) {
  return `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="${icons[name]}"/></svg>`;
}
// Filled, the way System Settings draws its symbols.
const symbols = {
  help: "M12 2.5a9.5 9.5 0 1 1 0 19 9.5 9.5 0 0 1 0-19ZM8.45 9.1h2c.1-.93.66-1.53 1.6-1.53.96 0 1.54.56 1.54 1.4 0 .7-.4 1.12-1.27 1.72-1.14.8-1.42 1.53-1.36 2.95v.45h1.95v-.36c0-.9.23-1.28 1.24-1.99 1.1-.77 1.64-1.57 1.64-2.86 0-1.88-1.43-3.1-3.68-3.1-2.13 0-3.55 1.3-3.66 3.32ZM12 15.5a1.3 1.3 0 1 0 0 2.6 1.3 1.3 0 0 0 0-2.6Z",
  key: "M15.5 2.5a6 6 0 1 1-2.1 11.6L11.5 16H9.5v2h-2v2.2H3.3a.8.8 0 0 1-.8-.8v-3.1l7.3-7.3A6 6 0 0 1 15.5 2.5ZM17.2 5.3a1.7 1.7 0 1 0 0 3.4 1.7 1.7 0 0 0 0-3.4Z",
  check:
    "M12 2.5a9.5 9.5 0 1 1 0 19 9.5 9.5 0 0 1 0-19ZM16.6 8.2a1 1 0 0 0-1.4.1l-4.5 5.2-2-2.1a1 1 0 0 0-1.4 1.4l2.7 2.8a1 1 0 0 0 1.5 0l5.2-6a1 1 0 0 0-.1-1.4Z",
  lock: "M12 2.5a4.7 4.7 0 0 1 4.7 4.7V10H17a2 2 0 0 1 2 2v7.5a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V12a2 2 0 0 1 2-2h.3V7.2A4.7 4.7 0 0 1 12 2.5ZM12 4.5a2.7 2.7 0 0 0-2.7 2.7V10h5.4V7.2A2.7 2.7 0 0 0 12 4.5Z",
};
function symbol(name: keyof typeof symbols) {
  return `<svg class="solid" viewBox="0 0 24 24" aria-hidden="true"><path d="${symbols[name]}"/></svg>`;
}

// A bar in the copy is a place where a narrow screen may break the line, and a shortcut reads as
// a key. The tests take the tags out again.
const prose = (text: string) =>
  escapeHtml(text).replaceAll("|", "<wbr>").replaceAll("⌥A", "<kbd>⌥A</kbd>");

const lights = '<span class="lights"></span>';
const tools = (names: Icon[]) =>
  names.length ? `<span class="tools">${names.map(icon).join("")}</span>` : "";

function menuBar(language: SiteLanguage, front = "") {
  const [day, time] = siteCopy[language].mac.clock;
  return `<div class="menuBar">${front}${icon("wifi")}<span class="battery"></span><span class="clock"><span>${day}</span>${time}</span></div>`;
}

// What the stage takes turns with (client.ts), one for each AI; the first shows until it plays.
const turns = (art: (service: Service) => string) =>
  services.map((service, i) => `<b data-agent${i ? " hidden" : ""}>${art(service)}</b>`).join("");

const appTitle = ({ id, app }: Service) => mark(id) + app;

// The words are the ones ato? passes on (UsageAlertSettings.swift), with your message below.
function renderAlert(language: SiteLanguage) {
  const reading = turns(
    ({ label, left, resets }) =>
      `${label} / ${left.length > 1 ? "5h" : "Week"} · <span>${critical}% remaining,</span> <span>reset in ${resets[0]}.</span>`,
  );
  return `<div class="alert"><i class="atoIcon"></i><p>${reading}</p><p>${escapeHtml(siteCopy[language].message.sample)}</p></div>`;
}

const dots = '<p class="typing"><i></i><i></i><i></i></p>';
function renderChat(title: string, log: string, field = "") {
  return `<div class="window chat"><div class="titleBar">${lights}${title}</div><div class="log">${log}</div>${field}</div>`;
}

// One task the stage plays by itself; client.ts moves it from step to step.
function renderTour(language: SiteLanguage) {
  const { usage, mac } = siteCopy[language];
  const told = usage.steps.map((step) => `<li>${escapeHtml(step)}</li>`).join("");
  const menus = mac.menus.map((name) => `<span>${escapeHtml(name)}</span>`).join("");
  const log = `<p class="asked">${escapeHtml(usage.prompt)}</p>${renderAlert(language)}${dots}<p class="answer">${escapeHtml(usage.done)}</p>`;
  const field = `<p class="field"><span class="hint">${escapeHtml(usage.placeholder)}</span></p>`;
  return `<section class="tour" aria-labelledby="usage-title">
    <h2 class="sr" id="usage-title">${escapeHtml(usage.title)}</h2>
    <ol class="sr" role="list">${told}</ol>
    <div class="desk" aria-hidden="true">
      ${menuBar(language, `<div class="front">${turns(({ app }) => app)}${menus}</div>`)}
      <div class="windows" style="--remaining:${critical}">
        ${renderWidget("medium")}
        ${renderChat(turns(appTitle), log, field)}
      </div>
    </div>
  </section>`;
}

// The space between English parts stays outside them, where the line can break.
const parts = (title: readonly string[]) =>
  title.map((part) => escapeHtml(part).replace(/^(.+?)( ?)$/, "<span>$1</span>$2")).join("");

// The app's panel (SettingsPanel.swift), measured in its own points.
function panel(kind: string, title: string, names: Icon[], body: string) {
  return `<div class="panel ${kind}"><div class="panelBar">${title}${tools(names)}</div>${body}</div>`;
}

// The third AI connects while the picture plays, so at rest it shows as connected.
const connect = '<span class="state">Connect</span>';
const connected = '<span class="state on">Connected</span>';
const states = [
  connected,
  connected,
  `<span class="switch">${connect}<span class="spin"></span>${connected}</span>`,
  connect,
];
const integrations = panel(
  "",
  "<b>Integrations</b>",
  ["refresh", "close"],
  `<ul class="rows links">${services
    .map((service, i) => `<li>${mark(service.id)}<b>${service.app}</b>${states[i]!}</li>`)
    .join("")}</ul>`,
);

// The list the shortcut opens (RingRows.swift), and beside it the AI you choose in it.
const list = panel(
  "list",
  '<i class="wordmark"></i>',
  ["refresh", "gear", "close"],
  `<p class="heads"><span>Remaining</span><span>5h</span><span>Week</span></p>
  <ul class="rows">${services
    .map((service, i) => {
      const read = percents(service).map(
        (p, w) => `<span>${p}<small>in ${service.resets[w]}</small></span>`,
      );
      // Grok's week goes in the second column.
      const columns = read.length > 1 ? read.join("") : `<span></span>${read[0]}`;
      return `<li ${unit(service, i === 0)}>${ring(service)}<strong>${service.name}</strong>${columns}</li>`;
    })
    .join("")}</ul>`,
);
const details = panel(
  "details",
  "<b>Codex</b>",
  [],
  `<p class="heads"><span>Remaining</span></p>
  <ul class="rows">
    <li class="low"><span>5 hours</span><b>${low}%</b><i style="--part:${low}%"></i><small>Resets Jun 9, 11:11 AM</small></li>
    <li><span>Week</span><b>64%</b><i style="--part:64%"></i><small>Resets Jun 13, 3:41 PM</small></li>
  </ul>
  <p class="heads"><span>Last reading</span><span>Jun 9, 9:41 AM</span></p>`,
);

// The Mac's own notifications, in the words of UsageNotificationController.swift.
const banner = (percent: number, reset: string) =>
  `<div class="banner"><i class="atoIcon"></i><b>Codex · 5h</b><span>${percent}% remaining. Resets in ${reset}.</span></div>`;
const alerts = `<div class="banners">${banner(20, "1h 30m")}${banner(critical, "42m")}</div>
  <div ${unit(services[0])}>${ring(services[0])}</div>`;

function renderFeatures(language: SiteLanguage) {
  const { features } = siteCopy[language];
  const tiles: [string, string, string][] = [
    ["listArt", list + details, features.list],
    ["alertsArt", alerts, features.alerts],
    ["connectArt", integrations, features.connect],
    ["widgetsArt", renderWidget("small") + renderWidget("medium"), features.widgets],
  ];
  const items = tiles
    .map(
      ([demo, art, title]) =>
        `<li class="tile"><div class="art ${demo}" aria-hidden="true" data-demo="${demo}">${art}</div><h3>${prose(title)}</h3></li>`,
    )
    .join("");
  return `<section class="part" aria-labelledby="features-title">
    <h2 class="sr" id="features-title">${escapeHtml(features.title)}</h2>
    <ul class="tiles" role="list">${items}</ul>
  </section>`;
}

// The AI answers with what the widget beside it shows.
function renderAsk(language: SiteLanguage) {
  const { ask } = siteCopy[language];
  const log = `<p class="asked">${escapeHtml(ask.prompt)}</p>${dots}<p class="answer">${escapeHtml(ask.answer)}</p>`;
  const chat = renderChat(`<b>${appTitle(services[0])}</b>`, log);
  return `<section class="part" aria-labelledby="ask-title">
    <div class="wide">
      <h2 id="ask-title">${parts(ask.title)}</h2>
      <p>${prose(ask.body)}</p>
      <div class="device" aria-hidden="true" data-demo="ask">
        <div class="wall">${menuBar(language)}${renderWidget("medium")}${chat}</div>
        <img src="/assets/laptop.webp" alt="" width="1508" height="901">
      </div>
    </div>
  </section>`;
}

// The app's editor for the message (UsageAlertFields.swift).
function renderMessage(language: SiteLanguage) {
  const { title, body, sample } = siteCopy[language].message;
  const editor = panel(
    "editor",
    `<b>${critical}% message</b>`,
    ["back", "close"],
    `<div class="rows"><p><span class="written">${escapeHtml(sample)}</span><i class="caret"></i></p>
    <div class="actions" style="--count:${sample.length}"><small></small><span class="state">Cancel</span><span class="state primary">Save</span></div></div>`,
  );
  return `<section class="part library" aria-labelledby="message-title">
    <div>
      <h2 id="message-title">${parts(title)}</h2>
      <p>${prose(body)}</p>
    </div>
    <div class="art messageArt" aria-hidden="true" data-demo="message">${editor}</div>
  </section>`;
}

const safetySymbols = ["key", "check", "lock"] as const;
function renderSafety(language: SiteLanguage) {
  const { safety, unblock, finePrint } = siteCopy[language];
  const points = safety.points
    .map((point, i) => `<li>${symbol(safetySymbols[i]!)}<span>${prose(point)}</span></li>`)
    .join("");
  return `<section class="part safety" aria-labelledby="safety-title">
    <h2 id="safety-title">${parts(safety.title)}</h2>
    <ul class="group" role="list">
      ${points}
      <li class="help">
        <a href="${appleHelp(language)}" data-launch="guide" aria-haspopup="dialog">
          ${symbol("help")}
          <span>${escapeHtml(unblock)}<small>${prose(finePrint)}</small></span>
          ${icon("forward")}
        </a>
      </li>
    </ul>
  </section>`;
}

export const renderTitle = (language: SiteLanguage) => parts(siteCopy[language].heroTitle);

const appleHelp = (language: SiteLanguage) =>
  language === "ja" ? "https://support.apple.com/ja-jp/102445" : "https://support.apple.com/102445";

const appIdentity = `<span class="appIdentity">
  <span class="wordmark" role="img" aria-label="ato?"></span>
  <span class="releaseVersion">${escapeHtml(installRelease.tag)}</span>
</span>`;

function renderLaunchGuide(language: SiteLanguage) {
  const { launch } = siteCopy[language];
  const alert = (confirm: boolean) => `<div class="macAlert">
      <div class="alertIcon"><img src="/assets/ato-icon.webp" alt="">${confirm ? "" : "<i>!</i>"}</div>
      <b>${escapeHtml(confirm ? launch.confirm : launch.unverified)}</b>
      ${confirm ? "" : `<small>${escapeHtml(launch.reason)}</small>`}
      <div><span>${escapeHtml(confirm ? launch.cancel : launch.trash)}</span>
        <strong>${escapeHtml(confirm ? launch.open : launch.done)}</strong></div>
    </div>`;
  const art = [
    alert(false),
    `<div class="appleStrip"><b></b> Finder</div>
      <div class="appleMenu"><span>${escapeHtml(launch.about)}</span><strong>${escapeHtml(launch.settings)}</strong><span>App Store…</span></div>`,
    `<div class="settingsList">
      ${lights}
      <span>${icon("controls")}${escapeHtml(launch.general)}</span>
      <span>${icon("person")}${escapeHtml(launch.access)}</span>
      <strong>${icon("shield")}${escapeHtml(launch.privacy)}</strong>
    </div>`,
    `<div class="securityPane">
      <b>${icon("shield")}${escapeHtml(launch.security)}</b>
      <div><span>${escapeHtml(launch.denied)}</span><strong>${escapeHtml(launch.anyway)}</strong></div>
    </div>`,
    alert(true),
  ];
  const steps = launch.steps
    .map(
      (
        [title, description],
        i,
      ) => `<section class="launchStep"${i ? " hidden" : ""} data-panel="${i}">
    <div class="launchArt" aria-hidden="true"><small>${escapeHtml(launch.example)}</small>${art[i]}</div>
    ${i === 0 ? `<div data-step-label="match"><h3>${escapeHtml(launch.match)}</h3><p class="launchWarning">${escapeHtml(launch.warning)}</p></div>` : ""}
    <div data-step-label="${i}">
      <h3>${escapeHtml(title)}</h3>
      <p>${prose(description)}</p>
      ${i === 3 ? `<details><summary>${escapeHtml(launch.blocked)}${icon("forward")}</summary><p>${escapeHtml(launch.hint)}</p></details>` : ""}
    </div>
  </section>`,
    )
    .join("");
  return `<dialog class="launch" id="launch" aria-labelledby="launch-title">
    <div class="launchSheet">
      <div class="launchHeading">
        <span data-step-label="download">${appIdentity}</span>
        <span data-step-label="match stop" class="wordmark" aria-hidden="true"></span>
        <button type="button" data-guide-back hidden aria-label="${escapeHtml(launch.back)}">${icon("back")}</button>
        <h2 id="launch-title">${escapeHtml(launch.title)}</h2>
        <progress aria-hidden="true" max="5" value="1"></progress>
        <form method="dialog"><button type="submit" aria-label="${escapeHtml(launch.close)}">${icon("close")}</button></form>
      </div>
      <div aria-live="polite">
        ${steps}
        <section class="downloadHelp" data-panel="download" hidden>
          <h3 id="download-title">${escapeHtml(launch.downloadTitle)}</h3>
          <p>${escapeHtml(launch.downloadHint)}</p>
          <ol>${launch.downloadSteps
            .map(
              ([before, name, after], i) =>
                `<li><span aria-hidden="true">${i + 1}</span><span>${escapeHtml(before)}<b>${escapeHtml(name)}</b>${escapeHtml(after)}</span></li>`,
            )
            .join("")}</ol>
        </section>
        <section class="decision" data-panel="trust" hidden>
          ${icon("shield")}<h3>${escapeHtml(launch.trust)}</h3>
          <p>${prose(launch.trustBody)}</p>
        </section>
        <section class="decision" data-panel="stop" hidden>
          ${icon("shield")}<h3>${escapeHtml(launch.stop)}</h3><p>${prose(launch.stopBody)}</p>
          <a href="${appleHelp(language)}" target="_blank" rel="noopener noreferrer">${escapeHtml(launch.apple)}${icon("external")}</a>
        </section>
      </div>
      <div class="guideActions">
        <button type="button" data-guide-stop><span data-step-label="download">${escapeHtml(launch.blockedAction)}</span><span data-step-label="match">${escapeHtml(launch.unsure)}</span><span data-step-label="trust">${escapeHtml(launch.no)}</span></button>
        <button type="button" data-guide-next><span data-step-label="download">${escapeHtml(launch.opened)}</span><span data-step-label="match">${escapeHtml(launch.same)}</span><span data-step-label="trust">${escapeHtml(launch.yes)}</span><span data-step-label="0 1 2 3">${escapeHtml(launch.next)} ${icon("forward")}</span><span data-step-label="4 stop">${escapeHtml(launch.finish)}</span></button>
      </div>
    </div>
  </dialog>`;
}

function renderAI(language: SiteLanguage) {
  const copy = siteCopy[language].ai;
  const text = escapeHtml;
  return `<dialog class="launch request" id="request" aria-labelledby="request-title">
   <div class="requestSheet">
    <div class="launchHeading">
      ${appIdentity}
      <form method="dialog"><button type="submit" aria-label="${text(siteCopy[language].launch.close)}">${icon("close")}</button></form>
    </div>
    <div class="requestBody">
      <div data-in="start">
        <h2 id="request-title">${text(copy.title)}</h2>
        <p>${text(copy.subtitle)}</p>
        <figure>
          <figcaption>${text(copy.excerpt)}</figcaption>
          <blockquote>${text(copy.prompt.split("\n\n")[0]!)}</blockquote>
        </figure>
      </div>
      <div class="reader" data-in="read manual">
        <div id="reader-title"><b data-in="read">${text(copy.request)}</b><b data-in="manual">${text(copy.manual)}</b><span>hayashiii-ghub/ato</span></div>
        <textarea aria-label="${text(copy.request)}" readonly spellcheck="false">${text(copy.prompt)}</textarea>
      </div>
      <div data-in="paste">
        <div class="pasteKeys" aria-hidden="true"><kbd>⌘</kbd><kbd>V</kbd></div>
        <h2 id="paste-title">${text(copy.paste)}</h2>
        <p role="status" data-status>✓ ${text(copy.copied)}</p>
      </div>
    </div>
    <div class="guideActions">
      <button type="button" data-request="read"><span data-in="start paste">${icon("document")}${text(copy.view)}</span><span data-in="read manual">${icon("back")}${text(siteCopy[language].launch.back)}</span></button>
      <button type="button" data-request="copy">${icon("duplicate")}<span data-in="start read">${text(copy.copy)}</span><span data-in="manual">${text(copy.select)}</span><span data-in="paste">${text(copy.again)}</span></button>
    </div>
   </div>
  </dialog>`;
}

function renderHeader(language: SiteLanguage) {
  const copy = siteCopy[language];
  return `<header class="masthead">
    <a class="brand" href="#top">
      <picture>
        <source srcset="/assets/header-dark.svg" media="(prefers-color-scheme: dark)">
        <img src="/assets/header-light.svg" alt="${escapeHtml(copy.home)}" width="32" height="32">
      </picture>
    </a>
    <a class="button small" href="${downloadUrl}" data-launch="download" aria-haspopup="dialog">${icon("download")}${escapeHtml(copy.download)}</a>
    <div class="languageSwitch" role="group" aria-label="${escapeHtml(copy.languageLabel)}">
      <button type="button" lang="ja" aria-label="日本語" aria-pressed="${language === "ja"}" data-action="language" data-language="ja">JA</button>
      <button type="button" lang="en" aria-label="English" aria-pressed="${language === "en"}" data-action="language" data-language="en">EN</button>
    </div>
  </header>`;
}

function renderHero(language: SiteLanguage) {
  const copy = siteCopy[language];
  return `<section class="hero" id="top" aria-labelledby="ato-title">
    <p class="heroLead">${prose(copy.heroLead)}</p>
    <h1 id="ato-title">${renderTitle(language)}</h1>
    <div class="installActions">
      <a class="button" href="${downloadUrl}" data-launch="download" aria-haspopup="dialog">${escapeHtml(copy.download)}</a>
      <a class="button plain" href="${repositoryUrl}" data-launch="ai" aria-haspopup="dialog">${escapeHtml(copy.ai.action)}</a>
    </div>
    <p class="requirement">${escapeHtml(copy.requirement)}</p>
  </section>`;
}

function renderRelated(language: SiteLanguage, preview: boolean) {
  const text = siteCopy[language].related;
  const apps = [
    ["cc", "cc:"],
    ["ato", "ato?"],
    ["nee", "nee."],
  ] as const;
  const suffix = preview ? "-site-preview.hayashigoto.workers.dev" : ".shigoto.dev";
  return `<nav class="related" aria-label="${escapeHtml(text.label)}"${preview ? " data-preview" : ""}>
    ${apps
      .map(([id, name]) => {
        const current = id === "ato";
        const href = current ? "#top" : `https://${id}${suffix}/?lang=${language}`;
        return `<a href="${href}"${current ? ' aria-current="page"' : ""}>
      <picture>
        <source srcset="/assets/${id}-icon-dark.webp" media="(prefers-color-scheme: dark)">
        <img src="/assets/${id}-icon.webp" alt="" loading="lazy" width="26" height="26">
      </picture>
      <span>${name}<span class="sr"> ${escapeHtml(text[id])}</span></span>
    </a>`;
      })
      .join("")}
  </nav>`;
}

export function renderPage(language: SiteLanguage, preview = false): string {
  const copy = siteCopy[language];
  return [
    `<div class="page" lang="${escapeHtml(language)}" data-page>`,
    `<a class="skipLink" href="#content">${escapeHtml(copy.skip)}</a>`,
    ringColors,
    renderHeader(language),
    '<main id="content">',
    renderHero(language),
    renderTour(language),
    renderFeatures(language),
    renderAsk(language),
    renderMessage(language),
    renderSafety(language),
    "</main>",
    `<footer class="footer">
      ${renderRelated(language, preview)}
      <div class="footerLinks">
        <a href="${repositoryUrl}#install-and-use">${escapeHtml(copy.guide)}</a>
        <a href="${repositoryUrl}">GitHub</a>
        <a href="/assets/THIRD_PARTY_NOTICES.md">${escapeHtml(copy.licenses)}</a>
      </div>
    </footer>`,
    renderLaunchGuide(language),
    renderAI(language),
    "</div>",
  ].join("");
}
