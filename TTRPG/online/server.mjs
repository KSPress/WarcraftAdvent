import { createHash, randomBytes, scrypt, timingSafeEqual } from "node:crypto";
import { createReadStream } from "node:fs";
import { mkdir, realpath, stat } from "node:fs/promises";
import { createServer } from "node:http";
import { basename, dirname, extname, resolve, sep } from "node:path";
import { DatabaseSync } from "node:sqlite";
import { fileURLToPath } from "node:url";
import { promisify } from "node:util";

const derive = promisify(scrypt);
const digest = value => createHash("sha256").update(value).digest("hex");
const random = length => randomBytes(length).toString("hex");
const clock = () => Math.floor(Date.now() / 1000);
const limit = 8 * 1024 * 1024;
const sessionAge = 7 * 24 * 3600;
const presenceAge = 30;
const usernamePattern = /^[a-z0-9_]{3,24}$/;
const types = {
  ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8",
  ".json": "application/json", ".wasm": "application/wasm", ".png": "image/png",
  ".pck": "application/octet-stream", ".webmanifest": "application/manifest+json",
};

function fail(status, message) {
  throw Object.assign(new Error(message), { status });
}

async function body(request, maximum = 4096) {
  if (!request.headers["content-type"]?.startsWith("application/json")) fail(415, "Expected JSON.");
  if (Number(request.headers["content-length"]) > maximum) fail(413, "Request is too large.");
  const chunks = [];
  let length = 0;
  for await (const chunk of request.iterator({ destroyOnReturn: false })) {
    length += chunk.length;
    if (length > maximum) fail(413, "Request is too large.");
    chunks.push(chunk);
  }
  try {
    const parsed = JSON.parse(Buffer.concat(chunks).toString("utf8"));
    if (!record(parsed)) throw Error();
    return parsed;
  } catch {
    fail(400, "Invalid JSON object.");
  }
}

const record = value => value !== null && typeof value === "object" && !Array.isArray(value);
const string = (value, size) => typeof value === "string" ? value.trim().slice(0, size) : "";

function validateChronicle(snapshot) {
  if (!record(snapshot) || !Array.isArray(snapshot.party) || snapshot.party.length > 64) {
    fail(422, "Invalid chronicle.");
  }
  for (const actor of snapshot.party) {
    if (!record(actor) || typeof actor.name !== "string" || typeof actor.race !== "string" ||
        typeof actor.class !== "string" || !record(actor.stats) || !Array.isArray(actor.bag) ||
        !record(actor.equip) || !Number.isFinite(actor.hp) || !Number.isFinite(actor.coin)) {
      fail(422, "Invalid character in chronicle.");
    }
  }
  for (const key of ["visited", "marked_regions", "met", "journal", "item_overrides", "imported_items", "encounter"]) {
    if (key in snapshot && !record(snapshot[key])) fail(422, "Invalid chronicle section.");
  }
  for (const key of ["vehicles", "roll_log"]) {
    if (key in snapshot && !Array.isArray(snapshot[key])) fail(422, "Invalid chronicle list.");
  }
}

function activeHero(snapshot) {
  const actor = snapshot.party[Number.isInteger(snapshot.active) ? snapshot.active : 0];
  return actor ? { name: string(actor.name, 64), race: string(actor.race, 32), class: string(actor.class, 32) } : {};
}

