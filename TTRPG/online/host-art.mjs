import { createHash } from "node:crypto";
import { readdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";

export const hash = data => createHash("sha256").update(data).digest("hex");

function dimensions(data) {
  if (data.toString("ascii", 1, 4) === "PNG") return [data.readUInt32BE(16), data.readUInt32BE(20)];
  const bits = data.readUInt32LE(21);
  switch (data.toString("ascii", 12, 16)) {
    case "VP8L": return [1 + (bits & 16383), 1 + ((bits >>> 14) & 16383)];
    case "VP8X": return [1 + data.readUIntLE(24, 3), 1 + data.readUIntLE(27, 3)];
    case "VP8 ": return [data.readUInt16LE(26) & 16383, data.readUInt16LE(28) & 16383];
    default: throw Error("Unsupported hosted artwork");
  }
}

// Keep these folders in sync with the Hosted Web preset exclusions.
export async function exportArtwork(directory) {
  const manifest = {};
  const written = new Set();
  for (const folder of ["maps", "expanded-maps", "race-portraits", "icons"]) {
    const root = new URL("../assets/" + folder + "/", import.meta.url);
    const names = (await readdir(root)).filter(name => /\.(webp|png)$/i.test(name)).sort();
    for (let i = 0; i < names.length; i += 32) {
      const entries = await Promise.all(names.slice(i, i + 32).map(async name => {
        const data = await readFile(new URL(encodeURIComponent(name), root));
        const file = "index.art-" + hash(data).slice(0, 32) + ".bin";
        if (!written.has(file)) {
          written.add(file);
          await writeFile(join(directory, file), data);
        }
        return ["res://assets/" + folder + "/" + name, [file, ...dimensions(data)]];
      }));
      for (const [path, entry] of entries) manifest[path] = entry;
    }
  }
  console.log("Hosted artwork:", Object.keys(manifest).length, "paths,", written.size, "unique files");
  return manifest;
}
