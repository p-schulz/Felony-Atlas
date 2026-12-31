// The pictures of the comic (scripts/ui/pages.gd) and the portraits, all drawn by code: node tools/make-comic.mjs [part of a name]
// godot/assets/comic: p-<place>, t-<thing>, f-<who>-<view and mood> with a clear ground; godot/assets/faces/<who>.png.
// Who and where: deco-people.mjs, deco-places.mjs. Rain, smoke, grain and lightning are added by the game.
import { createRequire } from 'node:module';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { person, PEOPLE } from './deco-people.mjs';
import { scene, stand, STYLES, PLACES, THINGS } from './deco-places.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');
const root = fileURLToPath(new URL('../godot/assets/', import.meta.url)), s = STYLES.blood, only = process.argv[2] ?? '';
mkdirSync(root + 'comic', { recursive: true });

const font = readFileSync(root + 'fonts/league-gothic.woff2').toString('base64');
const svg = (box, inner, w, h) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${box}" width="${w}" height="${h}">${inner.includes('font-family') ? `<style>@font-face{font-family:"League Gothic";src:url(data:font/woff2;base64,${font})}</style>` : ''}${inner}</svg>`;
const jobs = [];
const add = (name, box, inner, w, h, type = 'webp') => { if (name.includes(only)) jobs.push([`${name}.${type}`, svg(box, inner, w, h), w, h, type]); };
for (const p of Object.keys(PLACES)) add(`comic/p-${p}`, '0 0 1600 1000', scene(s, p), 1600, 1000);
for (const t of Object.keys(THINGS)) add(`comic/t-${t}`, '0 0 1600 1000', scene(s, 't-' + t), 1280, 800);
const MOODS = { garage: 'hard', krall: 'hard', emil: 'worn', pfeil: 'worn', ilse: 'worn' };
for (const id of Object.keys(PEOPLE)) {
  if (id !== 'elf' && !PEOPLE[id].only) for (const [k, view, light, mood] of [['calm', 'front', 'key', 'calm'], ['hard', 'front', 'key', 'hard'], ['worn', 'front', 'key', 'worn'], ['rim', 'front', 'rim', 'calm'], ['side', 'side', 'key', 'calm'], ['back', 'back', 'dusk', 'calm']])
    add(`comic/f-${id}-${k}`, '0 0 1000 1200', person(id, view, light, mood, s), 800, 960);
  const cone = id === 'elf' ? 60 : 0;
  add(`faces/${id}`, `${220 - cone} ${40 - cone * 1.6} ${560 + 2 * cone} ${560 + 2 * cone}`, `<linearGradient id="sk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2a1238"/><stop offset=".55" stop-color="#8a2a34"/><stop offset="1" stop-color="#d8623a"/></linearGradient><rect width="1000" height="900" y="-200" fill="url(#sk)"/>` + person(id, 'front', id === 'tipster' ? 'rim' : 'key', MOODS[id] ?? 'calm', s), 256, 256, 'png');
}
for (const [id, t] of [['phone', 'phone'], ['scanner', 'radio']]) add(`faces/${id}`, '400 160 800 800', scene(s, 't-' + t), 256, 256, 'png');
// Mika with a receiver, and four people far away.
add('comic/f-self-ear', '0 0 1000 1200', person('self', 'side', 'key', 'calm', s) + `<g transform="translate(20 0)"><path d="M330 1210 L440 780 L500 560 L596 600 L570 800 L540 1210 Z" fill="#d9621c" stroke="#08070a" stroke-width="7" stroke-linejoin="round"/><path d="M330 1210 L440 780 L500 560 L526 571 L490 800 L430 1210 Z" fill="#74402b"/><g transform="translate(528 420) rotate(-30) scale(.92)"><path d="M-22 -110 Q34 -112 36 -66 L20 -44 L14 74 L32 94 Q28 138 -26 130 Q-6 20 -22 -110 Z" fill="#23222c" stroke="#08070a" stroke-width="6"/></g><path d="M486 470 L560 436 L596 470 L600 560 L560 610 L500 588 Z" fill="#d9a183" stroke="#08070a" stroke-width="6" stroke-linejoin="round"/><path d="M500 498 L566 476 M502 528 L574 508 M508 558 L574 542" stroke="#08070a" stroke-width="4" fill="none"/></g>`, 800, 960);
const FAR = { man: { cloth: '#5a6076', legs: '#30344a' }, self: { cloth: '#d9621c', under: '#23262d', legs: '#2f3a55' }, slim: { slim: 1, cloth: '#7a2f4c', hair: '#4a2a22' }, hat: { hat: 1, cloth: '#6c6470' } };
for (const [id, o] of Object.entries(FAR)) add(`comic/s-${id}`, '-130 -640 260 660', stand(0, 0, 600, o), 260, 660);
// A sign that flickers: three letters every language knows.
const tube = (w, c, o = 1) => ['B', 'A', 'R'].map((q, i) => `<text x="90" y="${150 + i * 150}" font-family="League Gothic" font-size="170" text-anchor="middle" fill="none" stroke="${c}" stroke-width="${w}" opacity="${o}">${q}</text>`).join('') + `<rect x="24" y="14" width="132" height="462" rx="26" fill="none" stroke="${c}" stroke-width="${w}" opacity="${o}"/>`;
add('comic/n-bar', '-40 -40 260 570', `<filter id="b"><feGaussianBlur stdDeviation="14"/></filter><g filter="url(#b)">${tube(22, s.sky, 0.8)}</g>${tube(8, '#ff5a48')}${tube(3, '#ffe2d4')}`, 260, 570);

const b = await chromium.launch();
await Promise.all([0, 1, 2, 3].map(async () => {
  const pg = await b.newPage();
  while (jobs.length) {
    const [file, code, w, h, type] = jobs.shift();
    const url = await pg.evaluate(async ([code, w, h, type]) => {
      const img = new Image(); img.src = URL.createObjectURL(new Blob([code], { type: 'image/svg+xml' })); await img.decode(); if (code.includes('@font-face')) await new Promise((r) => setTimeout(r, 300));
      const c = document.createElement('canvas'); c.width = w; c.height = h; c.getContext('2d').drawImage(img, 0, 0, w, h); return c.toDataURL('image/' + type, 0.9);
    }, [code, w, h, type]);
    writeFileSync(root + file, Buffer.from(url.split(',')[1], 'base64'));
  }
}));
await b.close();
