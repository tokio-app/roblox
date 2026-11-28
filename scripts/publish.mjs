// Publishes a built place file with Open Cloud's place publishing.
//
//   ROBLOX_API_KEY=... ROBLOX_UNIVERSE_ID=... ROBLOX_PLACE_ID=... node scripts/publish.mjs build/runner.rbxl
//
// The key needs the universe-places:write permission for that universe. It is never printed.

import { readFile } from "node:fs/promises";

const file = process.argv[2];
const { ROBLOX_API_KEY: key, ROBLOX_UNIVERSE_ID: universe, ROBLOX_PLACE_ID: place } = process.env;

if (!file || !/\.rbxlx?$/.test(file)) fail("Usage: node scripts/publish.mjs <place.rbxl>");
if (!key) fail("Set ROBLOX_API_KEY.");
if (!/^\d+$/.test(universe ?? "")) fail("Set ROBLOX_UNIVERSE_ID to the universe's id.");
if (!/^\d+$/.test(place ?? "")) fail("Set ROBLOX_PLACE_ID to the place's id.");

const body = await readFile(file);
const url = `https://apis.roblox.com/universes/v1/${universe}/places/${place}/versions?versionType=Published`;
const res = await fetch(url, {
  method: "POST",
  headers: {
    "x-api-key": key,
    "Content-Type": file.endsWith(".rbxlx") ? "application/xml" : "application/octet-stream",
  },
  body,
});
const text = await res.text();
if (!res.ok) fail(`Publishing failed: ${res.status} ${text.replaceAll(key, "<key>")}`);
const { versionNumber } = JSON.parse(text);
console.log(`Published ${file} to place ${place} as version ${versionNumber}.`);

function fail(message) {
  console.error(message);
  process.exit(1);
}
