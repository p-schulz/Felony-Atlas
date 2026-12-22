// The files of a map package, made from the generator's result. No Node here: the game runs
// this too, inside its own script engine (tools/lib/generator-entry.mjs).
import { tileMeshes, writeGLB } from './glb.mjs';

// JSON with typed arrays as plain arrays; numbers rounded to `digits` decimals when given.
export function toJSON(v, digits = null) {
  const k = digits == null ? 0 : 10 ** digits;
  const r = x => (k && !Number.isInteger(x) ? Math.round(x * k) / k : x);
  return JSON.stringify(v, (_, x) => (ArrayBuffer.isView(x) ? Array.from(x, r) : typeof x === 'number' ? (Number.isFinite(x) ? r(x) : null) : x));
}

// -> [{ name, data: string or Uint8Array }], the manifest first. Formats: docs/map-package.md.
export function packageFiles(R, info, SIZE = 160) {
  const files = [], put = (name, data) => files.push({ name, data }), half = info.half;
  // Tiles. The generator's parked cars become vehicles in the game, so their meshes stay out.
  const meshes = R.meshes.filter(q => q.group !== 'car' && q.indices.length), tiles = [];
  for (const [k, T] of [...tileMeshes(meshes, half, SIZE)].sort(([, a], [, b]) => a.j - b.j || a.i - b.i)) {
    const { glb, box } = writeGLB(T.parts, { tile: [T.i, T.j] });
    put(`tiles/t_${k}.glb`, glb);
    tiles.push({ i: T.i, j: T.j, file: `tiles/t_${k}.glb`, min: box[0], max: box[1] });
  }

  // Features: the class of every surface, and what the walk grid needs to know.
  const kinds = [], kindOf = new Map(), kind = [], under = [], passage = [];
  R.features.forEach((f, i) => {
    const c = [f.kind, f.cls].filter(Boolean).join(':');
    if (!kindOf.has(c)) { kindOf.set(c, kinds.length); kinds.push(c); }
    kind.push(kindOf.get(c));
    if (f.under != null) under.push([i, f.under]);
    if (f.tags && (f.tags.tunnel === 'building_passage' || f.tags.covered === 'yes')) passage.push(i);
  });
  put('features.json', toJSON({ kinds, kind, way: R.features.map(f => f.wayIds?.[0] ?? 0), under, passage }));

  // Objects, and one candidate spot per 8 m cell of each area kind (where the tank may stand).
  const O = R.objects ?? {}, spots = { military: [], industrial: [], lot: [], open: [] }, taken = new Set();
  for (const q of R.meshes) {
    const list = q.material === 'lu_military' ? 'military' : q.material === 'lu_industrial' ? 'industrial' : q.group === 'parking_lot' ? 'lot' : q.group === 'landuse_paved' || q.group === 'landcover' ? 'open' : null;
    if (!list) continue;
    const P = q.positions, I = q.indices;
    for (let t = 0; t < I.length; t += 3) {
      const a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3, x = (P[a] + P[b] + P[c]) / 3, y = -(P[a + 2] + P[b + 2] + P[c + 2]) / 3, k = `${Math.floor(x / 8)},${Math.floor(y / 8)}`;
      if (taken.has(k)) continue;
      taken.add(k); spots[list].push(x, y);
    }
  }
  put('objects.json', toJSON({ points: O.points ?? [], lines: O.lines ?? [], knock: O.knock ?? [], lamps: O.lamps ?? [], neon: O.neon ?? [], trees: O.trees ?? [], parked: O.parked ?? [],
    stairs: (O.stairs ?? []).map(s => ({ path: s.path, top: s.top })), roof_links: (O.roofLinks ?? []).map(s => ({ kind: s.kind, path: s.path })), spots }, 3));
  put('traffic.json', toJSON(R.traffic ?? null, 4));
  put('districts.json', toJSON(R.districts ?? null, 2));
  files.unshift({ name: 'manifest.json', data: JSON.stringify({
    format: 1, name: info.name, title: info.title, lat: info.lat, lon: info.lon, half, country: info.country, left_hand: !!R.traffic?.leftHand, terrain: info.terrain, tile_size: SIZE,
    attribution: '© OpenStreetMap contributors', license: 'ODbL 1.0, https://www.openstreetmap.org/copyright',
    materials: [...new Set(meshes.map(q => q.material))].sort(), tiles }, null, 1) });
  return files;
}
