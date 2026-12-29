import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { join } from "node:path";
import { siteCopy, type SiteLanguage } from "./copy.ts";
import { escapeHtml, renderPage } from "./render.ts";

const siteName = "ato?";
const siteURL = "https://ato.shigoto.dev";
// 画像を差し替えたときに SNS やブラウザが古い表示を使い続けないよう、中身のハッシュを URL に付ける。
function versionedPath(publicDirectory: string, path: string): string {
  const hash = createHash("sha256")
    .update(readFileSync(join(publicDirectory, path)))
    .digest("hex")
    .slice(0, 12);
  return `/${path}?v=${hash}`;
}

type Assets = { scripts: string[]; styles: string[] };

export function renderDocument(
  body: string,
  assets: Assets,
  language: SiteLanguage = "en",
  images = { en: `${siteURL}/assets/ato-og.png`, ja: `${siteURL}/assets/ato-og-ja.png` },
  iconPath: (file: string) => string = (file) => `/assets/${file}`,
): string {
  const meta = siteCopy[language].meta;
  const title = escapeHtml(meta.title);
  const description = escapeHtml(meta.description);
  const imageAlt = escapeHtml(meta.imageAlt);
  const image = escapeHtml(images[language]);
  const home = `${siteURL}/`;
  const japanese = `${home}?lang=ja`;
  const pageURL = language === "ja" ? japanese : home;
  const website = JSON.stringify({
    "@context": "https://schema.org",
    "@type": "WebSite",
    name: siteName,
    url: home,
  });
  const icon = (file: string) => escapeHtml(iconPath(file));
  const styles = assets.styles
    .map((url) => `<link rel="stylesheet" href="${escapeHtml(url)}">`)
    .join("\n");
  const scripts = assets.scripts
    .map((url) => `<script type="module" src="${escapeHtml(url)}"></script>`)
    .join("\n");
  return `<!DOCTYPE html>
<html lang="${language}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<meta name="theme-color" media="(prefers-color-scheme: light)" content="#ffffff">
<meta name="theme-color" media="(prefers-color-scheme: dark)" content="#161618">
<title>${title}</title>
<meta name="description" content="${description}">
<link rel="canonical" href="${pageURL}">
<link rel="alternate" hreflang="en" href="${home}">
<link rel="alternate" hreflang="ja" href="${japanese}">
<link rel="alternate" hreflang="x-default" href="${home}">
<meta property="og:site_name" content="${siteName}">
<script type="application/ld+json">${website}</script>
<link rel="icon" href="${icon("favicon-32.png")}" type="image/png" sizes="32x32" media="(prefers-color-scheme: light)">
<link rel="icon" href="${icon("favicon-32-dark.png")}" type="image/png" sizes="32x32" media="(prefers-color-scheme: dark)">
<link rel="icon" href="${icon("favicon.svg")}" type="image/svg+xml" media="(prefers-color-scheme: light)">
<link rel="icon" href="${icon("header-dark.svg")}" type="image/svg+xml" media="(prefers-color-scheme: dark)">
<link rel="apple-touch-icon" href="${icon("apple-touch-icon.png")}">
<meta property="og:title" content="${title}">
<meta property="og:description" content="${description}">
<meta property="og:type" content="website">
<meta property="og:url" content="${pageURL}">
<meta property="og:image" content="${image}" data-en="${escapeHtml(images.en)}" data-ja="${escapeHtml(images.ja)}">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:type" content="image/png">
<meta property="og:image:alt" content="${imageAlt}">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="${title}">
<meta name="twitter:description" content="${description}">
<meta name="twitter:image" content="${image}">
<meta name="twitter:image:alt" content="${imageAlt}">
${styles}
</head>
<body>
${body}
${scripts}
</body>
</html>
`;
}

// Vite の入口。client.ts が読む CSS は、Vite がビルド時に <link> として差し込む。
export function renderSiteDocument(
  publicDirectory: string,
  preview = false,
  language: SiteLanguage = "en",
): string {
  return renderDocument(
    renderPage(language, preview),
    { scripts: ["/src/client.ts"], styles: [] },
    language,
    {
      en: `${siteURL}${versionedPath(publicDirectory, "assets/ato-og.png")}`,
      ja: `${siteURL}${versionedPath(publicDirectory, "assets/ato-og-ja.png")}`,
    },
    (file) => versionedPath(publicDirectory, `assets/${file}`),
  );
}
