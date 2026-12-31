// Bakes a map package that ships with the game. The C++ generator makes the map, inside Godot
// (--godot <binary> or the environment variable GODOT); --web takes the web edition's instead.
//
//   node tools/bake-map.mjs stuttgart                 the default map, full extent
//   node tools/bake-map.mjs stuttgart --half 500 --name stuttgart-small
//   node tools/bake-map.mjs --osm city.osm --lat 48.77 --lon 9.18 --half 400 --country de --name city --title City
//   options: --terrain (elevation tiles from AWS), --tile 160, --no-images, --out <file>,
//            --smooth 10 (metres; longer road segments are curved, 0: none),
//            --stairs 0 (as few roof stairs as in the web edition), --ridges 0 (pitched roofs only where mapped),
//            --tunnels 0 (roads end at the portal), --railtunnels 0 (tracks do), --joined 0 (buildings are not united),
//            --curbs 0 (no kerbstones), --adverts 0 (no posters),
//            --hydrants 0 (only those on the map), --objects 0 (no machines, cabinets, signposts ...),
//            --scenery 0 (plain fences, pitches without goals, tidy yards),
//            --works 0 (no chimneys, docks, airports ...), --sites 0 (no building sites, car parks to drive up ...), --lifts 0 (none up to tall roofs), --tags 0 (houses without the colours, materials, ages the map gives, no arcades), --boards 0 (no motorway signs), --rails 0 (no guard rails), --turns 0 (turning lanes as the web edition cuts them),
//            --highways 0 (motorways and country roads look like streets), --subways 0 (no stairs down to the underground),
//            --junctions 0 (a junction for every node on the map),
//            --clean 0 (streets, pavements and crossings as they come),
//            --churches 0 (churches are houses like all others, pyramid roofs only where mapped)
//
// A package is a zip: manifest.json, tiles/t_<i>_<j>.glb, features.json, objects.json,
// traffic.json, districts.json, minimap.png. Formats: docs/map-package.md.
import { readFileSync, writeFileSync, mkdirSync, mkdtempSync, rmSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { FIXTURES, generateMap, trafficFromJSON } from './fixtures.mjs';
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
  if (['terrain', 'no-images', 'web'].includes(k)) args[k] = true; else args[k] = A[++i];
}
const fixture = args._[0], half0 = args.half ? +args.half : undefined;
let m;
if (args.osm) {
  const b = readFileSync(args.osm);
  const text = (args.osm.endsWith('.gz') ? gunzipSync(b) : b).toString('utf8');
  m = { text, osm: parseOSMText(text), lat: +args.lat, lon: +args.lon, half: half0 ?? 400, countryCode: args.country ?? null };
} else if (FIXTURES[fixture]) { m = FIXTURES[fixture](half0); if (half0) m.half = half0; } else { console.error('Which map? One of', Object.keys(FIXTURES).join(', '), 'or --osm <file>'); process.exit(2); }
const name = args.name ?? fixture ?? 'map';
const out = args.out ?? fileURLToPath(new URL(`../godot/maps/${name}.fmap`, import.meta.url));
const SIZE = +(args.tile ?? 160);
const title = args.title ?? { stuttgart: 'Stuttgart', monaco: 'Monaco', oakland: 'West Oakland', synthetic: 'Test town' }[fixture] ?? name;

const t0 = performance.now(), log = s => console.log(`${((performance.now() - t0) / 1000).toFixed(1).padStart(6)} s  ${s}`);
const terrain = args.terrain ? await loadTerrain(createProjection(m.lat, m.lon), m.half) : null;
const R = generateMap(m, {}, terrain), half = m.half;
log(`generated ${R.meshes.length} meshes, ${R.meshes.reduce((s, q) => s + q.indices.length / 3, 0)} triangles`);
let files = packageFiles(R, { name, title, lat: m.lat, lon: m.lon, half, country: m.countryCode, terrain: !!terrain }, SIZE)
  .map(f => ({ name: f.name, data: Buffer.from(f.data) }));
if (!args.web) {
  const godot = args.godot ?? process.env.GODOT;
  if (!godot || !m.text) { console.error(m.text ? 'Where is Godot? --godot <binary>, or --web' : 'This map has no source file: use --web'); process.exit(2); }
  const dir = mkdtempSync(join(tmpdir(), 'felony-')), h = terrain;
  writeFileSync(join(dir, 'map'), !h ? m.text : JSON.stringify({ format: 'osm-mesh-bundle', origin: { lat: m.lat, lon: m.lon }, half, countryCode: m.countryCode, settings: {}, hasBuildings: false, osm: { text: m.text },
    terrain: { x0: h.x0, step: h.step, n: h.n, data: Buffer.from(h.data.buffer, h.data.byteOffset, h.data.byteLength).toString('base64'), originElevation: h.originElevation } }));
  writeFileSync(join(dir, 'opts'), JSON.stringify({ name, title, lat: m.lat, lon: m.lon, half, country: m.countryCode, smooth: +(args.smooth ?? 10), more_stairs: +(args.stairs ?? 1), earthworks: +(args.earthworks ?? 1), ridged_roofs: +(args.ridges ?? 1), road_tunnels: +(args.tunnels ?? 1), rail_tunnels: +(args.railtunnels ?? 1), joined_buildings: +(args.joined ?? 1), curbstones: +(args.curbs ?? 1), adverts: +(args.adverts ?? 1), hydrants: +(args.hydrants ?? 1), street_objects: +(args.objects ?? 1), scenery: +(args.scenery ?? 1), works: +(args.works ?? 1), sites: +(args.sites ?? 1), road_boards: +(args.boards ?? 1), guard_rails: +(args.rails ?? 1), turn_lanes: +(args.turns ?? 1), highways: +(args.highways ?? 1), subways: +(args.subways ?? 1), churches: +(args.churches ?? 1), merged_junctions: +(args.junctions ?? 1), clean_streets: +(args.clean ?? 1), lifts: +(args.lifts ?? 1), building_tags: +(args.tags ?? 1) }));
  execFileSync(godot, ['--headless', '--path', fileURLToPath(new URL('../godot', import.meta.url)), '-s', 'res://tests/generate.gd', '--', join(dir, 'map'), join(dir, 'opts'), join(dir, 'out')]);
  const get = n => ({ name: n, data: readFileSync(join(dir, 'out', n)) }), manifest = get('manifest.json');
  files = [manifest, ...JSON.parse(manifest.data).tiles.map(t => get(t.file)), ...['features', 'objects', 'traffic', 'districts', 'places'].map(n => get(n + '.json'))];
  R.traffic = trafficFromJSON(files.find(f => f.name === 'traffic.json').data.toString());
  rmSync(dir, { recursive: true });
}
const put = (n, data) => files.push({ name: n, data });
log(`${files.length - 6} tiles`);

const O = args.web ? R.objects ?? {} : JSON.parse(files.find(f => f.name === 'objects.json').data.toString());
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
    stairs: [...(O.stairs ?? []), ...(O.roofLinks ?? O.roof_links ?? [])].map(s => s.path.flatMap(q => [q.x, q.y])),
    districts: D && { lines: D.lines.map(l => ({ id: l.id, pts: arr(l.pts) })), regions: D.regions.map(r => ({ name: r.name, level: r.level, cells: r.cells, label: r.label })) } }));
  await br.close();
  log('minimap and tracks');
}
const Z = zip(files);
mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, Z);
log(`${out}: ${(Z.length / 1048576).toFixed(1)} MB in ${files.length} files`);
