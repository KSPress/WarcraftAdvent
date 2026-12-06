const files = __HOST_ASSETS__;
const prefix = "warcraft-adventures:" + self.registration.scope + ":";
const cacheName = prefix + "host-stream-v1:" + __HOST_VERSION__;
const base = new URL(self.registration.scope);
const saving = new Set();
const partSize = 8 * 1024 * 1024;
const chunkKey = (name, index) => new URL(".__host_game__/" + name + "/" + index, base).href;

self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", event => {
  event.waitUntil((async () => {
    for (const name of await caches.keys()) {
      if (name.startsWith(prefix) && name !== cacheName) await caches.delete(name);
    }
    await self.clients.claim();
  })());
});

async function saveAsset(cache, name, response) {
  const reader = response.body.getReader();
  let part = new Uint8Array(partSize);
  let filled = 0;
  let count = 0;
  let size = 0;
  const key = new URL(name, base).href;
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.length;
      for (let offset = 0; offset < value.length;) {
        const length = Math.min(partSize - filled, value.length - offset);
        part.set(value.subarray(offset, offset + length), filled);
        filled += length;
        offset += length;
        if (filled === partSize) {
          await cache.put(chunkKey(name, count++), new Response(part));
          part = new Uint8Array(partSize);
          filled = 0;
        }
      }
    }
    if (size !== files[name]) throw new Error("Incomplete game download");
    if (filled) await cache.put(chunkKey(name, count++), new Response(part.subarray(0, filled)));
    await cache.put(key, new Response(JSON.stringify({
      count, size, type: response.headers.get("Content-Type") ?? "application/octet-stream",
    })));
  } catch (error) {
    await reader.cancel().catch(() => {});
    await Promise.all(Array.from({ length: count }, (_, index) => cache.delete(chunkKey(name, index))));
    throw error;
  }
}

async function restoreAsset(cache, name, marker) {
  const { count, size, type } = await marker.json();
  let index = 0;
  return new Response(new ReadableStream({
    async pull(controller) {
      if (index === count) {
        controller.close();
        return;
      }
      const part = await cache.match(chunkKey(name, index++));
      if (!part) throw new Error("A cached game file is incomplete");
      controller.enqueue(new Uint8Array(await part.arrayBuffer()));
    },
  }), { headers: { "Content-Type": type, "Content-Length": String(size) } });
}

self.addEventListener("fetch", event => {
  const request = event.request;
  const url = new URL(request.url);
  const name = url.pathname.slice(base.pathname.length);
  if (request.method !== "GET" || !url.href.startsWith(base.href) || !Object.hasOwn(files, name)) return;
  let cached = Promise.resolve();
  const response = (async () => {
    const cache = await caches.open(cacheName).catch(() => null);
    const marker = await cache?.match(new URL(name, base).href).catch(() => null);
    if (marker) return restoreAsset(cache, name, marker);
    const result = await fetch(request);
    if (cache && result.ok && result.body && !saving.has(name)) {
      saving.add(name);
      cached = saveAsset(cache, name, result.clone())
        .catch(() => {})
        .finally(() => saving.delete(name));
    }
    return result;
  })();
  event.respondWith(response);
  event.waitUntil(response.then(() => cached, () => {}));
});
