// The people of the comic pages: drawn like a cartoon of the nineties that dreams of the forties: flat
// colours, one tone of shadow, an ink line around everything. Vector drawings, 1000 x 1200, waist up.
// view: front | side (looks to the right) | back.  light: key (a lamp from the left) | rim (night, nothing but edges) | dusk (out of the light).
// mood: calm | hard | worn.  Everything a person wears comes from PEOPLE; make-comic.mjs renders them.
const INK = '#08070a';
const rgb = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
export const mix = (a, b, k) => '#' + rgb(a).map((v, i) => Math.round(v + (rgb(b)[i] - v) * k).toString(16).padStart(2, '0')).join('');
let sharp = 1;                        // how much is left of every rounding: people are cut from straight lines
/** A closed shape of straight planes whose corners are a little rounded; [x, y, r] has a radius of its own. */
export function shape(pts, r = 10) {
  const n = pts.length;
  let d = '';
  for (let i = 0; i < n; i++) {
    const p = pts[i], a = pts[(i + n - 1) % n], b = pts[(i + 1) % n], q = p[2] ?? r;
    const to = (o) => { const l = Math.hypot(o[0] - p[0], o[1] - p[1]) || 1, k = Math.min(q * sharp, l / 2) / l; return `${(p[0] + (o[0] - p[0]) * k).toFixed(1)} ${(p[1] + (o[1] - p[1]) * k).toFixed(1)}`; };
    d += `${i ? 'L' : 'M'}${to(a)} Q${p[0]} ${p[1]} ${to(b)} `;
  }
  return d + 'Z';
}
export const fill = (pts, c, r = 10, more = '') => `<path d="${typeof pts === 'string' ? pts : shape(pts, r)}" fill="${c}" ${more}/>`;
export const line = (d, w, c = INK, more = '') => `<path d="${sharp < 1 ? d.replace(/Q/g, 'L') : d}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" ${more}/>`;
/** The one tone of shadow a colour has, and the one below it. */
export const shade = (c) => mix(mix(c, '#2b2350', 0.42), INK, 0.2);
const deepOf = (c) => mix(shade(c), INK, 0.42);
const flesh = (s) => mix(mix(s, '#6a2c40', 0.38), INK, 0.06);
/** A shape with its ink line. */
export const inked = (pts, c, r = 10, w = 6, more = '') => fill(pts, c, r, `stroke="${INK}" stroke-width="${w}" stroke-linejoin="${sharp < 1 ? 'miter' : 'round'}" stroke-miterlimit="6" ${more}`);
const mirror = (pts, c = 500) => pts.map((p) => [2 * c - p[0], p[1], ...p.slice(2)]).reverse();
const whole = (half) => [...half, ...mirror(half)];

/** Who they are. head: half width at the temples, at the jaw, of the chin; y of the chin. broad: half the shoulders. */
export const PEOPLE = {
  // Five who hold a grudge (scripts/game/rivals.gd): portraits only, they are on no comic page.
  kite: { only: 1, skin: '#e6bd9f', hair: '#b8482a', cut: 'bangs', eyes: '#5a7d5c', head: [108, 90, 32, 502], broad: 266, soft: 1, top: 'jacket', cloth: '#7e2c2c', under: '#22252a', trim: '#e0c9a4', brow: 9, lips: '#a04a3c' },
  anvil: { only: 1, skin: '#cf9a78', hair: '#8c8880', cut: 'rim', eyes: '#4f6f8c', head: [130, 140, 84, 532], broad: 460, top: 'open', cloth: '#35506e', under: '#8b8f94', age: 2, beard: 'moustache', brow: 14 },
  apex: { only: 1, skin: '#c99a78', hair: '#e3d9b0', cut: 'swept', eyes: '#7a6a3a', head: [112, 106, 44, 526], broad: 380, top: 'jacket', cloth: '#1f7a4a', under: '#d8dad8', trim: '#d8dad8', brow: 9 },
  lot: { only: 1, skin: '#dcb092', hair: '#3a2f28', cut: 'slick', eyes: '#7c848a', head: [110, 102, 42, 538], broad: 376, top: 'trench', cloth: '#b09a6a', under: '#efece2', tie: '#2c4a48', gaunt: 1, glasses: '#26282c', brow: 8 },
  moth: { only: 1, skin: '#d9b8a4', hair: '#17151c', cut: 'bob', eyes: '#878c8e', head: [108, 86, 30, 508], broad: 268, soft: 1, top: 'hood', cloth: '#3a3350', brow: 6, lips: '#5c2f48' },
  self: { skin: '#d9a183', hair: '#33211a', cut: 'swept', eyes: '#4a3524', head: [116, 110, 50, 524], broad: 378, top: 'jacket', cloth: '#d9621c', under: '#23262d', trim: '#e9dcc0', brow: 10 },
  dispatch: { skin: '#dfb08e', hair: '#a9a59d', cut: 'bun', eyes: '#6d7378', head: [116, 102, 50, 506], broad: 288, soft: 1, top: 'knit', cloth: '#8c3f2d', age: 2, glasses: '#1b1c20', phones: '#2a2b30', brow: 6, lips: '#8e3a35' },
  garage: { skin: '#cf9270', hair: '#c9c5bb', cut: 'rim', eyes: '#4f6f8c', head: [126, 130, 74, 528], broad: 440, top: 'open', cloth: '#2f5891', under: '#d9d2c2', age: 2, cap: 'flat', capc: '#4a525c', beard: 'moustache', brow: 13, cigarette: 1 },
  runner: { skin: '#7a5138', hair: '#140f0d', cut: 'curls', eyes: '#2a1a12', head: [112, 104, 46, 522], broad: 356, top: 'jacket', cloth: '#2f8a3c', under: '#17191c', trim: '#dfe6d2', brow: 11 },
  mira: { skin: '#ecc8b0', hair: '#3a2743', cut: 'bob', eyes: '#5a7d5c', head: [110, 88, 32, 502], broad: 262, soft: 1, top: 'roll', cloth: '#57467a', brow: 6, lips: '#9a4550' },
  ilse: { skin: '#e3b698', hair: '#b99a5c', cut: 'wave', eyes: '#5b7d99', head: [110, 90, 34, 506], broad: 292, soft: 1, top: 'trench', cloth: '#3d3b52', under: '#d8d6d0', age: 1, brow: 6, lips: '#a3262a', cigarette: 1 },
  viktor: { skin: '#e0b795', hair: '#d9d6cd', cut: 'slick', eyes: '#7c848a', head: [112, 104, 46, 532], broad: 372, top: 'suit', cloth: '#b59f72', under: '#efece2', tie: '#5a1b1b', age: 2, glasses: '#8a8d92', brow: 8 },
  ama: { skin: '#85593f', hair: '#17100d', cut: 'afro', eyes: '#2a1a12', head: [108, 88, 32, 500], broad: 262, soft: 1, top: 'open', cloth: '#d0662c', under: '#23262b', cap: 'wrap', capc: '#e0a92e', brow: 7, lips: '#8c4038' },
  yasmin: { skin: '#c98f68', hair: '#241519', cut: 'bangs', eyes: '#4a3020', head: [112, 92, 34, 502], broad: 270, soft: 1, top: 'hood', cloth: '#9c2f5c', phones: '#d8d9da', brow: 7, lips: '#a33a44' },
  bo: { skin: '#dba380', hair: '#a5622b', cut: 'crop', eyes: '#4f7391', head: [128, 136, 80, 530], broad: 456, top: 'jacket', cloth: '#b7a136', under: '#6b6f73', trim: '#e9e4c4', cap: 'hard', capc: '#e2c02c', beard: 'full', brow: 13 },
  harms: { skin: '#dcae90', hair: '#9aa0a5', cut: 'bob', eyes: '#56758c', head: [108, 90, 35, 508], broad: 282, soft: 1, top: 'suit', cloth: '#2f5f6e', under: '#f0eee8', age: 1, glasses: '#15171a', brow: 7, lips: '#8a4643' },
  pfeil: { skin: '#e2b295', hair: '#4d4038', cut: 'rim', eyes: '#63785d', head: [124, 128, 70, 516], broad: 350, top: 'suit', cloth: '#5b6068', under: '#efece2', tie: '#6a5a2a', bow: 1, age: 1, glasses: '#b08a3a', brow: 8 },
  krall: { skin: '#cdb39c', hair: '#2b2622', cut: 'crop', eyes: '#878c8e', head: [108, 100, 44, 540], broad: 412, top: 'trench', cloth: '#35332f', under: '#d9d5cb', tie: '#17161a', age: 1, gaunt: 1, cap: 'fedora', capc: '#24211e', brow: 8 },
  thal: { skin: '#ecc6aa', hair: '#e8e5dc', cut: 'sleek', eyes: '#6b93b0', head: [108, 88, 33, 508], broad: 302, soft: 1, top: 'suit', cloth: '#dfe3e6', under: '#b9c4cc', age: 1, brow: 6, lips: '#a8232a', pearls: 1 },
  emil: { skin: '#d6a583', hair: '#dedad0', cut: 'rim', eyes: '#5f7d66', head: [118, 114, 56, 524], broad: 384, top: 'jacket', cloth: '#46604f', under: '#4f4538', trim: '#c9cfa8', cap: 'hard', capc: '#d5761d', beard: 'long', age: 3, brow: 13 },
  edda: { skin: '#e3b79c', hair: '#e4e1da', cut: 'curls', eyes: '#6a8aa0', head: [112, 98, 44, 498], broad: 252, soft: 1, top: 'cardigan', cloth: '#8e6a7c', under: '#e7dfd0', age: 3, glasses: '#b08a3a', brow: 5, lips: '#9a5552' },
  buyer: { skin: '#c79a7c', hair: '#221d1b', cut: 'slick', eyes: '#3c3a38', head: [120, 126, 70, 530], broad: 444, top: 'trench', cloth: '#1f4a47', under: '#cfcabd', tie: '#7a1c1c', cap: 'fedora', capc: '#173533', brow: 10 },
};
PEOPLE.elf = { ...PEOPLE.garage, skin: '#e0a88a', hair: '#d8d2c6', cloth: '#2f6b40', under: '#c8261e', cap: 'cone', capc: '#2f8f4a', beard: '', age: 2, broad: 270, cigarette: 0, head: [112, 104, 44, 514] };
// Nobody anyone would recognise: those who have no face in the story yet.
PEOPLE.tipster = { ...PEOPLE.mira, only: 'rim' };
PEOPLE.fare = { ...PEOPLE.buyer, tie: '', cloth: '#7a6a2c', cap: '', hair: '#4a3524', cut: 'swept', broad: 380, only: '' };

