// The tutorial town as an OpenStreetMap file: everything the game knows on one square kilometre. A square
// with shops, an underground with three stations, a motorway around it all, industry in the east, a park in the
// west, houses in the north, a lake with a harbour in the south. The missions there: story.json, "map".
//
//   node tools/make-tutorial-map.mjs musterstadt.json
//   node tools/bake-map.mjs --osm musterstadt.json --lat 48.4 --lon 10.2 --half 560 --country de --name musterstadt --title "Musterstadt"
//
// x is east, y is north, in metres from the middle of the square.
import { writeFileSync } from 'node:fs';
const LAT = 48.4, LON = 10.2, a = LAT * Math.PI / 180, w = 1 - 0.00669437999 * Math.sin(a) ** 2;
const ky = 180 / Math.PI / (6378137 * (1 - 0.00669437999) / w ** 1.5), kx = 180 / Math.PI / (6378137 / Math.sqrt(w) * Math.cos(a));
const elements = [], known = new Map();
let seed = 7;
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647, pick = l => l[Math.floor(rnd() * l.length)];
const node = (x, y, tags) => {
  const k = `${x.toFixed(2)},${y.toFixed(2)}`;
  if (known.has(k)) { const n = known.get(k); if (tags) n.tags = { ...n.tags, ...tags }; return n.id; }
  const n = { type: 'node', id: elements.length + 1, lat: LAT + y * ky, lon: LON + x * kx, ...(tags && { tags }) };
  elements.push(n); known.set(k, n);
  return n.id;
};
const way = (pts, tags, id) => { const nodes = pts.map(([x, y]) => node(x, y)); elements.push({ type: 'way', id: id ?? elements.length + 1, nodes, tags }); };
const area = (pts, tags, id) => way([...pts, pts[0]], tags, id);
const box = (x, y, l, b, tags, id) => area([[x, y], [x + l, y], [x + l, y + b], [x, y + b]], tags, id);
const round = (x, y, r, tags, n = 16) => area(Array.from({ length: n }, (_, i) => [x + r * Math.cos(i / n * 2 * Math.PI), y + r * Math.sin(i / n * 2 * Math.PI)]), tags);
const many = (n, f) => { for (let i = 0; i < n; i++) f(i); };

// ---------- streets of the centre: a grid of 120 x 100 m, the square in the middle ----------
const X = [-240, -120, 0, 120, 240], Y = [-200, -100, 100, 200];
const NS = ['Westring', 'Uhrmachergasse', 'Hauptstraße', 'Bäckergasse', 'Ostring'], EW = ['Seestraße', 'Marktstraße', 'Rathausstraße', 'Gartenstraße'];
const street = (cls, name, more) => ({ highway: cls, name, sidewalk: 'both', surface: 'asphalt', lit: 'yes', ...more });
/** The corners of the grid, and those of the lanes between them. */
const cuts = (l, at) => [...l, ...at].sort((a, b) => a - b);
Y.forEach((y, i) => way(cuts(X, i === 3 ? [-180, -60, 60] : [-60, 60]).map(x => [x, y]), street(i === 0 || i === 3 ? 'secondary' : 'residential', EW[i], { lanes: '2', maxspeed: i === 0 || i === 3 ? '50' : '30' })));
X.forEach((x, i) => {
  const t = street(i === 0 || i === 4 ? 'secondary' : 'residential', NS[i], { lanes: '2', maxspeed: i === 0 || i === 4 ? '50' : '30' });
  if (x) way(cuts([-200, -100, 0, 100, 200], [-150, 150]).map(y => [x, y]), t);
});
// The main street goes under the square: a road tunnel.
way([[0, -200], [0, -170]], street('secondary', 'Hauptstraße', { lanes: '2' }));
way([[0, 170], [0, 200]], street('secondary', 'Hauptstraße', { lanes: '2' }));
// Lanes through the blocks: across the outer ones, along the inner ones.
const LANE = name => street('residential', name, { lanes: '2', maxspeed: '30' });
way([[-240, 150], [-120, 150]], LANE('Lindengasse')); way([[120, 150], [240, 150]], LANE('Spritzengasse'));
way([[-240, -150], [-120, -150]], LANE('Fischergasse')); way([[120, -150], [240, -150]], LANE('Ankergasse'));
way([[-60, 100], [-60, 200]], LANE('Färbergasse')); way([[60, 100], [60, 200]], LANE('Theatergasse'));
way([[-60, -200], [-60, -100]], LANE('Kellergasse')); way([[60, -200], [60, -100]], LANE('Netzgasse'));
way([[-240, 0], [-120, 0]], LANE('Amtsstraße')); way([[120, 0], [240, 0]], LANE('Wachtstraße'));
way([[0, -170], [0, 170]], { highway: 'secondary', name: 'Markttunnel', lanes: '2', tunnel: 'yes', layer: '-1', maxspeed: '50', lit: 'yes' });
for (const y of [-100, 100]) for (const x of X) node(x, y, { highway: 'crossing' });
for (const y of [-200, 200]) for (const x of [-240, 0, 240]) node(x, y, { highway: 'traffic_signals' });
node(90, -200, { highway: 'speed_camera', direction: '90' });
for (const [x, y] of [[-30, 48], [48, -30], [-118, 60]]) node(x, y, { man_made: 'surveillance', surveillance: 'public', 'camera:direction': '180' });

