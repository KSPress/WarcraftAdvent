#!/usr/bin/env bash
# Install a private Node.js 24 runtime without modifying the OS; run on the host itself.
set -euo pipefail
umask 077
dir="${WA_RUNTIME_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/warcraft-adventures/node}"
if [[ -x "$dir/bin/node" ]] && "$dir/bin/node" -e 'if (+process.versions.node.split(".")[0]<24) process.exit(1);require("node:sqlite");' >/dev/null 2>&1; then
  printf '%s\n' "$dir/bin/node"; exit 0
fi
case "$(uname -m)" in x86_64) arch=x64;; aarch64) arch=arm64;; *) echo 'Unsupported architecture for this installer.' >&2;exit 1;;esac
if [[ -e "$dir" ]]; then echo "Existing runtime directory is not usable: $dir. Back it up before retrying." >&2;exit 1;fi
mkdir -p -- "$(dirname -- "$dir")"
tmp="$(mktemp -d "$(dirname -- "$dir")/.node-install.XXXXXX")"
trap 'rm -rf -- "$tmp"' EXIT
base=https://nodejs.org/dist/latest-v24.x
curl --fail --silent --show-error --location --proto '=https' "$base/SHASUMS256.txt" -o "$tmp/SHASUMS256.txt"
archive="$(awk -v arch="$arch" '$2 ~ "^node-v24\\.[0-9]+\\.[0-9]+-linux-"arch"\\.tar\\.xz$" {print $2}' "$tmp/SHASUMS256.txt")"
[[ "$archive" =~ ^node-v24\.[0-9]+\.[0-9]+-linux-(x64|arm64)\.tar\.xz$ ]] || { echo "Could not identify official Node archive." >&2;exit 1; }
curl --fail --silent --show-error --location --proto '=https' "$base/$archive" -o "$tmp/$archive"
(cd "$tmp"; awk -v name="$archive" '$2==name' SHASUMS256.txt | sha256sum --check >&2)
mkdir "$tmp/runtime";tar -xJf "$tmp/$archive" --strip-components=1 -C "$tmp/runtime"
"$tmp/runtime/bin/node" -e 'if (+process.versions.node.split(".")[0]<24) process.exit(1);require("node:sqlite");' >&2
mv -- "$tmp/runtime" "$dir"
printf '%s\n' "$dir/bin/node"
