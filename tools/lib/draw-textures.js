// Runs in the browser page of bake-textures.mjs: paints every material of the web edition
// (web/src/materials.js, surfaces.js, traffic/skins.js, traffic/peds.js, play/fx.js) and
// returns raw pixels plus the material table.
import * as THREE from 'three';
import { LOOK, realisticMaterial, glowTexture, SEMANTIC } from '/src/materials.js';
import { NEON_COLOURS } from '/src/surfaces.js';
import { neonKey, signWord } from '/src/neon.js';
import { STAND_WORDS } from '/src/props.js';
import { spec, noiseData, coverageTable } from '/src/weather.js';
import { vehicleAtlas, vehicleShadowTexture } from '/src/traffic/skins.js';
import { pedTexture } from '/src/traffic/peds.js';
import { bloodTexture } from '/src/play/fx.js';

const b64 = u8 => { let s = ''; for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000)); return btoa(s); };
const raw = (w, h, data) => ({ w, h, data: b64(new Uint8Array(data.buffer ?? data)) });
const canvas = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d', { willReadFrequently: true }); g.imageSmoothingQuality = 'high'; return [c, g]; };
const px = c => c.getContext('2d').getImageData(0, 0, c.width, c.height);
// Transparent pixels take the average colour of the opaque ones: no dark rims in mipmaps.
function bleed(d) {
  let r = 0, g = 0, b = 0, n = 0;
  for (let i = 0; i < d.length; i += 4) if (d[i + 3] > 40) { const a = d[i + 3]; r += d[i] * a; g += d[i + 1] * a; b += d[i + 2] * a; n += a; }
  if (n) for (let i = 0; i < d.length; i += 4) if (d[i + 3] < 8) { d[i] = r / n; d[i + 1] = g / n; d[i + 2] = b / n; }
}

// Grid image of equally sized layers (a Texture2DArray on the Godot side).
function sheet(list, size, cols) {
  const rows = Math.ceil(list.length / cols), W = cols * size, H = rows * size, out = new Uint8ClampedArray(W * H * 4);
  for (let i = 3; i < out.length; i += 4) out[i] = 255;
  list.forEach((src, k) => {
    const [c, g] = canvas(size, size);
    if (src.image) g.drawImage(src.image, 0, 0, size, size);
    const D = g.getImageData(0, 0, size, size), d = D.data;
    if (src.shadow) for (let i = 0; i < d.length; i += 4) { d[i + 3] = d[i + 1] * 0.9; d[i] = d[i + 1] = d[i + 2] = 0; }
    else bleed(d);
    const x0 = (k % cols) * size, y0 = Math.floor(k / cols) * size;
    for (let y = 0; y < size; y++) out.set(d.subarray(y * size * 4, (y + 1) * size * 4), ((y0 + y) * W + x0) * 4);
    void c;
  });
  return { ...raw(W, H, out), cols, rows, layers: list.length };
}

// Painted by tools/paint-textures.py instead.
const PAINTED = /^(road|sidewalk|curb$|path_|cycleway|steps|bus_lane|ballast|sleeper|facade_|roof_flat|roof_tiles|parapet|bridge|ground|lu_|grass|forest_floor|farmland|sand|pitch|playground|water|sea$|foliage|hedge|wall$|container_)/;

