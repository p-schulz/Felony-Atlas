// The people of the comic pages: light painted on black paper. Vector drawings, 1000 x 1200, waist up.
// view: front | side (looks to the right) | back.  light: key (a lamp from the left) | rim (nothing but edges).
// mood: calm | hard | worn.  Everything a person wears comes from PEOPLE; make-deco.mjs renders them.
const INK = '#08070a';
const rgb = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
export const mix = (a, b, k) => '#' + rgb(a).map((v, i) => Math.round(v + (rgb(b)[i] - v) * k).toString(16).padStart(2, '0')).join('');
/** A closed shape of straight planes whose corners are a little rounded; [x, y, r] has a radius of its own. */
export function shape(pts, r = 10) {
  const n = pts.length;
  let d = '';
  for (let i = 0; i < n; i++) {
    const p = pts[i], a = pts[(i + n - 1) % n], b = pts[(i + 1) % n], q = p[2] ?? r;
    const to = (o) => { const l = Math.hypot(o[0] - p[0], o[1] - p[1]) || 1, k = Math.min(q, l / 2) / l; return `${(p[0] + (o[0] - p[0]) * k).toFixed(1)} ${(p[1] + (o[1] - p[1]) * k).toFixed(1)}`; };
    d += `${i ? 'L' : 'M'}${to(a)} Q${p[0]} ${p[1]} ${to(b)} `;
  }
  return d + 'Z';
}
export const fill = (pts, c, r = 10, more = '') => `<path d="${typeof pts === 'string' ? pts : shape(pts, r)}" fill="${c}" ${more}/>`;
export const line = (d, w, c = INK, more = '') => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" ${more}/>`;
const mirror = (pts, c = 500) => pts.map((p) => [2 * c - p[0], p[1], ...p.slice(2)]).reverse();
const whole = (half) => [...half, ...mirror(half)];

/** Who they are. head: half width at the temples, at the jaw, of the chin; y of the chin. broad: half the shoulders. */
export const PEOPLE = {
  self: { skin: '#d9a183', hair: '#33211a', cut: 'swept', eyes: '#4a3524', head: [116, 98, 42, 516], broad: 318, top: 'jacket', cloth: '#d9621c', under: '#23262d', trim: '#e9dcc0', brow: 10 },
  dispatch: { skin: '#dfb08e', hair: '#a9a59d', cut: 'bun', eyes: '#6d7378', head: [116, 102, 50, 506], broad: 288, soft: 1, top: 'knit', cloth: '#8c3f2d', age: 2, glasses: '#1b1c20', phones: '#2a2b30', brow: 6, lips: '#8e3a35' },
  garage: { skin: '#cf9270', hair: '#c9c5bb', cut: 'rim', eyes: '#4f6f8c', head: [124, 114, 60, 520], broad: 384, top: 'open', cloth: '#2f5891', under: '#d9d2c2', age: 2, cap: 'flat', capc: '#4a525c', beard: 'moustache', brow: 13, cigarette: 1 },
  runner: { skin: '#7a5138', hair: '#140f0d', cut: 'curls', eyes: '#2a1a12', head: [112, 92, 42, 512], broad: 322, top: 'jacket', cloth: '#2f8a3c', under: '#17191c', trim: '#dfe6d2', brow: 11 },
  mira: { skin: '#ecc8b0', hair: '#3a2743', cut: 'bob', eyes: '#5a7d5c', head: [110, 88, 32, 502], broad: 262, soft: 1, top: 'roll', cloth: '#57467a', brow: 6, lips: '#9a4550' },
  ilse: { skin: '#e3b698', hair: '#b99a5c', cut: 'wave', eyes: '#5b7d99', head: [110, 90, 34, 506], broad: 292, soft: 1, top: 'trench', cloth: '#3d3b52', under: '#d8d6d0', age: 1, brow: 6, lips: '#a3262a', cigarette: 1 },
  viktor: { skin: '#e0b795', hair: '#d9d6cd', cut: 'slick', eyes: '#7c848a', head: [112, 92, 38, 524], broad: 338, top: 'suit', cloth: '#b59f72', under: '#efece2', tie: '#5a1b1b', age: 2, glasses: '#8a8d92', brow: 8 },
  ama: { skin: '#85593f', hair: '#17100d', cut: 'afro', eyes: '#2a1a12', head: [108, 88, 32, 500], broad: 262, soft: 1, top: 'open', cloth: '#d0662c', under: '#23262b', cap: 'wrap', capc: '#e0a92e', brow: 7, lips: '#8c4038' },
  yasmin: { skin: '#c98f68', hair: '#241519', cut: 'bangs', eyes: '#4a3020', head: [112, 92, 34, 502], broad: 270, soft: 1, top: 'hood', cloth: '#9c2f5c', phones: '#d8d9da', brow: 7, lips: '#a33a44' },
  bo: { skin: '#dba380', hair: '#a5622b', cut: 'crop', eyes: '#4f7391', head: [126, 118, 62, 524], broad: 396, top: 'jacket', cloth: '#b7a136', under: '#6b6f73', trim: '#e9e4c4', cap: 'hard', capc: '#e2c02c', beard: 'full', brow: 13 },
  harms: { skin: '#dcae90', hair: '#9aa0a5', cut: 'bob', eyes: '#56758c', head: [108, 90, 35, 508], broad: 282, soft: 1, top: 'suit', cloth: '#2f5f6e', under: '#f0eee8', age: 1, glasses: '#15171a', brow: 7, lips: '#8a4643' },
  pfeil: { skin: '#e2b295', hair: '#4d4038', cut: 'rim', eyes: '#63785d', head: [124, 122, 64, 510], broad: 336, top: 'suit', cloth: '#5b6068', under: '#efece2', tie: '#6a5a2a', bow: 1, age: 1, glasses: '#b08a3a', brow: 8 },
  krall: { skin: '#cdb39c', hair: '#2b2622', cut: 'crop', eyes: '#878c8e', head: [106, 84, 36, 530], broad: 352, top: 'trench', cloth: '#35332f', under: '#d9d5cb', tie: '#17161a', age: 1, gaunt: 1, cap: 'fedora', capc: '#24211e', brow: 8 },
  thal: { skin: '#ecc6aa', hair: '#e8e5dc', cut: 'sleek', eyes: '#6b93b0', head: [108, 88, 33, 508], broad: 302, soft: 1, top: 'suit', cloth: '#dfe3e6', under: '#b9c4cc', age: 1, brow: 6, lips: '#a8232a', pearls: 1 },
  emil: { skin: '#d6a583', hair: '#dedad0', cut: 'rim', eyes: '#5f7d66', head: [116, 100, 46, 520], broad: 330, top: 'jacket', cloth: '#46604f', under: '#4f4538', trim: '#c9cfa8', cap: 'hard', capc: '#d5761d', beard: 'long', age: 3, brow: 13 },
  edda: { skin: '#e3b79c', hair: '#e4e1da', cut: 'curls', eyes: '#6a8aa0', head: [112, 98, 44, 498], broad: 252, soft: 1, top: 'cardigan', cloth: '#8e6a7c', under: '#e7dfd0', age: 3, glasses: '#b08a3a', brow: 5, lips: '#9a5552' },
  buyer: { skin: '#c79a7c', hair: '#221d1b', cut: 'slick', eyes: '#3c3a38', head: [116, 104, 50, 520], broad: 372, top: 'trench', cloth: '#1f4a47', under: '#cfcabd', tie: '#7a1c1c', cap: 'fedora', capc: '#173533', brow: 10 },
};
PEOPLE.elf = { ...PEOPLE.garage, skin: '#e0a88a', hair: '#d8d2c6', cloth: '#2f6b40', under: '#c8261e', cap: 'cone', capc: '#2f8f4a', beard: '', age: 2, broad: 250, cigarette: 0, head: [112, 96, 40, 508] };
// Nobody anyone would recognise: those who have no face in the story yet.
PEOPLE.tipster = { ...PEOPLE.mira, only: 'rim' };
PEOPLE.fare = { ...PEOPLE.buyer, tie: '', cloth: '#7a6a2c', cap: '', hair: '#4a3524', cut: 'swept', broad: 320, only: '' };