const MOODS = { calm: { in: 0, out: 0, open: 1, mouth: 0 }, hard: { in: 13, out: -7, open: 0.78, mouth: -5 }, worn: { in: -11, out: 7, open: 0.92, mouth: -7 } };

// ---------- clothes ----------
/** How far a body hangs below its head, and where a height on the body is in the whole drawing. */
const drop = (p) => (p.soft ? -34 : -14), onBody = (p, y) => y * 1.045 + drop(p);
function body(p, view) {
  const b = p.broad, soft = p.soft, c = view === 'back' ? mix(p.cloth, shade(p.cloth), 0.55) : p.cloth, dark = shade(c), deep = deepOf(c), lit = mix(c, '#ffe2b0', 0.1);
  const y = soft ? 664 : 640, neck = soft ? 54 : 100, waist = b * (soft ? 0.7 : 0.72);
  const chest = soft ? whole([[500 - neck - 12, 566], [500 - b * 0.62, y - 16], [500 - b, y + 26, 60], [500 - b - 22, y + 170], [500 - b - 14, 1250], [500 - waist * 0.3, 1260]])
    : whole([[500 - neck - 8, 552], [500 - b * 0.56, y - 40], [500 - b * 0.94, y - 6, 40], [500 - b - 14, y + 40, 40], [500 - b - 34, y + 250], [500 - b - 6, 1250], [500 - waist * 0.3, 1260]]);
  const open = `<g transform="translate(0 ${drop(p)}) scale(1 1.045)">`;
  let o = open + inked(chest, c, 10, 7) + `<clipPath id="chest"><path d="${shape(chest)}"/></clipPath><g clip-path="url(#chest)">`;
  // One side is turned away from the lamp; the arms lie on the body with a line and a wedge of shadow.
  o += fill([[500 + b * 0.40, 540], [500 + b * 0.30, y + 70], [500 + b * 0.44, y + 130], [500 + b * 0.30, y + 330], [500 + b * 0.36, 1260], [1000, 1260], [1000, 540]], dark, 16);
  // The neck stands in the collar: over the back of the clothes, under what lies in front of it.
  if (view === 'front') o += '</g></g>' + neckOf(p) + open + '<g clip-path="url(#chest)">' + front(p, y, neck, dark, deep, lit);
  else {
    o += line(`M500 590 Q488 900 500 1250`, 5) + line(`M${500 - b * 0.5} ${y + 90} Q${500 - b * 0.3} ${y + 170} ${500 - b * 0.34} ${y + 300}`, 5);
    o += inked([[500 - neck - 30, 552], [500 + neck + 30, 552], [500 + neck + 50, 632], [500, 662], [500 - neck - 50, 632]], mix(c, INK, 0.2), 14);
  }
  // The arms: a line from the armpit down, a wedge of shadow under it, creases at the shoulder and the elbow. The chest narrows to the waist.
  for (const q of [-1, 1]) o += fill([[500 + q * b * 0.7, y + 120], [500 + q * b * 0.66, 1260], [500 + q * b * 0.46, 1260], [500 + q * b * 0.58, y + 300]], q < 0 ? dark : deep, 0) + line(`M${500 + q * b * 0.76} ${y + 84} L${500 + q * b * 0.69} ${y + 150} L${500 + q * b * 0.66} 1260`, 7) + line(`M${500 + q * b * 0.69} ${y + 150} L${500 + q * b * 0.56} ${y + 112}`, 5);
  o += line(`M${500 - b * 0.98} ${y + 330} L${500 - b * 0.82} ${y + 356} L${500 - b * 0.9} ${y + 318}`, 5) + line(`M${500 + b * 0.7} ${y + 372} L${500 + b * 0.86} ${y + 350}`, 5);
  return o + '</g></g>';
}
function front(p, y, neck, dark, deep, lit) {
  const b = p.broad, c = p.cloth, u = p.under ?? '#c9c2b4', ud = shade(u);
  // Its upper edge is the neckline: deeper where a shirt is open.
  const low = ['jacket', 'open'].includes(p.top) ? 626 : 648, W = (w) => Math.max(w, neck + 6);
  const vee = (w, to, col, dk) => fill([[500 - W(w), 556], [500 - 14, low], [500 + 10, low], [500 + W(w), 556], [500, to]], col, 0, `stroke="${INK}" stroke-width="5"`) + fill([[500 + W(w) - 4, 562], [500 + 40, low - 10], [500 + 30, to * 0.5 + low * 0.5], [500 + 6, to - 20]], dk, 0);
  const lapel = (w, to, col, dk, notch = 1) => [-1, 1].map((s) => {
    const q = [[500 + s * (neck - 8), 566], [500 + s * (w + 62), 640], ...(notch ? [[500 + s * (w + 96), 722], [500 + s * (w + 52), 730], [500 + s * (w + 80), 768]] : [[500 + s * (w + 88), 742]]), [500 + s * 4, to]];
    return fill(q, s < 0 ? col : dk, 5) + line(shape(q, 5), 5);
  }).join('');
  const tie = (col) => p.bow ? fill([[430, 626], [494, 650], [506, 650], [570, 626], [570, 694], [506, 668], [494, 668], [430, 694]], col, 6)
    : fill([[478, 628], [522, 628], [514, 666], [538, 860], [500, 900], [462, 860], [486, 666]], col, 4) + fill([[500, 628], [522, 628], [514, 666], [538, 860], [500, 900]], shade(col), 4);
  const collar = (col, dk) => inked([[500 - neck - 4, 570], [500 - 6, 652], [500 - 62, 706], [500 - neck - 40, 606]], col, 5, 4) + inked([[500 + neck + 4, 570], [500 + 6, 652], [500 + 62, 706], [500 + neck + 40, 606]], dk, 5, 4);
  switch (p.top) {
    case 'suit': return vee(b * 0.34, 930, u, ud) + (p.tie ? tie(p.tie) : '') + collar(u, ud) + lapel(b * 0.16, 960, lit, dark) + line(`M496 960 L486 1230`, 5) + (p.pearls ? [-3, -2, -1, 0, 1, 2, 3].map((i) => `<circle cx="${500 + i * 21}" cy="${634 - i * i * 4}" r="10" fill="${i > 0 ? '#6f6a62' : '#efe8da'}"/>`).join('') : '');
    case 'trench': return vee(b * 0.3, 880, u, ud) + (p.tie ? tie(p.tie) : '') + collar(u, ud) + lapel(b * 0.26, 930, lit, dark, 0) // the collar stands up
      + inked([[500 - neck - 34, 520], [500 - neck + 2, 580], [500 - 74, 706], [500 - neck - 92, 640]], lit, 8, 5) + inked([[500 + neck + 34, 520], [500 + neck - 2, 580], [500 + 74, 706], [500 + neck + 92, 640]], deep, 8, 5)
      + line(`M500 930 L500 1230`, 5) + [980, 1100].map((q) => `<circle cx="446" cy="${q}" r="11" fill="${mix(c, INK, 0.6)}" stroke="${lit}" stroke-width="3"/>`).join('');
    case 'jacket': return vee(b * 0.26, 800, u, ud) + lapel(b * 0.12, 800, lit, dark, 0) + line(`M500 800 L500 1230`, 7, p.trim ?? INK) + (p.trim ? [[-1.2, 0.36, p.trim], [0.36, 1.2, shade(p.trim)]].map(([a, e, q]) => fill([[500 + b * a, 880], [500 + b * e, 880], [500 + b * e, 918], [500 + b * a, 918]], q, 0, `stroke="${INK}" stroke-width="3"`)).join('') + line('M500 870 L500 930', 9, p.trim) : '');
    case 'open': return vee(b * 0.36, 1000, u, ud) + lapel(b * 0.16, 1010, lit, dark, 0) + line(`M500 640 L500 990`, 3, ud);
    case 'hood': return inked([[500 - neck - 70, 640], [500 - neck - 6, 556], [500, 650], [500 + neck + 6, 556], [500 + neck + 70, 640], [500, 772]], dark, 26) + line('M470 720 L462 880', 7, '#d8cdb8') + line('M530 720 L540 850', 7, '#5f594f');
    case 'cardigan': return vee(b * 0.3, 860, u, ud) + collar(u, ud) + lapel(b * 0.12, 880, lit, dark, 0) + [930, 1010, 1090].map((q) => `<circle cx="488" cy="${q}" r="9" fill="${u}"/>`).join('');
    case 'roll': return inked([[500 - neck - 14, 536], [500 + neck + 14, 536], [500 + neck + 26, 618], [500, 640], [500 - neck - 26, 618]], lit, 16) + fill([[548, 536], [500 + neck + 14, 536], [500 + neck + 26, 618], [540, 634]], dark, 10) + [470, 446].map((x) => line(`M${x} 552 L${x - 8} 616`, 4, dark)).join('');
    default: return inked([[500 - neck - 24, 574], [500, 640], [500 + neck + 24, 574], [500 + neck + 40, 618], [500, 694], [500 - neck - 40, 618]], lit, 12) + [380, 430].map((x) => line(`M${x} 760 L${x + 6} 1200`, 4, dark, 'opacity=".5"')).join('');
  }
}

