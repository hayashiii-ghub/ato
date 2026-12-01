import { cloudflare } from "@cloudflare/vite-plugin";
import { defineConfig } from "vite-plus";

export default defineConfig({
  // テストはビルド結果のファイルを読むだけなので、Worker を起動しない。
  plugins: process.env.VITEST ? [] : [cloudflare()],
  server: { host: "0.0.0.0", port: 8796 },
  // public/ は配るファイルそのもの（第三者ライセンスの文面を含む）なので、整形しない。
  fmt: { ignorePatterns: ["public/**"] },
  lint: { options: { typeAware: true, typeCheck: true } },
});
