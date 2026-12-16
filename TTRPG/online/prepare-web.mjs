import { exportArtwork, hash } from "./host-art.mjs";
import { createHash } from "node:crypto";
import { createReadStream, createWriteStream } from "node:fs";
import { open, readFile, rename, stat, writeFile } from "node:fs/promises";
import { resolve } from "node:path";
import { pipeline } from "node:stream/promises";
import { createGzip, gzipSync } from "node:zlib";

const directory = resolve(process.argv[2] ?? "TTRPG/builds/online-web");
const index = resolve(directory, "index.html");
const original = await readFile(index, "utf8");
const configLine = /^const GODOT_CONFIG = (\{.*\});$/m;
const config = JSON.parse(original.match(configLine)?.[1] ?? "null");
if (!config || config.executable !== "index" || config.ensureCrossOriginIsolationHeaders) {
  throw new Error("Expected a non-threaded Hosted Web export");
}
delete config.serviceWorker;
const art = await exportArtwork(directory);
const registration = `if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("./index.service.worker.js?build=__HOST_VERSION__")
    .catch(() => console.warn("Offline launch unavailable"));
}`;
const html = original.replace(configLine, "const GODOT_CONFIG = " + JSON.stringify(config) + ";")
  .replace('<script src="index.js"></script>', '<script src="__BUNDLE__"></script><script>' + registration + '</script>')
  .replace("</head>", `<style>
#host-download { position:fixed; left:8%; right:8%; bottom:6%; text-align:center; color:#fff0d6; font:16px/1.4 system-ui,sans-serif; }
#host-retry { margin:12px auto 0; padding:8px 24px; border:1px solid #b59455; border-radius:5px; color:#fff0d6; background:#3a271c; font:inherit; cursor:pointer; }
</style></head>`)
  .replace('<div id="status-notice"></div>', '<div id="status-notice"></div><div id="host-download" role="status"><span id="host-status-text">Opening Warcraft Adventures…</span><br><button id="host-retry" hidden>Retry download</button></div>')
  .replace("let initializing = true;", `const downloadText = document.getElementById('host-status-text');
	const retry = document.getElementById('host-retry');
	retry.addEventListener('click', () => location.reload());
	let lastAdvance = Date.now();
	const timer = setInterval(() => {
		if (!initializing) { clearInterval(timer); return; }
		if (Date.now() - lastAdvance > 12000) {
			downloadText.textContent = 'Still preparing the game…';
			retry.hidden = false;
		}
	}, 1000);
	let initializing = true;`)
  .replace("console.error(err);", `console.error(err);
		downloadText.textContent = 'Completed parts will be reused when you retry.';
		retry.hidden = false;`)
  .replace("statusProgress.value = current;", `lastAdvance = Date.now();
					retry.hidden = true;
					downloadText.textContent = Math.min(100, Math.round(current / total * 100)) + '% · ' + Math.round(current / 1048576) + ' of ' + Math.round(total / 1048576) + ' MB ready';
					statusProgress.value = current;`);

const sizes = {};
const hashes = {};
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
  hashes[name] = [];
  console.log(name + ": " + raw.size + " → " + compressed.size + " bytes");
}
const blockSize = 2 * 1024 * 1024;
for (const [name, size] of Object.entries(sizes)) {
  const file = await open(resolve(directory, name));
  try {
    for (let offset = 0; offset < size; offset += blockSize) {
      const bytes = Buffer.alloc(Math.min(blockSize, size - offset));
      const { bytesRead } = await file.read(bytes, 0, bytes.length, offset);
      if (bytesRead !== bytes.length) throw new Error("Incomplete Web export: " + name);
      const digest = hash(bytes);
      hashes[name].push(digest);
      const part = resolve(directory, "index.block-" + digest + ".bin");
      await writeFile(part, gzipSync(bytes, { level: 6 }));
    }
  } finally {
    await file.close();
  }
}
const engine = resolve(directory, "index.js");
const engineSource = await readFile(engine, "utf8");
const onProgress = /(onloadprogress\(reader, controller\)\.then\(function \(\) \{\s*controller\.close\(\);\s*\})\);/;
if (!onProgress.test(engineSource)) throw new Error("Expected Godot's stream reader");
const hook = "return fetch(file).then(function (response)";
if (!engineSource.includes(hook) || !html.includes("__BUNDLE__")) throw Error("Unexpected Godot loader");
const loader = (await readFile(new URL("./host-loader.js", import.meta.url), "utf8"))
  .replace("__HOST_ASSETS__", JSON.stringify({ sizes, hashes, blockSize }));
const source = "window.waArt=" + JSON.stringify(art) + ";\n" + loader + "\n" + engineSource
  .replace(hook, "return window.waLoad(file).then(function (response)")
  .replace(onProgress, "$1, error => controller.error(error));");
const bundle = "index.bundle-" + hash(source).slice(0, 32) + ".js";
await writeFile(resolve(directory, bundle), source);
await writeFile(resolve(directory, bundle + ".gz"), gzipSync(source));
const template = await readFile(new URL("./host-worker.js", import.meta.url), "utf8");
const version = createHash("sha256").update(bundle).update(html).update(template).digest("hex").slice(0, 16);
await writeFile(index, html.replace("__HOST_VERSION__", version).replace("__BUNDLE__", bundle));
const worker = template
  .replace("__HOST_ASSETS__", JSON.stringify({
    bundle,
    blocks: Object.values(hashes).flat().map(id => "index.block-" + id + ".bin"),
    art: [...new Set(Object.values(art).map(([name]) => name))],
  }))
  .replace("__HOST_VERSION__", JSON.stringify(version));
await writeFile(resolve(directory, "index.service.worker.js"), worker);