// ---------- head from the front ----------
const T = -24;                        // the face looks to the left, towards the lamp; the ear is on the other side
function headShape(p) {
  const [w, jaw, chin, end] = p.head, c = 500 + T, s = p.soft;
  return [[500 - w * 0.5, 156, 60], [500 - w, 222, 40], [500 - w, 304], [500 - w + 13, 338], [500 - w + (s ? 4 : 1), s ? 388 : 396], [500 - jaw * (s ? 0.8 : 0.9), s ? 436 : end - 54], [c - chin * (s ? 0.62 : 0.95), end - 3, s ? 16 : 6], [c + chin * (s ? 0.5 : 1.2), end, s ? 16 : 6], [500 + jaw * (s ? 0.92 : 1.02), s ? 442 : end - 46, 6], [500 + w + 3, 352], [500 + w, 222, 40], [500 + w * 0.5, 156, 60]];
}
/** An eye of straight cuts. far: the one that is turned away. */
function eye(c, p, m, far) {
  const q = far ? -1 : 1, X = (a) => c + q * a, soft = p.soft, k = m.open * (p.age > 1 ? 0.9 : 1), id = far ? 'el' : 'er', y = 346;
  const i = soft ? 22 : 20, a = far ? (soft ? 72 : 70) : (soft ? 94 : 92), mid = i + (a - i) * 0.48, up = (soft ? 24 : 15) * k, low = (soft ? 11 : 8) * k;
  const pts = [[X(i), y + 5], [X(mid - 8), y - up], [X(mid + 16), y - up + 2], [X(a), y - (soft ? 7 : 5)], [X(mid + 10), y + low]], ix = X(mid) - (far ? 6 : 8);
  return `<clipPath id="${id}"><path d="${shape(pts, 0)}"/></clipPath>` + (p.lips ? fill([[X(i), y], [X(mid - 8), y - up - 12], [X(a + 4), y - 22], [X(a), y - 7]], mix(flesh(p.skin), p.lips, 0.3), 0, 'opacity=".75"') : '')
    + `<g clip-path="url(#${id})"><rect x="${c - 140}" y="290" width="280" height="110" fill="#f3eee4"/><ellipse cx="${ix}" cy="${y - (soft ? 5 : 3)}" rx="${soft ? 12 : 9}" ry="${soft ? 16 : 11}" fill="${p.eyes}"/><circle cx="${ix}" cy="${y - (soft ? 5 : 3)}" r="5" fill="${INK}"/><rect x="${ix - 6}" y="${y - 13}" width="5" height="6" fill="#fff"/></g>`
    + fill([[X(i - 3), y + 8], [X(mid - 9), y - up - (soft ? 8 : 6)], [X(mid + 18), y - up - (soft ? 7 : 5)], [X(a + (soft ? 16 : 6)), y - (soft ? 17 : 8)], [X(a), y - (soft ? 5 : 3)], [X(mid + 15), y - up + 3], [X(mid - 7), y - up + 2]], INK, 0) + line(`M${X(mid - 10)} ${y + low + 1} L${X(mid + 12)} ${y + low + 1} L${X(a - 8)} ${y + 2}`, 3);
}
function face(p, mood) {
  const m = MOODS[mood], [w, jaw, chin, end] = p.head, s = p.skin, dim = flesh(s), h = shape(headShape(p)), c = 500 + T, hard = mood === 'hard' ? 1 : 0, soft = p.soft;
  let o = inked([[500 + w - 12, 306], [500 + w + 18, 300], [500 + w + 25, 326], [500 + w + 12, 392], [500 + w - 10, 404]], dim, 4, 6) + line(`M${500 + w + 14} 316 L${500 + w + 4} 346 L${500 + w + 9} 372`, 4);
  o += inked(h, s, 4, 7) + `<clipPath id="head"><path d="${h}"/></clipPath><g clip-path="url(#head)">`;
  // The side of the head is a plane of its own, and it lies in the shadow; with somebody hard it takes more.
  const d = -20 * hard;
  o += fill([[c + 84 + d, 120], [c + 66 + d, 250], [c + 104 + d, 296], [c + 86 + d, 336], [c + 98 + d, 372], [c + (soft ? 84 : 76) + d, 430], [c + chin * 0.9 + d, end - (soft ? 26 : 40)], [c + chin * 0.5, end + 8], [760, 620], [760, 120]], dim, 0);
  if (p.gaunt || hard) o += fill([[c + 92, 398], [c + 58, 408], [c + 40, 462], [c + 66, 452]], dim, 0) + fill([[500 - w, 392], [500 - w + 26, 404], [500 - jaw * 0.62, 462], [500 - jaw, 460]], dim, 0, p.gaunt ? '' : 'opacity="0"');
  o += '</g>' + (soft ? '' : line(`M${500 + jaw - 24} ${end - 104} L${500 + jaw - 44} ${end - 64}`, 5) + line(`M${c - 9} ${end - 14} L${c - 6} ${end - 3}`, 4));
  // Nose: one straight line from the brow, a hard turn, a wedge below it.
  o += soft ? line(`M${c - 13} 380 L${c - 24} 408 L${c - 5} 415`, 5) + fill([[c - 20, 409], [c - 5, 415], [c + 8, 408], [c - 4, 424]], dim, 0)
    : fill([[c - 32, 410], [c - 2, 420], [c + 15, 402], [c + 9, 428], [c - 8, 431]], dim, 0) + line(`M${c - 9} 328 L${c - 35} 409 L${c - 3} 421`, 6) + line(`M${c + 13} 404 L${c + 17} 418`, 4);
  o += eye(c, p, m, true) + eye(c, p, m, false);
  // Brows: wedges.
  const bw = p.brow * (soft ? 1.1 : 1.5), by = soft ? 304 : 312, brow = p.age > 1 ? mix(p.hair, INK, 0.1) : mix(p.hair, INK, soft ? 0.55 : 0.72);
  for (const q of [-1, 1]) {
    const X = (a) => c + q * a, a = q < 0 ? 84 : 108, k = q < 0 ? 0.84 : 1;
    o += fill([[X(q < 0 ? 12 : 13), by + m.in + 6], [X(52 * k), by - 17 + m.in * 0.3 + m.out * 0.4], [X(a), by - (soft ? 6 : 2) + m.out], [X(56 * k), by - 17 + bw * 0.95 + m.in * 0.3 + m.out * 0.4], [X(q < 0 ? 14 : 16), by + m.in + 8 + bw]], brow, 0, p.age > 1 ? `stroke="${INK}" stroke-width="3"` : '');
  }
  if (hard) o += line(`M${c - 2} 288 L${c + 3} 312`, 5);
  if (mood === 'worn') o += line(`M${c - 30} 272 L${c + 4} 264 L${c + 38} 274`, 4, dim);
  const my = 464 + (end - 510) * 0.4, mo = m.mouth;
  if (p.lips) o += fill([[c - 32, my - mo * 0.7], [c - 14, my - 13], [c - 6, my - 8], [c + 4, my - 13], [c + 32, my - mo * 0.7], [c + 8, my + 15], [c - 14, my + 15]], p.lips, 0) + fill([[c - 28, my - mo * 0.7 - 1], [c - 14, my - 13], [c - 6, my - 8], [c + 4, my - 13], [c + 28, my - mo * 0.7 - 1], [c - 4, my + 3]], mix(p.lips, INK, 0.35), 0) + line(`M${c - 33} ${my - mo * 0.7} L${c - 5} ${my + 2} L${c + 34} ${my - mo * 0.7}`, 4);
  else o += line(`M${c - 38} ${my - mo * 0.8} L${c - 14} ${my + 1} L${c + 44} ${my - mo - 3}`, 7) + line(`M${c - 18} ${my + 21} L${c + 10} ${my + 20}`, 5);
  if (p.age) o += line(`M${c + 30} 418 L${c + 52} 442 L${c + 50} ${my}`, 4, mix(dim, INK, 0.4)) + line(`M${c + 40} 372 L${c + 62} 380 L${c + 88} 368`, 3, mix(dim, INK, 0.3));
  if (p.age > 1) o += line(`M${c - 38} 262 L${c + 4} 255 L${c + 58} 263`, 4, mix(dim, INK, 0.2)) + line(`M${c - 30} 242 L${c + 4} 236 L${c + 46} 242`, 3, mix(dim, INK, 0.1));
  o += beard(p, c, my, end, w, jaw, chin);
  if (p.glasses) {
    const g = (x, k, lit) => { const e = 47 * k, r = shape([[x - e, 318], [x + e, 314], [x + e * 0.94, 372], [x + e * 0.7, 380], [x - e * 0.72, 380], [x - e * 0.96, 368]], p.age > 1 ? 40 : 6), col = lit ? p.glasses : shade(p.glasses); return `<path d="${r}" fill="#cfe0e4" fill-opacity=".14" stroke="${INK}" stroke-width="12"/><path d="${r}" fill="none" stroke="${col}" stroke-width="5"/>` + fill([[x - 6, 320], [x + 8, 319], [x - 14, 376], [x - 28, 376]], '#fff6df', 0, 'opacity=".4"'); };
    o += g(c - 48, 0.84, true) + g(c + 60, 1, true) + line(`M${c - 8} 340 L${c + 2} 334 L${c + 12} 340`, 7) + line(`M${c + 108} 332 L${500 + w + 6} 326`, 8);
  }
  return o;
}
function beard(p, c, my, end, w, jaw, chin) {
  const h = p.hair, lit = h, dk = shade(h);
  const both = (pts, r = 10) => { const id = 'b' + Math.round(pts[0][1]); return inked(pts, lit, r, 5) + `<clipPath id="${id}"><rect x="${c + 62}" y="0" width="400" height="900"/></clipPath>` + fill(pts, dk, r, `clip-path="url(#${id})"`); };
  if (p.beard === 'moustache') return both([[c - 6, my - 32], [c + 46, my - 20], [c + 76, my + 20], [c + 26, my + 6], [c - 4, my - 6], [c - 22, my + 5], [c - 60, my + 18], [c - 42, my - 20]], 0);
  if (!p.beard) return '';
  const long = p.beard === 'long' ? 150 : 22;
  const around = [[500 - w - 2, 372], [500 - w * 0.78, 420], [c - 46, my - 18], [c, my - 26], [c + 42, my - 18], [500 + w * 0.8, 420], [500 + w + 2, 372], [500 + jaw + 6, 470], [500 + chin + 22, end + long * 0.6], [500 + 6, end + long], [500 - chin - 22, end + long * 0.6], [500 - jaw - 6, 470]];
  let o = both(around, 14) + line(`M${c - 28} ${my + 2} Q${c - 4} ${my + 8} ${c + 26} ${my + 2}`, 6);
  for (let i = -3; i < 2; i++) o += line(`M${c + i * 22 - 6} ${my + 34} L${c + i * 18} ${end + long * 0.55}`, 4, shade(h));
  return o;
}
const tuft = (x, y, r, c) => fill(Array.from({ length: 6 }, (_, i) => { const a = i * 1.047 + x * 0.013; return [x + Math.cos(a) * r * 1.08, y + Math.sin(a) * r * 1.08]; }), c, 6);
/** Hair in front of the head: planes, lit from the left. */
function hair(p) {
  const [w, , , end] = p.head, h = p.hair, lit = mix(h, '#ffd9a0', 0.42), mid = mix(h, INK, 0.06), dk = shade(h);
  const L = 500 - w, R = 500 + w;
  const top = (pts, r = 16) => inked(pts, mid, r) + `<clipPath id="ht"><path d="${shape(pts, r)}"/></clipPath><g clip-path="url(#ht)">` + fill([[584, 60], [606, 200], [590, 330], [800, 700], [800, 60]], dk, 10);
  const shine = (d, k = 10) => line(d, k, lit, 'opacity=".85"');
  switch (p.cut) {
    case 'swept': return top([[L - 5, 306], [L - 12, 216], [L - 22, 176], [L + 12, 178], [L + 20, 118], [452, 104], [470, 72], [506, 92], [584, 70], [R + 2, 112], [R + 26, 116], [R + 14, 164], [R + 10, 306], [R - 12, 296], [R - 22, 236], [566, 196], [500, 212], [452, 236], [L + 34, 200], [L + 8, 244]], 0) + shine(`M${L + 26} 170 L452 128 L540 112`, 9) + shine(`M458 164 L560 138`, 6) + '</g>';
    case 'crop': return top([[L - 5, 300], [L - 8, 206], [L + 26, 134], [470, 112], [R - 30, 118], [R + 8, 190], [R + 8, 312], [R - 14, 300], [R - 20, 236], [570, 196], [456, 200], [L + 14, 240]], 0) + shine(`M${L + 24} 178 L470 142 L540 140`, 7) + '</g>';
    case 'curls': { let o = '', n = 0; for (const [x, y, r] of [[402, 196, 40], [440, 148, 44], [500, 128, 46], [562, 146, 44], [602, 196, 40], [612, 252, 28], [388, 252, 30], [470, 184, 34], [536, 182, 34]]) o = tuft(x, y, r + 6, INK) + o + tuft(x, y, r, x > 570 ? dk : mid) + (x < 520 ? line(`M${x - r * 0.6} ${y - r * 0.2} Q${x - r * 0.3} ${y - r * 0.8} ${x + r * 0.3} ${y - r * 0.6}`, 6, lit, `opacity="${n++ % 2 ? 0.5 : 0.9}"`) : ''); return o + '<g>' + '</g>'; }
    case 'afro': return inked([[330, 340], [318, 220], [372, 116], [500, 76], [628, 116], [682, 220], [670, 340], [614, 380], [612, 260], [560, 214], [440, 214], [388, 260], [386, 380]], mid, 50) + fill([[600, 104], [628, 116], [679, 220], [667, 340], [617, 376], [615, 260], [630, 200]], dk, 30) + shine('M346 230 Q376 140 470 108', 9);
    case 'rim': return inked([[L - 14, 306], [L - 16, 246], [L + 10, 214], [L + 16, 300], [L + 4, 372]], mid, 10) + inked([[R + 14, 306], [R + 16, 246], [R - 10, 214], [R - 14, 300], [R - 2, 372]], dk, 10);
    case 'slick': return top([[L - 4, 300], [L - 8, 206], [L + 24, 130], [500, 98], [R - 16, 122], [R + 14, 200], [R + 10, 322], [R - 14, 312], [R - 20, 240], [580, 178], [508, 206], [450, 172], [L + 14, 238]], 0) + shine(`M${L + 22} 176 L470 128 L540 120`) + line(`M470 170 L560 132 L${R - 4} 180`, 4, dk) + line(`M520 176 L590 158 L${R} 220`, 4, dk) + '</g>';
    case 'sleek': return top([[L - 12, 420], [L - 16, 210], [L + 26, 128], [500, 104], [R - 26, 128], [R + 16, 210], [R + 12, 420], [R - 4, 330], [R - 18, 246], [530, 172], [L + 40, 236], [L + 10, 340]]) + shine(`M${L} 260 Q${L + 20} 160 500 128`, 12) + shine(`M${L + 24} 250 Q440 170 520 150`, 5) + line(`M${L + 34} 244 Q${L + 60} 170 510 108`, 4) + line(`M560 112 Q${R - 14} 170 ${R - 4} 330`, 4) + line(`M${L + 2} 400 Q${L - 6} 300 ${L + 16} 236`, 3) + '</g>';
    case 'bun': return `<circle cx="516" cy="92" r="52" fill="${mid}" stroke="${INK}" stroke-width="6"/>` + fill([[516, 40], [568, 92], [516, 144]], dk, 26) + shine('M478 84 Q490 56 520 54', 7) + top([[L - 6, 340], [L - 12, 214], [L + 28, 136], [500, 114], [R - 28, 136], [R + 12, 214], [R + 6, 340], [R - 12, 262], [574, 200], [500, 184], [426, 200], [L + 12, 262]]) + shine(`M${L + 10} 230 Q420 150 500 136`) + shine(`M${L + 34} 226 Q440 170 508 158`, 5) + '</g>';
    case 'bangs': return top([[L - 26, 540], [L - 24, 220], [L + 14, 132], [500, 102], [R - 14, 132], [R + 24, 220], [R + 26, 540], [R - 6, 500], [R - 8, 312], [560, 302], [500, 306], [440, 302], [L + 8, 312], [L + 4, 500]]) + shine(`M${L - 8} 280 Q${L + 10} 160 490 130`, 12) + [430, 470, 512].map((x) => line(`M${x} 200 L${x - 10} 300`, 4, dk)).join('') + '</g>';
    case 'wave': return top([[L - 34, 470], [L - 40, 390], [L - 22, 320], [L - 30, 220], [L + 14, 128], [500, 100], [R - 14, 128], [R + 28, 216], [R + 20, 330], [R + 38, 400], [R + 28, 470], [R - 6, 440], [R + 2, 330], [R - 24, 250], [540, 180], [L + 54, 232], [L + 6, 330], [L + 8, 430]], 26) + shine(`M${L - 12} 300 Q${L - 10} 170 480 128`, 13) + shine(`M${L - 22} 400 Q${L - 10} 440 ${L - 14} 456`, 8) + shine(`M${L + 20} 270 Q430 180 530 158`, 6) + '</g>';
    default: return top([[L - 26, 462], [L - 24, 220], [L + 14, 134], [500, 104], [R - 14, 134], [R + 24, 220], [R + 28, 470], [R - 8, 452], [R - 2, 320], [R - 22, 250], [540, 184], [L + 56, 250], [L + 6, 340], [L + 6, 440]]) + shine(`M${L - 8} 300 Q${L + 6} 170 490 132`, 12) + shine(`M${L + 26} 270 Q430 180 530 160`, 5) + '</g>';
  }
}
/** Of the headphones, from ear to ear. */
const band = (w, y) => `M${500 - w} ${y} L${500 - w - 4} 236 L${500 - w * 0.62} 142 L462 104 L538 104 L${500 + w * 0.62} 142 L${500 + w + 4} 236 L${500 + w} ${y}`;
const long = (p) => ['bob', 'bangs', 'wave', 'sleek'].includes(p.cut);
function behind(p) {
  const [w] = p.head, dk = shade(p.hair);
  if (p.cut === 'wave') return inked(whole([[430, 120], [500 - w - 34, 230], [500 - w - 40, 430], [500 - w - 8, 552], [440, 560]]), dk, 40);
  if (p.cut === 'sleek') return inked(whole([[430, 120], [500 - w - 14, 230], [500 - w - 10, 460], [460, 520]]), dk, 30);
  return long(p) ? inked(whole([[430, 120], [500 - w - 26, 220], [500 - w - 30, p.cut === 'bangs' ? 560 : 480], [440, p.cut === 'bangs' ? 590 : 500]]), dk, 24) : '';
}
function cap(p) {
  const [w] = p.head, c = p.capc, lit = mix(c, '#ffe2b0', 0.3), dk = shade(c), L = 500 - w, R = 500 + w;
  const two = (pts, r, id) => inked(pts, c, r) + `<clipPath id="${id}"><path d="${shape(pts, r)}"/></clipPath>` + `<g clip-path="url(#${id})">` + fill([[574, 0], [596, 700], [900, 700], [900, 0]], dk, 0);
  switch (p.cap) {
    case 'fedora': return two([[L + 2, 270], [L + 12, 150], [440, 66], [492, 86], [556, 60], [R - 10, 150], [R - 2, 270]], 22, 'c1') + line(`M${L + 20} 180 Q430 90 470 96`, 10, lit, 'opacity=".7"') + '</g>'
      + fill([[L, 216], [R, 216], [R + 2, 268], [L - 2, 268]], INK, 4) + two([[L - 84, 268], [L - 10, 246], [500, 262], [R + 14, 246], [R + 86, 262], [R + 30, 300], [500, 322], [L - 30, 306]], 18, 'c2') + line(`M${L - 70} 272 Q${L} 292 480 300`, 6, lit, 'opacity=".8"') + '</g>'
      + `<path d="${shape([[L - 4, 300], [500, 322], [R + 4, 300], [R, 356], [500, 340], [L, 350]], 10)}" fill="${INK}" opacity=".5"/>`;
    case 'flat': return two([[L - 26, 250], [L - 20, 176], [L + 40, 112], [520, 92], [R + 10, 130], [R + 24, 200], [R + 14, 256], [500, 236]], 24, 'c1') + line(`M${L} 190 Q430 120 520 116`, 9, lit, 'opacity=".7"') + '</g>' + two([[L - 30, 250], [500, 226], [R + 20, 250], [R + 6, 288], [500, 276], [L - 14, 294]], 14, 'c2') + line(`M${L - 14} 256 Q440 240 500 240`, 5, lit) + '</g>' + fill([[L, 290], [500, 276], [R, 286], [R, 316], [500, 300], [L, 322]], INK, 6, 'opacity=".6"');
    case 'hard': return two([[L - 18, 262], [L - 14, 170], [L + 40, 88], [500, 62], [R - 40, 88], [R + 14, 170], [R + 18, 262]], 40, 'c1') + line(`M${L + 4} 190 Q${L + 40} 96 480 84`, 12, lit) + line('M500 60 L506 250', 16, mix(c, INK, 0.35)) + '</g>' + two([[L - 40, 258], [500, 240], [R + 40, 258], [R + 34, 282], [500, 280], [L - 34, 284]], 12, 'c2') + '</g>' + fill([[L, 284], [500, 280], [R, 284], [R, 312], [500, 304], [L, 316]], INK, 6, 'opacity=".55"');
    case 'cone': return two([[L - 6, 262], [L + 30, 150], [470, -20], [640, 60], [560, 90], [R - 20, 160], [R + 6, 262]], 16, 'c1') + line(`M${L + 26} 220 Q430 90 480 20`, 10, lit) + '</g>' + two([[L - 24, 250], [500, 226], [R + 24, 250], [R + 20, 292], [500, 274], [L - 20, 296]], 14, 'c2') + '</g>';
    case 'wrap': return two([[L - 16, 288], [L - 8, 226], [500, 178], [R + 8, 226], [R + 16, 288], [R, 250], [500, 222], [L, 252]], 10, 'c1') + line(`M${L + 4} 236 Q430 196 500 190`, 6, lit) + '</g>';
  }
  return '';
}
function neckOf(p) {
  const [, , chin, end] = p.head, soft = p.soft, n = soft ? 45 : 92, s = p.skin, c = 500 + T, dim = flesh(s), Y = (y) => onBody(p, y), tip = ['roll', 'knit', 'hood'].includes(p.top) ? 634 : 664;
  // A column that widens towards the shoulders and ends in the pit of the throat.
  const pts = [[500 - n + 8, 430], [500 + n + 6, 410], [500 + n + 2, Y(520)], [500 + n + 16, Y(560)], [500 + 24, Y(tip)], [500 - 24, Y(tip)], [500 - n - 12, Y(560)], [500 - n, Y(520)]];
  return inked(pts, s, 0) + `<clipPath id="neck"><path d="${shape(pts, 0)}"/></clipPath><g clip-path="url(#neck)">`
    + fill([[c - chin * 0.9, end - 40], [500 + n + 20, end - 130], [500 + n + 30, Y(570)], [500 + n * 0.62, Y(600)], [500 + n * 0.5, end + (soft ? 44 : 62)], [500 + 2, end + (soft ? 30 : 44)], [c - chin * 0.7, end + 16]], dim, 0)
    + line(`M${500 + n - 12} ${end - 10} L${500 + 20} ${Y(tip - 20)}`, soft ? 4 : 5) + (soft ? '' : line(`M${500 - n + 22} ${end + 26} L${500 - 22} ${Y(tip - 22)}`, 5)) + '</g>';
}

