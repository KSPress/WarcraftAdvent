import { createReadStream, createWriteStream } from "node:fs";
import { readFile, rename, stat, writeFile } from "node:fs/promises";
import { resolve } from "node:path";
import { pipeline } from "node:stream/promises";
import { createGzip } from "node:zlib";

const directory = resolve(process.argv[2] ?? "TTRPG/builds/online-web");
const index = resolve(directory, "index.html");
const original = await readFile(index, "utf8");
const configLine = /^const GODOT_CONFIG = (\{.*\});$/m;
const config = JSON.parse(original.match(configLine)?.[1] ?? "null");
if (!config || config.executable !== "index" || config.ensureCrossOriginIsolationHeaders) {
  throw new Error("Expected a non-threaded Hosted Web export");
}
delete config.serviceWorker;
const html = original.replace(configLine, "const GODOT_CONFIG = " + JSON.stringify(config) + ";");
const retiredWorker = `self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    const prefix = "warcraft-adventures:" + self.registration.scope + ":";
    for (const name of await caches.keys()) {
      if (name.startsWith(prefix)) await caches.delete(name);
    }
    await self.registration.unregister();
    await self.clients.claim();
  })());
});
`;

for (const name of ["index.wasm", "index.pck"]) {
  const file = resolve(directory, name);
  const temporary = file + ".gz.part";
  await pipeline(createReadStream(file), createGzip({ level: 6 }), createWriteStream(temporary));
  await rename(temporary, file + ".gz");
  const [raw, compressed] = await Promise.all([stat(file), stat(file + ".gz")]);
  console.log(name + ": " + raw.size + " → " + compressed.size + " bytes");
}
await writeFile(index, html);
await writeFile(resolve(directory, "index.service.worker.js"), retiredWorker);
