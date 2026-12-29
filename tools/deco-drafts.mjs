// Drafts of the comic style, nothing of it is in the game: node tools/deco-drafts.mjs <fonts> <page.html>
// Paints every panel in every style and writes one page with the pictures in it. fonts: a folder with limelight,
// poiret, josefin (600), league and barlow (condensed, 600), each a .woff2; all under the SIL Open Font License.
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { person, PEOPLE } from './deco-people.mjs';
import { scene, STYLES, stand, shadow } from './deco-places.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');
const fonts = process.argv[2], OUT = process.argv[3];

let uid = 0;
const own = (svg) => { const n = `p${uid++}`; return svg.replace(/ id="([^"]+)"/g, ` id="${n}$1"`).replace(/url\(#([^)]+)\)/g, `url(#${n}$1)`); };
const who = (s, id, view, light, mood, x, y, k, flip = false) => `<g transform="translate(${x} ${y}) scale(${flip ? -k : k} ${k}) translate(-500 0)">${own(person(id, view, light, mood, s))}</g>`;
const K = '#07060a';
// name: [place, what is in front of it (style, lightning) => svg, crop x y w h]
const PANELS = {
  city: ['skyline', () => '', [0, 90, 1600, 720]],
  meet: ['alley', (s) => shadow(735, 905, 26, 110, K, -60) + stand(735, 910, 300, { rim: s.sky }) + shadow(925, 900, 20, 110, K, 60) + stand(925, 900, 268, { slim: 1, rim: s.lamp }), [250, 300, 1000, 640]],
  shoulder: ['alley', (s) => who(s, 'self', 'front', 'key', 'calm', 690, 170, 0.98) + who(s, 'mira', 'back', 'rim', 'calm', 190, 380, 1.2), [120, 260, 1240, 740]],
  mira: ['alley', (s) => who(s, 'mira', 'front', 'key', 'worn', 790, -60, 1.45), [330, 60, 960, 800]],
  mirarim: ['alley', (s) => who(s, 'mira', 'front', 'rim', 'worn', 790, -60, 1.45), [330, 60, 960, 800]],
  rosa: ['office', (s) => who(s, 'dispatch', 'front', 'key', 'calm', 900, 120, 1.05), [300, 60, 1200, 820]],
  box: ['booth', (s) => shadow(800, 780, 30, 190) + stand(790, 772, 440, {}), [300, 40, 1000, 940]],
  ear: ['booth', (s) => who(s, 'self', 'side', 'key', 'calm', 560, 60, 1.15) + phone(742, 455, s), [180, 130, 1240, 640]],
  car: ['lights', () => '', [60, 280, 1480, 640]],
  krall: ['door', () => stand(822, 800, 440, { hat: 1 }), [430, 190, 780, 760]],
  eyes: ['door', (s) => `<rect width="1600" height="1000" fill="${K}"/>` + who(s, 'self', 'front', 'key', 'hard', 790, -500, 2.9), [330, 330, 960, 330]],
  men: ['alley', (s) => who(s, 'krall', 'front', 'rim', 'hard', 800, 60, 1.1) + who(s, 'buyer', 'front', 'rim', 'calm', 340, 170, 1.0) + who(s, 'buyer', 'front', 'rim', 'calm', 1270, 170, 1.0), [120, 60, 1360, 800]],
  menkey: ['alley', (s) => who(s, 'krall', 'front', 'key', 'hard', 800, 60, 1.1) + who(s, 'buyer', 'front', 'key', 'calm', 340, 170, 1.0) + who(s, 'buyer', 'front', 'key', 'calm', 1270, 170, 1.0), [120, 60, 1360, 800]],
};
const phone = (x, y, s) => `<g transform="translate(${x} ${y}) rotate(-14)"><path d="M-22 -96 Q30 -100 34 -60 L20 -40 L14 74 L30 92 Q26 134 -24 128 Q-4 20 -22 -96 Z" fill="${K}" stroke="${s.lamp}" stroke-width="4"/></g>`;
const CAST = ['self', 'dispatch', 'garage', 'runner', 'mira', 'ilse', 'viktor', 'ama', 'yasmin', 'bo', 'harms', 'pfeil', 'krall', 'thal', 'emil', 'edda'];
const NAMES = { self: 'Mika Falk', dispatch: 'Rosa Lindt', garage: 'Otto Kessler', runner: 'Dex Okoro', mira: 'Mira Aurel', ilse: 'Ilse Brandt', viktor: 'Viktor Aurel', ama: 'Ama Okoro', yasmin: 'Yasmin Kaya', bo: 'Bo Sommer', harms: 'Nele Harms', pfeil: 'Quirin Pfeil', krall: 'Anton Krall', thal: 'Helene Thal', emil: 'Emil Lindt', edda: 'Edda Novak' };

