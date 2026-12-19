import { repositoryUrl, siteCopy, type SiteLanguage } from "./copy";
import {
  codexRemaining,
  demoProviders,
  describeDemoRing,
  renderDemoRing,
  ringGradients,
  type DemoState,
} from "./widget";

export type PreviewState = {
  light: boolean;
  size: "small" | "medium";
  state: DemoState;
  providers: typeof demoProviders;
};

export const defaultPreviewState: PreviewState = {
  light: false,
  size: "medium",
  state: "low",
  providers: demoProviders,
};

const releasesUrl = `${repositoryUrl}/releases`;
const downloadUrl = `${releasesUrl}/latest/download/usage-rings-macos.dmg`;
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

export function previewDescription(language: SiteLanguage, { providers, state }: PreviewState) {
  const copy = siteCopy[language];
  return [
    ...providers.map((provider) => describeDemoRing(provider, state, language)),
    copy.sampleLabel + " " + copy[state],
  ].join(language === "ja" ? "。 " : ". ");
}

export function renderInteractivePreview(language: SiteLanguage, preview: PreviewState) {
  const copy = siteCopy[language];
  const { providers, state, light, size } = preview;
  const theme = escapeHtml(light ? copy.darkPreview : copy.lightPreview);
  const slots = providers.map((provider, index) => {
    const options = demoProviders
      .map(
        (option) =>
          `<option${option.name === provider.name ? " selected" : ""}>${escapeHtml(option.name)}</option>`,
      )
      .join("");
    return `<div class="slot">
     ${renderDemoRing(provider, state, language, size === "medium")}
     <select data-service-slot="${index}" aria-label="${escapeHtml(copy.slotLabel)} ${index + 1}" title="${escapeHtml(provider.name)}">${options}</select>
    </div>`;
  });
  const levels = Object.entries(codexRemaining).map(
    ([key, value]) =>
      `<button type="button" aria-pressed="${state === key}" data-demo-state="${key}">${value}%</button>`,
  );
  return `<div id="widget-preview" class="demo${light ? " preview-light" : ""}" role="group" aria-label="${escapeHtml(copy.previewLabel)}">
   <div class="widget-stage">${ringGradients}<div class="widget" data-widget="${size}">${slots.join("")}</div></div>
   <div class="previewControls">
     <div class="segmented" role="group" aria-label="${escapeHtml(copy.stateLabel)}">${levels.join("")}</div>
     <div class="segmented sizeControl" role="group" aria-label="${escapeHtml(copy.sizeLegend)}">
       <button type="button" aria-pressed="${size === "small"}" data-size="small" aria-label="${escapeHtml(copy.sizeSmall)}">${escapeHtml(copy.small)}</button>
       <button type="button" aria-pressed="${size === "medium"}" data-size="medium" aria-label="${escapeHtml(copy.sizeMedium)}">${escapeHtml(copy.medium)}</button>
     </div>
     <button class="tool" id="appearance" type="button" aria-label="${theme}" title="${theme}" aria-pressed="${light}"><svg viewBox="0 0 24 24" aria-hidden="true">
  <g class="sun"><circle cx="12" cy="12" r="4"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.4 1.4m11.2 11.2L19 19M5 19l1.4-1.4M17.6 6.4 19 5"/></g>
  <path class="moon" d="M20.7 13.6A9 9 0 0 1 10.4 3.3a9 9 0 1 0 10.3 10.3Z"/>
</svg></button>
   </div>
   <p class="demoNote"><strong>${escapeHtml(copy.sampleLabel)}</strong> <span id="response">${escapeHtml(copy[state])}</span></p>
   <p id="preview-status" class="sr-only" role="status">${escapeHtml(previewDescription(language, preview))}</p>
 </div>`;
}

function renderSetup(language: SiteLanguage): string {
  const copy = siteCopy[language];
  return `<section id="install" class="setup" aria-label="${escapeHtml(copy.setup)}">
    <ol>
      <li id="first-launch">
        <h2>${escapeHtml(copy.installTitle)}</h2>
        <p>${escapeHtml(copy.installNote)}</p>
        <a data-download="dmg" href="${downloadUrl}">${escapeHtml(copy.downloadDmg)} <span aria-hidden="true">↓</span></a>
      </li>
      <li id="ai-tools">
        <h2>${escapeHtml(copy.toolsTitle)}</h2>
        <p>${escapeHtml(copy.toolsNote)}</p>
        <a href="${repositoryUrl}#cli-and-ai-skill" id="ai-tools-setup">${escapeHtml(copy.toolsGuide)} <span aria-hidden="true">↗</span></a>
      </li>
    </ol>
  </section>`;
}

export function renderPage(
  language: SiteLanguage,
  state: PreviewState = defaultPreviewState,
): string {
  const copy = siteCopy[language];
  return [
    `<div class="page" lang="${escapeHtml(language)}" data-page>`,
    `<a class="skipLink" href="#content">${escapeHtml(copy.skip)}</a>`,
    `<nav class="navPill" aria-label="${escapeHtml(copy.primary)}">`,
    `<a class="brand" href="#"><img src="/assets/ato-mark.svg" alt="${escapeHtml(copy.home)}" width="74" height="44" decoding="async"></a>`,
    `<a href="${escapeHtml(repositoryUrl)}">GitHub</a>`,
    `<div class="languageSwitch" role="group" aria-label="${escapeHtml(copy.languageLabel)}">`,
    `<button class="languageButton" type="button" lang="ja" aria-label="日本語" aria-pressed="${language === "ja" ? "true" : "false"}" data-action="language" data-language="ja">JA</button>`,
    `<button class="languageButton" type="button" lang="en" aria-label="English" aria-pressed="${language === "en" ? "true" : "false"}" data-action="language" data-language="en">EN</button>`,
    "</div></nav>",
    '<main id="content"><section class="hero" id="top" aria-labelledby="hero-title">',
    `<div class="heroIntro"><h1 id="hero-title">${escapeHtml(copy.heroTitle)}</h1>
       <p class="lead">${copy.heroLead.map(escapeHtml).join("<br>")}</p></div>`,
    renderInteractivePreview(language, state),
    `<div class="heroDownload">
      <a class="button" href="#install">
        <svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.55" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10 2v10m-4-4 4 4 4-4M3 13v2.5A1.5 1.5 0 0 0 4.5 17h11a1.5 1.5 0 0 0 1.5-1.5V13"/></svg>
        ${escapeHtml(copy.downloadForMac)}
      </a>
      <p class="heroMeta">${escapeHtml(copy.heroMeta)}</p>
    </div>`,
    "</section>",
    renderSetup(language),
    "</main>",
    `<footer class="footer">
      <a class="brand" href="#"><img src="/assets/ato-mark.svg" alt="${escapeHtml(copy.home)}" width="41" height="24"></a>
      <a href="${repositoryUrl}">GitHub</a>
      <a href="${repositoryUrl}#install-and-use">${escapeHtml(copy.guideLabel)}</a>
      <a href="/assets/THIRD_PARTY_NOTICES.md">${escapeHtml(copy.footerNotices)}</a>
    </footer>`,
    "</div>",
  ].join("");
}
