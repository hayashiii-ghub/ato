import { bindTour } from "./tour";
import { bindLaunchGuide } from "./launch";
import { shorts } from "./copy";
import { bindLanguage, language } from "./language";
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

let shortIndex = 0;
function bindShort() {
  const offer = document.querySelector<HTMLElement>(".shortOffer")!;
  const links = Array.from(offer.querySelectorAll<HTMLAnchorElement>(".shortLink"));
  const dialog = document.querySelector<HTMLDialogElement>("#shortPlayer")!;
  const player = dialog.querySelector(".shortVideo")!;
  const external = dialog.querySelector<HTMLAnchorElement>(".shortBar a")!;
  const dots = offer.querySelectorAll(".shortDots i");

  function play() {
    // The posters stay local. Only a request to play should connect to YouTube.
    const frame = document.createElement("iframe");
    frame.title = shorts[shortIndex]![language];
    frame.allow = "autoplay; encrypted-media; picture-in-picture; fullscreen";
    frame.referrerPolicy = "strict-origin-when-cross-origin";
    frame.src = `https://www.youtube-nocookie.com/embed/${shorts[shortIndex]!.id}?playsinline=1&autoplay=1&rel=0`;
    player.replaceChildren(frame);
  }

  function select(step: number) {
    const focused = document.activeElement === links[shortIndex];
    shortIndex = (shortIndex + step + links.length) % links.length;
    const title = shorts[shortIndex]![language];
    links.forEach((link, i) => {
      link.dataset.layer = String((i - shortIndex + links.length) % links.length);
      link.inert = i !== shortIndex;
      dots[i]!.toggleAttribute("data-active", i === shortIndex);
    });
    external.href = links[shortIndex]!.href;
    dialog.setAttribute("aria-label", title);
    for (const surface of [offer, dialog]) {
      surface.querySelector(".shortStatus")!.textContent =
        `${shortIndex + 1} / ${links.length} · ${title}`;
    }
    if (focused) links[shortIndex]!.focus({ preventScroll: true });
    if (dialog.open) play();
  }

  select(0);
  for (const surface of [offer, dialog]) {
    surface.querySelectorAll<HTMLButtonElement>("[data-short-step]").forEach((button) => {
      button.addEventListener("click", () => select(Number(button.dataset.shortStep)));
    });
    surface.addEventListener("keydown", (event) => {
      if (event.altKey || event.metaKey || event.ctrlKey || event.shiftKey) return;
      if (event.key !== "ArrowLeft" && event.key !== "ArrowRight") return;
      event.preventDefault();
      select(event.key === "ArrowLeft" ? -1 : 1);
    });
    // Leave vertical scrolling, pinch zoom and YouTube's own player controls alone.
    let start: Touch | undefined;
    surface.addEventListener(
      "touchstart",
      (event) => {
        start = event.touches.length === 1 ? event.touches[0] : undefined;
      },
      { passive: true },
    );
    surface.addEventListener("touchcancel", () => {
      start = undefined;
    });
    surface.addEventListener(
      "touchend",
      (event) => {
        const end = event.changedTouches[0];
        if (!start || !end) return;
        const dx = end.clientX - start.clientX;
        const dy = end.clientY - start.clientY;
        start = undefined;
        // A short drag can still generate a click, even when it stops before the next card.
        if (Math.max(Math.abs(dx), Math.abs(dy)) < 10) return;
        if (event.cancelable) event.preventDefault();
        if (Math.abs(dx) >= 32 && Math.abs(dx) >= Math.abs(dy) * 1.5) select(dx < 0 ? 1 : -1);
      },
      { passive: false },
    );
  }

  offer.querySelector("[data-dismiss-short]")!.addEventListener("click", () => {
    document.body.setAttribute("data-short-dismissed", "");
    document.querySelector<HTMLElement>('.hero [data-launch="ai"]')?.focus({ preventScroll: true });
  });
  for (const link of links) {
    link.addEventListener("click", (event) => {
      if (!dialog.showModal || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey)
        return;
      event.preventDefault();
      link.focus({ preventScroll: true });
      dialog.showModal();
      play();
    });
  }
  dialog.addEventListener("click", (event) => {
    if (event.target === dialog) dialog.close();
  });
  dialog.addEventListener("close", () => {
    if (dialog.open) return;
    player.replaceChildren();
    links[shortIndex]!.focus({ preventScroll: true });
  });
}

addEventListener("pagehide", () => {
  document.querySelector<HTMLDialogElement>("#shortPlayer[open]")?.close();
});

const watch = bindTour(steps, show);
bindLaunchGuide();
bindLanguage(
  (next) => renderPage(next, preview),
  () => {
    watch();
    bindShort();
  },
);
