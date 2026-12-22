// The map generator as one script for the game (bundled by tools/bundle-generator.mjs into
// godot/assets/generator/generator.js). On the web a worker runs it, elsewhere the QuickJS
// engine inside osmcore. No I/O in here: the game fetches, this computes.
//
//   felony(command, optionsJSON, text) -> Promise<[{ name, data: string | Uint8Array }]>
import { parseOSMText, buildOverpassQuery, fileExtent } from '../../web/src/osm.js';
import { buildNetwork } from '../../web/src/network.js';
import { generate, DEFAULTS } from '../../web/src/generator.js';
import { createProjection, bboxAround } from '../../web/src/geo.js';
import { loadTerrain, HeightGrid } from '../../web/src/terrain.js';
import { packageFiles } from './package.mjs';

const B64 = new Uint8Array(128);
[...'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'].forEach((c, i) => { B64[c.charCodeAt(0)] = i; });
function bytes(s) {
  let n = s.length;
  while (n && s[n - 1] === '=') n--;
  const out = new Uint8Array(Math.floor(n * 3 / 4));
  for (let i = 0, o = 0; o < out.length; i += 4) {
    const v = (B64[s.charCodeAt(i)] << 18) | (B64[s.charCodeAt(i + 1)] << 12) | ((i + 2 < n ? B64[s.charCodeAt(i + 2)] : 0) << 6) | (i + 3 < n ? B64[s.charCodeAt(i + 3)] : 0);
    out[o++] = v >> 16;
    if (o < out.length) out[o++] = (v >> 8) & 255;
    if (o < out.length) out[o++] = v & 255;
  }
  return out;
}
const answer = o => [{ name: 'answer', data: JSON.stringify(o) }];

const COMMANDS = {
  // What to ask Overpass for, and the elevation tiles that cover the square.
  async plan({ lat, lon, half }) {
    const proj = createProjection(lat, lon), tiles = [];
    // loadTerrain asks for every tile it needs before it uses any.
    await loadTerrain(proj, half, { step: half, fetchTile: async url => { tiles.push(url); return FLAT; } });
    return answer({ query: buildOverpassQuery(bboxAround(proj, half)), tiles });
  },
  // Where a file of map data lies: centre and half extent, or the settings of a bundle.
  async extent(_, text) {
    if (isBundle(text)) { const d = JSON.parse(text); return answer({ ...d.origin, half: d.half, country: d.countryCode ?? null }); }
    const e = fileExtent(text);
    return answer({ lat: e.lat, lon: e.lon, half: e.half });
  },
  // tiles: { url: base64 of 256 x 256 RGB }.
  async generate(o, text) {
    let settings = {}, terrain = null, raw = text, buildings = !!o.has_buildings;
    if (isBundle(text)) {
      const d = JSON.parse(text);
      settings = { ...d.settings }; delete settings.traffic;
      raw = d.osm.text; buildings = !!d.hasBuildings;
      if (d.terrain) { const t = d.terrain, b = bytes(t.data); terrain = new HeightGrid(t.x0, t.step, t.n, new Float32Array(b.buffer, 0, b.length >> 2), t.originElevation); }
    }
    const osm = parseOSMText(raw);
    if (!osm.nodes.size) throw new Error('No map data here');
    if (buildings) osm.hasBuildings = true;   // asked for, so none means "none here"
    if (o.tiles && !terrain) terrain = await loadTerrain(createProjection(o.lat, o.lon), o.half, { fetchTile: async url => ({ width: 256, height: 256, channels: 3, data: bytes(o.tiles[url]) }) });
    const opts = { ...DEFAULTS, ...settings, lat: o.lat, lon: o.lon, half: o.half, countryCode: o.country ?? null };
    const R = generate(buildNetwork(osm, opts, terrain), opts);
    if (!R.traffic?.paths?.length) throw new Error('No streets here');
    return packageFiles(R, { name: o.name, title: o.title, lat: o.lat, lon: o.lon, half: o.half, country: o.country ?? null, terrain: !!terrain });
  },
};
const FLAT = { width: 256, height: 256, channels: 3, data: new Uint8Array(256 * 256 * 3) };
const isBundle = t => t.slice(0, 200).trimStart()[0] === '{' && t.slice(0, 200).includes('osm-mesh-bundle');

globalThis.felony = (command, options, text = '') => COMMANDS[command](JSON.parse(options), text);
