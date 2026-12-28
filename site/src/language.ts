import { siteCopy, siteLanguageStorageKey, type SiteLanguage } from "./copy";
import { restoreLaunch } from "./launch";

export let language: SiteLanguage = "en";
let temporaryLanguage: SiteLanguage | undefined;

function saveLanguage(next: SiteLanguage) {
  try {
    localStorage.setItem(siteLanguageStorageKey, next);
    temporaryLanguage = undefined;
  } catch {
    temporaryLanguage = next;
  }
}

function preferredLanguage(): SiteLanguage {
  if (temporaryLanguage) return temporaryLanguage;
  try {
    const stored = localStorage.getItem(siteLanguageStorageKey);
    if (stored === "en" || stored === "ja") return stored;
  } catch {
    // Browser language remains available when storage is blocked.
  }
  return (navigator.languages?.[0] || navigator.language || "en").toLowerCase().startsWith("ja")
    ? "ja"
    : "en";
}

function updateMetadata() {
  const meta = siteCopy[language].meta;
  document.documentElement.lang = language;
  document.title = meta.title;
  const values = [
    ['meta[name="description"]', meta.description],
    ['meta[property="og:title"]', meta.title],
    ['meta[property="og:description"]', meta.description],
    ['meta[property="og:image:alt"]', meta.imageAlt],
    ['meta[name="twitter:title"]', meta.title],
    ['meta[name="twitter:description"]', meta.description],
    ['meta[name="twitter:image:alt"]', meta.imageAlt],
  ] as const;
  for (const [selector, value] of values) {
    document.querySelector(selector)?.setAttribute("content", value);
  }
}

export function bindLanguage(render: (language: SiteLanguage) => string, onRender: () => void) {
  function updateLanguage() {
    const next = preferredLanguage();
    if (next === language) return;
    const page = document.querySelector<HTMLElement>("[data-page]")!;
    // Switching languages in another tab can replace an open guide mid-install.
    const openGuide = page.querySelector<HTMLDialogElement>("dialog[open]");
    // Both translations keep the same controls in the same order.
    const controls = "a,button,input,select,summary,textarea";
    const index = Array.from(page.querySelectorAll(controls)).findIndex(
      (el) => el === document.activeElement,
    );
    language = next;
    page.outerHTML = render(language);
    updateMetadata();
    onRender();
    if (openGuide) restoreLaunch(openGuide);
    if (index >= 0)
      document.querySelectorAll<HTMLElement>(controls)[index]?.focus({ preventScroll: true });
  }

  document.addEventListener("click", (event) => {
    if (!(event.target instanceof Element)) return;
    const next = event.target.closest<HTMLButtonElement>("button[data-language]")?.dataset.language;
    if (next !== "en" && next !== "ja") return;
    saveLanguage(next);
    updateLanguage();
  });
  window.addEventListener("storage", (event) => {
    if (event.key === null || event.key === siteLanguageStorageKey) updateLanguage();
  });
  // Each app has its own origin. Consume the incoming choice once so reloads respect later switches.
  const url = new URL(location.href);
  const incoming = url.searchParams.get("lang");
  if (incoming === "ja" || incoming === "en") {
    saveLanguage(incoming);
    url.searchParams.delete("lang");
    history.replaceState(history.state, "", url);
  }
  if (preferredLanguage() === language) onRender();
  else updateLanguage();
}
