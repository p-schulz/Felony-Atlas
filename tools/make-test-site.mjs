// The ground of the ragdoll test site (godot/scripts/game/sandbox.gd) as an OpenStreetMap file: a
// square, a test track around it, a footbridge with stairs, walls and roofs to fall from.
//
//   node tools/make-test-site.mjs test-site.json
//   node tools/bake-map.mjs --osm test-site.json --lat 48.137 --lon 11.575 --half 150 --country de --name test-site --title "Ragdoll test site"
import { writeFileSync } from 'node:fs';
const LAT = 48.137, LON = 11.575, a = LAT * Math.PI / 180, w = 1 - 0.00669437999 * Math.sin(a) ** 2;
const ky = 180 / Math.PI / (6378137 * (1 - 0.00669437999) / w ** 1.5), kx = 180 / Math.PI / (6378137 / Math.sqrt(w) * Math.cos(a));
const elements = [], known = new Map();
const node = (x, y, tags) => {
  const k = `${x},${y}`;
  if (!tags && known.has(k)) return known.get(k);
  const id = elements.length + 1;
  elements.push({ type: 'node', id, lat: LAT + y * ky, lon: LON + x * kx, ...(tags && { tags }) });
  if (!tags) known.set(k, id);
  return id;
};
const way = (pts, tags) => { const nodes = pts.map(([x, y]) => node(x, y)); elements.push({ type: 'way', id: elements.length + 1, nodes, tags }); };
const box = (x, y, l, b, tags) => way([[x, y], [x + l, y], [x + l, y + b], [x, y + b], [x, y]], tags);

// The square, the paths over it, and the player's start in the middle.
box(-60, -40, 120, 80, { highway: 'pedestrian', area: 'yes', surface: 'paving_stones', name: 'Aufprallplatz' });
way([[-60, 0], [0, 0], [60, 0]], { highway: 'footway' });
way([[0, -40], [0, 0], [0, 40]], { highway: 'footway' });
// Once around, with a straight of 220 m.
way([[-110, -58], [30, -58], [110, -58]], { highway: 'secondary', lanes: '2', sidewalk: 'both', name: 'Knautschzone' });
way([[110, -58], [110, 86]], { highway: 'residential', sidewalk: 'both', name: 'Bremsweg' });
way([[110, 86], [-110, 86]], { highway: 'residential', sidewalk: 'both', name: 'Knautschzone' });
way([[-110, 86], [-110, -58]], { highway: 'residential', sidewalk: 'both', name: 'Bremsweg' });
// A footbridge over the straight, stairs at both ends.
way([[-6, -44], [16, -44]], { highway: 'steps', width: '3' });
way([[16, -44], [30, -44], [30, -74], [16, -74]], { highway: 'footway', bridge: 'yes', layer: '1', width: '3' });
way([[16, -74], [-6, -74]], { highway: 'steps', width: '3' });
way([[-6, -44], [-6, -40]], { highway: 'footway' });
// Stairs on the square itself: long on one side, steep on the other.
way([[-46, 26], [-32, 26]], { highway: 'steps', width: '5' });
way([[-32, 26], [-14, 26]], { highway: 'footway', bridge: 'yes', layer: '1', width: '5' });
way([[-14, 26], [10, 26]], { highway: 'steps', width: '5' });
// (a bridge only rises where something passes under it)
way([[-23, 19], [-23, 33]], { highway: 'service', width: '4' });
// Roofs of every height along the north side; the lowest is a garage.
[[-56, 3], [-34, 5], [-12, 8], [10, 12], [32, 20]].forEach(([x, h]) => box(x, 50, 17, 16, { building: h > 10 ? 'office' : 'commercial', height: String(h), 'roof:shape': 'flat' }));
// Things to be thrown against and over.
way([[-48, -24], [-48, 18]], { barrier: 'wall', height: '2.2' });
way([[48, -24], [48, -4]], { barrier: 'fence' });
way([[48, 4], [48, 24]], { barrier: 'hedge' });
for (let i = 0; i < 6; i++) node(-30 + i * 1.5, -30, { barrier: 'bollard' });
for (const x of [-20, -10, 10, 20]) { node(x, 34, { amenity: 'bench' }); node(x + 2, 34, { amenity: 'waste_basket' }); }
for (const [x, y] of [[-40, 34], [40, 34], [-40, -34], [40, -34]]) node(x, y, { highway: 'street_lamp' });
node(34, 28, { advertising: 'column' }); node(-52, 28, { emergency: 'fire_hydrant' }); node(30, -30, { amenity: 'post_box' }); node(33, -30, { amenity: 'vending_machine', vending: 'drinks' });
for (const x of [-80, 80]) for (const y of [-20, 10, 40]) node(x, y, { natural: 'tree', leaf_type: 'broadleaved', height: '9' });
writeFileSync(process.argv[2] ?? 'test-site.json', JSON.stringify({ version: 0.6, elements }));