export async function createGameHost({ database, web, voices, origins = [], trustTunnel = false }) {
  const publicRoot = web ? await realpath(web) : "";
  const voiceRoot = voices ? await realpath(voices) : "";
  const databaseDirectory = dirname(resolve(database));
  await mkdir(databaseDirectory, { recursive: true });
  const storage = resolve(await realpath(databaseDirectory), basename(database));
  if (publicRoot && storage.startsWith(publicRoot + sep)) throw Error("Store saves outside the public directory.");
  const db = new DatabaseSync(storage);
  db.exec(`
    PRAGMA journal_mode=WAL;
    PRAGMA foreign_keys=ON;
    PRAGMA busy_timeout=5000;
    CREATE TABLE IF NOT EXISTS metadata (key TEXT PRIMARY KEY, value TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS accounts (
      id TEXT PRIMARY KEY, username TEXT UNIQUE NOT NULL, salt TEXT NOT NULL, password TEXT NOT NULL
    );
    CREATE TABLE IF NOT EXISTS sessions (
      token TEXT PRIMARY KEY, account TEXT NOT NULL REFERENCES accounts(id), expires INTEGER NOT NULL, seen INTEGER NOT NULL
    );
    CREATE INDEX IF NOT EXISTS sessions_by_account ON sessions(account);
    CREATE TABLE IF NOT EXISTS chronicles (
      account TEXT PRIMARY KEY REFERENCES accounts(id), revision INTEGER NOT NULL, snapshot TEXT NOT NULL, summary TEXT NOT NULL
    );
    CREATE TABLE IF NOT EXISTS parties (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, invite TEXT UNIQUE NOT NULL, owner TEXT NOT NULL REFERENCES accounts(id)
    );
    CREATE TABLE IF NOT EXISTS members (
      account TEXT PRIMARY KEY REFERENCES accounts(id), party TEXT NOT NULL REFERENCES parties(id) ON DELETE CASCADE,
      joined INTEGER NOT NULL
    );
    CREATE INDEX IF NOT EXISTS members_by_party ON members(party);
  `);
  const query = (sql, ...args) => db.prepare(sql).get(...args);
  const change = (sql, ...args) => db.prepare(sql).run(...args);
  change("INSERT OR IGNORE INTO metadata VALUES ('server', ?)", random(16));
  const serverId = query("SELECT value FROM metadata WHERE key='server'").value;
  const limits = new Map();
  let hashing = 0;
  const fakeSalt = random(16);
  const allowedOrigins = new Set(origins);

  function transaction(mutate) {
    db.exec("BEGIN IMMEDIATE");
    try {
      const value = mutate();
      db.exec("COMMIT");
      return value;
    } catch (error) {
      db.exec("ROLLBACK");
      throw error;
    }
  }

  function reply(response, status, data) {
    response.writeHead(status, { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" });
    response.end(JSON.stringify(data));
  }

  function rate(key, maximum) {
    const now = clock();
    if (limits.size >= 4096) {
      for (const [address, entry] of limits) if (entry.until <= now) limits.delete(address);
      if (limits.size >= 4096 && !limits.has(key)) fail(429, "Try again shortly.");
    }
    let entry = limits.get(key);
    if (!entry || entry.until <= now) {
      entry = { until: now + 60, count: 0 };
      limits.set(key, entry);
    }
    if (++entry.count > maximum) fail(429, "Too many attempts. Try again in a minute.");
  }

  function getSession(request) {
    const match = /^Bearer ([a-f0-9]{64})$/.exec(request.headers.authorization ?? "");
    if (!match) fail(401, "Sign in to continue.");
    const token = digest(match[1]);
    const user = query(
      "SELECT accounts.id, username FROM sessions JOIN accounts ON account=accounts.id WHERE token=? AND expires>?",
      token, clock(),
    );
    if (!user) fail(401, "Session expired. Sign in again.");
    change("UPDATE sessions SET seen=? WHERE token=?", clock(), token);
    return { ...user, token };
  }

  function partyFor(account) {
    const party = query("SELECT parties.* FROM parties JOIN members ON parties.id=party WHERE account=?", account);
    if (!party) return null;
    const members = db.prepare(`
      SELECT accounts.username, accounts.id, chronicles.summary,
        EXISTS (SELECT 1 FROM sessions WHERE sessions.account=accounts.id AND seen>=? AND expires>?) AS online
      FROM members JOIN accounts ON accounts.id=members.account LEFT JOIN chronicles ON chronicles.account=accounts.id
      WHERE party=? ORDER BY joined, accounts.id
    `).all(clock() - presenceAge, clock(), party.id);
    return {
      name: party.name, invite: party.owner === account ? party.invite : "",
      members: members.map(member => ({
        username: member.username, owner: member.id === party.owner, online: Boolean(member.online),
        character: member.summary ? JSON.parse(member.summary) : {},
      })),
    };
  }

  async function authenticate(request, registering) {
    const remote = trustTunnel ? request.headers["cf-connecting-ip"] ?? request.socket.remoteAddress : request.socket.remoteAddress;
    rate("ip:" + remote, 18);
    const data = await body(request);
    const username = string(data.username, 80).toLowerCase();
    const password = data.password;
    if (!usernamePattern.test(username) || typeof password !== "string" || password.length < 12 || password.length > 128) {
      fail(400, "Use a 3–24 character username and a password of 12–128 characters.");
    }
    rate("name:" + username, 8);
    const existing = query("SELECT * FROM accounts WHERE username=?", username);
    if (hashing >= 4) fail(429, "Try again shortly.");
    const salt = registering ? random(16) : existing?.salt ?? fakeSalt;
    hashing++;
    let hash;
    try {
      hash = await derive(password, salt, 64);
    } finally {
      hashing--;
    }
    let account;
    if (registering) {
      account = random(16);
      if (change("INSERT OR IGNORE INTO accounts VALUES (?, ?, ?, ?)", account, username, salt, hash.toString("hex")).changes === 0) {
        fail(409, "That username is already in use.");
      }
    } else {
      const stored = existing ? Buffer.from(existing.password, "hex") : Buffer.alloc(64);
      if (!timingSafeEqual(stored, hash) || !existing) fail(401, "The username or password is incorrect.");
      account = existing.id;
    }
    const token = random(32);
    change("DELETE FROM sessions WHERE expires<=?", clock());
    change("INSERT INTO sessions VALUES (?, ?, ?, ?)", digest(token), account, clock() + sessionAge, clock());
    return { token, username, account, server: serverId };
  }

  async function api(request, response, path) {
    const origin = request.headers.origin;
    if (origin) {
      const host = request.headers.host;
      const direct = origin === "https://" + host || origin === "http://" + host;
      if (!direct && !allowedOrigins.has(origin)) fail(403, "This browser origin is not configured.");
      response.setHeader("Access-Control-Allow-Origin", origin);
      response.setHeader("Vary", "Origin");
    }
    if (request.method === "OPTIONS") {
      response.writeHead(204, {
        "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE",
        "Access-Control-Allow-Headers": "Authorization, Content-Type",
      }).end();
      return;
    }
    const route = request.method + " " + path;
    if (route === "GET /api/health") return reply(response, 200, { service: "warcraft-adventures" });
    if (route === "POST /api/auth/register" || route === "POST /api/auth/login") {
      return reply(response, 200, await authenticate(request, path.endsWith("/register")));
    }
    const user = getSession(request);
    rate("account:" + user.id, 160);
    switch (route) {
      case "POST /api/auth/logout":
        change("DELETE FROM sessions WHERE token=?", user.token);
        return reply(response, 200, {});
      case "GET /api/chronicle": {
        const row = query("SELECT revision, snapshot FROM chronicles WHERE account=?", user.id);
        return reply(response, 200, { revision: row?.revision ?? 0, snapshot: row ? JSON.parse(row.snapshot) : null });
      }
      case "PUT /api/chronicle": {
        const { revision, snapshot } = await body(request, limit);
        if (!Number.isSafeInteger(revision) || revision < 0) fail(422, "Invalid save revision.");
        validateChronicle(snapshot);
        const next = transaction(() => {
          const current = query("SELECT revision FROM chronicles WHERE account=?", user.id)?.revision ?? 0;
          if (current !== revision) fail(409, "There is a newer cloud save.");
          change(`
            INSERT INTO chronicles VALUES (?, ?, ?, ?)
            ON CONFLICT(account) DO UPDATE SET revision=excluded.revision, snapshot=excluded.snapshot, summary=excluded.summary
          `, user.id, current + 1, JSON.stringify(snapshot), JSON.stringify(activeHero(snapshot)));
          return current + 1;
        });
        return reply(response, 200, { revision: next });
      }
      case "GET /api/party":
        return reply(response, 200, { party: partyFor(user.id) });
      case "POST /api/party": {
        const name = string((await body(request)).name, 60);
        if (!name) fail(422, "Enter a party name.");
        transaction(() => {
          if (query("SELECT party FROM members WHERE account=?", user.id)) fail(409, "Leave your current party first.");
          const id = random(16);
          change("INSERT INTO parties VALUES (?, ?, ?, ?)", id, name, random(8), user.id);
          change("INSERT INTO members VALUES (?, ?, ?)", user.id, id, clock());
        });
        return reply(response, 200, { party: partyFor(user.id) });
      }
      case "POST /api/party/join": {
        const invite = string((await body(request)).invite, 40).toLowerCase();
        transaction(() => {
          if (query("SELECT party FROM members WHERE account=?", user.id)) fail(409, "Leave your current party first.");
          const party = query("SELECT id FROM parties WHERE invite=?", invite);
          if (!party) fail(404, "Party invite not found.");
          if (query("SELECT COUNT(*) AS count FROM members WHERE party=?", party.id).count >= 12) fail(409, "That party is full.");
          change("INSERT INTO members VALUES (?, ?, ?)", user.id, party.id, clock());
        });
        return reply(response, 200, { party: partyFor(user.id) });
      }
      case "DELETE /api/party":
        transaction(() => {
          const party = query("SELECT parties.* FROM parties JOIN members ON parties.id=party WHERE account=?", user.id);
          if (!party) return;
          change("DELETE FROM members WHERE account=?", user.id);
          if (party.owner === user.id) {
            const next = query("SELECT account FROM members WHERE party=? ORDER BY joined, account LIMIT 1", party.id);
            if (next) change("UPDATE parties SET owner=?, invite=? WHERE id=?", next.account, random(8), party.id);
            else change("DELETE FROM parties WHERE id=?", party.id);
          }
        });
        return reply(response, 200, { party: null });
      default:
        fail(404, "Unknown account route.");
    }
  }

  async function files(request, response, path) {
    if (!publicRoot || !["GET", "HEAD"].includes(request.method)) fail(404, "File not found.");
    const relative = path === "/" ? "index.html" : path.slice(1);
    if (relative.endsWith(".gz") || relative.endsWith(".part") || !/^index[.][a-z0-9._-]+$/i.test(relative)) fail(404, "File not found.");
    const filename = await realpath(resolve(publicRoot, relative)).catch(() => "");
    if (!filename.startsWith(publicRoot + sep)) fail(404, "File not found.");
    const file = await stat(filename);
    if (!file.isFile()) fail(404, "File not found.");
    const immutable = /^index\.(?:(?:art-[a-f0-9]{32}|block-[a-f0-9]{64})\.bin|bundle-[a-f0-9]{32}\.js)$/.test(relative);
    const headers = {
      "Content-Type": types[extname(filename)] ?? "application/octet-stream",
      "Cache-Control": immutable ? "public, max-age=31536000, immutable" : "no-cache",
    };
    let body = filename;
    let bodyFile = file;
    if (relative === "index.pck" || relative === "index.wasm" || (immutable && relative.endsWith(".js"))) {
      headers.Vary = "Accept-Encoding";
      const acceptsGzip = (request.headers["accept-encoding"] ?? "").split(",").some(value => {
        const [coding, quality] = value.trim().toLowerCase().split(";").map(part => part.trim());
        return coding === "gzip" && (quality === undefined || Number(quality.replace(/^q\s*=\s*/, "")) > 0);
      });
      if (acceptsGzip) {
        const compressed = await realpath(filename + ".gz").catch(() => "");
        if (compressed.startsWith(publicRoot + sep)) {
          const candidate = await stat(compressed);
          if (candidate.isFile() && candidate.mtimeMs >= file.mtimeMs && candidate.size < file.size) {
            headers["Content-Encoding"] = "gzip";
            body = compressed;
            bodyFile = candidate;
          }
        }
      }
    }
    const tag = 'W/"' + bodyFile.size + "-" + bodyFile.mtimeMs + "-" + (headers["Content-Encoding"] ?? "identity") + '"';
    headers.ETag = tag;
    if ((request.headers["if-none-match"] ?? "").split(",").some(value => {
      const etag = value.trim();
      return etag === "*" || etag.replace(/^W\//, "") === tag.slice(2);
    })) {
      response.writeHead(304, headers);
      response.end();
      return;
    }
    headers["Content-Length"] = bodyFile.size;
    response.writeHead(200, headers);
    if (request.method === "HEAD") response.end();
    else {
      const stream = createReadStream(body);
      stream.on("error", () => response.destroy());
      response.once("close", () => stream.destroy());
      stream.pipe(response);
    }
  }

  async function questVoice(request, response, path) {
    const match = /^\/quest-voice\/([a-z0-9_-]{1,120}\.mp3)$/i.exec(path);
    if (!voiceRoot || !match || !["GET", "HEAD"].includes(request.method)) fail(404, "Recording not found.");
    const filename = await realpath(resolve(voiceRoot, match[1])).catch(() => "");
    if (!filename.startsWith(voiceRoot + sep)) fail(404, "Recording not found.");
    const file = await stat(filename);
    if (!file.isFile()) fail(404, "Recording not found.");
    response.writeHead(200, {
      "Content-Type": "audio/mpeg",
      "Content-Length": file.size,
      "Cache-Control": "public, max-age=86400",
    });
    if (request.method === "HEAD") return response.end();
    const stream = createReadStream(filename);
    stream.on("error", () => response.destroy());
    response.once("close", () => stream.destroy());
    stream.pipe(response);
  }

  const server = createServer({ requestTimeout: 30000, headersTimeout: 10000 }, async (request, response) => {
    response.setHeader("X-Content-Type-Options", "nosniff");
    response.setHeader("Referrer-Policy", "no-referrer");
    try {
      const path = new URL(request.url, "http://localhost").pathname;
      if (path.startsWith("/api/")) await api(request, response, path);
      else if (path.startsWith("/quest-voice/")) await questVoice(request, response, path);
      else await files(request, response, path);
    } catch (error) {
      if (response.headersSent) return response.destroy();
      if (!error.status) console.error("Request failed", error.code ?? error.name);
      reply(response, error.status ?? 500, { error: error.status ? error.message : "The server could not complete this request." });
    }
  });
  server.on("close", () => db.close());
  return server;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const database = process.env.WA_DATABASE ?? "TTRPG/builds/online-data/chronicles.sqlite";
  const web = process.env.WA_WEB_ROOT ?? "TTRPG/builds/online-web";
  const port = Number(process.env.WA_ONLINE_PORT ?? 8790);
  const origins = (process.env.WA_BROWSER_ORIGINS ?? "").split(",").map(value => value.trim()).filter(Boolean);
  const voices = process.env.WA_QUEST_VOICE_ROOT ?? resolve(dirname(fileURLToPath(import.meta.url)), "../assets/voice");
  const server = await createGameHost({ database, web, voices, origins, trustTunnel: process.env.WA_TRUST_TUNNEL === "1" });
  server.listen(port, "127.0.0.1", () => console.log("Warcraft Adventures host listening at http://127.0.0.1:" + port));
}
