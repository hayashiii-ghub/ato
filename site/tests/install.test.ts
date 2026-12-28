import { expect, test } from "vite-plus/test";
import { siteCopy, installRelease, repositoryUrl } from "../src/copy.ts";
import { escapeHtml, renderPage } from "../src/render.ts";

for (const lang of ["en", "ja"] as const) {
  test(`the ${lang} cards preview the copied text and name the downloaded file`, () => {
    const html = renderPage(lang);
    const headers = html.match(/<span class="appIdentity">[\s\S]*?<\/span>\s*<\/span>/g);
    expect(headers).toHaveLength(2);
    for (const header of headers!) {
      expect(header).not.toContain("<img");
      expect(header).toContain(installRelease.tag);
    }
    expect(html).toContain(`<figcaption>${escapeHtml(siteCopy[lang].ai.excerpt)}</figcaption>`);
    const excerpt = siteCopy[lang].ai.prompt.split("\n\n")[0]!;
    expect(html).toContain(`<blockquote>${escapeHtml(excerpt)}</blockquote>`);
    const download = html.split('data-panel="download"')[1]!.split("</section>")[0]!;
    expect(download.match(/<li>/g)).toHaveLength(3);
    expect(download).toContain(`<b>${escapeHtml(installRelease.asset)}</b>`);
    expect(download).toContain("<b>Install &amp; Open</b>");
  });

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
