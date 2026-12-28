import { ringColors, ring, services, unit } from "../src/widget";
import { siteCopy } from "../src/copy";
const lang = new URLSearchParams(location.search).get("lang") === "ja" ? "ja" : "en";
document.documentElement.lang = lang;
document.querySelector("h1")!.textContent = siteCopy[lang].meta.cardTitle;
const example = document.querySelector(".example")!;
example.insertAdjacentHTML("afterbegin", ringColors);
const groups = example.querySelectorAll(".services");
services.forEach((service, index) => {
  const group = groups[index < 2 ? 0 : 1]!;
  group.insertAdjacentHTML(
    "beforeend",
    "<span " + unit(service, service.id === "codex") + ">" + ring(service) + "</span>",
  );
});
