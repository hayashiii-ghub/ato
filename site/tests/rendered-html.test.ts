import { createHash } from "node:crypto";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { resolve } from "node:path";
import { expect, test } from "vite-plus/test";
import { siteCopy } from "../src/copy.ts";
import { escapeHtml, renderPage } from "../src/render.ts";
import { renderDocument } from "../src/document.ts";
import { codexRemaining, demoProviders, renderDemoRing } from "../src/widget";

const output = resolve(import.meta.dirname, "../.cloudflare/output/v1/workers/default/assets");
const text = (path: string) => readFileSync(path, "utf8");
const bytes = (path: string) => new Uint8Array(readFileSync(path));

test("changes the Codex five-hour allowance without changing the other readings", () => {
  expect(demoProviders.map((provider) => provider.name)).toEqual([
    "Codex",
    "Claude",
    "Grok",
    "Gemini",
  ]);
  const [codex, , grok] = demoProviders;
  const split = renderDemoRing(codex!, "normal", "en", true);
  expect(split.match(/class="ring-track"/g)).toHaveLength(2);
  expect(split.match(/class="ring-glint"/g)).toHaveLength(2);
  expect(split).toContain("0 0 0 93.04 59.15");
  expect(split).toContain('5h</span><span class="ring-percent">76%');
  expect(split).toContain('W</span><span class="ring-percent">64%');
  const low = renderDemoRing(codex!, "low", "ja", true);
  expect(low).toContain('class="ring-percent is-low">18%');
  expect(low).toContain('W</span><span class="ring-percent">64%');
  const critical = renderDemoRing(codex!, "critical", "ja", true);
  expect(critical).toContain('class="ring-percent is-critical">9%');
  expect(critical).toContain("5時間枠 残り9%");
  expect(critical).toContain('W</span><span class="ring-percent">64%');
  expect(renderDemoRing(codex!, "critical", "en")).not.toContain("ring-readout");
  const weekly = renderDemoRing(grok!, "normal", "en", true);
  expect(weekly).toContain("weekly-only");
  expect(weekly.match(/class="ring-track"/g)).toHaveLength(1);
  for (const provider of demoProviders.slice(1)) {
    for (const stage of ["low", "critical"] as const)
      expect(renderDemoRing(provider, stage, "en", true)).toBe(
        renderDemoRing(provider, "normal", "en", true),
      );
  }
});

