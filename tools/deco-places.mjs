// The places of the comic pages, 1600 x 1000, light painted on black paper. s: a style (see STYLES).
import { mix, shape, fill, line } from './deco-people.mjs';
const K = '#07060a';
const grey = (h) => { const v = [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16)), l = v[0] * 0.3 + v[1] * 0.59 + v[2] * 0.11; return mix('#0a090c', '#efe6d2', l / 255); };
export const STYLES = {
  blood: { name: 'Blood Sky', sky: '#d4231c', skyTop: '#2a0508', skyLow: '#c22a1a', lamp: '#ffd08a', cool: '#6d8794', wall: '#2c2026', tone: (c) => mix(c, '#5a3f3a', 0.2) },
  ink: { name: 'Two Inks', sky: '#e01a16', skyTop: '#0a0708', skyLow: '#b3110f', lamp: '#f3ead6', cool: '#9a958c', wall: '#26231f', tone: (c, k) => (k === 'lips' || k === 'tie' ? '#c81814' : grey(c)) },
  cold: { name: 'Night Shift', sky: '#e8892c', skyTop: '#04101c', skyLow: '#1f5f70', lamp: '#ffc46a', cool: '#5fb0bd', wall: '#13242e', tone: (c) => mix(c, '#1f4654', 0.3) },
};
let seed = 1; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const quad = (pts, c, more = '') => fill(pts, c, 0, more);
const grad = (id, stops, more = 'x1="0" y1="0" x2="0" y2="1"') => `<linearGradient id="${id}" ${more}>${stops.map(([o, c, a = 1]) => `<stop offset="${o}" stop-color="${c}" stop-opacity="${a}"/>`).join('')}</linearGradient>`;
const glow = (id, c) => `<radialGradient id="${id}"><stop offset="0" stop-color="${c}" stop-opacity=".9"/><stop offset=".35" stop-color="${c}" stop-opacity=".3"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></radialGradient>`;
const soft = (n) => `<filter id="b${n}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="${n}"/></filter>`;
const defs = (s) => `<defs>${grad('sky', [[0, s.skyTop], [0.55, mix(s.skyTop, s.skyLow, 0.55)], [1, s.skyLow]])}${glow('lampg', s.lamp)}${glow('skyg', s.sky)}${grad('cone', [[0, s.lamp, 0.75], [1, s.lamp, 0.02]])}${soft(4)}${soft(16)}${soft(40)}</defs>`;
const sky = (s, h = 1000) => `<rect width="1600" height="${h}" fill="url(#sky)"/>` + [[0, 0.32, 90], [260, 0.5, 60], [-200, 0.66, 44], [500, 0.8, 30]].map(([x, y, t]) => quad([[x - 300, h * y], [x + 700, h * y - t * 0.8], [x + 1500, h * y - t * 0.2], [x + 1000, h * y + t * 0.5], [x + 200, h * y + t * 0.3]], s.skyTop, 'opacity=".5" filter="url(#b16)"')).join('');
/** A tower that steps back towards its spire; one side has the light. */
function tower(x, base, w, h, col, s, lit = 0.35, spire = true) {
  let o = '', y = base, cw = w; const steps = h > 420 ? 4 : 3, edge = mix(col, s.lamp, 0.2);
  for (let i = 0; i < steps; i++) {
    const sh = h * [0.52, 0.24, 0.15, 0.09][i];
    o += quad([[x - cw / 2, y], [x - cw / 2, y - sh], [x + cw / 2, y - sh], [x + cw / 2, y]], col) + quad([[x - cw / 2, y], [x - cw / 2, y - sh], [x - cw * 0.34, y - sh], [x - cw * 0.34, y]], edge, 'opacity=".55"') + quad([[x + cw * 0.12, y], [x + cw * 0.12, y - sh], [x + cw / 2, y - sh], [x + cw / 2, y]], K, 'opacity=".5"');
    const n = Math.max(2, Math.round(cw / 24)), g = cw / (n + 1);
    for (let k = 1; k <= n; k++) for (let r = 1; r < sh / 30; r++) if (rnd() < lit) o += `<rect x="${x - cw / 2 + g * k - 4}" y="${y - r * 30 - 6}" width="8" height="17" fill="${rnd() < 0.86 ? s.lamp : s.sky}" opacity="${0.45 + rnd() * 0.5}"/>`;
    y -= sh; cw *= 0.72;
  }
  return o + (spire ? quad([[x - 7, y], [x, y - h * 0.2], [x + 7, y]], edge) : '');
}
/** Somebody standing far away. */
export function stand(x, y, h, o = {}) {
  const k = h / 100, c = o.c ?? K, P = (l) => l.map(([a, b]) => [x + a * k * (o.flip ? -1 : 1), y - b * k]);
  const coat = o.slim ? [[-9, 82], [9, 82], [13, 76], [12, 46], [9, 40], [8, 0], [1, 0], [0, 38], [-2, 0], [-9, 0], [-9, 42], [-12, 48], [-13, 76]] : [[-11, 84], [11, 84], [18, 78], [17, 46], [15, 30], [8, 30], [8, 0], [2, 0], [0, 30], [-2, 0], [-8, 0], [-8, 30], [-15, 30], [-17, 46], [-18, 78]];
  let q = fill(P(coat), c, k * 2) + fill(P([[-4, 80], [4, 80], [5, 98], [3, 101], [-3, 101], [-5, 98]]), c, k * 2);
  if (o.hat) q += fill(P([[-13, 96], [13, 95], [12, 98], [6, 99], [5, 107], [-5, 108], [-6, 99], [-13, 98]]), c, k);
  if (o.gun) q += fill(P([[14, 72], [36, 70], [36, 73], [26, 73.500], [26, 75], [14, 78]]), c, k * 0.5);
  if (o.rim) q += line(shape(P(coat), k * 2).replace(/Z$/, ''), k * 1.1, o.rim, 'opacity=".9" stroke-dasharray="' + k * 74 + ' 9999" stroke-dashoffset="-' + k * 18 + '"');
  return q;
}
const shadow = (x, y, w, len, c = K, lean = 0) => quad([[x - w, y], [x + w, y], [x + w * 2.6 + lean, y + len], [x - w * 2.6 + lean, y + len]], c, 'opacity=".85" filter="url(#b4)"');

