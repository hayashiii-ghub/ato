import { expect, test } from "vite-plus/test";
import { siteCopy, installRelease, repositoryUrl } from "../src/copy.ts";
import { escapeHtml, renderPage } from "../src/render.ts";

for (const lang of ["en", "ja"] as const) {
  test(`the ${lang} request identifies the exact artifact and separates review from installation`, () => {
    const html = renderPage(lang);
    const prompt = siteCopy[lang].ai.prompt;
    const { tag, asset, hash, commit } = installRelease;
    expect(hash).toMatch(/^[0-9a-f]{64}$/);
    expect(commit).toMatch(/^[0-9a-f]{40}$/);
    for (const item of [
      repositoryUrl + "/tree/" + commit,
      repositoryUrl + "/releases/tag/" + tag,
      asset,
      "SHA-256 " + hash,
    ])
      expect(prompt).toContain(item);
    expect(prompt).toContain(lang === "ja" ? "明示的に了承" : "explicit approval");
    expect(prompt).toContain(lang === "ja" ? "隔離属性" : "quarantine");
    expect(html).toContain(escapeHtml(prompt) + "</textarea>");
    expect(html.match(/data-launch="ai"/g)).toHaveLength(1);
    expect(html).toContain('data-request="copy"');
    expect(html).toContain('data-in="manual"');
    expect(html).toContain('data-panel="download"');
    expect(html).toContain('data-panel="trust"');
    expect(html).toContain('data-panel="stop"');
    expect(html).toContain("data-guide-stop");
    expect(html.match(/data-launch="download"/g)).toHaveLength(2);
  });
}
