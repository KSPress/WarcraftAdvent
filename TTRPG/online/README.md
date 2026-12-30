# Online Warcraft Adventures

The desktop host serves the Godot browser build and keeps accounts, save revisions, and party membership in SQLite. Players can open **Online** in the browser or **Settings → Account & online party** on any platform. Native clients can enter the desktop host's public HTTPS URL.

## Start the Windows desktop host

1. Export the Hosted Web preset to `TTRPG/builds/online-web/index.html`. Run `node TTRPG/online/prepare-web.mjs TTRPG/builds/online-web` after the export.
2. From the workspace root, run `powershell -File TTRPG/online/start-host.ps1`. Node.js 24 is required. The host listens on `http://127.0.0.1:8790/`.
3. For remote players, run the host with `-Cloudflare` when proxying it through Cloudflare Tunnel, and map the public HTTPS hostname to `http://127.0.0.1:8790`. A Cloudflare Quick Tunnel can supply a temporary test URL. A named tunnel and a configured hostname give players a stable link.

The database defaults to `TTRPG/builds/online-data/chronicles.sqlite`. Keep it and its WAL files on the desktop outside the public directory. For a file copy, stop the host before backing up the database directory. The starter script launches the server in the background for the current Windows session. The desktop and its tunnel must be running for remote access.

## Saves and parties

Sign in to create or reopen a separate account chronicle. **Copy device chronicle to account** is available for an empty account. A connection failure leaves the current account's edits on the device. The Online page offers the cached account for offline play and asks which copy to keep if another device has already saved a newer revision.

One player creates a party and shares its invite code. Other accounts join with the code. The party roster refreshes every eight seconds and reports which players are online. The roster shares account names and the active character's name, race, and class.

Run `node --test TTRPG/online/server.test.mjs` to exercise accounts, privacy, save conflicts, and party presence against a temporary local database.

The hosted preparation command precompresses the largest browser files and serves the game files in independently compressed blocks. Failed blocks retry automatically, and a reload can reuse completed blocks. For the portable offline Web ZIP, continue to use `TTRPG/tools/finalize_web.mjs` to generate its offline cache.

### Hosted browser performance

Use a fresh Hosted Web export directory per release. The preparation step reads the source maps, item icons, and race portraits, then writes immutable files and their dimensions into the hosted package. Deploy the entire directory. Use the same HTTPS address between releases so browsers can reuse their saved data. Switching domains or clearing site data starts a fresh cache.

The loader verifies and saves uncompressed 2 MiB game blocks by SHA-256. The service worker stores the launch page and previously visited artwork. Opening new areas for the first time and syncing accounts and parties still require connectivity. The standalone Web ZIP remains the complete offline option.

With Node, Playwright and Chromium installed, run `node TTRPG/online/startup-smoke.mjs /path/to/hosted`. Set WA_PLAYWRIGHT or WA_BROWSER to override the Playwright installation or browser executable. The check uses a disposable database and a browser profile that it closes and reopens between launches.

## Linux host

Install Node.js 24 or newer on the intended always-on Linux server. Copy the
prepared Hosted Web directory and the private quest-voice resources to that
server separately from the source checkout. Launch in the foreground:

```bash
WA_WEB_ROOT=/absolute/path/to/hosted/web \
WA_QUEST_VOICE_ROOT=/absolute/path/to/assets/voice \
WA_DATABASE=/absolute/private/path/chronicles.sqlite \
bash TTRPG/online/start-host.sh
```

Use an existing database path to preserve online campaigns; do not replace an
existing database with an empty one. The default is
`$XDG_DATA_HOME/warcraft-adventures/chronicles.sqlite` (or
`~/.local/share/warcraft-adventures/chronicles.sqlite`). The launcher binds
through the existing server to loopback on port 8790; only expose the service
through an authenticated private HTTPS connection for authorized players.
Do not publish the private game assets or recordings to a public static website.

Verify with `curl --fail http://127.0.0.1:8790/api/health`, then open the HTTPS
address from a separate authorized device. Test login, account save/reopen,
party invite/presence, quest audio and offline reopen before moving existing
players. Use one stable address so their browser data remains associated with
the same origin. For an always-on installation, configure your server's
service manager to run the launcher as an unprivileged user and restart on
failure. Back up the database with the host stopped or SQLite's backup API.