// ---------- the square ----------
box(-62, -44, 124, 88, { highway: 'pedestrian', area: 'yes', surface: 'paving_stones', name: 'Marktplatz' });
for (const s of [-1, 1]) {
  way([[s * 120, 0], [s * 62, 0], [0, 0]], { highway: 'pedestrian', name: s < 0 ? 'Goldschmiedgasse' : 'Kramergasse', width: '7', surface: 'sett' });
  way([[s * 34, 44], [s * 34, 100]], { highway: 'pedestrian', width: '6', surface: 'sett' });
  way([[s * 34, -44], [s * 34, -100]], { highway: 'pedestrian', width: '6', surface: 'sett' });
}
way([[0, 0], [-34, 44]], { highway: 'footway' }); way([[0, 0], [34, 44]], { highway: 'footway' });
way([[0, 0], [-34, -44]], { highway: 'footway' }); way([[0, 0], [34, -44]], { highway: 'footway' });
round(0, 20, 4.5, { amenity: 'fountain', name: 'Eulenbrunnen' });
node(0, -22, { amenity: 'marketplace', name: 'Wochenmarkt' });
node(-24, 22, { historic: 'memorial', name: 'Denkmal für niemand Bestimmtes' });
for (const [x, y] of [[-46, 30], [46, 30], [-46, -30], [46, -30], [-20, -34], [20, -34]]) node(x, y, { natural: 'tree', leaf_type: 'broadleaved', height: '9' });
for (const [x, y] of [[-12, 30], [12, 30], [-14, 12], [14, 12], [-50, 6], [50, 6]]) { node(x, y, { amenity: 'bench' }); node(x + 2.2, y, { amenity: 'waste_basket' }); }
for (const [x, y] of [[-56, 38], [56, 38], [-56, -38], [56, -38], [0, 40], [0, -40]]) node(x, y, { highway: 'street_lamp' });
node(-52, 18, { advertising: 'column' }); node(52, -18, { amenity: 'post_box' }); node(54, -14, { amenity: 'vending_machine', vending: 'drinks' }); node(-54, -20, { amenity: 'telephone' });
node(42, 38, { emergency: 'fire_hydrant' }); node(-38, 38, { tourism: 'information', information: 'map' }); node(38, 14, { amenity: 'clock' }); node(-30, -38, { amenity: 'bicycle_parking' });

