import { bindTour } from "./tour";
import { bindLaunchGuide } from "./launch";
import { bindLanguage } from "./language";
import { renderPage } from "./render";
import { services } from "./widget";
import "./styles/global.css";
import "./styles/preview.css";
import "./styles/ato.css";
import "./styles/launch.css";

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
  // The AI at work uses up its own ring.
  tour.querySelectorAll(".unit").forEach((unit, i) => {
    unit.classList.toggle("low", step > 0 && i === turn);
  });
}

bindLaunchGuide();
bindLanguage((language) => renderPage(language, preview), bindTour(steps, show));
