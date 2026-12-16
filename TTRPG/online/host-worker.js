const files = __HOST_ASSETS__;
const version = __HOST_VERSION__;
const base = new URL(self.registration.scope);
const prefix = "warcraft-adventures:" + base.href + ":";
const shell = prefix + "shell:" + version;
const blocks = prefix + "blocks-v2";
const artwork = prefix + "art-v1";

self.addEventListener("install", event => event.waitUntil((async () => {
  const cache = await caches.open(shell);
  await cache.addAll(["index.html", files.bundle, "index.png", "index.icon.png", "index.manifest.json"]);
  await self.skipWaiting();
})()));

self.addEventListener("activate", event => event.waitUntil((async () => {
  await self.clients.claim();
  for (const name of await caches.keys()) {
    if (!name.startsWith(prefix) || name === shell) continue;
    if (name === blocks || name === artwork) {
      const cache = await caches.open(name);
      const keep = new Set(name === blocks ? files.blocks : files.art);
      for (const request of await cache.keys()) {
        if (!keep.has(request.url.slice(base.href.length))) await cache.delete(request);
      }
    } else if (name.startsWith(prefix + "shell:") || name.startsWith(prefix + "host-chunks-v1:")) {
      await caches.delete(name);
    }
  }
})()));

async function fromCache(request, name, key) {
  const cache = await caches.open(name).catch(() => null);
  const saved = await cache?.match(key);
  if (saved) return saved;
  const response = await fetch(request);
  if (cache && response.ok && name === artwork) {
    await cache.put(key, response.clone()).catch(() => {});
  }
  return response;
}

self.addEventListener("fetch", event => {
  const request = event.request;
  if (request.method !== "GET" || !request.url.startsWith(base.href)) return;
  const path = new URL(request.url).pathname.slice(base.pathname.length);
  if (path === "" || path === "index.html") {
    // Check for releases online. Never store account, save, or party responses.
    event.respondWith(fetch(request).then(response => {
      if (response.status >= 500) throw Error("Host unavailable");
      return response;
    }).catch(async () => (await caches.open(shell)).match("index.html")));
  } else if (path === files.bundle || ["index.png", "index.icon.png", "index.manifest.json"].includes(path)) {
    event.respondWith(fromCache(request, shell, path));
  } else if (/^index\.art-[a-f0-9]{32}\.bin$/.test(path)) {
    event.respondWith(fromCache(request, artwork, path));
  }
});
