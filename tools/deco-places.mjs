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
  const coat = o.slim ? [[-9, 82], [9, 82], [13, 76], [12, 46], [9, 40], [8, 0], [1, 0], [0, 38], [-2, 0], [-9, 0], [-9, 42], [-12, 48], [-13, 76]] : [[-11, 84], [11, 84], [18, 78], [17, 46], [16, 22], [8, 20], [8, 0], [2, 0], [0, 20], [-2, 0], [-8, 0], [-8, 20], [-17, 20], [-17, 46], [-18, 78]];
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
/** A place with people in it. who: [svg group transform, person svg] */
export const scene = (s, place, more = '') => defs(s) + PLACES[place](s) + more;
export { shadow, defs };
