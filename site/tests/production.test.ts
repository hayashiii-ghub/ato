import { createHash } from "node:crypto";
import { existsSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { expect, test } from "vite-plus/test";
import { translations } from "../src/i18n";
import { demoProviders, renderDemoRing } from "../src/widget";

const output = resolve(import.meta.dirname, "../.cloudflare/output/v1/workers/default/assets");
const text = (path: string) => readFileSync(path, "utf8");
const bytes = (path: string) => new Uint8Array(readFileSync(path));

test("matches the app's allowance layout and unavailable state", () => {
  expect(demoProviders.map((provider) => provider.name)).toEqual([
    "Codex",
    "Claude",
    "Grok",
    "Gemini",
  ]);
  const [codex, , grok] = demoProviders;
  const split = renderDemoRing(codex!, "normal", "en", true);
  expect(split.match(/class="ring-track"/g)).toHaveLength(2);
  expect(split).toContain('5h:</span><span class="ring-percent">76%');
  expect(split).toContain('W:</span><span class="ring-percent">64%');
  const empty = renderDemoRing(codex!, "missing", "ja", true);
  expect(empty.match(/class="ring-track"/g)).toHaveLength(2);
  expect(empty).toContain("取得できません");
  expect(empty).not.toMatch(/ring-value|ring-percent|—/);
  const exhausted = renderDemoRing(grok!, "low", "en", true);
  expect(exhausted.match(/class="ring-track"/g)).toHaveLength(1);
  expect(exhausted).toContain('W:</span><span class="ring-percent">0%');
  expect(exhausted).not.toMatch(/ring-value|5h:/);
});

test("provides both languages for every published translation hook", async () => {
  const html = text(resolve(output, "index.html"));
  const keys = [...html.matchAll(/data-i18n(?:-aria)?="([^"]+)"/g)].map((match) => match[1]!);
  expect(keys.length).toBeGreaterThan(0);
  for (const language of ["en", "ja"] as const) {
    for (const key of keys)
      expect(Object.hasOwn(translations[language], key), `${language}: ${key}`).toBe(true);
  }
});

test("publishes canonical and social links at the product domain", async () => {
  const html = text(resolve(output, "index.html"));
  expect(html).toContain('rel="canonical" href="https://ato.shigoto.dev"');
  expect(html).toContain('property="og:url" content="https://ato.shigoto.dev"');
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
  const hash = createHash("sha256").update(image).digest("hex").slice(0, 8);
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

test("declares one fixed favicon and keeps matching legacy paths", async () => {
  const html = text(resolve(output, "index.html"));
  const icons = [...html.matchAll(/<link\b[^>]*rel="icon"[^>]*>/g)].map(([link]) => ({
    href: link.match(/href="([^"]+)"/)?.[1],
    type: link.match(/type="([^"]+)"/)?.[1],
    sizes: link.match(/sizes="([^"]+)"/)?.[1],
    media: link.match(/media="([^"]+)"/)?.[1],
  }));
  expect(icons).toEqual([
    { href: "/assets/favicon-32.png", type: "image/png", sizes: "32x32", media: undefined },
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
  expect(bytes(resolve(output, "assets/favicon-32-dark.png"))).toEqual(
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

test("keeps native geometry inside a circular dark favicon background", async () => {
  const native = text(resolve(import.meta.dirname, "../../Assets/AppIcon.svg"));
  const favicon = text(resolve(output, "assets/favicon.svg"));
  const geometry = (svg: string) =>
    svg.match(
      /\b(?:viewBox|cx|cy|r|d|stroke-width|stroke-linecap|stroke-dasharray|transform)="[^"]*"/g,
    );
  const background = favicon.match(/<circle\b[^>]*id="background"[^>]*>/)?.[0] ?? "";
  const track = native.match(/<circle\b[^>]*id="track"[^>]*>/)?.[0] ?? "";
  const attribute = (shape: string, name: string) =>
    Number(shape.match(new RegExp(`\\b${name}="([^"]+)"`))?.[1]);
  const artwork = favicon.replace(/<circle\b[^>]*id="background"[^>]*(?:\/>|>\s*<\/circle>)/, "");
  expect(geometry(native)).not.toBeNull();
  expect(geometry(artwork)).toEqual(geometry(native));
  expect(favicon).not.toContain("@media");
  expect(favicon).not.toContain("<rect");
  expect(background).toContain('fill="#000"');
  expect(attribute(background, "cx")).toBe(attribute(track, "cx"));
  expect(attribute(background, "cy")).toBe(attribute(track, "cy"));
  expect(attribute(background, "r")).toBe(
    attribute(track, "r") + attribute(track, "stroke-width") / 2,
  );
  expect(favicon).toMatch(/<path\b[^>]*id="question"[^>]*fill="rgb\(255\.0+,255\.0+,255\.0+\)"/);
});