const MOODS = { calm: { in: 0, out: 0, open: 1, mouth: 0 }, hard: { in: 13, out: -7, open: 0.78, mouth: -5 }, worn: { in: -11, out: 7, open: 0.92, mouth: -7 } };

// ---------- clothes ----------
function body(p, view) {
  const b = p.broad, soft = p.soft, c = p.cloth, dark = mix(c, INK, 0.62), deep = mix(c, INK, 0.86), lit = mix(c, '#ffe2b0', 0.16);
  const y = soft ? 664 : 640, neck = soft ? 56 : 80, waist = b * (soft ? 0.7 : 0.72);
  const chest = whole([[500 - neck - 12, 572, 30], [500 - b * 0.62, y - 24, 40], [500 - b, y + 18, 44], [500 - b - 34, 1210, 0], [500 - waist * 0.3, 1230, 0]]);
  let o = fill(chest, c);
  o += `<clipPath id="chest"><path d="${shape(chest)}"/></clipPath><g clip-path="url(#chest)">`;
  // Arms are planes of their own; the far half of the body belongs to the dark.
  o += fill([[500 - b * 0.78, y + 120], [500 - b * 0.7, 1230], [500 - b * 0.62, 1230], [500 - b * 0.62, y + 230]], dark, 4);
  o += fill([[500 - b - 40, y - 60], [500 - b * 0.35, y - 60], [500 - b * 0.8, y + 60], [500 - b * 0.96, 1230], [500 - b - 60, 1230]], lit, 20, 'opacity=".75"');
  o += fill([[500 + b * 0.04, 560], [500 + b * 0.18, y + 90], [500 + b * 0.02, y + 250], [500 + b * 0.22, 1230], [1000, 1230], [1000, 560]], view === 'back' ? dark : deep, 6);
  if (view === 'front') o += front(p, y, neck, dark, deep, lit);
  else {
    o += line(`M500 600 L500 1200`, 5, deep);
    o += fill([[500 - neck - 30, 560], [500 + neck + 30, 560], [500 + neck + 50, 640], [500, 668], [500 - neck - 50, 640]], mix(c, INK, 0.35), 14);
  }
  return o + '</g>';
}
function front(p, y, neck, dark, deep, lit) {
  const b = p.broad, c = p.cloth, u = p.under ?? '#c9c2b4', ud = mix(u, INK, 0.72);
  const vee = (w, to, col, shade) => fill([[500 - w, 560], [500 + w, 560], [500, to]], col, 4) + fill([[500 + 6, 560], [500 + w, 560], [500, to]], shade, 2);
  const lapel = (w, to, col, dk, notch = 1) => [-1, 1].map((s) => {
    const q = [[500 + s * (neck - 8), 566], [500 + s * (w + 62), 640], ...(notch ? [[500 + s * (w + 96), 722], [500 + s * (w + 52), 730], [500 + s * (w + 80), 768]] : [[500 + s * (w + 88), 742]]), [500 + s * 4, to]];
    return fill(q, s < 0 ? col : dk, 5) + line(shape(q, 5), 4, INK, 'opacity=".8"');
  }).join('');
  const tie = (col) => p.bow ? fill([[430, 626], [494, 650], [506, 650], [570, 626], [570, 694], [506, 668], [494, 668], [430, 694]], col, 6)
    : fill([[478, 628], [522, 628], [514, 666], [538, 860], [500, 900], [462, 860], [486, 666]], col, 4) + fill([[500, 628], [522, 628], [514, 666], [538, 860], [500, 900]], mix(col, INK, 0.7), 4);
  const collar = (col, dk) => fill([[500 - neck - 4, 570], [500 - 6, 652], [500 - 62, 706], [500 - neck - 40, 606]], col, 5) + fill([[500 + neck + 4, 570], [500 + 6, 652], [500 + 62, 706], [500 + neck + 40, 606]], dk, 5);
  switch (p.top) {
    case 'suit': return vee(b * 0.34, 930, u, ud) + (p.tie ? tie(p.tie) : '') + collar(u, ud) + lapel(b * 0.16, 960, lit, dark) + line(`M496 960 L486 1230`, 5) + (p.pearls ? [-3, -2, -1, 0, 1, 2, 3].map((i) => `<circle cx="${500 + i * 21}" cy="${634 - i * i * 4}" r="10" fill="${i > 0 ? '#6f6a62' : '#efe8da'}"/>`).join('') : '');
    case 'trench': return vee(b * 0.3, 880, u, ud) + (p.tie ? tie(p.tie) : '') + collar(u, ud) + lapel(b * 0.26, 930, lit, dark, 0) // the collar stands up
      + fill([[500 - neck - 34, 520], [500 - neck + 2, 580], [500 - 74, 706], [500 - neck - 92, 640]], lit, 8) + fill([[500 + neck + 34, 520], [500 + neck - 2, 580], [500 + 74, 706], [500 + neck + 92, 640]], deep, 8)
      + line(`M500 930 L500 1230`, 5) + [980, 1100].map((q) => `<circle cx="446" cy="${q}" r="11" fill="${mix(c, INK, 0.6)}" stroke="${lit}" stroke-width="3"/>`).join('');
    case 'jacket': return vee(b * 0.26, 800, u, ud) + lapel(b * 0.12, 800, lit, dark, 0) + line(`M500 800 L500 1230`, 7, p.trim ?? INK) + (p.trim ? fill([[500 - b * 0.92, 850], [500 - b * 0.1, 850], [500 - b * 0.1, 884], [500 - b * 0.92, 884]], mix(p.trim, c, 0.25), 2) : '');
    case 'open': return vee(b * 0.36, 1000, u, ud) + lapel(b * 0.16, 1010, lit, dark, 0) + line(`M500 640 L500 990`, 3, ud);
    case 'hood': return fill([[500 - neck - 70, 640], [500 - neck - 6, 556], [500, 650], [500 + neck + 6, 556], [500 + neck + 70, 640], [500, 772]], mix(c, INK, 0.45), 26) + line('M470 720 L462 880', 7, '#d8cdb8') + line('M530 720 L540 850', 7, '#5f594f');
    case 'cardigan': return vee(b * 0.3, 860, u, ud) + collar(u, ud) + lapel(b * 0.12, 880, lit, dark, 0) + [930, 1010, 1090].map((q) => `<circle cx="488" cy="${q}" r="9" fill="${u}"/>`).join('');
    case 'roll': return fill([[500 - neck - 14, 536], [500 + neck + 14, 536], [500 + neck + 26, 618], [500, 640], [500 - neck - 26, 618]], lit, 16) + fill([[508, 536], [500 + neck + 14, 536], [500 + neck + 26, 618], [508, 640]], dark, 10) + [470, 446].map((x) => line(`M${x} 552 L${x - 8} 616`, 4, dark)).join('');
    default: return fill([[500 - neck - 24, 574], [500, 640], [500 + neck + 24, 574], [500 + neck + 40, 618], [500, 694], [500 - neck - 40, 618]], lit, 12) + [380, 430].map((x) => line(`M${x} 760 L${x + 6} 1200`, 4, dark, 'opacity=".5"')).join('');
  }
}

