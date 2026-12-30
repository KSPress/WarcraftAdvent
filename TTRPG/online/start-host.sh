#!/usr/bin/env bash
# Start the private hosted web edition on Linux; keep the game database outside the web directory.
set -euo pipefail
umask 077
project="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
node_bin="${WA_NODE:-node}"
if ! command -v "$node_bin" >/dev/null 2>&1; then
  echo 'Node.js 24 or newer is required. Install Node.js on the hosting machine first.' >&2
  exit 1
fi
if ! "$node_bin" -e 'if (+process.versions.node.split(".")[0] < 24) process.exit(1); require("node:sqlite");'; then
  echo 'A Node.js 24+ runtime with node:sqlite is required.' >&2
  exit 1
fi
export WA_WEB_ROOT="${WA_WEB_ROOT:-$project/builds/online-web}"
export WA_DATABASE="${WA_DATABASE:-${XDG_DATA_HOME:-$HOME/.local/share}/warcraft-adventures/chronicles.sqlite}"
export WA_QUEST_VOICE_ROOT="${WA_QUEST_VOICE_ROOT:-$project/assets/voice}"
export WA_ONLINE_PORT="${WA_ONLINE_PORT:-8790}"
export WA_REQUIRE_PRIVATE_ACCESS="${WA_REQUIRE_PRIVATE_ACCESS:-1}"
export WA_TRADE_CATALOG="${WA_TRADE_CATALOG:-$project/builds/online-data/trade-catalog.json}"
export WA_INVITE_KEY_FILE="${WA_INVITE_KEY_FILE:-${XDG_DATA_HOME:-$HOME/.local/share}/warcraft-adventures/invite-code}"
export WA_TRUST_TUNNEL="${WA_TRUST_TUNNEL:-0}"
for file in index.html index.wasm index.pck index.service.worker.js; do
  if [[ ! -s "$WA_WEB_ROOT/$file" ]]; then
    echo "Missing hosted browser file: $WA_WEB_ROOT/$file" >&2
    exit 1
  fi
done
if [[ ! -d "$WA_QUEST_VOICE_ROOT" ]]; then
  echo "Missing private quest voice directory: $WA_QUEST_VOICE_ROOT" >&2
  exit 1
fi
if [[ ! -s "$WA_TRADE_CATALOG" ]]; then
  echo "Missing server-side trade catalogue: $WA_TRADE_CATALOG" >&2
  exit 1
fi
if [[ "$WA_REQUIRE_PRIVATE_ACCESS" == 1 && ! -s "$WA_INVITE_KEY_FILE" ]]; then
  echo "Missing private invite code file: $WA_INVITE_KEY_FILE (32–128 characters, permissions 600)." >&2
  exit 1
fi
mkdir -p -- "$(dirname -- "$WA_DATABASE")"
echo "Starting Warcraft Adventures on loopback port $WA_ONLINE_PORT."
echo 'Use a private HTTPS reverse proxy or tunnel for remote players; do not expose this port directly.'
exec "$node_bin" "$project/online/server.mjs"
