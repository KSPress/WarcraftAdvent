// Called by the Godot preloader even when service workers are unavailable.
window.waLoad = (() => {
const { sizes: files, hashes, blockSize } = __HOST_ASSETS__;
const base = new URL("./", location.href);
const cacheName = "warcraft-adventures:" + base.href + ":blocks-v2";
const prefetch = 3;

async function unpack(response, expected) {
  const bytes = await new Response(response.body.pipeThrough(new DecompressionStream("gzip"))).arrayBuffer();
  if (bytes.byteLength !== expected) throw new Error("Incomplete game download block");
  return new Uint8Array(bytes);
}

async function readBlock(cache, name, index) {
  const digest = hashes[name][index];
  const file = new URL("index.block-" + digest + ".bin", base).href;
  const expected = Math.min(blockSize, files[name] - index * blockSize);
  const saved = cache && await cache.match(file).catch(() => null);
  if (saved) {
    try {
      const data = new Uint8Array(await saved.arrayBuffer());
      if (data.length === expected) return data;
    } catch { /* Retry damaged cache entries from the network. */ }
    await cache.delete(file).catch(() => {});
  }
  for (let attempt = 0; ; attempt++) {
    try {
      const response = await fetch(file, { signal: AbortSignal.timeout(35000) });
      if (!response.ok) throw new Error("Game download HTTP " + response.status);
      const bytes = await unpack(response, expected);
      if (globalThis.crypto?.subtle) {
        const hash = await crypto.subtle.digest("SHA-256", bytes);
        const hex = Array.from(new Uint8Array(hash), n => n.toString(16).padStart(2, "0")).join("");
        if (hex !== digest) throw Error("Corrupt game block");
      }
      if (cache) await cache.put(file, new Response(bytes)).catch(() => {});
      return bytes;
    } catch (error) {
      if (attempt === 2) throw error;
      await new Promise(resolve => setTimeout(resolve, 500 * (attempt + 1)));
    }
  }
}

async function deliver(name) {
  let cache;
  try { cache = await caches.open(cacheName); } catch { /* Storage disabled. */ }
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

return file => Object.hasOwn(files, file) && typeof DecompressionStream === "function"
  ? deliver(file) : fetch(file);
})();