window.bakeTextures = () => {
  const small = [], atlas = [], mats = {}, images = {};
  const lin = h => new THREE.Color(h).toArray().map(v => +v.toFixed(5));
  const add = (list, image, extra) => list.push({ image, ...extra }) - 1;
  const keys = Object.keys(LOOK);
  // Props at twice the size the web edition uses.
  for (const k of keys) { const L = LOOK[k]; if (PAINTED.test(k) || L.shadowDecal || /^decal_(?!drain)/.test(k)) continue; if (L.w) { L.w *= 2; L.h *= 2; } else L.size = 2 * (L.size ?? 256); }
  const words = new Set();
  for (const k of ['restaurant', 'fast_food', 'cafe', 'bar', 'pub', 'nightclub', 'cinema', 'pharmacy', 'bank', 'fuel', 'casino', 'ice_cream', 'bureau_de_change', 'theatre']) words.add(signWord({ amenity: k }));
  for (const c of ['pizza', 'burger', 'sushi', 'kebab', 'chinese', 'noodle', 'chicken']) words.add(signWord({ amenity: 'restaurant', cuisine: c }));
  for (const s of ['supermarket', 'convenience', 'bakery', 'butcher', 'hairdresser', 'beauty', 'clothes', 'shoes', 'car_repair', 'car', 'electronics', 'mobile_phone', 'alcohol', 'tattoo', 'optician', 'florist', 'books', 'jewelry', 'kiosk', 'laundry', 'pawnbroker', 'x']) words.add(signWord({ shop: s }));
  for (const t of ['hotel', 'motel', 'hostel', 'guest_house']) words.add(signWord({ tourism: t }));
  words.add(signWord({ leisure: 'fitness_centre' }));
  const colourOf = w => [...w].reduce((a, c) => a * 31 + c.charCodeAt(0), 7) % 7;
  const neon = new Set([...words].map(w => neonKey(w, colourOf(w))));
  for (const w of STAND_WORDS) for (let c = 0; c < NEON_COLOURS.length; c++) neon.add(neonKey(w, c));
  const signs = ['stop', 'give_way', 'warning', 'priority', 'crossing', 'one_way', 'city_limit', 'info', 'no_entry', 'no_parking', 'mandatory', 'prohibit', 'speed'].map(s => 'sign_' + s);
  for (const v of [5, 6, 7, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90, 100, 110, 120, 130]) signs.push('sign_speed_' + v);
  for (let v = 10; v <= 85; v += 5) signs.push('sign_speedus_' + v);

  for (const key of [...keys, ...signs, ...neon]) {
    const m = realisticMaterial(key), L = LOOK[key] ?? {}, wx = spec(key), image = (m.map ?? m.alphaMap)?.image;
    const o = mats[key] = {
      pass: L.blend || L.shadowDecal ? 'blend' : L.alphaTest ? 'cut' : 'solid',
      mode: 'flat', layer: 0, color: lin('#' + m.color.getHexString()), rough: m.roughness, metal: m.metalness,
      su: 1 / (L.tileU ?? L.tile ?? 1), sv: 1 / (L.tileV ?? L.tile ?? 1), unit: !!L.unit || /^(sign_|neon_)/.test(key) && key !== 'sign_back',
      lift: m.polygonOffset ? 1 : 0, spin: key === 'roof_fan' ? 1 : 0,
      wet: wx ? [wx.k, wx.puddle ? 1 : 0, wx.bias, wx.snow, wx.track] : [0, 0, 0, 0, 0],
      emit: 'none', emit_layer: 0, emit_color: [1, 1, 1], emit_day: 0, emit_night: 0,
    };
    if (/^(sign_|neon_)/.test(key) && key !== 'sign_back') { o.mode = 'atlas'; atlas.push({ key, image, h: key.startsWith('neon_') ? 64 : 128 }); }
    else if (PAINTED.test(key)) o.mode = 'painted';
    else if (image) {
      o.mode = 'prop';
      o.layer = add(small, image, { shadow: L.shadowDecal });
      if (L.shadowDecal) o.color = [1, 1, 1];
    }
    const E = (emit, color, day, night) => Object.assign(o, { emit, emit_color: lin(color), emit_day: day, emit_night: night });
    if (key.startsWith('facade_')) E('windows', '#ffd9a6', 0, 1.05);
    else if (key === 'lamp') E('flat', '#ffdf9e', 0.15, 4);
    else if (key.startsWith('neon_')) E('self', '#ffffff', 0.5, 3.6);
    else if (key === 'vending_front') { E('prop', '#fff4dc', 0.3, 1.4); o.emit_layer = add(small, m.emissiveMap.image); }
    else if (key === 'skylight') E('flat', '#bcd2ff', 0, 0.9);
    else if (key === 'shelter_glass') E('flat', '#cfe6ff', 0, 0.6);
  }
  images.props = sheet(small, 512, 8);

  // Signs and neon in shelves, 4 px of padding with the edge pixels repeated.
  {
    const W = 2048, P = 4;
    const cells = atlas.map(a => ({ ...a, w: Math.min(W - 2 * P, Math.round(a.image.width * a.h / a.image.height)) })).sort((a, b) => b.h - a.h || b.w - a.w);
    let x = 0, y = 0, shelf = 0;
    for (const c of cells) { if (x + c.w + 2 * P > W) { x = 0; y += shelf; shelf = 0; } c.x = x + P; c.y = y + P; x += c.w + 2 * P; shelf = Math.max(shelf, c.h + 2 * P); }
    const H = 2 ** Math.ceil(Math.log2(y + shelf)), [cv, g] = canvas(W, H);
    for (const c of cells) {
      // The outermost pixels stretched over the padding, then the sign on top.
      const iw = c.image.width, ih = c.image.height, m = 2;
      g.drawImage(c.image, 0, 0, iw, m, c.x, c.y - P, c.w, P); g.drawImage(c.image, 0, ih - m, iw, m, c.x, c.y + c.h, c.w, P);
      g.drawImage(c.image, 0, 0, m, ih, c.x - P, c.y, P, c.h); g.drawImage(c.image, iw - m, 0, m, ih, c.x + c.w, c.y, P, c.h);
      g.drawImage(c.image, c.x, c.y, c.w, c.h);
      mats[c.key].rect = [c.x / W, c.y / H, c.w / W, c.h / H].map(v => +v.toFixed(6));
    }
    const D = px(cv).data;
    for (let i = 3; i < D.length; i += 4) D[i] = 255;
    images.signs = raw(W, H, D);
  }
  // Vehicles: the skin atlas, its mask (R paint, G dirt, B rust), the soft shadow.
  const A = vehicleAtlas();
  images.vehicles = raw(A.canvas.width, A.canvas.height, px(A.canvas).data);
  images.vehicles_mask = raw(A.maskCanvas.width, A.maskCanvas.height, px(A.maskCanvas).data);
  { const c = vehicleShadowTexture().image, d = px(c).data; for (let i = 0; i < d.length; i += 4) { d[i + 3] = d[i + 1]; d[i] = d[i + 1] = d[i + 2] = 0; } images.vehicle_shadow = raw(c.width, c.height, d); }
  // People: rows top-down (style 0 first).
  for (const part of ['torso', 'leg', 'arm', 'head']) {
    const t = pedTexture(part).image, d = new Uint8Array(t.data.length), row = t.width * 4;
    for (let y = 0; y < t.height; y++) d.set(t.data.subarray(y * row, (y + 1) * row), (t.height - 1 - y) * row);
    images['ped_' + part] = raw(t.width, t.height, d);
  }
  // Light spots: white with the shape in alpha.
  {
    const c = glowTexture('spot').image, d = px(c).data;
    for (let i = 0; i < d.length; i += 4) d[i] = d[i + 1] = d[i + 2] = 255;
    images.glow_spot = raw(c.width, c.height, d);
  }
  // Headlight beams along +u: a V. Two cones start at the lamps, turn outwards and widen; the
  // light between them keeps the road ahead lit. (The web edition's beams run almost parallel.)
  {
    const N = 256, d = new Uint8Array(N * N * 4).fill(255);
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
      const u = (x + 0.5) / N, v = ((y + 0.5) / N - 0.5) * 2;
      const sig = 0.05 + u * 0.32, off = 0.11 + u * 0.36, lobe = (c, w) => Math.exp(-(((v - c) / w) ** 2));
      const across = Math.min(1, lobe(off, sig) + lobe(-off, sig) + 0.55 * Math.min(1, u * 4) * lobe(0, 0.08 + u * 0.4));
      const along = Math.min(1, u * 14) * (1 - u) ** 1.15 * (0.75 + 0.25 * Math.exp(-(((u - 0.12) / 0.12) ** 2)));
      d[(y * N + x) * 4 + 3] = Math.round(255 * Math.min(1, across * along * 1.2) * (1 - v ** 6));
    }
    images.glow_beam = raw(N, N, d);
  }
  for (const k of ['pool', 'splat', 'track']) { const c = bloodTexture(k).image, d = px(c).data; bleed(d); images['blood_' + k] = raw(c.width, c.height, d); }
  // Puddle noise, and the water level for a covered fraction (0..0.4 in steps of 0.01).
  const T = noiseData(), nd = new Uint8Array(T.N * T.N * 4), level = coverageTable(T);
  for (let k = 0; k < T.data.length; k++) { nd.fill(Math.round(T.data[k] * 255), k * 4, k * 4 + 3); nd[k * 4 + 3] = 255; }
  images.noise = raw(T.N, T.N, nd);
  const levels = []; for (let i = 0; i <= 40; i++) levels.push(+level(i / 100).toFixed(5));
  const semantic = Object.fromEntries(Object.entries(SEMANTIC).map(([k, c]) => [k, lin(`rgb(${c.join(',')})`)]));
  return { images, table: { materials: mats, semantic, puddle_levels: levels, neon_colours: NEON_COLOURS } };
};