// ---------- head from the front ----------
const T = 14;                         // the face looks a little to the right
function headShape(p) {
  const [w, jaw, chin, end] = p.head;
  return whole([[500 - w * 0.55, 158, 60], [500 - w, 226, 60], [500 - w - 2, 360, 40], [500 - jaw, 440, p.soft ? 60 : 34], [500 - chin, end - 4, p.soft ? 34 : 20], [500 - 4, end, 6]]);
}
function eye(x, p, m, lit, skin) {
  const s = x < 500 + T ? -1 : 1, w = (p.soft ? 31 : 28) * (s > 0 ? 0.92 : 1), o = (p.soft ? 13 : 10) * m.open * (p.age > 1 ? 0.88 : 1), y = 346;
  const top = `M${x - w} ${y + 3 - (s > 0 ? 3 : 0)} Q${x - w * 0.2 * s} ${y - o * 1.9} ${x + w} ${y + (s > 0 ? 3 : 0) - (s < 0 ? 0 : 0)}`;
  const id = 'e' + (s < 0 ? 'l' : 'r');
  const white = lit ? '#e6dcc8' : '#6e6a68';
  return `<clipPath id="${id}"><path d="${top} Q${x} ${y + o * 1.5} ${x - w} ${y + 3} Z"/></clipPath>`
    + fill([[x - w - 12, y - 30], [x + w + 12, y - 30], [x + w + 8, y + 6], [x, y + o + 7], [x - w - 6, y + 8]], mix(skin, INK, lit ? 0.42 : 0.6), 14)
    + `<g clip-path="url(#${id})"><rect x="${x - 60}" y="${y - 40}" width="120" height="80" fill="${white}"/><rect x="${x - 60}" y="${y - 40}" width="120" height="${40 - o * 0.45}" fill="${INK}" opacity=".45"/>`
    + `<circle cx="${x + 4}" cy="${y - 1}" r="${p.soft ? 13.5 : 11.5}" fill="${lit ? p.eyes : mix(p.eyes, INK, 0.5)}"/><circle cx="${x + 4}" cy="${y - 1}" r="6" fill="${INK}"/><circle cx="${x - 1}" cy="${y - 6}" r="3.4" fill="#fff" opacity="${lit ? 1 : 0.7}"/></g>`
    + line(top, p.soft ? 8 : 7) + (p.soft ? line(`M${x + s * w} ${y + 1} L${x + s * (w + 10)} ${y - 8}`, 6) : '')
    + line(`M${x - w + 10} ${y + o + 4} Q${x} ${y + o + 9} ${x + w - 8} ${y + o + 3}`, 2.5, mix(skin, INK, 0.7), 'opacity=".8"');
}
function face(p, mood) {
  const m = MOODS[mood], [w, jaw, chin, end] = p.head, s = p.skin, warm = mix(s, '#ffe0ae', 0.2), dim = mix(s, INK, 0.5), deep = mix(mix(s, '#3a1a2a', 0.5), INK, 0.66);
  const h = shape(headShape(p)), c = 500 + T;
  let o = fill([[500 - w - 16, 326], [500 - w + 8, 318], [500 - w + 10, 412], [500 - w - 8, 396]], dim, 12) + fill([[500 + w + 13, 326], [500 + w - 8, 318], [500 + w - 10, 412], [500 + w + 5, 396]], deep, 12);
  o += fill(h, warm) + `<clipPath id="head"><path d="${h}"/></clipPath><g clip-path="url(#head)">`;
  // The side of the head turns away from the lamp, then the dark begins at the line of the nose.
  o += fill([[340, 140], [500 - w * 0.86, 210], [500 - w * 0.88, 380], [500 - jaw * 0.74, 470], [430, 560], [340, 560]], mix(s, INK, 0.22), 12, p.soft ? 'opacity=".55"' : '');
  const edge = [[c + 26, 130], [c + 34, 240], [c + 12, 306], [c + 7, 340], [c + 26, 404], [c + 28, 422], [c + 4, 434], [c + 13, 452], [c + 8, 478], [c + 14, 500], [c + 2, 560]];
  o += fill([...edge, [700, 560], [700, 130]], deep, p.soft ? 14 : 6, p.soft ? 'filter="url(#s2)"' : '');
  // A patch of light on the dark cheek.
  o += fill([[c + 36, 376], [c + 86, 368], [c + 74, 398], [c + 44, 426]], mix(s, INK, 0.3), 10, p.soft ? 'filter="url(#s2)" opacity=".85"' : 'opacity=".8"');
  if (p.gaunt) o += fill([[500 - w, 392], [500 - w * 0.5, 404], [500 - jaw * 0.62, 456], [500 - jaw, 450]], dim, 10, 'opacity=".8"');
  o += '</g>';
  // Nose: one plane, one wing.
  o += fill([[c - 4, 344], [c + 8, 340], [c + 27, 408], [c + 24, 424], [c + 2, 434], [c - 20, 428], [c - 10, 420]], deep, 5, p.soft ? 'opacity=".55"' : 'opacity=".8"');
  o += line(`M${c - 24} 424 Q${c - 26} 412 ${c - 17} 408`, 4, dim) + fill([[c - 12, 400], [c + 4, 396], [c + 8, 416], [c - 8, 420]], mix(s, '#fff0cc', 0.45), 8, 'opacity=".7"');
  // Eyes and brows.
  o += eye(c - 58, p, m, true, s) + eye(c + 50, p, m, false, s);
  const bw = p.brow, by = 312, brow = mix(p.hair, INK, p.age > 1 ? 0.25 : 0.55);
  for (const q of [-1, 1]) {
    const i = c + q * 24, a = c + q * (q < 0 ? 98 : 88);
    o += fill([[i, by + m.in - bw * 0.2], [(i + a) / 2, by - 9 + m.in * 0.3 + m.out * 0.4], [a, by + 5 + m.out], [(i + a) / 2, by - 9 + bw + m.in * 0.3 + m.out * 0.4], [i, by + m.in + bw]], q < 0 ? brow : mix(brow, INK, 0.5), 3);
  }
  if (mood === 'hard') o += line(`M${c - 7} 300 L${c - 3} 322`, 4, dim) + line(`M${c + 9} 302 L${c + 7} 320`, 4, INK);
  if (mood === 'worn') o += line(`M${c - 44} 280 Q${c - 6} 270 ${c + 24} 282`, 4, dim, 'opacity=".8"');
  // Mouth.
  const my = 462 + (end - 510) * 0.35, mw = p.soft ? 33 : 38, mo = m.mouth;
  if (p.lips) {
    const lip = (col, k) => fill([[c - mw, my - mo * 0.7], [c - 10, my - 11], [c, my - 7], [c + 10, my - 11], [c + mw * 0.9, my - mo * 0.7], [c + 12, my + 14], [c - 12, my + 14]], col, 5, k);
    o += lip(p.lips, '') + `<clipPath id="lip"><rect x="${c + 7}" y="${my - 30}" width="80" height="70"/></clipPath>` + lip(mix(p.lips, INK, 0.65), 'clip-path="url(#lip)"') + line(`M${c - mw + 2} ${my - mo * 0.7} Q${c} ${my + 3} ${c + mw * 0.9} ${my - mo * 0.7}`, 3.5);
  } else o += line(`M${c - mw} ${my - mo * 0.8} Q${c - 6} ${my + 1} ${c + mw * 0.86} ${my - mo * 0.8}`, 6) + fill([[c - 20, my + 15], [c + 16, my + 15], [c + 8, my + 26], [c - 10, my + 26]], dim, 6, 'opacity=".7"');
  // Years.
  if (p.age) o += line(`M${c - 34} 424 Q${c - 54} 440 ${c - 50} ${my + 4}`, 3 + p.age * 0.6, dim, 'opacity=".85"') + line(`M${c - 80} 368 Q${c - 56} 380 ${c - 34} 372`, 3, dim, 'opacity=".7"');
  if (p.age > 1) o += line(`M${c - 70} 266 Q${c - 20} 256 ${c + 26} 264`, 3, dim, 'opacity=".7"') + line(`M${c - 62} 244 Q${c - 20} 236 ${c + 22} 243`, 3, dim, 'opacity=".5"');
  o += beard(p, c, my, end, w, jaw, chin);
  if (p.glasses) {
    const g = (x, k, lit) => `<rect x="${x - 45 * k}" y="318" width="${90 * k}" height="60" rx="${p.age > 1 ? 26 : 14}" fill="${lit ? '#cfe0e4' : '#7a1216'}" fill-opacity="${lit ? 0.1 : 0.12}" stroke="${lit ? p.glasses : mix(p.glasses, INK, 0.45)}" stroke-width="7"/>` + (lit ? line(`M${x - 22} 366 L${x + 6} 330`, 6, '#fff6df', 'opacity=".35"') : '');
    o += g(c - 58, 1, true) + g(c + 52, 0.92, false) + line(`M${c - 13} 344 Q${c} 336 ${c + 11} 344`, 6, p.glasses) + line(`M${c - 103} 338 L${500 - w - 2} 332`, 6, p.glasses);
  }
  return o;
}
function beard(p, c, my, end, w, jaw, chin) {
  const h = p.hair, lit = mix(h, '#ffe2b0', 0.12), dk = mix(h, INK, 0.74);
  const both = (pts, r = 10) => { const id = 'b' + Math.round(pts[0][1]); return fill(pts, lit, r) + `<clipPath id="${id}"><rect x="${c + 4}" y="0" width="400" height="900"/></clipPath>` + fill(pts, dk, r, `clip-path="url(#${id})"`); };
  if (p.beard === 'moustache') return both([[c - 4, my - 28], [c + 40, my - 14], [c + 56, my + 10], [c + 24, my + 4], [c, my - 4], [c - 24, my + 4], [c - 60, my + 12], [c - 44, my - 14]], 8);
  if (!p.beard) return '';
  const long = p.beard === 'long' ? 150 : 22;
  const around = [[500 - w - 2, 372], [500 - w * 0.78, 420], [c - 46, my - 18], [c, my - 26], [c + 42, my - 18], [500 + w * 0.8, 420], [500 + w + 2, 372], [500 + jaw + 6, 470], [500 + chin + 22, end + long * 0.6], [500 + 6, end + long], [500 - chin - 22, end + long * 0.6], [500 - jaw - 6, 470]];
  let o = both(around, 14) + line(`M${c - 28} ${my + 2} Q${c - 4} ${my + 8} ${c + 26} ${my + 2}`, 6);
  for (let i = -3; i < 2; i++) o += line(`M${c + i * 22 - 6} ${my + 34} L${c + i * 18} ${end + long * 0.55}`, 4, mix(h, INK, 0.45), 'opacity=".6"');
  return o;
}
/** Hair in front of the head: planes, lit from the left. */
function hair(p) {
  const [w, , , end] = p.head, h = p.hair, lit = mix(h, '#ffe2b0', 0.18), mid = mix(h, INK, 0.3), dk = mix(h, INK, 0.72);
  const L = 500 - w, R = 500 + w;
  const top = (pts, r = 16) => fill(pts, mid, r) + `<clipPath id="ht"><path d="${shape(pts, r)}"/></clipPath><g clip-path="url(#ht)">` + fill([[540, 60], [560, 200], [540, 330], [800, 700], [800, 60]], dk, 10);
  const shine = (d, k = 10) => line(d, k, lit, 'opacity=".85"');
  switch (p.cut) {
    case 'swept': return top([[L - 8, 300], [L - 18, 210], [L + 24, 138], [470, 100], [566, 104], [R + 12, 160], [R + 12, 292], [R - 10, 296], [R - 18, 232], [560, 206], [470, 226], [L + 30, 214], [L + 12, 250]]) + shine(`M${L + 14} 196 Q430 128 540 130`) + shine(`M${L + 40} 206 Q440 160 520 164`, 6) + '</g>';
    case 'crop': return top([[L - 5, 300], [L - 8, 206], [L + 34, 142], [500, 124], [R - 34, 142], [R + 8, 206], [R + 5, 300], [R - 12, 238], [560, 204], [440, 204], [L + 12, 238]]) + shine(`M${L + 20} 190 Q440 150 500 148`, 7) + '</g>';
    case 'curls': { let o = '', n = 0; for (const [x, y, r] of [[402, 196, 40], [440, 148, 44], [500, 128, 46], [562, 146, 44], [602, 196, 40], [612, 252, 28], [388, 252, 30], [470, 184, 34], [536, 182, 34]]) o += `<circle cx="${x}" cy="${y}" r="${r}" fill="${x > 520 ? dk : mid}"/>` + (x < 520 ? line(`M${x - r * 0.6} ${y - r * 0.2} Q${x - r * 0.3} ${y - r * 0.8} ${x + r * 0.3} ${y - r * 0.6}`, 6, lit, `opacity="${n++ % 2 ? 0.5 : 0.9}"`) : ''); return o + '<g>' + '</g>'; }
    case 'afro': return fill([[330, 340], [318, 220], [372, 116], [500, 76], [628, 116], [682, 220], [670, 340], [614, 380], [612, 260], [560, 214], [440, 214], [388, 260], [386, 380]], mid, 50) + fill([[540, 80], [628, 116], [682, 220], [670, 340], [614, 380], [612, 260], [560, 214]], dk, 30) + shine('M346 230 Q376 140 470 108', 9);
    case 'rim': return fill([[L - 14, 306], [L - 16, 246], [L + 10, 214], [L + 16, 300], [L + 4, 372]], mid, 10) + fill([[R + 14, 306], [R + 16, 246], [R - 10, 214], [R - 14, 300], [R - 2, 372]], dk, 10);
    case 'slick': return top([[L - 5, 320], [L - 8, 214], [L + 30, 138], [500, 112], [R - 30, 138], [R + 8, 214], [R + 5, 320], [R - 12, 246], [570, 190], [500, 176], [430, 190], [L + 12, 246]]) + shine(`M${L + 18} 214 Q430 140 500 136`) + shine(`M${L + 34} 218 Q450 158 512 156`, 5) + line(`M${L + 60} 206 Q470 160 540 150`, 4, dk) + '</g>';
    case 'sleek': return top([[L - 12, 420], [L - 16, 210], [L + 26, 128], [500, 104], [R - 26, 128], [R + 16, 210], [R + 12, 420], [R - 4, 330], [R - 18, 246], [530, 172], [L + 40, 236], [L + 10, 340]]) + shine(`M${L} 260 Q${L + 20} 160 500 128`, 12) + shine(`M${L + 24} 250 Q440 170 520 150`, 5) + '</g>';
    case 'bun': return `<circle cx="516" cy="92" r="52" fill="${mid}"/>` + fill([[516, 40], [568, 92], [516, 144]], dk, 26) + shine('M478 84 Q490 56 520 54', 7) + top([[L - 6, 340], [L - 12, 214], [L + 28, 136], [500, 114], [R - 28, 136], [R + 12, 214], [R + 6, 340], [R - 12, 262], [574, 200], [500, 184], [426, 200], [L + 12, 262]]) + shine(`M${L + 10} 230 Q420 150 500 136`) + shine(`M${L + 34} 226 Q440 170 508 158`, 5) + '</g>';
    case 'bangs': return top([[L - 26, 540], [L - 24, 220], [L + 14, 132], [500, 102], [R - 14, 132], [R + 24, 220], [R + 26, 540], [R - 6, 500], [R - 8, 312], [560, 302], [500, 306], [440, 302], [L + 8, 312], [L + 4, 500]]) + shine(`M${L - 8} 280 Q${L + 10} 160 490 130`, 12) + [430, 470, 512].map((x) => line(`M${x} 200 L${x - 10} 300`, 4, dk)).join('') + '</g>';
    case 'wave': return top([[L - 34, 470], [L - 40, 390], [L - 22, 320], [L - 30, 220], [L + 14, 128], [500, 100], [R - 14, 128], [R + 28, 216], [R + 20, 330], [R + 38, 400], [R + 28, 470], [R - 6, 440], [R + 2, 330], [R - 24, 250], [540, 180], [L + 54, 232], [L + 6, 330], [L + 8, 430]], 26) + shine(`M${L - 12} 300 Q${L - 10} 170 480 128`, 13) + shine(`M${L - 22} 400 Q${L - 10} 440 ${L - 14} 456`, 8) + shine(`M${L + 20} 270 Q430 180 530 158`, 6) + '</g>';
    default: return top([[L - 26, 462], [L - 24, 220], [L + 14, 134], [500, 104], [R - 14, 134], [R + 24, 220], [R + 28, 470], [R - 8, 452], [R - 2, 320], [R - 22, 250], [540, 184], [L + 56, 250], [L + 6, 340], [L + 6, 440]]) + shine(`M${L - 8} 300 Q${L + 6} 170 490 132`, 12) + shine(`M${L + 26} 270 Q430 180 530 160`, 5) + '</g>';
  }
}
const long = (p) => ['bob', 'bangs', 'wave', 'sleek'].includes(p.cut);
function behind(p) {
  const [w] = p.head, dk = mix(p.hair, INK, 0.78);
  if (p.cut === 'wave') return fill(whole([[430, 120], [500 - w - 34, 230], [500 - w - 40, 430], [500 - w - 8, 552], [440, 560]]), dk, 40);
  if (p.cut === 'sleek') return fill(whole([[430, 120], [500 - w - 14, 230], [500 - w - 10, 460], [460, 520]]), dk, 30);
  return long(p) ? fill(whole([[430, 120], [500 - w - 26, 220], [500 - w - 30, p.cut === 'bangs' ? 560 : 480], [440, p.cut === 'bangs' ? 590 : 500]]), dk, 24) : '';
}
function cap(p) {
  const [w] = p.head, c = p.capc, lit = mix(c, '#ffe2b0', 0.2), dk = mix(c, INK, 0.74), L = 500 - w, R = 500 + w;
  const two = (pts, r, id) => fill(pts, c, r) + `<clipPath id="${id}"><path d="${shape(pts, r)}"/></clipPath>` + `<g clip-path="url(#${id})">` + fill([[534, 0], [556, 700], [900, 700], [900, 0]], dk, 0);
  switch (p.cap) {
    case 'fedora': return two([[L + 2, 270], [L + 12, 150], [440, 66], [492, 86], [556, 60], [R - 10, 150], [R - 2, 270]], 22, 'c1') + line(`M${L + 20} 180 Q430 90 470 96`, 10, lit, 'opacity=".7"') + '</g>'
      + fill([[L, 216], [R, 216], [R + 2, 268], [L - 2, 268]], INK, 4) + two([[L - 84, 268], [L - 10, 246], [500, 262], [R + 14, 246], [R + 86, 262], [R + 30, 300], [500, 322], [L - 30, 306]], 18, 'c2') + line(`M${L - 70} 272 Q${L} 292 480 300`, 6, lit, 'opacity=".8"') + '</g>'
      + `<path d="${shape([[L - 4, 300], [500, 322], [R + 4, 300], [R, 356], [500, 344], [L, 362]], 10)}" fill="${INK}" opacity=".72"/>`;
    case 'flat': return two([[L - 26, 250], [L - 20, 176], [L + 40, 112], [520, 92], [R + 10, 130], [R + 24, 200], [R + 14, 256], [500, 236]], 24, 'c1') + line(`M${L} 190 Q430 120 520 116`, 9, lit, 'opacity=".7"') + '</g>' + two([[L - 30, 250], [500, 226], [R + 20, 250], [R + 6, 288], [500, 276], [L - 14, 294]], 14, 'c2') + line(`M${L - 14} 256 Q440 240 500 240`, 5, lit) + '</g>' + fill([[L, 290], [500, 276], [R, 286], [R, 316], [500, 300], [L, 322]], INK, 6, 'opacity=".6"');
    case 'hard': return two([[L - 18, 262], [L - 14, 170], [L + 40, 88], [500, 62], [R - 40, 88], [R + 14, 170], [R + 18, 262]], 40, 'c1') + line(`M${L + 4} 190 Q${L + 40} 96 480 84`, 12, lit) + line('M500 60 L506 250', 16, mix(c, INK, 0.35)) + '</g>' + two([[L - 40, 258], [500, 240], [R + 40, 258], [R + 34, 282], [500, 280], [L - 34, 284]], 12, 'c2') + '</g>' + fill([[L, 284], [500, 280], [R, 284], [R, 312], [500, 304], [L, 316]], INK, 6, 'opacity=".55"');
    case 'cone': return two([[L - 6, 262], [L + 30, 150], [470, -20], [640, 60], [560, 90], [R - 20, 160], [R + 6, 262]], 16, 'c1') + line(`M${L + 26} 220 Q430 90 480 20`, 10, lit) + '</g>' + two([[L - 24, 250], [500, 226], [R + 24, 250], [R + 20, 292], [500, 274], [L - 20, 296]], 14, 'c2') + '</g>';
    case 'wrap': return two([[L - 16, 288], [L - 8, 226], [500, 178], [R + 8, 226], [R + 16, 288], [R, 250], [500, 222], [L, 252]], 10, 'c1') + line(`M${L + 4} 236 Q430 196 500 190`, 6, lit) + '</g>';
  }
  return '';
}
function neckOf(p) {
  const [, , , end] = p.head, n = p.soft ? 50 : 74, s = p.skin;
  const pts = [[500 - n, 440], [500 + n, 440], [500 + n + 6, 590], [500 + n + 40, 640], [500 - n - 40, 640], [500 - n - 6, 590]];
  return fill(pts, mix(s, INK, 0.18), 10) + fill([[500 - n - 6, end - 40], [500 + n + 10, end - 40], [500 + n + 40, 650], [500 + 4, 650], [500 - 20, end + 52], [500 - n - 4, end + 26]], mix(mix(s, '#3a1a2a', 0.5), INK, 0.7), 8);
}

