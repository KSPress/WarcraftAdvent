import { createHash } from "node:crypto";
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
const bootstrap = `async function waitForHostedAssetsWorker() {
		if (!("serviceWorker" in navigator)) return;
		try {
			await Promise.race([
				(async () => {
					const workerUrl = new URL("./index.service.worker.js?build=__HOST_VERSION__", location.href).href;
					const controlled = () => navigator.serviceWorker.controller?.scriptURL === workerUrl;
					await navigator.serviceWorker.register(workerUrl);
					if (controlled()) return;
					await new Promise(resolve => {
						const onChange = () => {
							if (!controlled()) return;
							navigator.serviceWorker.removeEventListener("controllerchange", onChange);
							resolve();
						};
						navigator.serviceWorker.addEventListener("controllerchange", onChange);
					});
				})(),
				new Promise(resolve => setTimeout(resolve, 2500)),
			]);
		} catch {}
	}
	waitForHostedAssetsWorker().then(() => engine.startGame({`;
const launch = "\t\tengine.startGame({";
if (!original.includes(launch)) throw new Error("Expected a Godot startGame call");
const html = original.replace(configLine, "const GODOT_CONFIG = " + JSON.stringify(config) + ";")
  .replace(launch, "\t\t" + bootstrap)
  .replace("},\n\t\t}).then(() => {", "},\n\t\t})).then(() => {");

const sizes = {};
const digest = createHash("sha256");
for (const name of ["index.wasm", "index.pck"]) {
  const file = resolve(directory, name);
  const raw = await stat(file);
  const sidecar = file + ".gz";
  const existing = await stat(sidecar).catch(() => null);
  if (!existing || existing.mtimeMs < raw.mtimeMs) {
    const temporary = sidecar + ".part";
    await pipeline(createReadStream(file), createGzip({ level: 6 }), createWriteStream(temporary));
    await rename(temporary, sidecar);
  }
  const compressed = await stat(sidecar);
  sizes[name] = raw.size;
  for await (const bytes of createReadStream(file)) digest.update(bytes);
  console.log(name + ": " + raw.size + " → " + compressed.size + " bytes");
}
const version = digest.digest("hex").slice(0, 16);
await writeFile(index, html.replace("__HOST_VERSION__", version));
const worker = (await readFile(new URL("./host-worker.js", import.meta.url), "utf8"))
  .replace("__HOST_ASSETS__", JSON.stringify(sizes))
  .replace("__HOST_VERSION__", JSON.stringify(version));
await writeFile(resolve(directory, "index.service.worker.js"), worker);
