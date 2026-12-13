import { siteCopy } from "../src/copy";
import { demoProviders, renderDemoRing } from "../src/widget";

document.querySelector("h1")!.textContent = siteCopy.en.heroTitle;
document.querySelector("[data-widget]")!.innerHTML = demoProviders
  .map((provider) => `<div class="slot">${renderDemoRing(provider, "low", "en", true)}</div>`)
  .join("");
