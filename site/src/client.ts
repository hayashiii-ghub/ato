import { bindTour } from "./tour";
import { bindLaunchGuide } from "./launch";
import { shortId } from "./copy";
import { bindLanguage } from "./language";
import { renderPage } from "./render";
import { services } from "./widget";
import "./styles/global.css";
import "./styles/preview.css";
import "./styles/ato.css";
import "./styles/launch.css";
import "./styles/short.css";

// Keep a single Home Screen icon for clients that ignore media on apple-touch-icon links.
const touchIcon = document.querySelector<HTMLLinkElement>('link[rel="apple-touch-icon"]');
if (touchIcon && touchIcon.dataset.darkHref) {
  const light = touchIcon.href;
  const dark = touchIcon.dataset.darkHref;
  const appearance = matchMedia("(prefers-color-scheme: dark)");
  const updateIcon = () => {
    touchIcon.href = appearance.matches ? dark : light;
  };
  updateIcon();
  appearance.addEventListener("change", updateIcon);
}

const preview = document.querySelector(".related[data-preview]") !== null;
const steps = [1600, 2800, 3200, 5000];
const end = steps.length - 1;
function show(step: number, round: number) {
  const tour = document.querySelector<HTMLElement>(".tour")!;
  const turn = round % services.length;
  if (step === end) delete tour.dataset.step;
  else tour.dataset.step = String(step);
  tour.querySelectorAll<HTMLElement>("[data-agent]").forEach((name, i) => {
    name.hidden = i % services.length !== turn;
  });
  // Both widget sizes repeat the same service order.
  tour.querySelectorAll(".unit").forEach((unit, i) => {
    unit.classList.toggle("low", step > 0 && i % services.length === turn);
  });
}

function bindShort() {
  const link = document.querySelector<HTMLAnchorElement>(".shortLink")!;
  const dialog = document.querySelector<HTMLDialogElement>("#shortPlayer")!;
  const player = dialog.querySelector(".shortVideo")!;
  document.querySelector("[data-dismiss-short]")!.addEventListener("click", () => {
    document.body.setAttribute("data-short-dismissed", "");
    document.querySelector<HTMLElement>('.hero [data-launch="ai"]')?.focus({ preventScroll: true });
  });
  link.addEventListener("click", (event) => {
    if (!dialog.showModal || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey)
      return;
    event.preventDefault();
    link.focus({ preventScroll: true });
    dialog.showModal();
    // The poster stays local. Only a request to play should connect to YouTube.
    const frame = document.createElement("iframe");
    frame.title = dialog.getAttribute("aria-label")!;
    frame.allow = "autoplay; encrypted-media; picture-in-picture; fullscreen";
    frame.referrerPolicy = "strict-origin-when-cross-origin";
    frame.src = `https://www.youtube-nocookie.com/embed/${shortId}?playsinline=1&autoplay=1&rel=0`;
    player.replaceChildren(frame);
  });
  dialog.addEventListener("click", (event) => {
    if (event.target === dialog) dialog.close();
  });
  dialog.addEventListener("close", () => {
    if (!dialog.open) player.replaceChildren();
  });
}

addEventListener("pagehide", () => {
  document.querySelector<HTMLDialogElement>("#shortPlayer[open]")?.close();
});

const watch = bindTour(steps, show);
bindLaunchGuide();
bindLanguage(
  (language) => renderPage(language, preview),
  () => {
    watch();
    bindShort();
  },
);