// ---------- from the side ----------
function sideBody(p) {
  const c = p.cloth, dark = shade(c), k = p.broad / 330, X = (l) => l.map(([x, y, r]) => [490 + (x - 490) * k, y, ...(r === undefined ? [] : [r])]), u = p.under ?? c;
  const all = X(p.soft ? [[412, 560], [330, 606], [262, 690, 40], [244, 900], [262, 1260], [700, 1260], [722, 850], [684, 690], [590, 600], [560, 588]] : [[372, 552], [300, 592], [238, 676, 40], [212, 860], [262, 1260], [690, 1260], [744, 860], [728, 740], [640, 624], [560, 588]]);
  let o = `<g transform="translate(0 ${p.soft ? 18 : 34})">` + inked(all, c, 10, 7) + `<clipPath id="chest"><path d="${shape(all)}"/></clipPath><g clip-path="url(#chest)">` + fill(X([[200, 540], [390, 540], [340, 740], [386, 900], [410, 1260], [200, 1260]]), dark, 20);
  if (!['roll', 'knit', 'hood'].includes(p.top)) o += inked(X([[560, 560], [640, 610], [716, 800], [690, 860], [600, 700]]), u, 8, 5) + inked(X([[470, 556], [566, 584], [632, 740], [700, 900], [610, 800], [560, 700], [500, 640]]), mix(c, '#ffe2b0', 0.12), 6, 5) + (p.tie ? fill(X([[606, 640], [640, 650], [712, 800], [694, 850]]), p.tie, 4, `stroke="${INK}" stroke-width="4"`) : '');
  // The arm on this side.
  const arm = X([[404, 610, 70], [300, 740, 60], [300, 1260, 0], [520, 1260, 0], [536, 800, 80], [500, 640, 60]]);
  o += fill(arm, c, 10) + `<clipPath id="arm"><path d="${shape(arm)}"/></clipPath><g clip-path="url(#arm)">` + fill(X([[200, 540], [390, 540], [340, 740], [386, 900], [410, 1260], [200, 1260]]), dark, 20) + '</g>'
    + (p.trim ? [[180, 384, shade(p.trim)], [384, 522, p.trim]].map(([a, b, q]) => fill(X([[a, 880], [b, 880], [b, 918], [a, 918]]), q, 0, `stroke="${INK}" stroke-width="3"`)).join('') : '') + line(shape(X([[500, 700, 40], [540, 830, 90], [520, 1300, 0]])).replace(/Z$/, '').replace(/^M\S+ \S+ Q\S+ \S+/, 'M'), 6) + line(shape(X([[440, 1010], [500, 990], [524, 1010]]), 6).replace(/Z$/, ''), 4);
  o += '</g>';
  // The collar: high at the back, open in front.
  const w = p.soft ? 0 : 30;
  if (p.top === 'roll') o += inked([[420 - w, 548], [470, 574], [546 + w, 574], [554 + w, 604], [480, 612], [404 - w, 588]], mix(c, '#ffe2b0', 0.12), 0, 5);
  else if (p.top === 'hood') o += inked([[330, 604], [396, 536], [480, 588], [566, 590], [612, 640], [560, 690], [420, 700]], dark, 10, 6);
  else {
    // It narrows towards the front and becomes the lapel; a band of one width would be a scarf.
    const l = p.top === 'trench' ? 22 : 0;
    o += inked([[408 - w, 540 - l], [448 - w * 0.4, 584 - l * 0.5], [540 + w * 0.5, 598], [562 + w * 0.6, 612], [462, 632], [384 - w, 592]], mix(c, INK, 0.08), 0, 5) + fill([[411 - w, 546 - l], [446 - w * 0.4, 588 - l * 0.5], [440, 624], [388 - w, 590]], dark, 0);
  }
  return o + '</g>';
}
function sideNeck(p) {
  const s = p.skin, dim = flesh(s), soft = p.soft, pts = soft ? [[430, 420], [540, 480], [534, 570], [556, 680], [420, 680], [424, 540]] : [[384, 390], [566, 500], [562, 580], [604, 700], [350, 700], [366, 540]];
  return inked(pts, s, 0) + `<clipPath id="neck"><path d="${shape(pts, 0)}"/></clipPath><g clip-path="url(#neck)">` + fill(soft ? [[400, 400], [560, 490], [530, 552], [482, 566], [462, 690], [400, 690]] : [[340, 380], [600, 520], [556, 582], [492, 588], [448, 710], [330, 710]], dim, 0) + line(soft ? 'M462 500 L534 640' : 'M446 490 L560 660', soft ? 4 : 5) + '</g>';
}
function side(p, mood) {
  const m = MOODS[mood], s = p.skin, dim = flesh(s), deep = mix(dim, INK, 0.4), [w, , , end] = p.head;
  const soft = p.soft, e = end - 510, nose = soft ? 650 : p.age > 1 ? 670 : 662;
  // Forehead, nose, lips, chin, jaw, neck: one line that has to be right.
  const prof = soft ? [[470, 152, 60], [566, 168, 40], [608, 236], [608, 306], [600, 326], [nose, 408], [nose - 10, 424], [620, 430], [634, 456 + e * 0.3], [620, 465 + e * 0.35], [628, 478 + e * 0.4], [613, 490 + e * 0.6], [616, 512 + e, 12], [592, 532 + e, 12], [510, 510 + e * 0.8], [452, 456], [404, 430], [372, 330, 60], [390, 210, 60]]
    : [[470, 150, 60], [570, 166, 40], [612, 232], [622, 308], [604, 330], [nose, 406], [nose - 6, 422], [620, 430], [634, 456 + e * 0.3], [621, 465 + e * 0.35], [630, 478 + e * 0.4], [616, 490 + e * 0.6], [632, 508 + e], [622, 538 + e], [586, 544 + e], [470, 506 + e * 0.7], [434, 424], [396, 420], [370, 330, 60], [390, 210, 60]];
  const h = shape(prof, 4);
  let o = '';
  o += inked(h, s, 4, 7) + `<clipPath id="head"><path d="${h}"/></clipPath><g clip-path="url(#head)">`;
  o += fill([[340, 200], [470, 250], [486, 330], [466, 392], [528, 430], [500, 470], [soft ? 566 : 590, 506 + e], [600, 590], [300, 590]], dim, 0) + '</g>' + (soft ? '' : line(`M476 416 L488 456`, 5));
  // Ear.
  o += inked([[446, 330], [486, 322], [494, 356], [470, 410], [448, 392]], s, 14, 5) + line('M458 344 Q480 340 474 372', 4);
  // Eye.
  const y = 342, op = 11 * m.open;
  o += (p.lips ? fill([[562, y - 4], [576, y - 26], [606, y - 20], [604, y - 6]], mix(dim, p.lips, 0.25), 8, 'opacity=".7"') : '') + fill([[566, y + 4], [584, y - op], [602, y - op * 0.6], [598, y + 7]], '#f3eee4', 3) + `<ellipse cx="593" cy="${y - 1}" rx="6" ry="${op * 0.85}" fill="${INK}"/>` + line(`M560 ${y + 3} Q582 ${y - op - 6} 606 ${y - op * 0.5}`, soft ? 8 : 7) + (soft ? line(`M604 ${y - op * 0.5} L617 ${y - op - 3}`, 5) : '');
  o += fill([[548, 316 + m.out], [584, 298 + m.in * 0.4], [614, 306 + m.in], [612, 306 + m.in + p.brow], [582, 299 + p.brow + m.in * 0.4]], mix(p.hair, INK, p.age > 1 ? 0.15 : 0.5), 3);
  o += line(`M${nose - 32} 422 Q${nose - 40} 410 ${nose - 30} 404`, 4) + line(`M592 ${464 + e * 0.35 - m.mouth * 0.7} Q606 ${465 + e * 0.35} 622 ${465 + e * 0.35}`, 5);
  if (p.lips) o += fill([[604, 463 + e * 0.35], [632, 453 + e * 0.3], [631, 463 + e * 0.35]], p.lips, 3) + fill([[606, 467 + e * 0.35], [622, 467 + e * 0.35], [628, 476 + e * 0.4], [616, 482 + e * 0.4]], p.lips, 4);
  if (p.age) o += line('M612 426 Q586 442 590 470', 4, dim) + line('M562 366 Q580 376 598 368', 3, dim);
  // Hair and whatever is on it.
  const mid = mix(p.hair, INK, 0.06), lit = mix(p.hair, '#ffd9a0', 0.42), dk = shade(p.hair);
  const H = (pts, r = 22) => inked(pts, mid, r) + `<clipPath id="ht"><path d="${shape(pts, r)}"/></clipPath><g clip-path="url(#ht)">` + fill([[300, 60], [420, 60], [384, 200], [420, 330], [400, 700], [250, 700]], dk, 10) + '</g>';
  const cuts = {
    bob: () => H([[604, 226], [580, 146], [480, 106], [380, 140], [340, 240], [338, 470], [420, 500], [496, 470], [512, 330], [546, 252]]) + line('M390 190 Q470 120 566 162', 11, lit),
    wave: () => H([[610, 236], [586, 144], [480, 100], [372, 136], [326, 250], [346, 340], [318, 430], [344, 540], [440, 560], [486, 470], [500, 340], [548, 262]], 34) + line('M380 190 Q460 116 570 160', 12, lit) + line('M470 330 Q440 420 462 480', 9, lit, 'opacity=".6"'),
    bangs: () => H([[616, 310], [600, 160], [490, 102], [380, 134], [330, 250], [330, 560], [430, 580], [492, 500], [512, 330], [560, 306]]) + line('M390 190 Q470 116 580 170', 11, lit),
    sleek: () => H([[606, 226], [576, 142], [480, 106], [384, 136], [348, 240], [352, 430], [420, 480], [474, 420], [506, 310], [552, 240]]) + line('M380 220 Q450 120 566 158', 12, lit) + line('M420 250 Q490 170 580 190', 5, lit),
    bun: () => `<circle cx="368" cy="196" r="58" fill="${mid}" stroke="${INK}" stroke-width="6"/>` + line('M330 176 Q352 144 390 150', 8, lit) + H([[606, 226], [576, 146], [480, 112], [388, 146], [360, 240], [384, 380], [440, 400], [476, 320], [540, 250]]) + line('M400 190 Q470 130 566 164', 10, lit),
    slick: () => H([[604, 220], [572, 144], [480, 108], [386, 140], [354, 240], [376, 400], [430, 440], [462, 350], [520, 322], [540, 240]]) + line('M390 200 Q460 126 564 160', 10, lit),
    swept: () => H([[616, 222], [612, 150], [520, 98], [400, 124], [352, 230], [372, 390], [430, 440], [458, 350], [520, 326], [536, 250], [580, 222]]) + line('M390 200 Q470 118 596 160', 11, lit) + line('M430 210 Q500 160 586 186', 6, lit),
    crop: () => H([[600, 222], [566, 150], [480, 126], [394, 152], [364, 240], [380, 390], [430, 420], [456, 340], [524, 320], [540, 236]]) + line('M400 190 Q470 142 556 164', 7, lit),
    curls: () => { const l = [[590, 190, 36], [560, 146, 42], [500, 120, 46], [430, 132, 46], [382, 184, 46], [362, 250, 44], [374, 320, 42], [410, 380, 34], [450, 210, 60]]; return l.map(([x, y2, r]) => tuft(x, y2, r + 6, INK)).join('') + l.map(([x, y2, r]) => tuft(x, y2, r, x < 400 ? dk : mid) + line(`M${x - r * 0.4} ${y2 - r * 0.6} Q${x} ${y2 - r * 0.9} ${x + r * 0.5} ${y2 - r * 0.5}`, 6, lit, 'opacity=".7"')).join(''); },
    afro: () => inked([[614, 214], [600, 120], [500, 70], [370, 90], [296, 200], [310, 350], [390, 430], [450, 390], [480, 320], [540, 240]], mid, 50) + fill([[380, 96], [299, 200], [313, 350], [388, 426], [370, 260]], dk, 40) + line('M400 110 Q500 80 586 132', 9, lit),
    rim: () => inked([[520, 290], [500, 330], [452, 336], [440, 420], [390, 420], [362, 320], [372, 250], [440, 270]], mid, 18),
  };
  o += cuts[p.cut]();
  if (p.beard) {
    const lb = p.beard === 'long' ? 130 : 26;
    o += p.beard === 'moustache' ? inked([[616, 424], [640, 442], [628, 462], [590, 474], [574, 466], [592, 438]], mid, 8)
      : inked([[500, 370], [560, 410], [612, 428], [636, 446], [626, 464], [640, 486], [640, 530 + lb], [590, 560 + lb], [530, 530 + lb * 0.6], [470, 470]], mid, 18) + fill([[500, 370], [540, 430], [560, 560 + lb * 0.7], [530, 530 + lb * 0.6], [470, 470]], dk, 14) + line('M600 464 L628 463', 5);
  }
  if (p.glasses) o += `<rect x="574" y="320" width="40" height="52" rx="14" fill="#cfe0e4" fill-opacity=".14" stroke="${p.glasses}" stroke-width="7"/>` + line('M574 338 L470 344', 7, mix(p.glasses, INK, 0.3));
  o += sideCap(p);
  if (p.phones) o += line('M468 350 L456 210 L478 100', 28) + line('M468 350 L456 210 L478 100', 17, mix(p.phones, INK, 0.1)) + `<ellipse cx="468" cy="366" rx="34" ry="50" fill="${mix(p.phones, INK, 0.2)}"/><ellipse cx="462" cy="366" rx="18" ry="32" fill="${INK}" opacity=".6"/>`;
  if (p.cigarette) o += line('M622 468 L694 478', 9, '#d8cfbd') + `<circle cx="697" cy="478.500" r="7" fill="#ff5a20"/>`;
  return o;
}
function sideCap(p) {
  const c = p.capc, lit = c && mix(c, '#ffe2b0', 0.3), dk = c && shade(c);
  switch (p.cap) {
    case 'fedora': return inked([[366, 270], [376, 130], [440, 64], [560, 78], [606, 150], [610, 262]], c, 26) + fill([[366, 270], [376, 130], [440, 64], [452, 270]], dk, 20) + line('M460 90 Q540 84 584 140', 9, lit) + fill([[364, 214], [612, 206], [614, 258], [362, 268]], INK, 4) + inked([[280, 262], [480, 256], [700, 268], [716, 290], [600, 300], [420, 296], [300, 288]], c, 14) + line('M520 270 Q620 270 700 284', 6, lit) + fill([[540, 300], [620, 300], [612, 340], [548, 330]], INK, 6, 'opacity=".6"');
    case 'flat': return inked([[350, 262], [352, 178], [430, 112], [540, 110], [622, 176], [630, 244], [500, 256]], c, 26) + fill([[350, 262], [352, 178], [430, 112], [450, 258]], dk, 20) + line('M450 130 Q550 122 606 180', 8, lit) + inked([[560, 236], [640, 232], [694, 262], [684, 276], [590, 264]], c, 8) + line('M600 238 Q650 240 686 264', 5, lit);
    case 'hard': return inked([[356, 264], [360, 160], [430, 74], [540, 72], [610, 150], [618, 262]], c, 40) + fill([[356, 264], [360, 160], [430, 74], [448, 264]], dk, 24) + line('M456 92 Q560 84 598 160', 11, lit) + inked([[340, 256], [600, 250], [694, 270], [686, 286], [350, 284]], c, 8);
    case 'wrap': return inked([[356, 300], [362, 236], [500, 186], [608, 200], [612, 236], [500, 230], [380, 310]], c, 12) + line('M480 200 Q560 192 604 210', 6, lit);
  }
  return '';
}

