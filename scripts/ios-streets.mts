import { execFileSync } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { gunzipSync } from "node:zlib";
import { VectorTile } from "@mapbox/vector-tile";
import Pbf from "pbf";
import { nativeBundle } from "../apps/web/src/protomaps-regions.ts";

// Keep the pinned map's tile coordinates. Group 8x8 tiles per file so the
// phone can look up a short trail without decoding either entire city.
export function prepareStreets(trial: string, output: string) {
  const side = 2 ** 15;
  const tileX = (lon: number) => Math.floor((lon + 180) / 360 * side);
  const tileY = (lat: number) => Math.floor((1 - Math.asinh(Math.tan(lat * Math.PI / 180)) / Math.PI) * side / 2);
  const dir = join(output, "streets");
  mkdirSync(dir, { recursive: true });
  for (const { bounds: [west, south, east, north], name } of nativeBundle.regions) {
    const blocks = new Map<string, Record<string, Record<string, number[][]>>>();
    for (let x = tileX(west); x <= tileX(east); x++) {
      for (let y = tileY(north); y <= tileY(south); y++) {
        const data = execFileSync(join(trial, "tools/pmtiles"),
          ["tile", join(trial, nativeBundle.file), "15", String(x), String(y)]);
        if (!data.length) continue;
        const roads = new VectorTile(new Pbf(gunzipSync(data))).layers.roads;
        if (!roads) continue;
        const lines: Record<string, number[][]> = Object.create(null);
        for (let i = 0; i < roads.length; i++) {
          const feature = roads.feature(i);
          const { name, kind, is_tunnel, kind_detail } = feature.properties;
          if (feature.type !== 2 || !name || typeof name !== "string" || is_tunnel ||
              !["minor_road", "major_road", "path"].includes(String(kind)) || kind_detail === "motorway") continue;
          if (feature.extent !== 4096) throw new Error("Unexpected street tile extent");
          for (const line of feature.loadGeometry()) {
            (lines[name] ??= []).push(line.flatMap(point => [point.x, point.y]));
          }
        }
        if (!Object.keys(lines).length) continue;
        const key = (x >> 3) + "-" + (y >> 3);
        if (!blocks.has(key)) blocks.set(key, {});
        blocks.get(key)![x + "-" + y] = lines;
      }
    }
    if (!blocks.size) throw new Error("No named streets for " + name);
    for (const [key, block] of blocks) writeFileSync(join(dir, key + ".json"), JSON.stringify(block));
    console.log("Indexed named streets for " + name);
  }
}