// ---------- from the side ----------
function side(p, mood) {
  const m = MOODS[mood], s = p.skin, warm = mix(s, '#ffe0ae', 0.2), dim = mix(s, INK, 0.5), deep = mix(mix(s, '#3a1a2a', 0.5), INK, 0.66), [w, , , end] = p.head;
  const soft = p.soft, e = end - 510, nose = soft ? 652 : p.age > 1 ? 672 : 664;
  // Forehead, nose, lips, chin, jaw, neck: one line that has to be right.
  const prof = [[470, 152, 60], [566, 170, 50], [610, 236, 30], [612, 300, 10], [606, 322, 10], [628, 362, 12], [nose, 408, 7], [nose - 8, 422, 7], [618, 430, 7], [625, 446, 6], [634, 456 + e * 0.3, 6], [619, 465 + e * 0.35, 4], [628, 476 + e * 0.4, 7], [612, 490 + e * 0.6, 8], [soft ? 612 : 624, 510 + e, 12], [soft ? 588 : 600, 532 + e, 18], [520, 520 + e * 0.8, 40], [462, 470, 30], [410, 440, 40], [372, 330, 60], [390, 210, 60]];
  const neck = [[440, 420], [536, 500], [532, 560], [soft ? 546 : 566, 650], [soft ? 424 : 400, 650], [soft ? 436 : 414, 540]];
  const h = shape(prof);
  let o = fill(neck, mix(s, INK, 0.45), 14) + fill([[430, 480], [570, 520], [524, 566], [488, 660], [390, 660], [400, 470]], deep, 12);
  o += fill(h, warm) + `<clipPath id="head"><path d="${h}"/></clipPath><g clip-path="url(#head)">`;
  // Lit from the front: the dark begins at the temple and runs down to the jaw.
  o += fill([[380, 100], [562, 130], [560, 250], [532, 330], [548, 380], [522, 440], [560, 500], [580, 560], [300, 560], [300, 100]], deep, soft ? 26 : 12, soft ? 'filter="url(#s2)"' : '') + fill([[566, 392], [606, 420], [596, 452], [556, 440]], dim, 12, 'opacity=".45"') + '</g>';
  // Ear.
  o += fill([[446, 330], [486, 322], [494, 356], [470, 410], [448, 392]], mix(s, INK, 0.55), 14) + line('M458 344 Q480 340 474 372', 5, deep);
  // Eye.
  const y = 342, op = 11 * m.open;
  o += fill([[570, y - 24], [608, y - 22], [604, y + 12], [570, y + 14]], mix(s, INK, 0.4), 10) + fill([[566, y + 4], [584, y - op], [602, y - op * 0.6], [598, y + 7]], '#e6dcc8', 3) + `<ellipse cx="593" cy="${y - 1}" rx="6" ry="${op * 0.85}" fill="${INK}"/>` + line(`M560 ${y + 3} Q582 ${y - op - 6} 606 ${y - op * 0.5}`, soft ? 8 : 7) + (soft ? line(`M604 ${y - op * 0.5} L617 ${y - op - 3}`, 5) : '');
  o += fill([[548, 316 + m.out], [584, 298 + m.in * 0.4], [614, 306 + m.in], [612, 306 + m.in + p.brow], [582, 299 + p.brow + m.in * 0.4]], mix(p.hair, INK, p.age > 1 ? 0.2 : 0.5), 3);
  o += line(`M${nose - 32} 422 Q${nose - 40} 410 ${nose - 30} 404`, 4, dim) + line(`M592 ${464 + e * 0.35 - m.mouth * 0.7} Q606 ${465 + e * 0.35} 622 ${465 + e * 0.35}`, 5);
  if (p.lips) o += fill([[604, 463 + e * 0.35], [632, 453 + e * 0.3], [631, 463 + e * 0.35]], p.lips, 3) + fill([[606, 467 + e * 0.35], [622, 467 + e * 0.35], [628, 476 + e * 0.4], [616, 482 + e * 0.4]], p.lips, 4);
  if (p.age) o += line('M612 426 Q586 442 590 470', 4, dim) + line('M562 366 Q580 376 598 368', 3, dim);
  // Hair and whatever is on it.
  const mid = mix(p.hair, INK, 0.38), lit = mix(p.hair, '#ffe2b0', 0.18), dk = mix(p.hair, INK, 0.72);
  const H = (pts, r = 22) => fill(pts, mid, r) + `<clipPath id="ht"><path d="${shape(pts, r)}"/></clipPath><g clip-path="url(#ht)">` + fill([[300, 60], [450, 60], [420, 200], [450, 330], [430, 700], [250, 700]], dk, 10) + '</g>';
  const cuts = {
    bob: () => H([[604, 226], [580, 146], [480, 106], [380, 140], [340, 240], [338, 470], [420, 500], [496, 470], [512, 330], [546, 252]]) + line('M390 190 Q470 120 566 162', 11, lit),
    wave: () => H([[610, 236], [586, 144], [480, 100], [372, 136], [326, 250], [346, 340], [318, 430], [344, 540], [440, 560], [486, 470], [500, 340], [548, 262]], 34) + line('M380 190 Q460 116 570 160', 12, lit) + line('M470 330 Q440 420 462 480', 9, lit, 'opacity=".6"'),
    bangs: () => H([[616, 310], [600, 160], [490, 102], [380, 134], [330, 250], [330, 560], [430, 580], [492, 500], [512, 330], [560, 306]]) + line('M390 190 Q470 116 580 170', 11, lit),
    sleek: () => H([[606, 226], [576, 142], [480, 106], [384, 136], [348, 240], [352, 430], [420, 480], [474, 420], [506, 310], [552, 240]]) + line('M380 220 Q450 120 566 158', 12, lit) + line('M420 250 Q490 170 580 190', 5, lit),
    bun: () => `<circle cx="368" cy="196" r="58" fill="${dk}"/>` + line('M330 176 Q352 144 390 150', 8, lit) + H([[606, 226], [576, 146], [480, 112], [388, 146], [360, 240], [384, 380], [440, 400], [476, 320], [540, 250]]) + line('M400 190 Q470 130 566 164', 10, lit),
    slick: () => H([[604, 220], [572, 144], [480, 108], [386, 140], [354, 240], [376, 400], [430, 440], [462, 350], [520, 322], [540, 240]]) + line('M390 200 Q460 126 564 160', 10, lit),
    swept: () => H([[616, 222], [612, 150], [520, 98], [400, 124], [352, 230], [372, 390], [430, 440], [458, 350], [520, 326], [536, 250], [580, 222]]) + line('M390 200 Q470 118 596 160', 11, lit) + line('M430 210 Q500 160 586 186', 6, lit),
    crop: () => H([[600, 222], [566, 150], [480, 126], [394, 152], [364, 240], [380, 390], [430, 420], [456, 340], [524, 320], [540, 236]]) + line('M400 190 Q470 142 556 164', 7, lit),
    curls: () => [[590, 190, 36], [560, 146, 42], [500, 120, 46], [430, 132, 46], [382, 184, 46], [362, 250, 44], [374, 320, 42], [410, 380, 34], [450, 210, 60]].map(([x, y2, r]) => `<circle cx="${x}" cy="${y2}" r="${r}" fill="${x < 440 ? dk : mid}"/>` + line(`M${x - r * 0.4} ${y2 - r * 0.6} Q${x} ${y2 - r * 0.9} ${x + r * 0.5} ${y2 - r * 0.5}`, 6, lit, 'opacity=".7"')).join(''),
    afro: () => fill([[614, 214], [600, 120], [500, 70], [370, 90], [296, 200], [310, 350], [390, 430], [450, 390], [480, 320], [540, 240]], mid, 50) + fill([[400, 90], [296, 200], [310, 350], [390, 430], [420, 260]], dk, 40) + line('M400 110 Q500 80 586 132', 9, lit),
    rim: () => fill([[520, 290], [500, 330], [452, 336], [440, 420], [390, 420], [362, 320], [372, 250], [440, 270]], mid, 18),
  };
  o += cuts[p.cut]();
  if (p.beard) {
    const lb = p.beard === 'long' ? 130 : 26;
    o += p.beard === 'moustache' ? fill([[616, 424], [640, 442], [628, 462], [590, 474], [574, 466], [592, 438]], mix(p.hair, INK, 0.1), 8)
      : fill([[500, 370], [560, 410], [612, 428], [636, 446], [626, 464], [640, 486], [640, 530 + lb], [590, 560 + lb], [530, 530 + lb * 0.6], [470, 470]], mix(p.hair, INK, 0.25), 18) + fill([[500, 370], [540, 430], [560, 560 + lb * 0.7], [530, 530 + lb * 0.6], [470, 470]], dk, 14) + line('M600 464 L628 463', 5);
  }
  if (p.glasses) o += `<rect x="574" y="320" width="40" height="52" rx="14" fill="#cfe0e4" fill-opacity=".14" stroke="${p.glasses}" stroke-width="7"/>` + line('M574 338 L470 344', 7, mix(p.glasses, INK, 0.3));
  o += sideCap(p);
  if (p.phones) o += line('M498 330 Q440 60 470 330', 1, INK) + line('M468 350 Q470 90 500 108', 18, mix(p.phones, INK, 0.4)) + `<ellipse cx="468" cy="366" rx="34" ry="50" fill="${mix(p.phones, INK, 0.2)}"/><ellipse cx="462" cy="366" rx="18" ry="32" fill="${INK}" opacity=".6"/>`;
  if (p.cigarette) o += line('M622 468 L694 478', 9, '#d8cfbd') + `<circle cx="697" cy="478.500" r="7" fill="#ff5a20"/>`;
  return o;
}
function sideCap(p) {
  const c = p.capc, lit = c && mix(c, '#ffe2b0', 0.2), dk = c && mix(c, INK, 0.7);
  switch (p.cap) {
    case 'fedora': return fill([[366, 270], [376, 130], [440, 64], [560, 78], [606, 150], [610, 262]], c, 26) + fill([[366, 270], [376, 130], [440, 64], [452, 270]], dk, 20) + line('M460 90 Q540 84 584 140', 9, lit) + fill([[364, 214], [612, 206], [614, 258], [362, 268]], INK, 4) + fill([[280, 262], [480, 256], [700, 268], [716, 290], [600, 300], [420, 296], [300, 288]], c, 14) + line('M520 270 Q620 270 700 284', 6, lit) + fill([[540, 300], [620, 300], [612, 340], [548, 330]], INK, 6, 'opacity=".6"');
    case 'flat': return fill([[350, 262], [352, 178], [430, 112], [540, 110], [622, 176], [630, 244], [500, 256]], c, 26) + fill([[350, 262], [352, 178], [430, 112], [450, 258]], dk, 20) + line('M450 130 Q550 122 606 180', 8, lit) + fill([[560, 236], [640, 232], [694, 262], [684, 276], [590, 264]], c, 8) + line('M600 238 Q650 240 686 264', 5, lit);
    case 'hard': return fill([[356, 264], [360, 160], [430, 74], [540, 72], [610, 150], [618, 262]], c, 40) + fill([[356, 264], [360, 160], [430, 74], [448, 264]], dk, 24) + line('M456 92 Q560 84 598 160', 11, lit) + fill([[340, 256], [600, 250], [694, 270], [686, 286], [350, 284]], c, 8);
    case 'wrap': return fill([[356, 300], [362, 236], [500, 186], [608, 200], [612, 236], [500, 230], [380, 310]], c, 12) + line('M480 200 Q560 192 604 210', 6, lit);
  }
  return '';
}

