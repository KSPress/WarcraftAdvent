import assert from "node:assert/strict";
import { once } from "node:events";
import { mkdtemp, realpath, rm, writeFile, mkdir } from "node:fs/promises";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { gzipSync } from "node:zlib";
import { createGameHost } from "./server.mjs";

test("accounts retain private revisions and join a live party across devices", async () => {
  const temporaryRoot = await realpath(tmpdir());
  const directory = await mkdtemp(join(temporaryRoot, "wa-online-"));
  const web = join(directory, "www");
  const database = join(directory, "data", "chronicles.sqlite");
  await mkdir(web);
  await writeFile(join(web, "index.html"), "<title>Warcraft Adventures</title>");
  const pack = Buffer.from("Warcraft Adventures".repeat(128));
  const compressedPack = gzipSync(pack);
  await writeFile(join(web, "index.pck"), pack);
  await writeFile(join(web, "index.pck.gz"), compressedPack);
  let server;
  let root;
  const start = async () => {
    server = await createGameHost({ database, web });
    server.listen(0, "127.0.0.1");
    await once(server, "listening");
    root = "http://127.0.0.1:" + server.address().port;
  };
  const stop = async () => {
    if (server?.listening) await new Promise((done, reject) => server.close(error => error ? reject(error) : done()));
  };
  async function call(path, { method = "GET", token, data } = {}) {
    const headers = { "Content-Type": "application/json" };
    if (token) headers.Authorization = "Bearer " + token;
    const result = await fetch(root + "/api/" + path, { method, headers, body: data === undefined ? undefined : JSON.stringify(data) });
    return { ...await result.json(), code: result.status };
  }
  const password = "local-fixture-123!";
  const auth = (username, route = "register") => call("auth/" + route, { method: "POST", data: { username, password } });
  const character = name => ({ name, race: "Dwarf", class: "Warrior", stats: {}, bag: [], equip: {}, hp: 10, coin: 0 });
  try {
    await start();
    assert.match(await (await fetch(root)).text(), /Warcraft Adventures/);
    const packed = await fetch(root + "/index.pck");
    assert.equal(packed.headers.get("content-encoding"), "gzip");
    assert.equal(packed.headers.get("vary"), "Accept-Encoding");
    assert.equal(Number(packed.headers.get("content-length")), compressedPack.length);
    assert.deepEqual(Buffer.from(await packed.arrayBuffer()), pack);
    const unchanged = await fetch(root + "/index.pck", { headers: { "If-None-Match": packed.headers.get("etag") } });
    assert.equal(unchanged.status, 304);
    const raw = await fetch(root + "/index.pck", {
      method: "HEAD",
      headers: { "Accept-Encoding": "br, gzip;q=0", "If-None-Match": packed.headers.get("etag") },
    });
    assert.equal(raw.status, 200);
    assert.equal(raw.headers.get("content-encoding"), null);
    assert.equal(Number(raw.headers.get("content-length")), pack.length);
    assert.equal((await fetch(root + "/index.pck.gz")).status, 404);
    assert.equal((await call("chronicle")).code, 401);
    const captain = await auth("captain");
    const member = await auth("member");
    assert.equal(captain.code, 200);
    assert.equal(member.code, 200);
    const snapshot = { party: [character("Bruni")], active: 0, notes: "Private campaign notes" };
    const save = token => call("chronicle", { method: "PUT", token, data: { revision: 0, snapshot } });
    assert.equal((await save(captain.token)).revision, 1);
    assert.equal((await save(captain.token)).code, 409);
    assert.equal((await call("chronicle", { token: member.token })).snapshot, null);
    const otherDevice = await auth("captain", "login");
    assert.deepEqual((await call("chronicle", { token: otherDevice.token })).snapshot, snapshot);
    const created = await call("party", { method: "POST", token: captain.token, data: { name: "The Hearth" } });
    assert.ok(created.party.invite);
    assert.equal((await call("party", { token: member.token })).party, null);
    const joined = await call("party/join", { method: "POST", token: member.token, data: { invite: created.party.invite } });
    assert.equal(joined.party.invite, "");
    assert.equal(joined.party.members.length, 2);
    assert.deepEqual(joined.party.members.find(person => person.username === "captain").character,
      { name: "Bruni", race: "Dwarf", class: "Warrior" });
    assert.ok(joined.party.members.every(person => person.online));
    await call("auth/logout", { method: "POST", token: member.token });
    assert.equal((await call("party", { token: captain.token })).party.members.find(person => person.username === "member").online, false);
    assert.equal((await fetch(root + "/chronicles.sqlite")).status, 404);
    await stop();
    await start();
    const nextDevice = await auth("captain", "login");
    assert.equal(nextDevice.server, captain.server);
    assert.deepEqual((await call("chronicle", { token: nextDevice.token })).snapshot, snapshot);
    assert.equal((await call("party", { token: nextDevice.token })).party.members.length, 2);
  } finally {
    await stop();
    const resolved = await realpath(directory);
    assert.equal(dirname(resolved), temporaryRoot);
    await rm(resolved, { recursive: true, force: true });
  }
});