for (const language of ["en", "ja"] as const) {
  test(`renders the ${language} page including all demo content without JavaScript`, () => {
    const copy = siteCopy[language];
    const html = renderPage(language);
    const document = renderDocument(html, { scripts: [], styles: [] }, language);
    expect(document).toContain(`<html lang="${language}">`);
    expect(document).toContain(
      `<meta name="description" content="${escapeHtml(copy.meta.description)}">`,
    );
    for (const phrase of [
      copy.heroTitle,
      ...copy.heroLead,
      copy.low,
      copy.toolsNote,
      copy.installNote,
      copy.guideLabel,
      copy.footerNotices,
    ])
      expect(html).toContain(escapeHtml(phrase));
    expect(html.match(/class="ring-unit"/g)).toHaveLength(4);
    for (const state of ["normal", "low", "critical"] as const) {
      const result = renderPage(language, {
        state,
        providers: [...demoProviders].reverse(),
        size: "small",
        light: true,
      });
      expect(result).toContain(escapeHtml(copy[state]));
      expect(result).toContain('data-widget="small"');
      expect(result).toContain("preview-light");
      expect(result).toContain("<option selected>Gemini</option>");
      expect(result).not.toContain('class="ring-readout');
    }
  });
}
test("ships the English widget and sample values in the initial HTML", () => {
  const html = text(resolve(output, "index.html"));
  expect(html).toContain('<html lang="en">');
  expect(html).toContain('<meta name="color-scheme" content="light dark">');
  for (const mode of ["light", "dark"])
    expect(html).toContain(`name="theme-color" media="(prefers-color-scheme: ${mode})"`);
  expect(html.match(/class="ring-unit"/g)).toHaveLength(4);
  expect(html.match(/class="ring-percent\b/g)).toHaveLength(7);
  expect(html).toContain('class="ring-percent is-low">18%');
  for (const id of ["normal", "low", "critical", "glint"]) {
    expect(html.split(`<linearGradient id="${id}"`)).toHaveLength(2);
  }
  expect(html).toContain(siteCopy.en.low);
  expect(html).toContain(siteCopy.en.meta.description);
});

test("publishes canonical and social links at the product domain", async () => {
  const html = text(resolve(output, "index.html"));
  expect(html).toContain('rel="canonical" href="https://ato.shigoto.dev/"');
  expect(html).toContain('property="og:url" content="https://ato.shigoto.dev/"');
  expect(html).not.toContain("hayashiii-gpt.chatgpt.site");
  expect(html).toContain(
    "https://github.com/hayashiii-ghub/ato/releases/latest/download/usage-rings-macos.dmg",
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
});

test("ships every local HTML asset in the static output", async () => {
  const html = text(resolve(output, "index.html"));
  for (const match of html.matchAll(/(?:src|href)="([^"#]+)"/g)) {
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
    `<link rel="icon" href="${iconURL("favicon-32.png")}" type="image/png" sizes="32x32">`,
    `<link rel="icon" href="${iconURL("favicon-32-dark.png")}" type="image/png" sizes="32x32" media="(prefers-color-scheme: dark)">`,
    `<link rel="icon" href="${iconURL("favicon.svg")}" type="image/svg+xml">`,
  ]);
  expect(html).toContain(`rel="apple-touch-icon" href="${iconURL("apple-touch-icon.png")}"`);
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
    expect(geometry(favicon)).toEqual([...geometry(ring), ...geometry(mark)]);
    for (const [color] of (ring + mark).matchAll(/#[\da-f]{6}/gi)) expect(favicon).toContain(color);
  }
});

test("lets visitors switch one widget between small and medium", () => {
  const html = text(resolve(output, "index.html"));
  expect(html.match(/data-widget="/g)).toHaveLength(1);
  expect(html).toContain('data-widget="medium"');
  expect([...html.matchAll(/data-size="([^"]+)"/g)].map(([, size]) => size)).toEqual([
    "small",
    "medium",
  ]);
  expect(html).not.toMatch(/widget-size|value="both"|両方のサイズ/);
  for (const [state, percent] of Object.entries(codexRemaining)) {
    expect(html).toMatch(new RegExp(`data-demo-state="${state}"[^>]*>\\s*${percent}%`));
  }
});

test("describes AI integration without repeating the settings screen", () => {
  const html = text(resolve(output, "index.html"));
  expect(html).toContain(
    'class="button" data-download="dmg" href="https://github.com/hayashiii-ghub/ato/releases/latest/download/usage-rings-macos.dmg"',
  );
  expect(html).toContain("hayashiii-ghub/ato#install-and-use");
  expect(html).not.toContain("ai-tools-setup");
  for (const language of ["ja", "en"] as const) {
    const copy = siteCopy[language];
    const html = renderPage(language);
    const setup = html.slice(html.indexOf('<section id="install"'), html.indexOf("</main>"));
    expect(setup.match(/<li\b/g)).toHaveLength(2);
    expect(setup).toContain(escapeHtml(copy.toolsTitle));
    expect(setup).not.toMatch(
      /<a\b|<button\b|Usage monitoring|Notifications|AI Tools|Set up|Enable/i,
    );
    expect(copy.toolsNote).toMatch(/reset|リセット時刻/);
    expect(copy.toolsNote).toContain("AI");
    expect(copy.heroLead[1]).toMatch(/20%.*10%/);
    for (const state of ["normal", "low", "critical"] as const) {
      expect(copy[state]).toContain("Codex");
      expect(copy[state]).toContain(`${codexRemaining[state]}%`);
      if (state !== "normal") expect(copy[state]).toMatch(/reset in|リセットまで/);
    }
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
