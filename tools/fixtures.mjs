// The test maps shared by the bake tool and the parity checks.
import { readFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { parseOSMText, fileExtent } from '../web/src/osm.js';
import { buildNetwork } from '../web/src/network.js';
import { generate, DEFAULTS } from '../web/src/generator.js';
import { createProjection } from '../web/src/geo.js';
import { loadTerrain } from '../web/src/terrain.js';
import { syntheticOSM, ORIGIN } from '../web/tests/synthetic.mjs';

const at = f => new URL('../web/' + f, import.meta.url);
const text = f => { const b = readFileSync(at(f)); return (f.endsWith('.gz') ? gunzipSync(b) : b).toString('utf8'); };

export const FIXTURES = {
  synthetic: () => ({ osm: syntheticOSM(), ...ORIGIN, half: 300, countryCode: 'de' }),
  monaco: () => ({ osm: parseOSMText(text('tests/fixtures/monaco.osm.gz')), lat: 43.7384, lon: 7.4246, half: 600, countryCode: 'mc' }),
  oakland: () => ({ osm: parseOSMText(text('tests/fixtures/West-Oakland.osm')), lat: 37.8076, lon: -122.3004, half: 250, countryCode: 'us' }),
  stuttgart: half => {
    const raw = text('osm-files/map.osm.gz'), osm = parseOSMText(raw), ext = fileExtent(raw, osm.bounds);
    return { osm, lat: ext.lat, lon: ext.lon, half: half ?? ext.half, countryCode: 'de' };
  },
};

export function generateMap(m, extra = {}, terrain = null) {
  const opts = { ...DEFAULTS, lat: m.lat, lon: m.lon, half: m.half, countryCode: m.countryCode, ...extra };
  return generate(buildNetwork(m.osm, opts, terrain), opts);
}
export async function monacoTerrain(m) {
  return loadTerrain(createProjection(m.lat, m.lon), m.half, { fetchTile: async url => {
    const [z, x, y] = url.match(/(\d+)\/(\d+)\/(\d+)\.png$/).slice(1);
    return readFileSync(at(`tests/fixtures/terrain/${z}/${x}/${y}.png`));
  } });
}

// JSON with typed arrays as plain arrays; numbers rounded to `digits` decimals when given.
export function toJSON(v, digits = null) {
  const k = digits == null ? 0 : 10 ** digits;
  const r = x => (k && !Number.isInteger(x) ? Math.round(x * k) / k : x);
  return JSON.stringify(v, (_, x) => (ArrayBuffer.isView(x) ? Array.from(x, r) : typeof x === 'number' ? (Number.isFinite(x) ? r(x) : null) : x));
}
// The graph as the game reads it, back in the shape the JavaScript simulation expects.
export function trafficFromJSON(text) {
  const T = JSON.parse(text), f = Float32Array.from.bind(Float32Array);
  for (const p of T.paths) { p.pts = f(p.pts); p.cum = f(p.cum); if (p.vc) p.vc = f(p.vc); }
  T.ped.nodes = f(T.ped.nodes);
  for (const l of T.ped.links) l.pts = f(l.pts);
  return T;
}