// ---------- houses in a row: every one a shop, or not ----------
// What a front looks like comes from the kind of house, its storeys and a hash of its number (facade_for in
// core/src/gen/buildings.cpp). The kind is dealt out here and the number is one that gives the front wanted.
const hash = id => { let x = Math.abs(id | 0) * 2654435761 >>> 0; x = (x ^ x >>> 15) >>> 0; return x / 4294967296; };
let number = 100000;
const numbered = ([lo, hi]) => { for (;;) { const h = hash(++number * 7 + 3); if (h >= lo && h < hi) return number; } };
const LOOKS = [
  { front: 'plaster', roof: 'red', storeys: [3, 5], of: [0, 0.75], tags: { building: 'apartments', 'roof:shape': 'gabled', 'roof:colour': 'red' } },
  { front: 'brick', roof: 'flat', storeys: [3, 4], of: [0, 0.45], tags: { building: 'apartments', 'roof:shape': 'flat' } },
  { front: 'office', roof: 'flat', storeys: [4, 6], of: [0, 0.55], tags: { building: 'commercial', 'roof:shape': 'flat' } },
  { front: 'plaster', roof: 'flat', storeys: [5, 6], of: [0.75, 1], tags: { building: 'apartments', 'roof:shape': 'flat' } },
  { front: 'brick', roof: 'red', storeys: [3, 4], of: [0.75, 1], tags: { building: 'apartments', 'roof:shape': 'gabled', 'roof:colour': 'red' } },
  { front: 'concrete', roof: 'flat', storeys: [5, 7], of: [0, 0.45], tags: { building: 'apartments', 'roof:shape': 'flat' } },
  { front: 'stone', roof: 'flat', storeys: [3, 5], of: [0.55, 0.85], tags: { building: 'commercial', 'roof:shape': 'flat' } },
  { front: 'dark', roof: 'flat', storeys: [3, 4], of: [0.6, 1], tags: { building: 'manufacture', 'roof:shape': 'flat' } },
  // Fronts the map asks for by name (core/src/gen/walls.cpp).
  { front: 'timber', roof: 'red', storeys: [3, 4], of: [0, 1], tags: { building: 'apartments', 'building:material': 'timber_framing', 'roof:shape': 'gabled', start_date: '1680' } },
  { front: 'sandstone', roof: 'slate', storeys: [3, 4], of: [0, 1], tags: { building: 'apartments', 'building:material': 'sandstone', 'roof:shape': 'mansard', 'roof:colour': '#55585c', start_date: '1902' } },
  { front: 'stucco', roof: 'slate', storeys: [4, 5], of: [0, 1], tags: { building: 'apartments', 'building:architecture': 'historicism', 'building:colour': '#d9b98c', 'roof:shape': 'half-hipped', 'roof:material': 'slate', start_date: '1893' } },
  { front: 'modern', roof: 'flat', storeys: [4, 5], of: [0, 1], tags: { building: 'apartments', 'building:colour': 'white', 'roof:shape': 'flat', start_date: '2009' } },
];
/** The next house: never the front or the height of the one before, and none that turned up a moment ago. */
const last = [];
const next = () => {
  const l = LOOKS.filter(q => !last.slice(-3).includes(q) && q.front !== last.at(-1)?.front), q = pick(l);
  last.push(q);
  let n; do n = q.storeys[0] + Math.floor(rnd() * (q.storeys[1] - q.storeys[0] + 1)); while (n === last.storeys);
  last.storeys = n;
  return [{ ...q.tags, 'building:levels': String(n) }, numbered(q.of)];
};
/** From (x, y) along l to the east or, with up, to the north; b deep. what: tags for each house, null: homes, 0: a gap. No two are equally wide. */
const row = (x, y, l, b, what, up = false) => {
  const wide = what.map(() => 0.82 + rnd() * 0.36), all = wide.reduce((p, q) => p + q, 0);
  let at = 0;
  what.forEach((t, i) => {
    const s = i === what.length - 1 ? l - at : Math.round(wide[i] / all * l * 10) / 10, from = +at.toFixed(2);
    at += s;
    if (t === 0) { if (rnd() < 0.7) node(+(up ? x + b / 2 : x + from + s / 2).toFixed(1), +(up ? y + from + s / 2 : y + b / 2).toFixed(1), { natural: 'tree', leaf_type: 'broadleaved', height: String(5 + Math.floor(rnd() * 4)) }); return; }
    const [look, id] = next(), tags = { ...look, ...(t ?? {}) };
    if (up) box(x, y + from, b, +s.toFixed(2), tags, id); else box(x + from, y, +s.toFixed(2), b, tags, id);
  });
};
const H = 'Mo-Fr 08:00-19:00; Sa 08:00-16:00', shop = (kind, name, more) => ({ shop: kind, name, opening_hours: H, ...more }), am = (kind, name, more) => ({ amenity: kind, name, ...more });
const RETAIL = { building: 'retail' };
// Around the square: north side with the town hall, south side with the museum.
row(-108, 58, 66, 28, [shop('bakery', 'Bäckerei Krume'), null, am('bank', 'Sparbuchbank', { building: 'office' }), null, am('cafe', 'Café Pause')]);
box(-28, 58, 56, 26, { building: 'civic', amenity: 'townhall', name: 'Rathaus', height: '19', 'roof:shape': 'hipped', 'roof:colour': '#8f3f2c', 'building:colour': '#d8c9a8', 'building:architecture': 'neo-renaissance', heritage: '2', start_date: '1888' });
// Its arcade: a footpath through the house, along the square.
way([[-32, 59.7], [32, 59.7]], { highway: 'footway', covered: 'arcade' });
row(42, 58, 66, 28, [am('pharmacy', 'Eulen-Apotheke'), null, shop('clothes', 'Zweite Reihe'), null, am('restaurant', 'Zum letzten Heller')]);
row(-108, -86, 66, 28, [shop('books', 'Buchhandlung Eselsohr'), null, shop('electronics', 'Elektro Funke'), null, shop('kiosk', 'Kiosk am Eck')]);
area([[-26, -86], [26, -86], [26, -58], [0, -58], [-26, -58]], { building: 'public', tourism: 'museum', name: 'Museum für verlegte Straßen', height: '15', 'building:colour': '#cbbfa8', 'building:architecture': 'neoclassicism', heritage: '2', start_date: '1838' });
node(0, -58, { entrance: 'main' });
row(42, -86, 66, 28, [shop('shoes', 'Schuh Schnell'), null, shop('hairdresser', 'Haarscharf'), null, am('bar', 'Bar Null')]);
// The lanes west and east of it: the goldsmiths, and the rest.
row(-110, 8, 44, 32, [RETAIL, null, RETAIL]);
row(-110, -40, 44, 32, [shop('optician', 'Optik Durchblick'), RETAIL, null]);
// As points behind their windows: the doors are on the lane then, not on the next road.
for (const [x, y, name] of [[-103, 8.6, 'Juwelier Karat'], [-73, 8.6, 'Goldschmiede Feingehalt'], [-88, -8.6, 'Uhren Unruh']]) node(x, y, shop('jewelry', name));
row(66, 8, 44, 32, [shop('pawnbroker', 'Pfandhaus Notnagel'), null, shop('florist', 'Blumen Welk')]);
row(66, -40, 44, 32, [am('fast_food', 'Dreh dich um', { cuisine: 'kebab' }), null, shop('convenience', 'Spätkauf')]);
// The outer blocks, a lane across: a row on the street, gardens, a row on the lane, and the same again.
const OUTER = [
  [-228, 112, [null, shop('butcher', 'Metzgerei Hieb'), null, null, null, null], [null, 0, null, null, 0, null], [null, null, 0, null, null, null], [null, null, shop('laundry', 'Waschsalon'), null, null, null]],
  [132, 112, [null, null, null, shop('beauty', 'Schönheitssalon'), null, null], [null, null, 0, null, null, 0], [0, null, null, null, 0, null], [null, null, null, null, { tourism: 'hostel', name: 'Herberge' }, null]],
  [-228, -188, [null, null, null, null, shop('bakery', 'Backstube'), null], [null, null, null, 0, null, null], [0, null, null, null, null, 0], [null, null, null, shop('alcohol', 'Getränke Pegel'), null, null]],
  [132, -188, [null, null, null, null, null, null], [null, 0, null, null, null, 0], [null, null, 0, null, null, null], [null, am('pub', 'Zum Anker'), null, null, null, null]],
];
for (const [x, y, a, b, c, d] of OUTER) {
  row(x, y, 96, 13, a); row(x, y + 18.5, 96, 11, b);
  row(x, y + 46.5, 96, 11, c); row(x, y + 63, 96, 13, d);
}
// The inner ones, a lane along: houses on all four sides of a yard, twice. [x, y, south, north, west, east]
const INNER = [
  [-108, 112, [null, { tourism: 'hotel', name: 'Hotel Musterhof' }, null], [null, null, null], [null, null, null], [null, 0, null]],
  [-52, 112, [shop('tattoo', 'Tinte'), null, null], [null, null], [null, null, null], [null, null]],
  [12, 112, [am('theatre', 'Kammerspiele'), null, null], [null, null], [null, null], [null, null, null]],
  [68, 112, [null, null, null], [null, am('cinema', 'Lichtspiele'), null], [null, 0, null], [null, null, null]],
  [-108, -188, [null, am('nightclub', 'Keller'), null], [null, null, null], [null, null, null], [null, null, 0]],
  [-52, -188, [null, null], [null, null, shop('mobile_phone', 'Funkloch')], [null, null, null], [null, null]],
  [12, -188, [am('restaurant', 'Ristorante Prova', { cuisine: 'pizza' }), null], [null, null, null], [null, null], [null, null, null]],
  [68, -188, [null, null, null], [null, null, null], [0, null, null], [null, null, null]],
];
for (const [x, y, south, north, west, east] of INNER) {
  // Beside the ramps of the tunnel the houses stand back.
  const back = x === -52 || x === 12 ? 6 : 0, X0 = x === 12 ? x + back : x, l = 40 - back;
  row(X0, y, l, 13, south); row(X0, y + 63, l, 13, north);
  row(X0, y + 16, 44, 12, west, true); row(X0 + l - 12, y + 16, 44, 12, east, true);
  node(X0 + l / 2, y + 38, { natural: 'tree', leaf_type: 'broadleaved', height: '8' });
}
// Office blocks and services on the outer sides of the centre.
box(-228, -88, 42, 36, { building: 'office', name: 'Katasteramt', office: 'government', height: '24', 'roof:shape': 'flat' }, numbered([0, 0.55]));
row(-182, -88, 50, 14, [null, null, null]); row(-228, -23, 96, 14, [null, null, null, null, null, null]);
row(-146, -70, 44, 14, [null, null, null], true);
box(-228, 14, 88, 34, { building: 'hospital', amenity: 'hospital', name: 'Klinikum Musterstadt', height: '22', 'roof:shape': 'flat', emergency: 'yes' });
row(-228, 74, 96, 14, [null, null, null, null, null, null]);
box(134, 14, 90, 30, { building: 'public', amenity: 'police', name: 'Polizeirevier Mitte', height: '13', 'roof:shape': 'flat' });
box(134, 56, 58, 28, { building: 'fire_station', amenity: 'fire_station', name: 'Feuerwache 1', height: '10', 'roof:shape': 'flat' });
row(198, 56, 28, 28, [null, null]);
box(134, -52, 40, 40, { building: 'office', name: 'Kontor Ost', height: '46', 'roof:shape': 'flat' });
box(180, -56, 50, 48, { landuse: 'construction', name: 'Kontor Ost II' });
box(134, -91, 90, 28, { building: 'parking', amenity: 'parking', parking: 'multi-storey', 'building:levels': '3', name: 'Parkhaus Ost' }, 484);        // the number decides who parks where
way([[120, -59.5], [240, -59.5]], { highway: 'service', service: 'parking_aisle' });
for (const x of X) for (const y of [-150, -60, 60, 150]) if (x) for (const s of [-1, 1]) node(x + s * 6.5, y + s * 9, s < 0 ? { highway: 'street_lamp' } : { natural: 'tree', leaf_type: 'broadleaved', height: '7' });
for (const y of Y) for (const x of [-180, -60, 60, 180]) { node(x + 12, y + 6.5, { highway: 'street_lamp' }); node(x - 12, y - 6.5, { amenity: 'waste_basket' }); }

