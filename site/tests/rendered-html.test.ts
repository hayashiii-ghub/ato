import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { resolve } from "node:path";
import { expect, test } from "vite-plus/test";
import { shorts, siteCopy } from "../src/copy.ts";
import { renderDocument } from "../src/document.ts";
import { escapeHtml, renderPage } from "../src/render.ts";
import { critical, renderWidget, services } from "../src/widget.ts";

const output = resolve(import.meta.dirname, "../.cloudflare/output/v1/workers/default/assets");
const text = (path: string) => readFileSync(path, "utf8");
const bytes = (path: string) => new Uint8Array(readFileSync(path));
const repo = "https://github.com/hayashiii-ghub/ato";
const strings = (value: unknown): string[] =>
  typeof value === "string" ? [value] : Object.values(value as object).flatMap(strings);

test("draws a ring for each AI: halves for five hours and the week, or one for the week", () => {
  expect(services.map(({ name }) => name)).toEqual(["Codex", "Claude", "Grok", "Gemini"]);
  const medium = renderWidget("medium");
  const units = medium.split("<li ").slice(1);
  expect(units).toHaveLength(4);
  for (const [i, { id, left }] of services.entries()) {
    const unit = units[i]!;
    const arcs = left.length;
    expect(unit.match(/class="track"/g)).toHaveLength(arcs);
    expect(unit.match(/class="glint /g)).toHaveLength(arcs);
    expect(unit.includes("0 0 0 93.04 59.15")).toBe(arcs === 2);
    expect(unit).toContain(`class="agentMark ${id}"`);
    // The styles draw both arcs and print the moving percentage from these.
    expect(unit).toContain(`style="--from:${left[0]};--week:${left[1] ?? 0}"`);
    const markers = [...unit.matchAll(/<small>(\w+)<\/small>/g)].map(([, marker]) => marker);
    expect(markers).toEqual(arcs === 2 ? ["5h", "W"] : ["W"]);
    if (arcs === 2) expect(unit).toContain(`<b>${left[1]}%</b>`);
  }
  // One AI at a time runs low; the small widget has no numbers.
  expect(medium.match(/class="unit low"/g)).toHaveLength(1);
  expect(renderWidget("medium", "grok").indexOf("unit low")).toBeGreaterThan(
    medium.indexOf("unit low"),
  );
  expect(renderWidget("small")).not.toMatch(/readout|%/);
});

for (const language of ["en", "ja"] as const) {
  test(`renders the ${language} page with all of its copy without JavaScript`, () => {
    const { meta, ...shown } = siteCopy[language];
    const html = renderPage(language);
    const document = renderDocument(html, { scripts: [], styles: [] }, language);
    expect(document).toContain(`<html lang="${language}">`);
    expect(document).toContain(
      `<meta name="description" content="${escapeHtml(meta.description)}">`,
    );
    const words = html.replace(/<\/?(?:kbd|bdi|wbr|span)\b[^>]*>/g, "");
    for (const phrase of strings(shown))
      expect(words).toContain(escapeHtml(phrase.replaceAll("|", "")));
    // The bars that mark line breaks in the copy never reach the page.
    expect(html).not.toContain("|");
    expect(html).toMatch(/id="top"[^>]*>\s*<p class="heroLead">.+?<\/p>\s*<h1\b/);
    expect(html.match(/<h1\b/g)).toHaveLength(1);
    expect(html).toContain(
      `aria-pressed="true" data-action="language" data-language="${language}"`,
    );
  });

  test(`keeps the ${language} page to media, language, download and install controls`, () => {
    const html = renderPage(language);
    expect(html).not.toMatch(
      /<button\b(?![^>]*(?:data-action="language"|type="submit"|data-guide-|data-request=|data-dismiss-short\b|data-short-step=))/,
    );
    // The header and the hero are the only ways in.
    expect(html.split(`${repo}/releases/latest/download/ato-macos.dmg`)).toHaveLength(3);
    const footer = html.slice(html.indexOf("<footer"), html.indexOf("</footer>"));
    const { guide, licenses } = siteCopy[language];
    expect(
      Array.from(footer.matchAll(/<a href="([^"]+)">([^<]+)<\/a>/g), (match) => match.slice(1)),
    ).toEqual([
      [`${repo}#install-and-use`, guide],
      [repo, "GitHub"],
      ["/assets/THIRD_PARTY_NOTICES.md", licenses],
    ]);
    for (const [, target] of html.matchAll(/href="#([^"]+)"/g))
      expect(html.split(`id="${target}"`), target).toHaveLength(2);
  });

  test(`offers the ${language} Shorts newest first without loading YouTube before a click`, () => {
    const html = renderPage(language);
    const ids = ["DBI2l-1Tu0k", "7bWweeR2SNo"];
    assert.deepEqual(
      shorts.map((video) => video.id),
      ids,
    );
    assert.deepEqual(
      Array.from(
        html.matchAll(
          /class="shortLink" href="https:\/\/www.youtube.com\/shorts\/([\w-]+)" aria-haspopup="dialog" aria-controls="shortPlayer" data-layer="(\d+)"/g,
        ),
        (match) => match.slice(1),
      ),
      ids.map((id, i) => [id, String(i)]),
    );
    for (const video of shorts) {
      assert.ok(html.includes(`url('${video.poster}')`));
      assert.ok(html.includes(escapeHtml(video[language])));
      assert.ok(existsSync(resolve(output, `.${video.poster}`)));
    }
    assert.equal(html.match(/<dialog id="shortPlayer"/g)?.length, 1);
    assert.ok(
      html.includes(
        `href="https://www.youtube.com/shorts/${ids[0]}" target="_blank" rel="noopener noreferrer"`,
      ),
    );
    for (const step of [-1, 1]) {
      assert.equal(html.split(`data-short-step="${step}"`).length - 1, 2);
    }
    assert.doesNotMatch(html, /<iframe\b|src="https:\/\/(?:i\.ytimg|www\.youtube)/);
    assert.equal(html.match(/data-dismiss-short/g)?.length, 1);
    assert.equal(html.match(/class="shortOffer"/g)?.length, 1);
    assert.ok(html.includes(`data-dismiss-short aria-label="${siteCopy[language].short.dismiss}"`));
  });

  test(`tells one ${language} task on a Mac screen that plays by itself`, () => {
    const { usage, message } = siteCopy[language];
    const html = renderPage(language);
    const start = html.indexOf('<section class="tour"');
    const tour = html.slice(start, html.indexOf("</section>", start)).replace(/>\n\s*</g, "><");
    // No step is set until the script runs, so without it the stage shows how the story ends.
    expect(tour.startsWith('<section class="tour" aria-labelledby="usage-title">')).toBe(true);
    // Screen readers get the story in words; the screen itself shows it without them.
    const told = usage.steps.map((step) => `<li>${escapeHtml(step)}</li>`).join("");
    expect(tour).toContain(`<ol class="sr" role="list">${told}</ol>`);
    expect(tour).toContain('<div class="desk" aria-hidden="true">');
    expect(tour).toContain(renderWidget("medium") + renderWidget("small"));
    // The AIs take turns in the menu bar, in the chat and in the alert; until then only the first
    // one shows. The alert is worded as the app words it.
    const names = [...tour.matchAll(/<b data-agent( hidden)?>(.*?)<\/b>/g)].map(
      ([, hidden, name]) => [name!.replace(/<[^>]+>/g, ""), Boolean(hidden)],
    );
    const turns = (name: (service: (typeof services)[number]) => string) =>
      services.map((service, i) => [name(service), i > 0]);
    expect(names).toEqual([
      ...turns(({ app }) => app),
      ...turns(({ app }) => app),
      ...turns(
        ({ label, left, resets }) =>
          `${label} / ${left.length > 1 ? "5h" : "Week"} · ${critical}% remaining, reset in ${resets[0]}.`,
      ),
    ]);
    expect(tour).toContain(`style="--remaining:${critical}"`);
    expect(html).toContain(`<b>${critical}% message</b>`);
    // The message is one the app would take.
    expect(message.sample.length).toBeLessThanOrEqual(60);
    expect(tour).toContain(`<p>${escapeHtml(message.sample)}</p></div><p class="typing">`);
  });

  test(`keeps four ${language} feature tiles with only the phone in the last one`, () => {
    const html = renderPage(language);
    const tiles = html.split('<li class="tile">').slice(1);
    expect(tiles).toHaveLength(4);
    const phone = tiles[3]!.split("</section>")[0]!;
    expect(phone).toContain('src="/assets/phone.webp"');
    expect(phone).not.toContain('class="widget ');
    expect(phone).toContain("Tailscale");
    expect(phone.match(/09:41/g)).toHaveLength(1);
    expect(phone).toContain("Last reading 09:41");
    expect(phone).toContain("<strong>Grok</strong><span></span>");
    for (const { name } of services) expect(phone).toContain(name);
  });
}

test("ships the English page in the initial HTML", () => {
  const html = text(resolve(output, "index.html"));
  expect(html).toContain('<html lang="en">');
  expect(html).toContain('<meta name="color-scheme" content="light dark">');
  for (const mode of ["light", "dark"])
    expect(html).toContain(`name="theme-color" media="(prefers-color-scheme: ${mode})"`);
  // The space stays between the two parts, so a narrow screen can break the title there.
  expect(html).toContain(
    '<h1 id="ato-title"><span>Your AI knows</span> <span>what’s left, too.</span></h1>',
  );
  // Every ring refers to the same four colors.
  for (const id of ["normal", "low", "critical", "glint"])
    expect(html.split(`<linearGradient id="${id}"`)).toHaveLength(2);
  expect(html).toContain(escapeHtml(siteCopy.en.meta.description));
});

test("draws the brand and the AIs with the app's own files", () => {
  const app = resolve(import.meta.dirname, "../..");
  const same = (site: string, file: string) =>
    expect(bytes(resolve(output, "assets", site)), site).toEqual(bytes(resolve(app, file)));
  same("ato-mark.svg", "Assets/SettingsWordmark.svg");
  for (const mark of ["codex", "claude", "grokBot", "gemini"])
    same(`${mark}.svg`, `Sources/AtoCore/Resources/${mark}.svg`);
});

test("publishes canonical and social links at the product domain", async () => {
  const html = text(resolve(output, "index.html"));
  expect(html).toContain('rel="canonical" href="https://ato.shigoto.dev/"');
  expect(html).toContain('property="og:url" content="https://ato.shigoto.dev/"');
  expect(html).not.toContain("hayashiii-gpt.chatgpt.site");
  expect(html).toContain(
    "https://github.com/hayashiii-ghub/ato/releases/latest/download/ato-macos.dmg",
  );
  expect(text(resolve(output, "sitemap.xml"))).toContain("https://ato.shigoto.dev/");

  const metadata = (name: string) =>
    html.match(new RegExp(`<meta\\b[^>]*(?:property|name)="${name}"[^>]*content="([^"]+)"`))?.[1];
  const image = bytes(resolve(output, "assets/ato-og.png"));
  expect(Array.from(image.slice(0, 8))).toEqual([137, 80, 78, 71, 13, 10, 26, 10]);
  const png = new DataView(image.buffer, image.byteOffset, image.byteLength);
  const width = png.getUint32(16, false);
  const height = png.getUint32(20, false);
  expect([width, height]).toEqual([1200, 630]);
  expect(metadata("og:image:width")).toBe(String(width));
  expect(metadata("og:image:height")).toBe(String(height));
  expect(metadata("og:image:type")).toBe("image/png");
  const hash = createHash("sha256").update(image).digest("hex").slice(0, 12);
  expect(metadata("og:image")).toBe(`https://ato.shigoto.dev/assets/ato-og.png?v=${hash}`);
  expect(metadata("twitter:image")).toBe(metadata("og:image"));
  for (const { meta } of Object.values(siteCopy)) expect(meta.imageAlt).toContain(meta.cardTitle);
});

test("ships the Short poster and every local HTML asset in the static output", async () => {
  const poster = bytes(resolve(output, "assets/hayayuki.jpg"));
  expect(Array.from(poster.slice(0, 3))).toEqual([0xff, 0xd8, 0xff]);
  const html = text(resolve(output, "index.html"));
  for (const match of html.matchAll(/(?:src|srcset|href)="([^"#]+)"/g)) {
    const value = match[1]!;
    const url = new URL(value, "https://ato.shigoto.dev");
    if (url.origin !== "https://ato.shigoto.dev" || url.pathname === "/") continue;
    expect(existsSync(resolve(output, `.${url.pathname}`)), value).toBe(true);
  }
});

test("versions the transparent light and dark icons and keeps legacy paths", () => {
  const html = text(resolve(output, "index.html"));
  const iconURL = (name: string) => {
    const asset = `assets/${name}`;
    const hash = createHash("sha256")
      .update(bytes(resolve(output, asset)))
      .digest("hex");
    return `/${asset}?v=${hash.slice(0, 12)}`;
  };
  const links = [...html.matchAll(/<link rel="icon" [^>]*>/g)].map(([tag]) => tag);
  expect(links).toEqual([
    `<link rel="icon" href="${iconURL("favicon-32.png")}" type="image/png" sizes="32x32" media="(prefers-color-scheme: light)">`,
    `<link rel="icon" href="${iconURL("favicon-32-dark.png")}" type="image/png" sizes="32x32" media="(prefers-color-scheme: dark)">`,
    `<link rel="icon" href="${iconURL("favicon.svg")}" type="image/svg+xml">`,
  ]);
  for (const asset of [
    "favicon.ico",
    "assets/favicon.svg",
    "assets/favicon-32.png",
    "assets/favicon-32-dark.png",
    "assets/AppIcon.png",
    "assets/AppIcon-dark.png",
    "assets/apple-touch-icon.png",
  ]) {
    expect(existsSync(resolve(output, asset)), asset).toBe(true);
  }
  expect(bytes(resolve(output, "assets/favicon-32-dark.png"))).not.toEqual(
    bytes(resolve(output, "assets/favicon-32.png")),
  );
  const ico = bytes(resolve(output, "favicon.ico"));
  const directory = new DataView(ico.buffer, ico.byteOffset, ico.byteLength);
  expect(directory.getUint16(0, true)).toBe(0);
  expect(directory.getUint16(2, true)).toBe(1);
  expect(directory.getUint16(4, true)).toBe(3);
  for (const [index, size] of [16, 32, 48].entries()) {
    const entry = 6 + index * 16;
    expect([ico[entry], ico[entry + 1]]).toEqual([size, size]);
    const length = directory.getUint32(entry + 8, true);
    const offset = directory.getUint32(entry + 12, true);
    expect(offset + length).toBeLessThanOrEqual(ico.length);
    if (size === 32)
      expect(ico.slice(offset, offset + length)).toEqual(
        bytes(resolve(output, "assets/favicon-32.png")),
      );
  }
});

test("uses the Icon Composer ring and question mark without a background tile", () => {
  const native = (name: string) =>
    text(resolve(import.meta.dirname, "../../Assets/AppIcon.icon/Assets", name));
  const favicon = text(resolve(output, "assets/favicon.svg"));
  const geometry = (svg: string) =>
    [...svg.matchAll(/\b(?:cx|cy|r|d|stroke-width|stroke-dasharray|transform)="[^"]+"/g)].map(
      ([attribute]) => attribute,
    );
  expect(favicon).not.toMatch(/<rect\b|#tile|#edge/);
  expect(favicon).toContain("@media (prefers-color-scheme: dark)");
  expect(favicon).toContain('stroke="url(#green)"');
  for (const mode of ["light", "dark"]) {
    const ring = native("ring-" + mode + ".svg");
    const mark = native("mark-" + mode + ".svg");
    const header = text(resolve(output, `assets/header-${mode}.svg`));
    expect(header).not.toMatch(/<rect\b|@media/);
    expect(geometry(header)).toEqual([...geometry(ring), ...geometry(mark)]);
    expect(header.match(/<path\b[^>]*fill="(#[\da-f]{6})"/i)?.[1]).toBe(
      mode === "dark" ? "#f6f7f9" : "#16171c",
    );
    expect(geometry(favicon)).toEqual([...geometry(ring), ...geometry(mark)]);
    for (const [color] of (ring + mark).matchAll(/#[\da-f]{6}/gi)) expect(favicon).toContain(color);
  }
});

test("publishes only referenced site assets and required app files", () => {
  const assets = output;
  const folder = "assets";
  const jsAndCSS = readdirSync(`${assets}/assets`)
    .filter((file) => /\.(?:css|js)$/.test(file))
    .map((file) => readFileSync(`${assets}/assets/${file}`, "utf8"))
    .join("\n");
  const rendered = readFileSync(`${assets}/index.html`, "utf8") + "\n" + jsAndCSS;
  const appFiles = new Set(["LICENSE.txt", "AppIcon.png", "AppIcon-dark.png"]);
  for (const file of readdirSync(`${import.meta.dirname}/../public/${folder}`)) {
    if (appFiles.has(file)) continue;
    expect(rendered, file).toContain(file);
  }
});

test("uses the transparent header mark, a two-part title and named download actions", () => {
  for (const language of ["ja", "en"] as const) {
    const html = renderPage(language);
    const header = html.split("<header")[1]!.split("</header>")[0]!;
    const hero = html.split('<section class="hero"')[1]!.split("</section>")[0]!;
    assert.ok(header.includes('<a class="brand" href="#top">'));
    assert.ok(
      header.includes(
        '<source srcset="/assets/header-dark.svg" media="(prefers-color-scheme: dark)">',
      ),
    );
    assert.ok(
      header.includes(
        `<img src="/assets/header-light.svg" alt="${escapeHtml(siteCopy[language].home)}"`,
      ),
    );
    assert.doesNotMatch(header, /-icon(?:-dark)?\.webp/);
    assert.equal(hero.match(/<h1.*?<\/h1>/)?.[0].match(/<span>/g)?.length, 2);
    assert.doesNotMatch(hero, /<picture|<img/);
    for (const section of [header, hero]) {
      const download = section.split('data-launch="download"')[1]!.split("</a>")[0]!;
      assert.ok(download.includes(language === "ja" ? "ato?をダウンロード" : "Download ato?"));
    }
  }
});

test("opens first-launch help from the last safety row", () => {
  for (const language of ["ja", "en"] as const) {
    const html = renderPage(language);
    const group = html.split('<ul class="group"')[1]!.split("</ul>")[0]!;
    const rows = group.split("<li").slice(1);
    assert.equal(rows.length, 4);
    const path = language === "ja" ? "/ja-jp/102445" : "/102445";
    assert.ok(
      rows[3]!.includes(
        `href="https://support.apple.com${path}" data-launch="guide" aria-haspopup="dialog"`,
      ),
    );
    assert.ok(rows[3]!.includes(escapeHtml(siteCopy[language].unblock)));
    assert.ok(rows[3]!.includes(escapeHtml(siteCopy[language].finePrint).replaceAll("|", "<wbr>")));
    assert.doesNotMatch(html.split("<footer")[1]!.split("</footer>")[0]!, /data-launch="guide"/);
  }
});

test("keeps the language between apps and links the current app back to the top", () => {
  for (const preview of [true, false]) {
    const suffix = preview ? "-site-preview.hayashigoto.workers.dev" : ".shigoto.dev";
    for (const language of ["ja", "en"] as const) {
      const html = renderPage(language, preview);
      const footer = html.slice(html.indexOf("<footer"), html.indexOf("</footer>"));
      const links = footer.slice(footer.indexOf('<nav class="related"'), footer.indexOf("</nav>"));
      assert.deepEqual(
        [...links.matchAll(/<a href="([^"]+)"/g)].map((m) => m[1]),
        ["cc", "ato", "nee"].map((id) =>
          id === "ato" ? "#top" : `https://${id}${suffix}/?lang=${language}`,
        ),
      );
      assert.match(links, /<a href="#top" aria-current="page">/);
      assert.equal(links.match(/<picture>/g)?.length, 3);
      assert.doesNotMatch(footer, /class="brand/);
    }
  }
});

test("serves the Japanese description and card without running client scripts", () => {
  const html = readFileSync(resolve(output, "ja/index.html"), "utf8");
  const png = readFileSync(resolve(output, "assets/ato-og-ja.png"));
  assert.deepEqual([png.readUInt32BE(16), png.readUInt32BE(20)], [1200, 630]);
  const hash = createHash("sha256").update(png).digest("hex").slice(0, 12);
  const image = `https://ato.shigoto.dev/assets/ato-og-ja.png?v=${hash}`;
  assert.ok(html.includes('<html lang="ja">'));
  assert.ok(html.includes('property="og:url" content="https://ato.shigoto.dev/?lang=ja"'));
  for (const key of ['property="og', 'name="twitter']) {
    assert.ok(html.includes(`${key}:image" content="${image}"`));
    assert.ok(
      html.includes(`${key}:description" content="${escapeHtml(siteCopy.ja.meta.description)}"`),
    );
    assert.ok(
      html.includes(`${key}:image:alt" content="${escapeHtml(siteCopy.ja.meta.imageAlt)}"`),
    );
  }
});

test("connects both published languages and identifies the app in search results", () => {
  const home = "https://ato.shigoto.dev/";
  const links = { en: home, ja: home + "?lang=ja", "x-default": home };
  const sitemap = readFileSync(resolve(output, "sitemap.xml"), "utf8");
  assert.deepEqual(
    [...sitemap.matchAll(/<loc>(.*?)<\/loc>/g)].map((m) => m[1]),
    [home, links.ja],
  );
  for (const lang of ["en", "ja"] as const) {
    const html = readFileSync(
      resolve(output, lang === "en" ? "index.html" : "ja/index.html"),
      "utf8",
    );
    const copy = siteCopy[lang];
    assert.ok(html.includes(`<title>${escapeHtml(copy.meta.title)}</title>`));
    assert.ok(copy.meta.title.includes("Mac") || copy.meta.title.includes("Finder"));
    assert.ok(copy.meta.title.startsWith("ato?"));
    assert.ok(html.includes(`<link rel="canonical" href="${links[lang]}">`));
    for (const [locale, href] of Object.entries(links)) {
      assert.ok(html.includes(`<link rel="alternate" hreflang="${locale}" href="${href}">`));
    }
    const schema = html.match(/<script type="application\/ld\+json">(.+?)<\/script>/s);
    assert.ok(schema);
    assert.deepEqual(JSON.parse(schema[1]!), {
      "@context": "https://schema.org",
      "@type": "WebSite",
      name: "ato?",
      url: home,
    });
    assert.ok(
      copy.requirement.startsWith(lang === "ja" ? "無料 · macOS 26以降" : "Free · macOS 26+"),
    );
  }
});

test("keeps transparent browser icons separate from both opaque Home Screen icons", () => {
  const read = (path: string) => readFileSync(resolve(output, path));
  const asset = (file: string) => read("assets/" + file);
  const version = (file: string) =>
    createHash("sha256").update(asset(file)).digest("hex").slice(0, 12);
  const tab = asset("favicon-32.png");
  assert.deepEqual([tab.readUInt32BE(16), tab.readUInt32BE(20), tab[25]], [32, 32, 6]);
  const light = "apple-touch-icon.png";
  const dark = "apple-touch-icon-dark.png";
  for (const file of [light, dark]) {
    const png = asset(file);
    assert.deepEqual([png.readUInt32BE(16), png.readUInt32BE(20), png[25]], [180, 180, 2]);
  }
  assert.notEqual(version(light), version(dark));
  for (const path of ["index.html", "ja/index.html"]) {
    const html = read(path).toString();
    assert.ok(
      html.includes(`rel="icon" href="/assets/favicon-32.png?v=${version("favicon-32.png")}"`),
    );
    const links = html.match(/<link rel="apple-touch-icon"[^>]*>/g);
    assert.equal(links?.length, 1);
    assert.ok(links?.[0]?.includes(`href="/assets/${light}?v=${version(light)}"`));
    assert.ok(links?.[0]?.includes(`data-dark-href="/assets/${dark}?v=${version(dark)}"`));
  }
});
