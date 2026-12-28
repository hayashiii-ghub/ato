import type { InferEnv, UnwrapConfig } from "cf/config";
import type config from "../cloudflare.config";

type Env = InferEnv<UnwrapConfig<typeof config>["worker"]>;

export default {
  fetch(request: Request, env: Env) {
    const url = new URL(request.url);
    // Social crawlers read the initial HTML, before the language switcher runs.
    if (url.pathname === "/" && url.searchParams.get("lang") === "ja") {
      url.pathname = "/ja/";
      return env.ASSETS.fetch(new Request(url, request));
    }
    return env.ASSETS.fetch(request);
  },
};