// ---------- trams on two streets ----------
for (const s of [-1.6, 1.6]) way([[-240, 200 + s], [0, 200 + s], [240, 200 + s]], { railway: 'tram', gauge: '1435', electrified: 'contact_line' });
for (const [x, name] of [[-180, 'Klinikum'], [-90, 'Gartenstraße'], [190, 'Feuerwache']]) node(x, 201.6, { railway: 'tram_stop', name });

// ---------- the underground ----------
const LINE = 24;                   // m north of the middle
for (const s of [-6, 6]) way([[-430, LINE + s], [-120, LINE + s], [120, LINE + s], [430, LINE + s]], { railway: 'subway', tunnel: 'yes', layer: '-2', name: 'U1', gauge: '1435' });
for (const [x, name] of [[-320, 'Stadtpark'], [0, 'Marktplatz'], [320, 'Industriepark']]) box(x - 50, LINE - 4.2, 100, 8.4, { railway: 'platform', public_transport: 'platform', tunnel: 'yes', layer: '-2', name });
for (const [x, y, name] of [[-44, 14, 'Marktplatz'], [44, -12, 'Marktplatz'], [-300, 14, 'Stadtpark'], [300, 12, 'Industriepark']]) node(x, y, { railway: 'subway_entrance', name });

// ---------- the motorway: twice around, one way each ----------
const ring = (r, corner, turn) => {
  const p = [];
  for (const [cx, cy, from] of [[1, -1, -90], [1, 1, 0], [-1, 1, 90], [-1, -1, 180]]) for (let i = 0; i <= 8; i++) {
    const t = (from + i * 11.25) * Math.PI / 180, o = r - corner;
    p.push([+(cx * o + corner * Math.cos(t)).toFixed(2), +(cy * o + corner * Math.sin(t)).toFixed(2)]);
  }
  return turn ? p.reverse() : p;
};
const M = { highway: 'motorway', oneway: 'yes', lanes: '2', maxspeed: '120', ref: 'A 999', surface: 'concrete', lit: 'no' };
const L = { highway: 'motorway_link', oneway: 'yes', lanes: '1', maxspeed: '60', surface: 'asphalt' };
const OUT = 477, IN = 463;         // traffic keeps right: outside against the clock
/** The ring with the ends of the ramps in it, cut there. */
const carriageway = (r, corner, cw, stops) => {
  const p = ring(r, corner, cw), out = [];
  p.forEach((q, i) => {
    const n = p[(i + 1) % p.length];
    out.push(q);
    const on = stops.filter(([x, y]) => (Math.abs(q[0] - n[0]) < 0.1 && Math.abs(x - q[0]) < 0.1 && (y - q[1]) * (y - n[1]) < 0) || (Math.abs(q[1] - n[1]) < 0.1 && Math.abs(y - q[1]) < 0.1 && (x - q[0]) * (x - n[0]) < 0));
    on.sort((u, v) => Math.hypot(u[0] - q[0], u[1] - q[1]) - Math.hypot(v[0] - q[0], v[1] - q[1])).forEach(s => out.push(s));
  });
  const cuts = out.map((q, i) => stops.some(s => s[0] === q[0] && s[1] === q[1]) ? i : -1).filter(i => i >= 0);
  cuts.forEach((c, k) => { const e = cuts[(k + 1) % cuts.length], part = []; for (let i = c; ; i = (i + 1) % out.length) { part.push(out[i]); if (i === e && part.length > 1) break; } way(part, M); });
};
const FAR = 190, SIDE = 24;        // where ramps leave, and how far beside the motorway they meet the road
const outStops = [], inStops = [];
for (const [s, name, nr, to] of [[1, 'Musterstadt-Ost', '1', 'Industriegebiet;Zentrum'], [-1, 'Musterstadt-West', '2', 'Stadtpark;Zentrum']]) {
  const o = s * OUT, i = s * IN, oo = s * (OUT + SIDE), ii = s * (IN - SIDE);
  outStops.push([o, -s * FAR], [o, s * FAR]); inStops.push([i, s * FAR], [i, -s * FAR]);
  const curve = (x0, x1, y0, y1) => [[x0, y0], [x0 + (x1 - x0) * 0.35, y0 + (y1 - y0) * 0.3], [x0 + (x1 - x0) * 0.85, y0 + (y1 - y0) * 0.62], [x1, y1]];
  const off = { ...L, destination: to }, exit = { highway: 'motorway_junction', ref: nr, name };
  way(curve(o, oo, -s * FAR, 0), off); way(curve(o, oo, s * FAR, 0).reverse(), { ...L, destination: 'Ring' });
  way(curve(i, ii, s * FAR, 0), off); way(curve(i, ii, -s * FAR, 0).reverse(), { ...L, destination: 'Ring' });
  node(o, -s * FAR, exit); node(i, s * FAR, exit);
  // The road into town crosses above.
  const R = street('secondary', s > 0 ? 'Industriestraße' : 'Parkallee', { lanes: '2', maxspeed: '50' });
  way(s > 0 ? [[240, 0], [251, 0], [340, 0], [ii, 0]] : [[-240, 0], [-340, 0], [ii, 0]], R);
  way([[ii, 0], [oo, 0]], { ...R, bridge: 'yes', layer: '1' });
  way([[oo, 0], [s * 535, 0]], R);
  way([[s * 535, 0], [s * 535, 60]], { ...R, highway: 'residential' });
  node(s * 535, 60, { highway: 'turning_circle' });
}
carriageway(OUT, 170, false, outStops);
carriageway(IN, 156, true, inStops);