// ---------- from behind ----------
function backNeck(p) {
  const n = p.soft ? 46 : 92, Y = (y) => onBody(p, y), s = flesh(p.skin);
  return inked([[500 - n, 420], [500 + n, 420], [500 + n + 2, Y(520)], [500 + n + 26, Y(580)], [500 - n - 26, Y(580)], [500 - n - 2, Y(520)]], s, 0) + (p.soft ? '' : line(`M462 470 L456 ${Y(540)}`, 5) + line(`M538 470 L544 ${Y(540)}`, 5));
}
function back(p) {
  const [w] = p.head, dk = mix(p.hair, shade(p.hair), 0.6), lit = mix(p.hair, '#ffd9a0', 0.3);
  let o = '';
  o += inked([[500 - w - 16, 326], [500 - w + 8, 318], [500 - w + 10, 412], [500 - w - 8, 396]], p.skin, 12, 5) + inked([[500 + w + 13, 326], [500 + w - 8, 318], [500 + w - 10, 412], [500 + w + 5, 396]], flesh(p.skin), 12, 5);
  const low = long(p) ? (p.cut === 'bob' ? 500 : 560) : 446, big = p.cut === 'afro' ? 66 : long(p) ? 22 : 4;
  o += inked(whole([[500 - w * 0.5, 118 - big * 0.6, 60], [500 - w - big, 220, 60], [500 - w - big, 380, 40], [500 - w * 0.72 - big * 0.7, low, 24], [480, low + 8, 6]]), p.cut === 'rim' ? flesh(p.skin) : dk);
  if (p.cut === 'rim') o += inked(whole([[500 - w - 5, 300], [500 - w * 0.9, 430], [450, 460], [480, 330]]), dk, 20);
  if (p.cut === 'bun') o += `<circle cx="500" cy="150" r="58" fill="${dk}" stroke="${INK}" stroke-width="6"/>`;
  o += line(`M${500 - w + 6} 300 Q${500 - w + 20} 170 480 132`, 10, lit, 'opacity=".6"');
  if (p.cap) o += cap({ ...p }).replace(/<path[^>]*opacity="\.\d+"\/>$/, '');
  if (p.phones) o += line(band(w + 14, 360), 20, mix(p.phones, INK, 0.4)) + [-1, 1].map((q) => `<rect x="${500 + q * (w + 12) - 20}" y="318" width="40" height="92" rx="18" fill="${mix(p.phones, INK, 0.5)}"/>`).join('');
  return o;
}

