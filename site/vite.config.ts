import { cloudflare } from "@cloudflare/vite-plugin";
import { defineConfig } from "vite-plus";

export default defineConfig({
  // テストはビルド結果のファイルを読むだけなので、Worker を起動しない。
  plugins: process.env.VITEST ? [] : [cloudflare()],
  server: { host: "0.0.0.0", port: 8796 },
  lint: { options: { typeAware: true, typeCheck: true } },
});
