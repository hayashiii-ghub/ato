import { ringColors, ring, services, unit } from "../src/widget";
import { siteCopy } from "../src/copy";
const lang = new URLSearchParams(location.search).get("lang") === "ja" ? "ja" : "en";
document.documentElement.lang = lang;
document.querySelector("h1")!.textContent = siteCopy[lang].meta.cardTitle;
document.querySelector(".services")!.innerHTML =
  ringColors +
  services.map((s) => "<span " + unit(s, s.id === "codex") + ">" + ring(s) + "</span>").join("");
