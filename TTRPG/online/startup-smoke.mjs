// Run with Node, Playwright and a fresh Hosted Web export.
import assert from "node:assert/strict";
import { once } from "node:events";
import { createRequire } from "node:module";
import { mkdtemp, rm } from "node:fs/promises";
import { join, resolve } from "node:path";
import { tmpdir } from "node:os";
import { createGameHost } from "./server.mjs";

const { chromium } = createRequire(import.meta.url)(process.env.WA_PLAYWRIGHT || "playwright");
const dir = await mkdtemp(join(tmpdir(), "wa-startup-"));
const server = await createGameHost({ database: join(dir, "test.sqlite"), web: resolve(process.argv[2]) });
let blocks = 0, bytes = 0, images = 0;
server.on("request", (req, res) => {
  if (/^\/index\.(block-|pck|wasm)/.test(req.url)) blocks++;
  if (req.url.startsWith("/index.art-")) images++;
  res.on("finish", () => { bytes += Number(res.getHeader("Content-Length") || 0); });
});
const errors = [];
let context;
try {
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  const entry = "http://127.0.0.1:" + server.address().port;
  for (const visit of ["first", "return", "offline"]) {
    blocks = bytes = images = 0;
    context = await chromium.launchPersistentContext(join(dir, "profile"), {
      executablePath: process.env.WA_BROWSER,
      args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"],
      viewport: { width: 460, height: 850 }, isMobile: true, hasTouch: true,
    });
    const page = context.pages()[0];
    page.on("pageerror", e => { console.error(e); errors.push(String(e)); });
    page.on("console", msg => {
      if (/SCRIPT ERROR|Parse Error|out of memory|ERROR:/.test(msg.text())) {
        console.error(msg.text());
        errors.push(msg.text());
      }
    });
    if (visit === "offline") await context.setOffline(true);
    const start = Date.now();
    await page.goto(entry, {waitUntil: "domcontentloaded"});
    await page.locator("#canvas").waitFor({state: "visible"});
    await page.locator("#status").waitFor({state: "detached", timeout: 120000});
    await page.evaluate(() => navigator.serviceWorker.ready.then(() => true));
    console.log({ visit, ms: Date.now() - start, blocks, bytes, images });
    assert.equal(blocks > 0, visit === "first");
    assert.equal(images, 0);
    const width = await page.evaluate(async () => {
      const [file, w] = window.waArt["res://assets/maps/world.webp"];
      const image = await createImageBitmap(await (await fetch(file)).blob());
      return image.width === w;
    });
    assert(width);
    assert.equal(images, visit === "first" ? 1 : 0);
    assert.deepEqual(errors, []);
    await context.close();
    context = null;
  }
} finally {
  await context?.close();
  server.close();
  await rm(dir, { recursive: true, force: true, maxRetries: 3 });
}