// ---------- west: the park ----------
area([[-425, 175], [-255, 175], [-255, 12], [-425, 12]], { leisure: 'park', name: 'Stadtpark' });
area([[-425, -12], [-255, -12], [-255, -175], [-425, -175]], { leisure: 'park', name: 'Eulenwiese' });
area([[-385, 95], [-365, 118], [-330, 122], [-305, 104], [-315, 82], [-350, 74]], { natural: 'water', water: 'pond' });
way([[-240, 100], [-290, 135], [-345, 140], [-405, 110], [-405, 55], [-340, 50], [-290, 60], [-290, 135]], { highway: 'footway', surface: 'gravel' });
way([[-290, 60], [-290, 0]], { highway: 'footway' }); way([[-340, 50], [-340, 0], [-340, -60]], { highway: 'footway' });
way([[-240, -100], [-300, -90], [-340, -60], [-400, -80], [-390, -140], [-310, -150], [-300, -90]], { highway: 'footway', surface: 'gravel' });
box(-386, -128, 62, 40, { leisure: 'pitch', sport: 'soccer' });
box(-292, -60, 26, 30, { leisure: 'playground' });
node(-360, 60, { tourism: 'viewpoint', name: 'Teichblick' });
round(-272, -140, 8, { building: 'tower', height: '26', historic: 'ruins', name: 'Alter Eulenturm', 'building:colour': '#9a8f7c', 'roof:shape': 'conical' }, 12);
for (const [x, y] of [[-300, 128], [-392, 120], [-330, 58], [-320, -140], [-352, -64]]) { node(x, y, { amenity: 'bench' }); node(x + 2.5, y, { amenity: 'waste_basket' }); }
node(-335, 64, { leisure: 'picnic_table' }); node(-331, 66, { leisure: 'picnic_table' });
many(70, () => { const x = -420 + rnd() * 160, y = (rnd() < 0.5 ? 20 : -170) + rnd() * 150; if (Math.hypot(x + 345, y - 98) > 48 && Math.hypot(x + 355, y + 108) > 48 && Math.abs(y) > 18 && !(x < -348 && y < -10 && y > -62)) node(+x.toFixed(1), +y.toFixed(1), { natural: 'tree', leaf_type: rnd() < 0.75 ? 'broadleaved' : 'needleleaved', height: String(7 + Math.floor(rnd() * 9)) }); });

