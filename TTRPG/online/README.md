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