export const PLACES = {
  skyline(s) {
    seed = 11; let o = sky(s) + `<ellipse cx="1120" cy="700" rx="760" ry="300" fill="url(#skyg)"/>`;
    for (const [x, a] of [[300, -0.32], [980, 0.42], [1010, 0.12]]) o += quad([[x - 4, 900], [x + 4, 900], [x + Math.sin(a) * 1200 + 70, 900 - Math.cos(a) * 1200], [x + Math.sin(a) * 1200 - 70, 900 - Math.cos(a) * 1200]], s.lamp, 'opacity=".13" filter="url(#b4)"');
    for (let i = 0; i < 15; i++) o += tower(i * 115 + 20 + rnd() * 40, 1000, 100 + rnd() * 50, 260 + rnd() * 240, mix(s.skyLow, K, 0.62), s, 0.1);
    o += `<rect y="650" width="1600" height="350" fill="${s.skyLow}" opacity=".18" filter="url(#b40)"/>`;
    o += tower(1080, 1000, 230, 800, mix(s.wall, K, 0.25), s, 0.34) + tower(250, 1000, 210, 610, mix(s.wall, K, 0.35), s, 0.3);
    for (let i = 0; i < 9; i++) o += tower(i * 200 + rnd() * 60, 1000, 170 + rnd() * 50, 170 + rnd() * 210, mix(s.wall, K, 0.62), s, 0.3, rnd() < 0.3);
    return o + quad([[0, 1000], [0, 900], [210, 890], [220, 850], [300, 850], [310, 905], [700, 930], [1250, 905], [1270, 860], [1400, 860], [1410, 900], [1600, 890], [1600, 1000]], K);
  },
  alley(s) {
    seed = 5; let o = sky(s) + `<ellipse cx="800" cy="560" rx="420" ry="420" fill="url(#skyg)"/>` + tower(790, 800, 190, 560, mix(s.skyLow, K, 0.6), s, 0.2);
    o += quad([[0, 0], [620, 0], [690, 640], [0, 1000]], K) + quad([[250, 0], [620, 0], [690, 640], [420, 780]], mix(s.wall, K, 0.45)) + quad([[1600, 0], [960, 0], [890, 640], [1600, 1000]], K) + quad([[1270, 0], [960, 0], [890, 640], [1130, 760]], mix(s.wall, K, 0.6));
    o += quad([[0, 1000], [690, 640], [890, 640], [1600, 1000]], mix(s.wall, K, 0.7)) + quad([[560, 1000], [760, 640], [820, 640], [1060, 1000]], s.skyLow, 'opacity=".38" filter="url(#b16)"');
    for (const [a, b] of [[90, 60], [220, 170], [350, 290], [480, 410]]) { const y = a, t = (y / 640) * 70; o += quad([[430 + t * 0.4, y + 70], [600 + t * 0.7, y + 30], [606 + t * 0.7, y + 40], [430 + t * 0.4, y + 82]], K) + line(`M${440 + t * 0.4} ${y + 72} L${590 + t} ${y + 150}`, 5, K) + [0, 1, 2, 3, 4].map((i) => line(`M${450 + i * 34 + t * 0.4} ${y + 66 - i * 8} l0 -34`, 3, K)).join(''); }
    for (let i = 0; i < 7; i++) { const y = 80 + i * 78, x = 1010 + (i % 2) * 92; if (i !== 2 && i !== 5) o += quad([[x, y], [x + 46, y - 14 + i * 5], [x + 46, y + 40 + i * 5], [x, y + 50]], i === 3 ? s.sky : s.lamp, `opacity="${i === 3 ? 0.9 : 0.5}"`); }
    o += `<circle cx="1000" cy="300" r="190" fill="url(#lampg)" opacity=".8"/>` + quad([[990, 296], [1012, 296], [1240, 900], [780, 860]], 'url(#cone)', 'opacity=".7" filter="url(#b4)"') + quad([[950, 288], [1050, 280], [1030, 300], [972, 304]], K) + line('M1050 284 L1090 270', 9, K) + `<ellipse cx="1010" cy="880" rx="250" ry="44" fill="${s.lamp}" opacity=".32" filter="url(#b16)"/>`;
    return o;
  },
  booth(s) {
    seed = 9; let o = sky(s, 640) + tower(230, 640, 150, 420, mix(s.skyLow, K, 0.55), s, 0.2) + tower(1360, 640, 190, 520, mix(s.skyLow, K, 0.6), s, 0.25);
    for (let i = 0; i < 8; i++) o += tower(i * 230 + 20, 650, 210, 130 + rnd() * 150, mix(s.wall, K, 0.7), s, 0.2, false);
    o += quad([[0, 640], [1600, 640], [1600, 1000], [0, 1000]], mix(s.wall, K, 0.72)) + quad([[0, 700], [1600, 660], [1600, 668], [0, 716]], mix(s.wall, s.cool, 0.25), 'opacity=".6"');
    o += `<ellipse cx="800" cy="480" rx="520" ry="480" fill="url(#lampg)" opacity=".55"/>` + quad([[660, 806], [940, 806], [1240, 1000], [360, 1000]], s.lamp, 'opacity=".4" filter="url(#b16)"');
    o += quad([[660, 150], [940, 150], [940, 810], [660, 810]], mix(s.wall, K, 0.3)) + quad([[684, 214], [916, 214], [916, 780], [684, 780]], s.lamp) + quad([[684, 214], [916, 214], [916, 330], [684, 420]], '#fff', 'opacity=".35"');
    o += quad([[640, 110], [960, 110], [960, 160], [640, 160]], K) + quad([[700, 84], [900, 84], [920, 110], [680, 110]], K) + quad([[700, 172], [900, 172], [900, 200], [700, 200]], s.sky);
    o += [342, 470, 598, 726].map((y) => quad([[684, y], [916, y], [916, y + 9], [684, y + 9]], K)).join('') + quad([[796, 214], [804, 214], [804, 780], [796, 780]], K, 'opacity=".5"');
    return o + quad([[850, 400], [902, 400], [902, 540], [850, 540]], K) + line('M862 420 Q838 470 862 520', 13, mix(K, s.sky, 0.3)) + line('M862 520 Q880 590 850 620', 4, K);
  },
  office(s) {
    seed = 3; let o = `<rect width="1600" height="1000" fill="${mix(s.wall, K, 0.55)}"/>`;
    const slats = (x, y, w, h, n, k, c, a) => Array.from({ length: n }, (_, i) => quad([[x + i * k, y + i * h], [x + w + i * k, y + i * h - w * 0.16], [x + w + i * k, y + i * h - w * 0.16 + h * 0.52], [x + i * k, y + i * h + h * 0.52]], c, `opacity="${a}"`)).join('');
    o += `<g filter="url(#b4)">${slats(700, 190, 560, 52, 11, -10, s.lamp, 0.34)}</g>`;
    o += quad([[60, 70], [500, 110], [500, 690], [60, 740]], K) + `<clipPath id="win"><path d="${shape([[84, 98], [478, 134], [478, 668], [84, 712]], 0)}"/></clipPath><g clip-path="url(#win)">${sky(s, 740)}${tower(200, 760, 150, 520, mix(s.skyLow, K, 0.6), s, 0.3)}${tower(390, 760, 130, 380, mix(s.skyLow, K, 0.65), s, 0.3)}</g>`;
    o += Array.from({ length: 14 }, (_, i) => quad([[80, 110 + i * 44], [482, 144 + i * 39], [482, 160 + i * 39], [80, 130 + i * 44]], K, 'opacity=".88"')).join('') + quad([[274, 90], [286, 90], [286, 720], [274, 720]], K);
    o += quad([[0, 800], [1600, 740], [1600, 1000], [0, 1000]], K) + quad([[0, 800], [1600, 740], [1600, 752], [0, 814]], s.lamp, 'opacity=".5"');
    return o + `<ellipse cx="1290" cy="700" rx="360" ry="260" fill="url(#lampg)" opacity=".7"/>` + quad([[1210, 520], [1370, 520], [1420, 596], [1160, 596]], mix(s.sky, K, 0.35)) + quad([[1180, 590], [1400, 590], [1420, 598], [1160, 598]], s.lamp) + line('M1290 600 L1290 744', 10, K);
  },
  lights(s) {
    let o = sky(s, 560); seed = 21; for (let i = 0; i < 9; i++) o += tower(i * 200 + 40, 560, 170, 150 + rnd() * 300, mix(s.wall, K, 0.6), s, 0.18, rnd() < 0.4);
    o += quad([[0, 550], [1600, 550], [1600, 1000], [0, 1000]], mix(s.wall, K, 0.75)) + quad([[770, 550], [830, 550], [1500, 1000], [100, 1000]], K) + quad([[796, 600], [804, 600], [850, 1000], [750, 1000]], s.lamp, 'opacity=".18"');
    for (const x of [560, 1040]) o += quad([[x - 30, 604], [x + 30, 604], [x + (x - 800) * 2.4 + 300, 1000], [x + (x - 800) * 2.4 - 300, 1000]], s.lamp, 'opacity=".33" filter="url(#b16)"');
    o += fill([[430, 690], [440, 560], [520, 540], [600, 430], [1000, 430], [1080, 540], [1160, 560], [1170, 690]], K, 14) + fill([[610, 536], [650, 452], [950, 452], [990, 536]], mix(s.sky, K, 0.6), 8) + quad([[640, 610], [960, 610], [950, 660], [650, 660]], mix(s.wall, K, 0.2)) + Array.from({ length: 9 }, (_, i) => line(`M${660 + i * 35} 614 L${662 + i * 34.500} 656`, 4, s.cool, 'opacity=".6"')).join('');
    for (const x of [540, 1060]) o += `<circle cx="${x}" cy="604" r="330" fill="url(#lampg)"/><circle cx="${x}" cy="604" r="42" fill="#fff8e6"/>` + quad([[x - 460, 600], [x, 594], [x + 460, 600], [x, 614]], '#fff8e6', 'opacity=".7" filter="url(#b4)"');
    return o;
  },
  door(s) {
    let o = `<rect width="1600" height="1000" fill="${K}"/>` + quad([[0, 0], [1600, 0], [1600, 720], [0, 760]], mix(s.wall, K, 0.72));
    o += `<ellipse cx="820" cy="430" rx="560" ry="520" fill="url(#lampg)" opacity=".5"/>` + quad([[640, 130], [1010, 110], [1010, 735], [640, 748]], s.lamp) + quad([[640, 130], [1010, 110], [1010, 300], [640, 460]], '#fff', 'opacity=".35"');
    o += quad([[620, 748], [1030, 734], [1500, 1000], [60, 1000]], s.lamp, 'opacity=".55"') + quad([[1010, 110], [1150, 60], [1150, 790], [1010, 735]], mix(s.wall, K, 0.4)) + [[640, 60], [600, 60]].map(([x]) => quad([[x - 14, 90], [x, 90], [x, 760], [x - 14, 762]], mix(s.wall, s.lamp, 0.12))).join('');
    return o + `<g filter="url(#b4)">${quad([[770, 745], [880, 742], [1130, 1000], [560, 1000]], K, 'opacity=".9"')}</g>`;
  },
};