// ---------- north: houses with gardens ----------
area([[-250, 214], [250, 214], [250, 425], [-250, 425]], { landuse: 'residential', name: 'Gartenstadt' });
way([[-240, 200], [-240, 310], [-180, 310], [-60, 310], [0, 310], [60, 310], [120, 310], [180, 310], [240, 310], [240, 258], [240, 200]], street('residential', 'Am Anger', { maxspeed: '30' }));
way([[0, 200], [0, 258], [0, 310], [0, 400]], street('residential', 'Kirchweg', { maxspeed: '30' }));
way([[-180, 310], [-180, 400], [0, 400], [180, 400], [180, 310]], street('living_street', 'Rosenweg', { maxspeed: '10' }));
way([[-180, 200], [-180, 310]], street('residential', 'Nelkenweg', { maxspeed: '30' }));
way([[0, 258], [120, 258], [240, 258]], street('residential', 'Tulpenweg', { maxspeed: '30' })); way([[120, 258], [120, 310]], street('residential', 'Asterngasse', { maxspeed: '30' }));
const HOUSE = () => ({ building: 'house', 'building:levels': pick(['1', '2', '2']), 'roof:shape': pick(['gabled', 'gabled', 'hipped']), ...(rnd() < 0.6 && { 'roof:colour': 'red' }) });
for (const y of [226, 286, 322, 376, 410]) for (let x = -222; x < 215; x += 27) {
  if ((y < 300 && Math.abs(x + 186) < 14) || (y === 286 && Math.abs(x - 114) < 14)) continue;
  if (Math.abs(x + 6) < 22 || (y === 226 && Math.abs(x) < 20) || (y >= 322 && (Math.abs(Math.abs(x + 6) - 180) < 20 || (x > 10 && x < 110))) || (y > 400 && Math.abs(x + 6) > 190)) continue;
  box(x, y, 12, 10, HOUSE());
  if (rnd() < 0.6) node(x + 17, y + 6, { natural: 'tree', leaf_type: 'broadleaved', height: String(4 + Math.floor(rnd() * 4)) });
}
box(24, 330, 14, 34, { building: 'church', name: 'Eulenkirche', height: '14', 'roof:shape': 'gabled', 'roof:colour': '#5a5550', 'building:colour': '#d8d0c0' });
box(26, 364, 10, 10, { building: 'church', height: '32', 'roof:shape': 'pyramidal', 'roof:colour': '#3f6b5c', 'building:colour': '#d8d0c0' });
box(56, 336, 44, 18, { building: 'school', amenity: 'school', name: 'Grundschule am Anger', height: '9', 'roof:shape': 'flat' });
box(-120, 254, 40, 26, { leisure: 'playground' });
way([[-128, 250], [-72, 250]], { barrier: 'hedge' }); way([[-128, 250], [-128, 282]], { barrier: 'hedge' });

