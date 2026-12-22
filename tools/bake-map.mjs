// Bakes a map package for the Godot game with the JavaScript generator of web/.
//
//   node tools/bake-map.mjs stuttgart                 the default map, full extent
//   node tools/bake-map.mjs stuttgart --half 500 --name stuttgart-small
//   node tools/bake-map.mjs --osm city.osm --lat 48.77 --lon 9.18 --half 400 --country de --name city --title City
//   options: --terrain (elevation tiles from AWS), --tile 160, --no-images, --out <file>
//
// A package is a zip: manifest.json, tiles/t_<i>_<j>.glb, features.json, objects.json,
// traffic.json, districts.json, minimap.png, tracks.png. Formats: docs/map-package.md.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { FIXTURES, generateMap } from './fixtures.mjs';
import { packageFiles } from './lib/package.mjs';
import { zip } from './lib/zip.mjs';
import { parseOSMText } from '../web/src/osm.js';
import { createProjection } from '../web/src/geo.js';
import { loadTerrain } from '../web/src/terrain.js';
import { WorldGrid } from '../web/src/play/world.js';

const args = { _: [] };
for (let i = 2, A = process.argv; i < A.length; i++) {
  if (!A[i].startsWith('--')) { args._.push(A[i]); continue; }
  const k = A[i].slice(2);
  if (['terrain', 'no-images'].includes(k)) args[k] = true; else args[k] = A[++i];
}
const fixture = args._[0], half0 = args.half ? +args.half : undefined;
let m;
if (args.osm) {
  const b = readFileSync(args.osm);
  m = { osm: parseOSMText((args.osm.endsWith('.gz') ? gunzipSync(b) : b).toString('utf8')), lat: +args.lat, lon: +args.lon, half: half0 ?? 400, countryCode: args.country ?? null };
} else if (FIXTURES[fixture]) { m = FIXTURES[fixture](half0); if (half0) m.half = half0; } else { console.error('Which map? One of', Object.keys(FIXTURES).join(', '), 'or --osm <file>'); process.exit(2); }
const name = args.name ?? fixture ?? 'map';
const out = args.out ?? fileURLToPath(new URL(`../godot/maps/${name}.fmap`, import.meta.url));
const SIZE = +(args.tile ?? 160);
const title = args.title ?? { stuttgart: 'Stuttgart', monaco: 'Monaco', oakland: 'West Oakland', synthetic: 'Test town' }[fixture] ?? name;

const t0 = performance.now(), log = s => console.log(`${((performance.now() - t0) / 1000).toFixed(1).padStart(6)} s  ${s}`);
const terrain = args.terrain ? await loadTerrain(createProjection(m.lat, m.lon), m.half) : null;
const R = generateMap(m, {}, terrain), half = m.half;
log(`generated ${R.meshes.length} meshes, ${R.meshes.reduce((s, q) => s + q.indices.length / 3, 0)} triangles`);
const files = packageFiles(R, { name, title, lat: m.lat, lon: m.lon, half, country: m.countryCode, terrain: !!terrain }, SIZE)
  .map(f => ({ name: f.name, data: Buffer.from(f.data) }));
const put = (n, data) => files.push({ name: n, data });
log(`${files.length - 5} tiles`);

const O = R.objects ?? {};
if (!args['no-images']) {
  const { createRequire } = await import('node:module');
  const { chromium } = createRequire(import.meta.url)('playwright');
  const br = await chromium.launch(), page = await br.newPage();
  await page.addScriptTag({ path: join(dirname(fileURLToPath(import.meta.url)), 'lib/draw-map.js') });
  const W = new WorldGrid(R.meshes, half, R.objects, R.features), arr = a => Array.from(a, v => Math.round(v * 100) / 100);
  let block = '';
  for (let k = 0; k < W.n * W.n; k++) block += W.block[k] > -Infinity || W.ovTop[k] > -Infinity || W.objTop[k] > -Infinity ? '1' : '0';
  const AREA = { lu_urban: '#42423f', lu_residential: '#4a4944', lu_military: '#46473e', lu_education: '#4b4a45', lu_civic: '#4d4b46', lu_industrial: '#4d4a46',
    lu_railway: '#4b4540', lu_commercial: '#55504a', lu_retail: '#58504b', grass: '#35532c', forest_floor: '#24401f', farmland: '#4a4330',
    sand: '#6f6648', pitch: '#2f5f2a', playground: '#5d5240', road: '#4a4d52', water: '#2c5f86', sea: '#1f4f78' };
  const areas = [];
  for (const g of ['landuse', 'landuse_paved', 'landcover', 'parking_lot', 'water']) for (const q of R.meshes) {
    if (q.group !== g || !AREA[q.material]) continue;
    const tri = [];
    for (const v of q.indices) tri.push(q.positions[v * 3], -q.positions[v * 3 + 2]);
    areas.push({ colour: AREA[q.material], tri: arr(tri) });
  }
  const T = R.traffic, walks = (T?.ped.links ?? []), D = R.districts;
  const png = async (fn, d) => Buffer.from((await page.evaluate(([f, x]) => window[f](x), [fn, d])).split(',')[1], 'base64');
  put('minimap.png', await png('drawMinimap', { half, n: W.n, block, areas, paths: (T?.paths ?? []).map(p => arr(p.pts)), walks: walks.map(l => arr(l.pts)),
    stairs: [...(O.stairs ?? []), ...(O.roofLinks ?? [])].map(s => s.path.flatMap(q => [q.x, q.y])),
    districts: D && { lines: D.lines.map(l => ({ id: l.id, pts: arr(l.pts) })), regions: D.regions.map(r => ({ name: r.name, level: r.level, cells: r.cells, label: r.label })) } }));
  put('tracks.png', await png('drawTracks', { half, lanes: (T?.paths ?? []).filter(p => p.kind === 'lane' || p.kind === 'conn').map(p => arr(p.pts)), walks: walks.filter(l => l.cw < 0).map(l => arr(l.pts)) }));
  await br.close();
  log('minimap and tracks');
}
const Z = zip(files);
mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, Z);
log(`${out}: ${(Z.length / 1048576).toFixed(1)} MB in ${files.length} files`);