// ---------- from behind ----------
function back(p) {
  const [w] = p.head, dk = mix(p.hair, INK, 0.45), lit = mix(p.hair, '#ffe2b0', 0.1), n = p.soft ? 50 : 74;
  let o = fill([[500 - n, 430], [500 + n, 430], [500 + n + 20, 640], [500 - n - 20, 640]], mix(p.skin, INK, 0.55), 10);
  o += fill([[500 - w - 16, 326], [500 - w + 8, 318], [500 - w + 10, 412], [500 - w - 8, 396]], mix(p.skin, INK, 0.4), 12) + fill([[500 + w + 13, 326], [500 + w - 8, 318], [500 + w - 10, 412], [500 + w + 5, 396]], mix(p.skin, INK, 0.75), 12);
  const low = long(p) ? (p.cut === 'bob' ? 500 : 560) : 446, big = p.cut === 'afro' ? 66 : long(p) ? 22 : 4;
  o += fill(whole([[500 - w * 0.5, 118 - big * 0.6, 60], [500 - w - big, 220, 60], [500 - w - big, 380, 40], [500 - w * 0.72 - big * 0.7, low, 24], [480, low + 8, 6]]), p.cut === 'rim' ? mix(p.skin, INK, 0.3) : dk);
  if (p.cut === 'rim') o += fill(whole([[500 - w - 5, 300], [500 - w * 0.9, 430], [450, 460], [480, 330]]), dk, 20);
  if (p.cut === 'bun') o += `<circle cx="500" cy="150" r="58" fill="${lit}"/>`;
  o += line(`M${500 - w + 6} 300 Q${500 - w + 20} 170 480 132`, 10, lit, 'opacity=".6"');
  if (p.cap) o += cap({ ...p }).replace(/<path[^>]*opacity="\.\d+"\/>$/, '');
  if (p.phones) o += line(`M${500 - w - 14} 360 Q500 -40 ${500 + w + 14} 360`, 20, mix(p.phones, INK, 0.4)) + [-1, 1].map((q) => `<rect x="${500 + q * (w + 12) - 20}" y="318" width="40" height="92" rx="18" fill="${mix(p.phones, INK, 0.5)}"/>`).join('');
  return o;
}