// ---------- east: industry ----------
area([[256, 190], [432, 190], [432, 10], [256, 10]], { landuse: 'industrial', name: 'Industriepark Ost' });
area([[256, -10], [432, -10], [432, -190], [256, -190]], { landuse: 'industrial', name: 'Gewerbepark Ost' });
way([[340, 0], [340, 100], [340, 180]], { highway: 'service', name: 'Werkstraße', width: '7' }); way([[240, 100], [251, 100], [340, 100], [420, 100]], { highway: 'service', width: '7' });
way([[340, 0], [340, -100], [340, -180]], { highway: 'service', width: '7' }); way([[240, -100], [251, -100], [340, -100], [420, -100]], { highway: 'service', width: '7' });
box(262, 112, 66, 60, { building: 'industrial', man_made: 'works', name: 'Schraubenwerk Musterstadt', height: '13', 'roof:shape': 'sawtooth' });
box(352, 112, 70, 34, { building: 'warehouse', name: 'Lager Nord', height: '10', 'roof:shape': 'flat' });
box(352, 34, 68, 50, { building: 'warehouse', name: 'Halle 7', height: '11', 'roof:shape': 'flat' });
box(262, 40, 56, 44, { building: 'industrial', name: 'Presswerk', height: '12', 'roof:shape': 'flat' });
for (const [x, h] of [[300, 62], [316, 54]]) round(x, 182, 2.6, { man_made: 'chimney', height: String(h) }, 12);
for (const x of [366, 382, 398]) round(x, 164, 6, { man_made: 'storage_tank', height: '12' });
for (const x of [412, 421]) round(x, 164, 3.6, { man_made: 'silo', height: '19' });
box(262, -54, 60, 36, { building: 'supermarket', shop: 'supermarket', name: 'Markt am Ring', height: '6', 'roof:shape': 'flat', opening_hours: 'Mo-Sa 07:00-22:00' });
box(262, -90, 62, 30, { amenity: 'parking', surface: 'asphalt' });
box(352, -60, 28, 18, { building: 'retail', shop: 'car_repair', name: 'Werkstatt Ölfleck', height: '6', 'roof:shape': 'flat' });
box(390, -56, 26, 12, { building: 'roof', amenity: 'fuel', name: 'Tanke Ost', height: '5' });
box(352, -88, 34, 20, { building: 'retail', shop: 'car', name: 'Autohaus Blech', height: '6', 'roof:shape': 'flat' });
box(262, -172, 64, 56, { building: 'warehouse', name: 'Spedition Umweg', height: '10', 'roof:shape': 'flat' });
box(354, -176, 30, 30, { power: 'substation', name: 'Umspannwerk' });
box(392, -170, 34, 54, { building: 'industrial', height: '9', 'roof:shape': 'flat' });
way([[256, 192], [432, 192]], { barrier: 'fence' });
// The works' own railway, down to the harbour. Four roads cross it, on the level.
way([[251, 196], [251, 100], [251, 0], [251, -100], [251, -270], [251, -322]], { railway: 'rail', gauge: '1435', usage: 'industrial', name: 'Industriegleis', electrified: 'no' });
for (const y of [100, 0, -100, -270]) node(251, y, { railway: 'level_crossing', 'crossing:barrier': 'half', 'crossing:light': 'yes' });

