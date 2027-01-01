import { siteCopy, siteLanguageStorageKey, type SiteLanguage } from "./copy";
import { restoreLaunch } from "./launch";

export let language: SiteLanguage = document.documentElement.lang === "ja" ? "ja" : "en";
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

function syncShareURL() {
  const url = new URL(location.href);
  if (url.pathname === "/ja/") url.pathname = "/";
  if (language === "ja") url.searchParams.set("lang", "ja");
  else if (url.searchParams.has("lang")) url.searchParams.delete("lang");
  if (url.href !== location.href) history.replaceState(history.state, "", url);
}

function updateMetadata() {
  syncShareURL();
  const meta = siteCopy[language].meta;
  document.documentElement.lang = language;
  document.title = meta.title;
  const image = document.querySelector<HTMLMetaElement>('meta[property="og:image"]')!;
  const imageURL = image.dataset[language]!;
  const canonical = document.querySelector<HTMLLinkElement>('link[rel="canonical"]')!;
  const pageURL = new URL(language === "ja" ? "/?lang=ja" : "/", canonical.href).href;
  canonical.href = pageURL;
  const values = [
    ['meta[property="og:image"]', imageURL],
    ['meta[name="twitter:image"]', imageURL],
    ['meta[property="og:url"]', pageURL],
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
    const openGuide = page.querySelector<HTMLDialogElement>("dialog.launch[open]");
    const watching = page.querySelector("#shortPlayer[open]");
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
    if (watching)
      document
        .querySelector<HTMLElement>('.shortLink[data-layer="0"]')
        ?.focus({ preventScroll: true });
    else if (index >= 0)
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
  // Keep the selected language in links copied from the address bar.
  const url = new URL(location.href);
  const incoming = url.searchParams.get("lang") ?? (url.pathname === "/ja/" ? "ja" : null);
  if (incoming === "ja" || incoming === "en") saveLanguage(incoming);
  if (preferredLanguage() === language) {
    syncShareURL();
    onRender();
  } else updateLanguage();
}
