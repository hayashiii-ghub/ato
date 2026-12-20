import { siteCopy } from "./copy";
import { bindLanguage, language } from "./language";
import { defaultPreviewState, previewDescription, renderPage } from "./render";
import { demoProviders, renderDemoRing } from "./widget";
import "./styles/global.css";
import "./styles/ato.css";
import "./styles/preview.css";

const preview = { ...defaultPreviewState, providers: [...demoProviders] };
bindLanguage((next) => renderPage(next, preview));

function setPreviewLight(light: boolean) {
  preview.light = light;
  document.getElementById("widget-preview")!.classList.toggle("preview-light", light);
  const button = document.getElementById("appearance")!;
  const copy = siteCopy[language];
  button.title = light ? copy.darkPreview : copy.lightPreview;
  button.setAttribute("aria-label", button.title);
  button.setAttribute("aria-pressed", String(light));
}

const systemLight = window.matchMedia("(prefers-color-scheme: light)");
setPreviewLight(systemLight.matches);
systemLight.addEventListener("change", ({ matches }) => setPreviewLight(matches));

function updatePreview() {
  const root = document.querySelector<HTMLElement>("#widget-preview")!;
  const widget = root.querySelector<HTMLElement>("[data-widget]")!;
  widget.dataset.widget = preview.size;
  // Keep native selects mounted so reordering with the keyboard retains focus.
  widget.querySelectorAll<HTMLSelectElement>("select").forEach((select, index) => {
    const provider = preview.providers[index]!;
    select.value = select.title = provider.name;
    select.previousElementSibling!.outerHTML = renderDemoRing(
      provider,
      preview.state,
      language,
      preview.size === "medium",
    );
  });
  for (const button of root.querySelectorAll<HTMLButtonElement>("[data-size], [data-demo-state]")) {
    button.setAttribute(
      "aria-pressed",
      String(button.dataset.size === preview.size || button.dataset.demoState === preview.state),
    );
  }
  root.querySelector("#response")!.textContent = siteCopy[language][preview.state];
  root.querySelector("#preview-status")!.textContent = previewDescription(language, preview);
}

document.addEventListener("change", (event) => {
  const select = event.target;
  if (!(select instanceof HTMLSelectElement) || select.dataset.serviceSlot === undefined) return;
  const { providers } = preview;
  const index = Number(select.dataset.serviceSlot);
  const other = providers.findIndex((item) => item.name === select.value);
  const current = providers[index],
    next = providers[other];
  if (!current || !next || index === other) return;
  providers[other] = current;
  providers[index] = next;
  updatePreview();
});

document.addEventListener("click", (event) => {
  if (!(event.target instanceof Element)) return;
  const button = event.target.closest<HTMLButtonElement>("#widget-preview button");
  if (!button) return;
  const { size, demoState } = button.dataset;
  if (button.id === "appearance") {
    setPreviewLight(!preview.light);
    return;
  }
  if (size === "small" || size === "medium") preview.size = size;
  else if (demoState === "normal" || demoState === "low" || demoState === "critical")
    preview.state = demoState;
  else return;
  updatePreview();
});
