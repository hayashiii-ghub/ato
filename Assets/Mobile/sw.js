const cacheName = "ato-mobile-shell-v2";
const shell = ["/", "/mobile.js", "/mobile.css", "/SettingsWordmark.svg",
  "/manifest.webmanifest", "/manifest-dark.webmanifest",
  "/favicon.svg", "/favicon-32.png", "/favicon-32-dark.png", "/home-icon-light.png", "/home-icon-dark.png",
  "/codex.svg", "/claude.svg", "/grokBot.svg", "/gemini.svg"];

self.addEventListener("install", event => {
  event.waitUntil(caches.open(cacheName).then(cache => cache.addAll(shell)).then(() => self.skipWaiting()));
});

self.addEventListener("activate", event => {
  event.waitUntil(caches.delete("ato-mobile-shell-v1").then(() => self.clients.claim()));
});

// Only static interface files can enter this cache. Never intercept a reading.
self.addEventListener("fetch", event => {
  const url = new URL(event.request.url);
  if (event.request.method !== "GET" || url.origin !== self.location.origin ||
      url.search || !shell.includes(url.pathname)) return;
  event.respondWith((async () => {
    const cache = await caches.open(cacheName);
    try {
      const result = await fetch(event.request, { signal: AbortSignal.timeout(5000) });
      if (result.ok) await cache.put(event.request, result.clone()).catch(() => {});
      if (result.status < 500) return result;
    } catch {}
    return (await cache.match(event.request)) || Response.error();
  })());
});