/** The whole drawing. */
export function person(id, view, light, mood = 'calm', style = {}) {
  const p = { ...PEOPLE[id] };
  if (style.tone) for (const k of ['skin', 'hair', 'cloth', 'under', 'trim', 'capc', 'eyes', 'glasses', 'phones', 'tie', 'lips']) if (p[k]) p[k] = style.tone(p[k], k);
  const sky = style.sky ?? '#d4231c', lamp = style.lamp ?? '#ffd99a', cool = style.cool ?? '#6d8794';
  let o;
  if (view === 'front') {
    o = behind(p) + neckOf(p) + body(p, view) + face(p, mood) + (p.cap === 'hard' || p.cap === 'fedora' ? '' : hair(p)) + (p.cap === 'hard' || p.cap === 'fedora' ? hair({ ...p, cut: 'rim' }) : '') + (p.cap ? cap(p) : '');
    if (p.phones) o += line(`M${500 - p.head[0] - 12} 350 Q500 -30 ${500 + p.head[0] + 12} 350`, 20, mix(p.phones, INK, 0.25)) + [-1, 1].map((q) => `<rect x="${500 + q * (p.head[0] + 10) - 19}" y="314" width="38" height="96" rx="17" fill="${mix(p.phones, INK, q < 0 ? 0.15 : 0.75)}"/>`).join('');
    if (p.cigarette) o += line('M536 474 L604 500', 9, '#d8cfbd') + '<circle cx="606" cy="501" r="7" fill="#ff5a20"/>';
  } else if (view === 'side') o = `<g transform="translate(20 0)">${body(p, 'side')}</g>` + side(p, mood) + `<g transform="translate(20 0)">` + fill([[430, 652], [486, 640], [568, 640], [560, 672], [492, 690], [436, 684]], mix(p.cloth, INK, 0.45), 6) + '</g>';
  else o = back(p) ? body(p, 'back') + back(p) : '';
  // Edges: a cold one from the lamp's side, a red one from the sky.
  const edge = light === 'rim';
  const f = `<filter id="edge" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB">
    <feComponentTransfer in="SourceAlpha" result="a"><feFuncA type="linear" slope="1"/></feComponentTransfer>
    <feOffset in="a" dx="${edge ? -13 : -8}" dy="${edge ? 9 : 6}" result="r"/><feComposite in="a" in2="r" operator="out" result="rr"/><feGaussianBlur in="rr" stdDeviation="1.2" result="rs"/><feFlood flood-color="${edge ? sky : mix(sky, INK, 0.25)}"/><feComposite in2="rs" operator="in" result="red"/>
    <feOffset in="a" dx="9" dy="7" result="l"/><feComposite in="a" in2="l" operator="out" result="ll"/><feGaussianBlur in="ll" stdDeviation="1.2" result="ls"/><feFlood flood-color="${edge ? cool : lamp}" flood-opacity="${edge ? 0.55 : 0.5}"/><feComposite in2="ls" operator="in" result="cold"/>
    ${edge ? '<feColorMatrix in="SourceGraphic" type="matrix" values=".07 0 0 0 .022  0 .06 0 0 .018  0 0 .08 0 .03  0 0 0 1 0" result="g"/>' : '<feOffset in="SourceGraphic" dx="0" dy="0" result="g"/>'}
    <feMerge result="m"><feMergeNode in="g"/><feMergeNode in="cold"/><feMergeNode in="red"/></feMerge><feComposite in="m" in2="a" operator="in"/></filter>`;
  return `<defs>${f}<filter id="s2"><feGaussianBlur stdDeviation="3"/></filter></defs><g filter="url(#edge)">${o}</g>`;
}
