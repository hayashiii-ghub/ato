import { bindings, defineConfig } from "cf/config";

export default defineConfig(({ mode }) => {
  // Viteは開発サーバーをdevelopmentで起動する。preview と同じ独自ドメインなしの設定で動かす。
  if (mode !== undefined && mode !== "preview" && mode !== "production" && mode !== "development") {
    throw new Error(`Unsupported Cloudflare mode: ${mode}`);
  }

  return {
    accountId: "7e0d344d3920f4fa34ccd3b3c4e2a0c7",
    worker: {
      entrypoint: "./src/worker.ts",
      env: { ASSETS: bindings.assets() },
      assets: { runWorkerFirst: ["/"] },
      name: mode === "production" ? "ato-site" : "ato-site-preview",
      ...(mode === "production" ? { domains: ["ato.shigoto.dev"] } : {}),
      compatibilityDate: "2026-11-09",
      // 本番は独自ドメインだけで配信し、zone の bot 対策・WAF を迂回する入口を残さない。
      workersDev: mode !== "production",
      observability: { enabled: true },
    },
  };
});