/** What the hand and the paper do to a drawing. */
const paper = (id, w, h) => {
  const rough = { blood: 0, ink: 7, cold: 11 }[id], f = { blood: '.8', ink: '.05', cold: '.018 .05' }[id];
  return [`<filter id="hand" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency="${f}" numOctaves="3" seed="4" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="${rough}" xChannelSelector="R" yChannelSelector="G"/></filter>`
    + `<filter id="grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="${id === 'cold' ? '.012 .35' : '.75'}" numOctaves="3" seed="8"/><feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  ${id === 'cold' ? '0 0 0 2.6 -1.05' : id === 'ink' ? '0 0 0 3.4 -1.75' : '0 0 0 2.2 -1.05'}"/></filter>`, rough];
};
const sheet = (id, [x, y, w, h], inner, clear = false) => { const [d, r] = paper(id, w, h); return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${x} ${y} ${w} ${h}" width="100%" height="100%" preserveAspectRatio="xMidYMid slice"><defs>${d}</defs><g ${r ? 'filter="url(#hand)"' : ''}>${inner}</g>${clear ? '' : `<rect x="${x}" y="${y}" width="${w}" height="${h}" filter="url(#grain)" opacity=".55"/>`}</svg>`; };

const b = await chromium.launch();
async function shoot(id, name, box, inner, W) {
  const H = Math.round(W * box[3] / box[2]), pg = await b.newPage({ viewport: { width: W, height: H } });
  await pg.setContent(`<body style="margin:0;background:${K}">${sheet(id, box, inner)}`);
  const png = await pg.screenshot({ type: 'jpeg', quality: 84 }); await pg.close();
  return 'data:image/jpeg;base64,' + png.toString('base64');
}
const pics = {}, jobs = [];
for (const [id, s] of Object.entries(STYLES)) {
  pics[id] = {};
  for (const [name, [place, more, box]] of Object.entries(PANELS)) { uid = 0; const inner = scene(s, place, more(s)); jobs.push(async () => { pics[id][name] = await shoot(id, name, box, inner, 1100); }); }
  uid = 0; const row = CAST.map((c, i) => who(s, c, 'front', 'key', ['krall', 'garage'].includes(c) ? 'hard' : ['emil', 'pfeil', 'ilse'].includes(c) ? 'worn' : 'calm', 250 + (i % 8) * 420, 30 + Math.floor(i / 8) * 660, 0.62)).map((g, i) => `<clipPath id="cc${i}"><rect x="${50 + (i % 8) * 420}" y="${10 + Math.floor(i / 8) * 660}" width="400" height="600"/></clipPath><rect x="${50 + (i % 8) * 420}" y="${10 + Math.floor(i / 8) * 660}" width="400" height="600" fill="${mixc(s)}"/><g clip-path="url(#cc${i})"><circle cx="${250 + (i % 8) * 420}" cy="${260 + Math.floor(i / 8) * 660}" r="240" fill="${s.skyLow}" opacity=".45"/>${g}</g>`).join('');
  jobs.push(async () => { pics[id].cast = await shoot(id, 'cast', [30, 0, 3380, 1290], row, 1800); });
  uid = 0; const f = `<rect width="600" height="600" x="200" fill="${mixc(s)}"/><circle cx="500" cy="340" r="260" fill="${s.skyLow}" opacity=".5"/>` + who(s, 'garage', 'front', 'key', 'hard', 500, 0, 1);
  jobs.push(async () => { pics[id].face = await shoot(id, 'face', [220, 40, 560, 560], f, 260); });
}
function mixc(s) { return s.skyTop; }
await Promise.all([0, 1, 2, 3].map(async () => { while (jobs.length) await jobs.shift()(); }));
await b.close();

const font = (name, file, w = 400) => `@font-face{font-family:"${name}";font-weight:${w};src:url(data:font/woff2;base64,${readFileSync(`${fonts}/${file}`).toString('base64')}) format("woff2")}`;
const css = [font('Limelight', 'limelight.woff2'), font('Poiret', 'poiret.woff2'), font('Josefin', 'josefin.woff2', 600), font('League Gothic', 'league.woff2'), font('Barlow', 'barlow.woff2', 600)].join('\n');
const html = readFileSync(fileURLToPath(new URL('./deco-drafts.html', import.meta.url)), 'utf8');
writeFileSync(OUT, html.replace('/*FONTS*/', () => css).replace('/*PICS*/', () => 'const PICS=' + JSON.stringify(pics) + ';const NAMES=' + JSON.stringify(CAST.map((c) => NAMES[c])) + ';'));
console.log(Math.round(readFileSync(OUT).length / 1024) + ' KB');