// ---------- the rest of the town ----------
const block = (s, x, base, w, h, k = 0.5, lit = 0.25) => tower(x, base, w, h, mix(s.wall, K, k), s, lit, false);
const lampAt = (s, x, y, r, o = 0.8) => `<circle cx="${x}" cy="${y}" r="${r}" fill="url(#lampg)" opacity="${o}"/>`;
const floor = (s, y, k = 0.72) => quad([[0, y], [1600, y - 20], [1600, 1000], [0, 1000]], mix(s.wall, K, k));
const cone = (s, x, y, w, to, o = 0.6) => quad([[x - 14, y], [x + 14, y], [x + w, to], [x - w, to]], 'url(#cone)', `opacity="${o}" filter="url(#b4)"`);
/** Rays from a point, the way every lobby of that time has them. */
const rays = (x, y, r, n, c, o, from = Math.PI, to = 2 * Math.PI) => Array.from({ length: n }, (_, i) => { const a = from + (to - from) * (i + 0.5) / n, d = (to - from) / n * 0.24; return quad([[x, y], [x + Math.cos(a - d) * r, y + Math.sin(a - d) * r], [x + Math.cos(a + d) * r, y + Math.sin(a + d) * r]], c, `opacity="${o}"`); }).join('');
Object.assign(PLACES, {
  street(s) {
    seed = 31; let o = sky(s, 700) + tower(800, 640, 170, 420, mix(s.skyLow, K, 0.55), s, 0.2) + quad([[0, 640], [1600, 640], [1600, 1000], [0, 1000]], mix(s.wall, K, 0.78));
    for (const q of [-1, 1]) for (let i = 3; i >= 0; i--) { const n = 800 + q * (110 + i * 60 + (i > 0 ? i * i * 55 : 0)), f = 800 + q * (170 + (i + 1) * 60 + (i + 1) * (i + 1) * 55), top = (d) => 640 - Math.abs(d - 800) * 0.95, low = (d) => 640 + Math.abs(d - 800) * 0.42;
      o += quad([[n, top(n) + 40 * (i % 2)], [f, top(f) + 40 * (i % 2)], [f, low(f)], [n, low(n)]], mix(s.wall, K, q < 0 ? 0.42 + i * 0.05 : 0.62)); const w = Math.abs(f - n);
      for (let r = 0; r < 4; r++) for (let c = 0; c < 2; c++) { const a = n + q * w * (0.18 + c * 0.42), b = a + q * w * 0.2, y = (d, k) => top(d) + 40 * (i % 2) + (low(d) - top(d)) * k, k0 = 0.13 + r * 0.19; const on = rnd() < 0.4; o += quad([[a, y(a, k0)], [b, y(b, k0)], [b, y(b, k0 + 0.11)], [a, y(a, k0 + 0.11)]], on ? s.lamp : K, `opacity="${on ? 0.75 : 0.6}"`); } }
    o += quad([[770, 640], [830, 640], [1240, 1000], [360, 1000]], K, 'opacity=".55"') + quad([[797, 650], [803, 650], [830, 1000], [770, 1000]], s.lamp, 'opacity=".16"');
    for (const [x, y, k] of [[1180, 720, 1], [455, 690, 0.8], [940, 660, 0.35]]) o += line(`M${x} ${y + 60 * k} L${x} ${y - 330 * k} Q${x} ${y - 370 * k} ${x - 60 * k} ${y - 370 * k}`, 10 * k, K) + lampAt(s, x - 62 * k, y - 362 * k, 150 * k) + cone(s, x - 62 * k, y - 360 * k, 130 * k, y + 60 * k, 0.5) + `<ellipse cx="${x - 62 * k}" cy="${y + 62 * k}" rx="${170 * k}" ry="${26 * k}" fill="${s.lamp}" opacity=".3" filter="url(#b4)"/>`;
    return o;
  },
  dawn(s) { return PLACES.street(s); },
  garage(s) {
    let o = `<rect width="1600" height="1000" fill="${mix(s.wall, K, 0.5)}"/>` + Array.from({ length: 13 }, (_, i) => quad([[90, 150 + i * 46], [620, 170 + i * 42], [620, 174 + i * 42], [90, 156 + i * 46]], K)).join('') + quad([[620, 160], [640, 160], [640, 730], [620, 726]], mix(s.wall, s.lamp, 0.15));
    o += quad([[90, 690], [620, 690], [620, 728], [90, 752]], s.skyLow, 'opacity=".7"') + floor(s, 760);
    for (const [x, w, h] of [[720, 12, 96], [760, 26, 64], [812, 10, 120], [850, 34, 50], [910, 14, 104], [952, 44, 44], [1020, 12, 80]]) o += fill([[x, 250], [x + w, 250], [x + w * 0.8, 250 + h], [x + w * 0.2, 250 + h]], K, 4);
    o += quad([[690, 236], [1070, 236], [1070, 250], [690, 250]], mix(s.wall, s.lamp, 0.2)) + cone(s, 1010, 90, 480, 860, 0.5) + lampAt(s, 1010, 110, 300);
    o += line('M1010 0 L1010 70', 6, K) + quad([[960, 108], [1060, 108], [1034, 66], [986, 66]], K) + quad([[966, 106], [1054, 106], [1040, 118], [980, 118]], '#fff3d8');
    o += quad([[800, 560], [840, 560], [840, 800], [800, 800]], K) + quad([[1300, 556], [1340, 556], [1340, 796], [1300, 796]], K) + fill([[700, 552], [712, 470], [840, 446], [930, 356], [1210, 350], [1310, 436], [1430, 460], [1440, 548]], K, 18) + fill([[950, 440], [980, 376], [1070, 372], [1070, 436]], s.skyLow, 6, 'opacity=".6"') + fill([[1090, 436], [1090, 372], [1190, 370], [1256, 432]], s.skyLow, 6, 'opacity=".6"') + line('M716 474 L842 450 L932 360 L1208 354', 5, s.lamp, 'opacity=".7"');
    for (const x of [820, 1320]) o += `<circle cx="${x}" cy="552" r="62" fill="${K}"/><circle cx="${x}" cy="552" r="30" fill="${mix(s.wall, s.lamp, 0.22)}"/>`;
    return o + quad([[1160, 700], [1600, 690], [1600, 860], [1160, 850]], K) + quad([[1150, 688], [1600, 676], [1600, 694], [1150, 704]], mix(s.wall, s.lamp, 0.3));
  },
  archive(s) {
    seed = 13; let o = `<rect width="1600" height="1000" fill="${K}"/><circle cx="800" cy="440" r="420" fill="url(#skyg)" opacity=".8"/>` + quad([[700, 330], [900, 330], [900, 560], [700, 560]], s.skyLow) + quad([[700, 560], [900, 560], [1300, 1000], [300, 1000]], s.skyLow, 'opacity=".3"');
    for (const q of [-1, 1]) for (let i = 5; i >= 0; i--) { const a = 800 + q * (100 + i * i * 22 + i * 10), b = 800 + q * (100 + (i + 0.8) * (i + 0.8) * 22 + (i + 0.8) * 10), t = (x) => 440 - Math.abs(x - 800) * 0.62, l = (x) => 440 + Math.abs(x - 800) * 0.7 + 50;
      o += quad([[a, t(a)], [b, t(b)], [b, l(b)], [a, l(a)]], mix(s.wall, K, q < 0 ? 0.3 : 0.6)) + quad([[b, t(b)], [b + q * 8 * (i + 1), t(b) - 4 * i], [b + q * 8 * (i + 1), l(b) + 4 * i], [b, l(b)]], K);
      for (let r = 1; r < 13; r++) { const y = (x) => t(x) + (l(x) - t(x)) * r / 13; o += quad([[a, y(a)], [b, y(b)], [b, y(b) + 2 + i], [a, y(a) + 1 + i * 0.5]], K); for (let c = 0; c < 3; c++) if (rnd() < 0.5) { const x = a + (b - a) * (0.2 + c * 0.25); o += `<rect x="${x}" y="${y(x) + 5 + i * 2}" width="${4 + i * 2}" height="${3 + i}" fill="${rnd() < 0.3 ? s.sky : s.lamp}"/>`; } } }
    return o + quad([[640, 0], [960, 0], [880, 300], [720, 300]], mix(s.wall, K, 0.7)) + quad([[740, 40], [860, 40], [840, 260], [760, 260]], s.lamp, 'opacity=".55"');
  },
  studio(s) {
    let o = `<rect width="1600" height="1000" fill="${mix(s.wall, K, 0.6)}"/>`;
    for (let i = 0; i < 9; i++) for (let j = 0; j < 5; j++) o += quad([[i * 180, j * 150], [i * 180 + 172, j * 150], [i * 180 + 86, j * 150 + 142]], K, 'opacity=".45"');
    o += quad([[980, 150], [1500, 150], [1500, 540], [980, 540]], K) + `<clipPath id="sw"><rect x="1000" y="170" width="480" height="350"/></clipPath><g clip-path="url(#sw)">${sky(s, 560)}${tower(1130, 560, 130, 330, mix(s.skyLow, K, 0.6), s, 0.3)}${tower(1390, 560, 150, 260, mix(s.skyLow, K, 0.65), s, 0.3)}</g>`;
    o += lampAt(s, 380, 190, 330, 0.5) + quad([[220, 130], [560, 130], [560, 240], [220, 240]], K) + quad([[236, 146], [544, 146], [544, 224], [236, 224]], s.sky) + `<text x="390" y="208" font-family="League Gothic, Oswald, Impact" font-size="66" letter-spacing="8" text-anchor="middle" fill="#fff0dc">ON AIR</text>`;
    for (const x of [170, 420]) o += `<circle cx="${x}" cy="500" r="104" fill="${K}"/><circle cx="${x}" cy="500" r="92" fill="${mix(s.wall, s.lamp, 0.22)}"/>` + [0, 1, 2].map((i) => `<circle cx="${x + Math.cos(i * 2.09 + 0.4) * 50}" cy="${500 + Math.sin(i * 2.09 + 0.4) * 50}" r="24" fill="${K}"/>`).join('') + `<circle cx="${x}" cy="500" r="12" fill="${K}"/>`;
    return o + line('M170 604 Q296 700 420 604', 6, mix(s.wall, s.lamp, 0.3)) + quad([[0, 800], [1600, 770], [1600, 1000], [0, 1000]], K) + quad([[0, 800], [1600, 770], [1600, 780], [0, 812]], s.lamp, 'opacity=".5"') + line('M810 790 L810 560 Q810 510 850 480', 12, K) + fill([[800, 330], [880, 330], [894, 470], [786, 470]], mix(s.wall, s.lamp, 0.35), 30) + [352, 376, 400, 424, 448].map((y) => line(`M798 ${y} L884 ${y}`, 6, K)).join('');
  },
  tunnel(s) {
    let o = `<rect width="1600" height="1000" fill="${K}"/><circle cx="800" cy="500" r="420" fill="url(#lampg)" opacity=".6"/>`;
    const arch = (r, y) => `M${800 - r} ${y + r * 0.62} L${800 - r} ${y} A${r} ${r * 0.92} 0 0 1 ${800 + r} ${y} L${800 + r} ${y + r * 0.62} Z`;
    for (let i = 6; i >= 0; i--) { const r = 90 + i * i * 22 + i * 26; o += i === 6 ? '' : ''; }
    o += `<rect width="1600" height="1000" fill="${mix(s.wall, K, 0.55)}"/>`;
    for (let i = 6; i >= 0; i--) { const r = 95 + i * i * 20 + i * 30, y = 500 + i * 8; o += `<path d="${arch(r + 14 + i * 6, y - 4)}" fill="${mix(s.wall, s.lamp, 0.08 + (6 - i) * 0.045)}"/><path d="${arch(r, y)}" fill="${mix(s.wall, K, 0.86 - (6 - i) * 0.06)}"/>`; }
    o += `<path d="${arch(95, 500)}" fill="${s.lamp}"/>` + quad([[740, 558], [860, 558], [1500, 1000], [100, 1000]], mix(s.wall, K, 0.7)) + quad([[770, 558], [830, 558], [1080, 1000], [520, 1000]], s.lamp, 'opacity=".32" filter="url(#b16)"');
    for (const q of [-1, 1]) o += quad([[800 + q * 26, 558], [800 + q * 32, 558], [800 + q * 330, 1000], [800 + q * 296, 1000]], mix(s.wall, s.lamp, 0.5));
    return o + lampAt(s, 1210, 250, 230) + quad([[1190, 226], [1240, 232], [1236, 262], [1192, 256]], '#fff3d8') + line('M330 340 L330 720', 16, K) + line('M362 360 L362 720', 8, K);
  },
  roof(s) {
    seed = 17; let o = sky(s) + `<circle cx="1180" cy="270" r="150" fill="${s.lamp}" opacity=".85"/><circle cx="1180" cy="270" r="360" fill="url(#lampg)" opacity=".5"/>` + quad([[980, 250], [1500, 236], [1400, 266], [1060, 280]], s.skyTop, 'opacity=".6"');
    for (let i = 0; i < 12; i++) o += tower(i * 145 + rnd() * 40, 860, 120 + rnd() * 40, 160 + rnd() * 330, mix(s.skyLow, K, 0.6 + rnd() * 0.15), s, 0.22, rnd() < 0.5);
    o += quad([[0, 800], [1600, 770], [1600, 1000], [0, 1000]], K) + quad([[0, 790], [1600, 760], [1600, 778], [0, 810]], mix(s.wall, s.lamp, 0.28));
    o += fill([[170, 420], [430, 420], [420, 650], [180, 650]], K, 6) + quad([[150, 424], [300, 330], [450, 424]], K) + [190, 280, 400].map((x) => line(`M${x} 640 L${x - 10} 800`, 12, K)).join('') + line('M182 430 L186 640', 6, s.lamp, 'opacity=".6"');
    return o + line('M1420 780 L1420 380', 9, K) + [420, 470, 520].map((y, i) => line(`M${1350 + i * 14} ${y} L${1490 - i * 14} ${y - 10}`, 7, K)).join('') + `<circle cx="1420" cy="372" r="9" fill="${s.sky}"/>` + lampAt(s, 1420, 372, 60, 0.4);
  },
  hospital(s) {
    let o = `<rect width="1600" height="1000" fill="${mix(s.wall, s.cool, 0.12)}"/>` + quad([[0, 0], [1600, 0], [1600, 1000], [0, 1000]], K, 'opacity=".55"');
    o += quad([[880, 110], [1380, 140], [1380, 640], [880, 620]], K) + `<clipPath id="hw"><path d="${shape([[900, 132], [1360, 160], [1360, 620], [900, 602]], 0)}"/></clipPath><g clip-path="url(#hw)">${sky(s, 660)}<circle cx="1230" cy="270" r="70" fill="${s.lamp}"/>${tower(1010, 680, 150, 330, mix(s.skyLow, K, 0.6), s, 0.3)}${tower(1270, 680, 140, 230, mix(s.skyLow, K, 0.65), s, 0.3)}</g>` + quad([[1122, 140], [1136, 140], [1136, 620], [1122, 620]], K) + quad([[890, 366], [1370, 384], [1370, 398], [890, 380]], K);
    o += quad([[900, 640], [1380, 660], [1180, 1000], [420, 1000]], s.skyLow, 'opacity=".28" filter="url(#b16)"') + floor(s, 800, 0.62);
    o += fill([[60, 610], [740, 640], [740, 760], [60, 800]], mix('#d8d2c4', K, 0.55), 14) + fill([[60, 590], [250, 590], [262, 650], [60, 660]], mix('#efe8da', K, 0.25), 22) + line('M44 500 L44 900', 14, mix(s.cool, K, 0.3)) + line('M750 560 L750 900', 14, mix(s.cool, K, 0.45)) + line('M44 540 L44 540 M750 600 L640 596', 10, mix(s.cool, K, 0.45));
    return o + line('M600 90 L600 760', 8, mix(s.cool, K, 0.35)) + fill([[572, 120], [630, 120], [624, 240], [580, 240]], mix(s.cool, K, 0.1), 12) + line('M600 240 Q560 420 470 640', 4, mix(s.cool, K, 0.2)) + lampAt(s, 180, 460, 260, 0.35);
  },
  tower(s) {
    seed = 23; let o = sky(s) + rays(800, 1060, 1500, 17, s.lamp, 0.1, Math.PI * 1.08, Math.PI * 1.92) + `<circle cx="800" cy="900" r="700" fill="url(#skyg)"/>`;
    for (let i = 0; i < 10; i++) o += block(s, i * 180, 1000, 170, 180 + rnd() * 200, 0.7, 0.15);
    for (const [w, y0, y1, k] of [[560, 1000, 640, 0.35], [420, 640, 400, 0.3], [280, 400, 230, 0.25], [150, 230, 130, 0.2]]) { const t = w * 0.9; o += quad([[800 - w / 2, y0], [800 - t / 2, y1], [800 + t / 2, y1], [800 + w / 2, y0]], mix(s.wall, K, k)) + quad([[800, y0], [800, y1], [800 + t / 2, y1], [800 + w / 2, y0]], K, 'opacity=".5"');
      const n = Math.round(w / 40); for (let i = 0; i < n; i++) { const a = -w / 2 + (i + 0.5) * w / n, b = a * 0.9; o += quad([[800 + a - 5, y0], [800 + b - 4, y1 + 10], [800 + b + 4, y1 + 10], [800 + a + 5, y0]], i < n / 2 ? s.lamp : mix(s.lamp, K, 0.55), 'opacity=".55"'); } o += quad([[800 - t / 2 - 8, y1], [800 + t / 2 + 8, y1], [800 + t / 2, y1 + 14], [800 - t / 2, y1 + 14]], mix(s.wall, s.lamp, 0.4)); }
    return o + quad([[784, 130], [800, 20], [816, 130]], s.lamp) + lampAt(s, 800, 40, 160) + `<circle cx="800" cy="320" r="44" fill="${K}"/><circle cx="800" cy="320" r="36" fill="none" stroke="${s.lamp}" stroke-width="6"/>` + quad([[775, 330], [800, 292], [825, 330], [800, 322]], s.sky);
  },
  bridge(s) {
    seed = 37; let o = sky(s, 640); for (let i = 0; i < 12; i++) o += tower(i * 145, 610, 120, 90 + rnd() * 260, mix(s.skyLow, K, 0.6), s, 0.25, rnd() < 0.4);
    o += quad([[0, 600], [1600, 600], [1600, 1000], [0, 1000]], mix(s.skyLow, K, 0.78)); for (let i = 0; i < 26; i++) { const x = rnd() * 1600, y = 620 + rnd() * 300, w = 30 + rnd() * 130; o += quad([[x, y], [x + w, y + 2], [x + w * 0.8, y + 7], [x + 8, y + 5]], rnd() < 0.5 ? s.lamp : s.sky, 'opacity=".35"'); }
    o += `<path d="M-40 520 Q800 60 1640 520" fill="none" stroke="${K}" stroke-width="34"/>` + Array.from({ length: 17 }, (_, i) => { const x = i * 100, t = (x + 40) / 1680, y = 520 - 4 * t * (1 - t) * 230; return line(`M${x} ${y} L${x} 610`, 9, K); }).join('') + quad([[0, 590], [1600, 590], [1600, 650], [0, 650]], K) + quad([[0, 588], [1600, 588], [1600, 596], [0, 596]], s.lamp, 'opacity=".6"');
    for (const x of [260, 620, 980, 1340]) o += lampAt(s, x, 560, 90) + `<circle cx="${x}" cy="560" r="9" fill="#fff3d8"/>` + quad([[x - 8, 660], [x + 8, 660], [x + 20, 940], [x - 20, 940]], s.lamp, 'opacity=".22" filter="url(#b4)"');
    return o + quad([[0, 860], [1600, 900], [1600, 1000], [0, 1000]], K) + quad([[0, 852], [1600, 892], [1600, 900], [0, 864]], mix(s.wall, s.lamp, 0.3));
  },
  houses(s) {
    seed = 41; let o = sky(s) + `<circle cx="960" cy="640" r="440" fill="url(#skyg)"/>`; for (let i = 0; i < 9; i++) o += block(s, i * 200, 800, 190, 180 + rnd() * 160, 0.78, 0.08);
    const house = (x, w, h, n) => { let q = quad([[x, 830], [x, 830 - h], [x + w / 2, 830 - h - 110], [x + w, 830 - h], [x + w, 830]], mix(s.wall, K, 0.4)) + quad([[x + w * 0.6, 830], [x + w * 0.6, 830 - h - 88], [x + w, 830 - h], [x + w, 830]], K, 'opacity=".45"') + quad([[x - 14, 830 - h + 6], [x + w / 2, 830 - h - 124], [x + w + 14, 830 - h + 6], [x + w / 2, 830 - h - 100]], mix(s.wall, s.lamp, 0.22)); for (let i = 0; i < 3; i++) for (let j = 0; j < Math.floor(h / 110); j++) { const on = (i + j * 2 + n) % 4 === 0; q += quad([[x + w * (0.14 + i * 0.29), 830 - h + 30 + j * 106], [x + w * (0.3 + i * 0.29), 830 - h + 30 + j * 106], [x + w * (0.3 + i * 0.29), 830 - h + 98 + j * 106], [x + w * (0.14 + i * 0.29), 830 - h + 98 + j * 106]], on ? s.lamp : K, on ? 'opacity=".85"' : 'opacity=".7"'); } return q; };
    o += house(40, 270, 380, 0) + house(320, 250, 340, 1) + house(1250, 290, 360, 2);
    o += quad([[590, 830], [640, 740], [700, 790], [790, 700], [860, 800], [960, 760], [1040, 810], [1150, 742], [1230, 830]], K) + [[640, 760, -30], [900, 770, 24], [1080, 770, -12]].map(([x, y, a]) => `<g transform="rotate(${a} ${x} ${y})">${quad([[x, y - 90], [x + 14, y - 90], [x + 14, y + 40], [x, y + 40]], K)}</g>`).join('');
    o += line('M840 830 L840 150 L1330 110', 16, K) + line('M840 230 L960 144', 9, K) + line('M1210 120 L1210 430', 5, K) + `<circle cx="1210" cy="480" r="54" fill="${K}"/>` + line('M1170 456 Q1190 434 1220 432', 7, s.sky) + Array.from({ length: 9 }, (_, i) => line(`M828 ${220 + i * 66} L852 ${254 + i * 66}`, 5, K)).join('');
    return o + quad([[0, 824], [1600, 824], [1600, 1000], [0, 1000]], K) + quad([[0, 822], [1600, 822], [1600, 830], [0, 830]], mix(s.wall, s.lamp, 0.25));
  },
  hall(s) {
    let o = `<rect width="1600" height="1000" fill="${mix(s.wall, K, 0.45)}"/>` + rays(800, 640, 900, 15, s.lamp, 0.2) + lampAt(s, 800, 560, 640, 0.6) + `<path d="M560 700 L560 440 A240 240 0 0 1 1040 440 L1040 700 Z" fill="${s.lamp}"/><path d="M590 700 L590 440 A210 210 0 0 1 1010 440 L1010 700 Z" fill="${s.skyLow}"/>` + `<clipPath id="ha"><path d="M590 700 L590 440 A210 210 0 0 1 1010 440 L1010 700 Z"/></clipPath><g clip-path="url(#ha)">${((seed = 3), tower(800, 700, 170, 400, mix(s.skyLow, K, 0.6), s, 0.3))}${tower(660, 700, 110, 210, K, s, 0.3)}${tower(940, 700, 110, 240, K, s, 0.3)}</g>`;
    for (const x of [200, 420, 1180, 1400]) o += quad([[x - 46, 0], [x + 46, 0], [x + 46, 740], [x - 46, 740]], K) + [-26, -6, 14].map((d) => quad([[x + d, 0], [x + d + 8, 0], [x + d + 8, 740], [x + d, 740]], mix(s.wall, s.lamp, x < 800 ? 0.3 : 0.14))).join('') + quad([[x - 64, 60], [x + 64, 60], [x + 46, 96], [x - 46, 96]], mix(s.wall, s.lamp, 0.4));
    for (let i = 0; i < 7; i++) o += quad([[520 - i * 62, 700 + i * 44], [1080 + i * 62, 700 + i * 44], [1080 + i * 62, 744 + i * 44], [520 - i * 62, 744 + i * 44]], mix(s.wall, K, 0.55 + (i % 2) * 0.2)) + quad([[520 - i * 62, 700 + i * 44], [1080 + i * 62, 700 + i * 44], [1080 + i * 62, 706 + i * 44], [520 - i * 62, 706 + i * 44]], s.lamp, 'opacity=".4"');
    return o + quad([[690, 700], [910, 700], [1120, 1000], [480, 1000]], s.sky, 'opacity=".7"');
  },
  ride(s) {
    let o = `<rect width="1600" height="1000" fill="${K}"/><clipPath id="wi"><path d="${shape([[170, 130], [1430, 130], [1560, 610], [40, 610]], 40)}"/></clipPath><g clip-path="url(#wi)">${sky(s, 640)}`; seed = 8; for (let i = 0; i < 10; i++) o += tower(i * 180, 620, 160, 120 + rnd() * 330, mix(s.wall, K, 0.55), s, 0.25, rnd() < 0.5);
    o += quad([[0, 520], [1600, 520], [1600, 700], [0, 700]], mix(s.wall, K, 0.75)) + quad([[770, 520], [830, 520], [1200, 700], [400, 700]], K, 'opacity=".6"'); for (const [x, y, r] of [[610, 500, 80], [668, 500, 80], [1010, 470, 60], [330, 450, 70], [1260, 420, 80]]) o += lampAt(s, x, y, r) + `<circle cx="${x}" cy="${y}" r="9" fill="#fff3d8"/>`;
    o += '</g>' + quad([[0, 640], [1600, 640], [1600, 1000], [0, 1000]], K) + quad([[60, 636], [1540, 636], [1560, 652], [40, 652]], s.lamp, 'opacity=".35"') + fill([[700, 150], [900, 150], [886, 206], [714, 206]], mix(s.wall, K, 0.3), 12) + quad([[724, 164], [876, 164], [868, 194], [732, 194]], s.sky, 'opacity=".6"');
    for (const [x, r] of [[330, 62], [480, 46]]) o += `<circle cx="${x}" cy="760" r="${r}" fill="${mix(s.wall, K, 0.4)}"/><circle cx="${x}" cy="760" r="${r - 9}" fill="none" stroke="${s.lamp}" stroke-width="4" opacity=".8"/>` + line(`M${x} 760 L${x + r * 0.5} ${760 - r * 0.5}`, 6, s.sky);
    return o + `<circle cx="405" cy="900" r="270" fill="none" stroke="${mix(K, s.wall, 0.8)}" stroke-width="38"/>` + line('M190 760 Q300 640 405 632', 6, s.lamp, 'opacity=".6"');
  },
  cellar(s) {
    let o = `<rect width="1600" height="1000" fill="${mix(s.wall, K, 0.6)}"/>`; for (let r = 0; r < 9; r++) for (let i = 0; i < 9; i++) o += quad([[i * 200 - (r % 2) * 100, r * 90], [i * 200 + 192 - (r % 2) * 100, r * 90], [i * 200 + 192 - (r % 2) * 100, r * 90 + 82], [i * 200 - (r % 2) * 100, r * 90 + 82]], mix(s.wall, K, 0.42 + ((i * 7 + r * 3) % 5) * 0.06));
    o += quad([[0, 0], [1600, 0], [1600, 800], [1250, 800], [1000, 0], [600, 0], [350, 800], [0, 800]], K, 'opacity=".55" filter="url(#b40)"') + floor(s, 800) + cone(s, 800, 0, 330, 850, 0.7) + `<ellipse cx="800" cy="850" rx="360" ry="60" fill="${s.lamp}" opacity=".4" filter="url(#b4)"/>`;
    o += quad([[640, 640], [960, 640], [990, 880], [610, 880]], K) + quad([[620, 620], [980, 620], [980, 648], [620, 648]], mix(s.wall, s.lamp, 0.45)) + quad([[690, 380], [910, 380], [910, 620], [690, 620]], '#dfe9e6', 'opacity=".13"') + `<path d="M690 380 H910 V620 H690 Z" fill="none" stroke="#fff3d8" stroke-width="4" opacity=".7"/>`;
    return o + fill([[776, 470], [824, 470], [836, 496], [764, 496]], '#e0a040', 5) + fill([[784, 496], [816, 496], [812, 612], [788, 612]], '#b87828', 3) + fill([[802, 496], [816, 496], [812, 612], [802, 612]], '#5a3410', 3) + lampAt(s, 800, 500, 130, 0.5);
  },
});
// ---------- things, close by ----------
export const THINGS = {
  bolt(s) { return `<g transform="translate(-800 -520) scale(2)">${PLACES.cellar(s)}</g>`; },
  scanner(s) { let m = ''; seed = 77; for (let i = 0; i < 6; i++) m += line(`M560 ${250 + i * 82} L1040 ${230 + i * 88}`, i === 2 ? 12 : 6, i === 3 ? s.sky : s.lamp, i === 3 ? 'stroke-dasharray="22 20" opacity=".9"' : 'opacity=".55"') + line(`M${590 + i * 82} 200 L${570 + i * 92} 720`, 5, s.lamp, 'opacity=".45"'); return `<rect width="1600" height="1000" fill="${mix(s.skyTop, K, 0.4)}"/>` + lampAt(s, 800, 470, 700, 0.5) + `<g transform="rotate(-7 800 500)">${fill([[500, 90], [1100, 90], [1130, 900], [470, 900]], K, 46) + line('M506 130 L480 880', 7, s.lamp, 'opacity=".7"') + fill([[548, 190], [1052, 190], [1060, 720], [540, 720]], '#1c0d10', 10)}<clipPath id="sc"><path d="${shape([[548, 190], [1052, 190], [1060, 720], [540, 720]], 10)}"/></clipPath><g clip-path="url(#sc)">${m}<circle cx="800" cy="495" r="20" fill="#fff3d8"/><circle cx="800" cy="495" r="60" fill="none" stroke="#fff3d8" stroke-width="4" opacity=".6"/></g>${[640, 800, 960].map((x) => `<circle cx="${x}" cy="810" r="34" fill="${x === 800 ? s.sky : mix(s.wall, s.lamp, 0.2)}"/>`).join('')}</g>`; },
  letter(s) { return `<rect width="1600" height="1000" fill="${mix(s.wall, K, 0.6)}"/>` + lampAt(s, 700, 430, 760, 0.6) + `<g transform="rotate(-9 800 500)">` + quad([[480, 120], [1080, 120], [1080, 960], [480, 960]], K, 'opacity=".7" transform="translate(26 30)" filter="url(#b16)"') + quad([[480, 120], [1080, 120], [1080, 960], [480, 960]], '#e6d9bd') + Array.from({ length: 11 }, (_, i) => quad([[540, 300 + i * 46], [540 + [460, 430, 470, 300, 450, 470, 420, 250, 460, 440, 180][i], 300 + i * 46], [540 + [460, 430, 470, 300, 450, 470, 420, 250, 460, 440, 180][i], 312 + i * 46], [540, 312 + i * 46]], '#3a2a26', 'opacity=".75"')).join('') + quad([[540, 190], [860, 190], [860, 226], [540, 226]], '#1a1212') + `<g transform="rotate(14 900 740)" fill="none" stroke="${s.sky}" stroke-width="13"><circle cx="900" cy="740" r="120"/><circle cx="900" cy="740" r="88" stroke-width="5"/></g><g transform="rotate(14 900 740)">${quad([[770, 706], [1030, 706], [1030, 774], [770, 774]], '#e6d9bd')}${quad([[770, 706], [1030, 706], [1030, 718], [770, 718]], s.sky)}${quad([[770, 762], [1030, 762], [1030, 774], [770, 774]], s.sky)}${[800, 840, 880, 920, 960].map((x) => quad([[x, 730], [x + 26, 730], [x + 26, 750], [x, 750]], s.sky)).join('')}</g></g>`; },
  parcel(s) { return `<rect width="1600" height="1000" fill="${K}"/>` + floor(s, 640, 0.6) + cone(s, 800, 0, 620, 900, 0.65) + quad([[560, 760], [1060, 840], [1420, 960], [700, 960]], K, 'opacity=".8" filter="url(#b16)"') + quad([[470, 380], [860, 460], [860, 850], [470, 740]], '#b88a56') + quad([[860, 460], [1160, 370], [1160, 720], [860, 850]], '#3a2418') + quad([[470, 380], [780, 306], [1160, 370], [860, 460]], '#e2b67c') + quad([[620, 344], [664, 334], [1032, 408], [986, 422]], '#c81814') + quad([[640, 416], [686, 425], [686, 800], [640, 788]], '#c81814', 'opacity="0"') + quad([[520, 560], [700, 600], [700, 690], [520, 644]], '#e9dcc0') + [0, 1, 2, 3, 4, 5, 6].map((i) => quad([[538 + i * 21, 580 + i * 4.6], [546 + i * 21 + (i % 3) * 3, 582 + i * 4.6], [546 + i * 21 + (i % 3) * 3, 640 + i * 4.6], [538 + i * 21, 638 + i * 4.6]], K)).join(''); },
  radio(s) { return `<rect width="1600" height="1000" fill="${mix(s.wall, K, 0.55)}"/>` + lampAt(s, 560, 340, 760, 0.5) + quad([[0, 760], [1600, 730], [1600, 1000], [0, 1000]], K) + line('M1060 330 L1180 60', 14, K) + fill([[440, 330], [1160, 330], [1160, 800], [440, 800]], '#17100f', 34) + line('M452 360 L452 760', 8, s.lamp, 'opacity=".7"') + fill([[500, 390], [860, 390], [860, 740], [500, 740]], '#2a1c1c', 14) + [0, 1, 2, 3, 4, 5, 6].map((i) => line(`M524 ${430 + i * 46} L836 ${430 + i * 46}`, 14, K)).join('') + quad([[910, 390], [1110, 390], [1110, 480], [910, 480]], s.sky) + line('M926 440 L960 440 L976 408 L1000 464 L1022 424 L1040 440 L1094 440', 7, '#fff0dc') + `<circle cx="1010" cy="630" r="76" fill="#e6d9bd"/>` + line('M1010 630 L1052 584', 12, K); },
  tape(s) { return `<rect width="1600" height="1000" fill="${mix(s.wall, K, 0.62)}"/>` + lampAt(s, 640, 420, 760, 0.55) + `<g transform="rotate(-6 800 500)">` + fill([[380, 260], [1220, 260], [1220, 780], [380, 780]], '#1a1214', 26) + line('M396 286 L1200 286', 6, s.lamp, 'opacity=".6"') + quad([[440, 320], [1160, 320], [1160, 470], [440, 470]], '#e6d9bd') + quad([[440, 440], [1160, 440], [1160, 470], [440, 470]], s.sky) + line('M490 390 Q560 350 620 392 T760 386 T900 392 T1060 380', 8, '#2a1c1c') + fill([[540, 520], [1060, 520], [1060, 680], [540, 680]], '#3a1a1c', 80) + [630, 970].map((x) => `<circle cx="${x}" cy="600" r="66" fill="#e6d9bd"/><circle cx="${x}" cy="600" r="30" fill="${K}"/>` + [0, 1, 2, 3, 4, 5].map((i) => line(`M${x + Math.cos(i * 1.047) * 30} ${600 + Math.sin(i * 1.047) * 30} L${x + Math.cos(i * 1.047) * 46} ${600 + Math.sin(i * 1.047) * 46}`, 9, K)).join('')).join('') + '</g>'; },
  photo(s) { const inner = PLACES.hall(s).replace(/id="/g, 'id="ph').replace(/url\(#(ha)\)/g, 'url(#ph$1)'); return `<rect width="1600" height="1000" fill="${mix(s.wall, K, 0.62)}"/>` + lampAt(s, 900, 420, 800, 0.5) + `<g transform="rotate(8 800 500)">` + quad([[420, 160], [1180, 160], [1180, 880], [420, 880]], '#e6d9bd') + `<clipPath id="pc"><rect x="456" y="196" width="688" height="540"/></clipPath><g clip-path="url(#pc)"><g transform="translate(456 196) scale(.55)">${inner}</g>` + stand(700, 730, 420, { slim: 1 }) + stand(900, 734, 460, { hat: 1 }) + quad([[770, 560], [838, 560], [838, 606], [770, 606]], s.lamp) + '</g></g>'; },
  phone(s) { return `<rect width="1600" height="1000" fill="${mix(s.wall, K, 0.55)}"/>` + lampAt(s, 560, 340, 760, 0.65) + quad([[0, 720], [1600, 690], [1600, 1000], [0, 1000]], K) + fill([[470, 790], [560, 500], [1040, 500], [1130, 790]], '#17100f', 40) + line('M486 780 L570 512 L820 508', 8, s.lamp, 'opacity=".75"') + `<circle cx="800" cy="650" r="104" fill="#e6d9bd"/><circle cx="800" cy="650" r="40" fill="${s.sky}"/>` + Array.from({ length: 10 }, (_, i) => `<circle cx="${800 + Math.cos(i * 0.55 - 0.6) * 72}" cy="${650 + Math.sin(i * 0.55 - 0.6) * 72}" r="14" fill="${K}"/>`).join('') + fill([[400, 420], [470, 330], [1130, 330], [1200, 420], [1180, 500], [1060, 490], [1030, 420], [570, 420], [540, 490], [420, 500]], '#17100f', 36) + line('M430 420 L484 348 L1010 346', 9, s.lamp, 'opacity=".85"'); },
};

/** A place with people in it. who: [svg group transform, person svg] */
const morning = (s) => ({ ...s, skyTop: '#8a3a22', skyLow: '#f2b765', sky: '#ffd890', lamp: '#fff0c8', wall: mix(s.wall, '#c06a3a', 0.4) });
export const scene = (s, place, more = '') => { if (place === 'dawn') s = morning(s); return defs(s) + PLACES[place](s) + more; };
export { shadow, defs };