// ---------- south: the lake, a pier and a harbour ----------
area([[-250, -226], [140, -226], [175, -250], [178, -380], [60, -420], [-160, -418], [-290, -380], [-300, -270]], { natural: 'water', water: 'lake', name: 'Mustersee' });
way([[-240, -200], [-240, -214], [-120, -214], [0, -214], [120, -214], [120, -200]], { highway: 'footway', name: 'Uferweg', surface: 'gravel' });
way([[0, -200], [0, -214]], { highway: 'footway' });
way([[0, -214], [0, -262]], { man_made: 'pier', highway: 'footway', width: '4' });
way([[-120, -214], [-120, -244]], { man_made: 'pier', highway: 'footway', width: '3' });
area([[180, -214], [420, -214], [420, -330], [180, -330]], { landuse: 'port', industrial: 'port', name: 'Hafen Musterstadt' });
way([[240, -200], [240, -270], [251, -270], [330, -270], [400, -270]], { highway: 'service', name: 'Hafenstraße', width: '7' });
way([[177, -250], [178, -330]], { man_made: 'quay' });
box(262, -256, 60, 30, { building: 'warehouse', name: 'Kaischuppen', height: '9', 'roof:shape': 'gabled' });
box(344, -256, 60, 34, { building: 'warehouse', name: 'Zolllager', height: '10', 'roof:shape': 'flat' });
node(196, -300, { man_made: 'crane', 'crane:type': 'portal_crane', height: '28' });

// ---------- the corners inside the ring: a stadium, woods, allotments ----------
area([[290, 250], [400, 250], [420, 270], [420, 350], [400, 370], [290, 370], [270, 350], [270, 270]], { leisure: 'stadium', name: 'Eulenstadion' });
box(300, 276, 90, 62, { leisure: 'pitch', sport: 'soccer' });
for (const [x, y, l, b] of [[296, 254, 98, 12], [296, 350, 98, 12]]) box(x, y, l, b, { building: 'grandstand', height: '11', 'roof:shape': 'flat' });
way([[240, 310], [262, 310], [262, 240], [330, 240]], { highway: 'service', width: '6' });
area([[-440, 215], [-280, 215], [-280, 380], [-360, 420], [-440, 330]], { landuse: 'forest', name: 'Stangenwald' });
way([[-240, 310], [-300, 300], [-360, 320], [-400, 260], [-340, 235], [-300, 300]], { highway: 'path', surface: 'dirt' });
area([[-440, -200], [-320, -200], [-315, -330], [-350, -400], [-440, -330]], { landuse: 'forest', name: 'Seewald' });
way([[-240, -214], [-310, -210], [-330, -300], [-390, -310], [-400, -220], [-310, -210]], { highway: 'path', surface: 'dirt' });
way([[-300, -245], [-268, -245]], { man_made: 'pier', highway: 'footway', width: '3' });

// Taxis, a car wash, garden plots, a pool in the park, and a campsite for people who like motorways.
node(84, -106, { amenity: 'taxi', name: 'Taxistand Marktplatz' }); node(-170, 94, { amenity: 'taxi', name: 'Taxistand Klinikum' });
box(392, -34, 14, 6, { building: 'retail', amenity: 'car_wash', name: 'Waschstraße Glanz & Gloria' });
way([[330, -270], [330, -338], [196, -338]], { highway: 'service', width: '5' });
area([[190, -344], [345, -344], [345, -426], [190, -426]], { landuse: 'allotments', name: 'Kleingartenverein Harmonie' });
way([[330, -338], [330, -375], [196, -375]], { highway: 'footway', surface: 'gravel' }); way([[330, -375], [330, -407], [196, -407]], { highway: 'footway', surface: 'gravel' });
box(-414, -44, 25, 12.5, { leisure: 'swimming_pool', name: 'Freibad Eulenwiese' }); box(-376, -40, 8, 6, { leisure: 'swimming_pool', name: 'Nichtschwimmer' });
way([[-424, -60], [-350, -60]], { barrier: 'hedge' }); way([[-350, -60], [-350, -32]], { barrier: 'hedge' }); way([[-424, -60], [-424, -14]], { barrier: 'hedge' });
way([[535, 60], [535, 190]], { highway: 'service', width: '5' });
box(499, 72, 58, 122, { tourism: 'camp_site', name: 'Camping Autobahnblick' });

// ---------- outside the ring ----------
for (const [x, y] of [[-535, 515], [535, 515], [-535, -515]]) node(x, y, { power: 'generator', 'generator:source': 'wind', height: '80' });
box(-558, 100, 60, 380, { landuse: 'farmland' }); box(498, 200, 60, 280, { landuse: 'farmland' });
box(-558, -480, 60, 380, { landuse: 'forest' }); box(498, -480, 60, 380, { landuse: 'meadow' });
box(-440, 498, 880, 60, { landuse: 'forest' }); box(-440, -558, 880, 60, { landuse: 'meadow' });
box(500, 30, 26, 14, { building: 'roof', amenity: 'fuel', name: 'Rasthof Ost', height: '5' });
elements.push({ type: 'node', id: elements.length + 1, lat: LAT + 60 * ky, lon: LON, tags: { place: 'town', name: 'Musterstadt' } });

writeFileSync(process.argv[2] ?? 'musterstadt.json', JSON.stringify({ version: 0.6, elements }));