/** The whole drawing. */
export function person(...a) { sharp = 0.2; try { return draw(...a); } finally { sharp = 1; } }
function draw(id, view, light, mood = 'calm', style = {}) {
  const p = { ...PEOPLE[id] };
  if (style.tone) for (const k of ['skin', 'hair', 'cloth', 'under', 'trim', 'capc', 'eyes', 'glasses', 'phones', 'tie', 'lips']) if (p[k]) p[k] = style.tone(p[k], k);
  const sky = style.sky ?? '#d4231c', lamp = style.lamp ?? '#ffd99a', cool = style.cool ?? '#6d8794';
  let o;
  if (view === 'front') {
    o = behind(p) + body(p, view) + face(p, mood) + (p.cap === 'hard' || p.cap === 'fedora' ? '' : hair(p)) + (p.cap === 'hard' || p.cap === 'fedora' ? hair({ ...p, cut: 'rim' }) : '') + (p.cap ? cap(p) : '');
    if (p.phones) o += [[30, INK], [18, mix(p.phones, INK, 0.1)]].map(([k, q]) => line(band(p.head[0] + 12, 350), k, q)).join('') + [-1, 1].map((q) => `<rect x="${500 + q * (p.head[0] + 10) - 19}" y="314" width="38" height="96" rx="17" fill="${mix(p.phones, INK, q < 0 ? 0 : 0.4)}" stroke="${INK}" stroke-width="5"/>`).join('');
    if (p.cigarette) o += line('M456 478 L388 502', 13) + line('M456 478 L390 501', 8, '#e6dfd0') + '<circle cx="386" cy="503" r="7" fill="#ff5a20"/>';
  } else if (view === 'side') o = sideNeck(p) + sideBody(p) + side(p, mood);
  else o = backNeck(p) + body(p, 'back') + back(p);
  if (light === 'dusk') return `<defs><filter id="dusk" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB"><feColorMatrix type="matrix" values=".5 0 0 0 .02  0 .46 0 0 .02  0 0 .56 0 .05  0 0 0 1 0"/></filter></defs><g filter="url(#dusk)">${o}</g>`;
  if (light !== 'rim') return `<g>${o}</g>`;
  // Night: the colours sink into blue, a red edge from the sky and a cold one from the lamp's side remain.
  return `<defs><filter id="edge" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB">
    <feOffset in="SourceAlpha" dx="-13" dy="9" result="r"/><feComposite in="SourceAlpha" in2="r" operator="out" result="rr"/><feGaussianBlur in="rr" stdDeviation="1.2" result="rs"/><feFlood flood-color="${sky}"/><feComposite in2="rs" operator="in" result="red"/>
    <feOffset in="SourceAlpha" dx="9" dy="7" result="l"/><feComposite in="SourceAlpha" in2="l" operator="out" result="ll"/><feGaussianBlur in="ll" stdDeviation="1.2" result="ls"/><feFlood flood-color="${cool}" flood-opacity=".7"/><feComposite in2="ls" operator="in" result="cold"/>
    <feColorMatrix in="SourceGraphic" type="matrix" values=".12 0 0 0 .02  0 .12 0 0 .02  0 0 .2 0 .05  0 0 0 1 0" result="g"/>
    <feMerge result="m"><feMergeNode in="g"/><feMergeNode in="cold"/><feMergeNode in="red"/></feMerge><feComposite in="m" in2="SourceAlpha" operator="in"/></filter></defs><g filter="url(#edge)">${o}</g>`;
}
