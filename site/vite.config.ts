import { cloudflare } from "@cloudflare/vite-plugin";
import { defineConfig, type Plugin } from "vite-plus";
import { renderSiteDocument } from "./src/document.ts";

// index.html は空の入口にして、ページは既存の renderPage から毎回組み立てる。
// 設定ファイルに取り込んだ側では import.meta が使えないので、public/ の場所は Vite から受け取る。
const renderSite = (): Plugin => {
  let preview = false;
  let publicDirectory = "";
  return {
    name: "ato-render-site",
    configResolved(config) {
      preview = config.mode === "preview";
      publicDirectory = config.publicDir;
    },
    transformIndexHtml: {
      order: "pre",
      async handler(html, { server, filename }) {
        // media/ にある共有用画像のページは、書いたまま出す。
        if (filename.includes("/media/")) return html;
        const language = filename.endsWith("/ja/index.html") ? "ja" : "en";
        // 開発サーバーでは、ページの変更を再起動なしで反映するため毎回読み込み直す。
        if (!server) return renderSiteDocument(publicDirectory, preview, language);
        const document = (await server.ssrLoadModule(
          "/src/document.ts",
        )) as typeof import("./src/document.ts");
        return document.renderSiteDocument(publicDirectory, preview, language);
      },
    },
  };
};

export default defineConfig({
  // テストはビルド結果と描画関数を確かめるだけなので、Worker を起動しない。
  // Keep Vite's Node SSR environment available to render the document in development.
  plugins: process.env.VITEST
    ? []
    : [renderSite(), cloudflare({ viteEnvironment: { name: "worker" } })],
  environments: {
    client: { build: { rolldownOptions: { input: ["index.html", "ja/index.html"] } } },
  },
  server: { host: "0.0.0.0", port: 8796 },
  // public/ は配るファイルそのものなので整形しない。
  fmt: { ignorePatterns: ["public/**"] },
  lint: { options: { typeAware: true, typeCheck: true } },
});
