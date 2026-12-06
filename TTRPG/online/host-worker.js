const files = __HOST_ASSETS__;
const version = __HOST_VERSION__;
const prefix = "warcraft-adventures:" + self.registration.scope + ":";
const cacheName = prefix + "host-chunks-v1:" + version;
const base = new URL(self.registration.scope);
const blockSize = 8 * 1024 * 1024;
const prefetch = 3;

self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", event => {
  event.waitUntil((async () => {
    try {
      for (const name of await caches.keys()) {
        if (name.startsWith(prefix) && name !== cacheName) await caches.delete(name);
      }
    } finally {
      await self.clients.claim();
    }
  })());
});

async function unpack(response, expected) {
  const bytes = await new Response(response.body.pipeThrough(new DecompressionStream("gzip"))).arrayBuffer();
  if (bytes.byteLength !== expected) throw new Error("Incomplete game download block");
  return new Uint8Array(bytes);
}

async function readBlock(cache, name, index) {
  const file = new URL("index.chunk-" + version + "-" + name + "-" + index + ".bin", base).href;
  const expected = Math.min(blockSize, files[name] - index * blockSize);
  const saved = cache && await cache.match(file).catch(() => null);
  if (saved) {
    try {
      return await unpack(saved, expected);
    } catch {
      await cache.delete(file).catch(() => {});
    }
  }
  for (let attempt = 0; ; attempt++) {
    try {
      const response = await fetch(file, { signal: AbortSignal.timeout(35000) });
      if (!response.ok) throw new Error("Game download HTTP " + response.status);
      const compressed = await response.arrayBuffer();
      const bytes = await unpack(new Response(compressed), expected);
      if (cache) await cache.put(file, new Response(compressed)).catch(() => {});
      return bytes;
    } catch (error) {
      if (attempt === 2) throw error;
      await new Promise(resolve => setTimeout(resolve, 500 * (attempt + 1)));
    }
  }
}

async function deliver(name) {
  const cache = await caches.open(cacheName).catch(() => null);
  const count = Math.ceil(files[name] / blockSize);
  const pending = new Map();
  let reading = 0;
  let next = 0;
  function queue() {
    while (next < count && pending.size < prefetch) {
      const index = next++;
      pending.set(index, readBlock(cache, name, index).then(bytes => ({ bytes }), error => ({ error })));
    }
  }
  queue();
  return new Response(new ReadableStream({
    async pull(controller) {
      if (reading === count) {
        controller.close();
        return;
      }
      const result = await pending.get(reading);
      pending.delete(reading++);
      if (result.error) {
        controller.error(new Error("A game download stopped. Retry to keep the parts already downloaded."));
        return;
      }
      controller.enqueue(result.bytes);
      queue();
    },
  }), { headers: {
    "Content-Type": name === "index.wasm" ? "application/wasm" : "application/octet-stream",
    "Content-Length": String(files[name]),
  } });
}

self.addEventListener("fetch", event => {
  const request = event.request;
  const url = new URL(request.url);
  const name = url.pathname.slice(base.pathname.length);
  if (request.method !== "GET" || !url.href.startsWith(base.href) || !Object.hasOwn(files, name)) return;
  if (typeof DecompressionStream !== "function") return;
  event.respondWith(deliver(name));
});
