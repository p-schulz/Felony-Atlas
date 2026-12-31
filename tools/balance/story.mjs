// The page for the story: missions, what is said in them, the comic pages it is said on, and the German of all that.
// The English text is the key of its translation, so whoever changes one here takes the German along.
import { h, tip, say } from '/ui.mjs'
import * as calc from '/calc.mjs'
import * as P from '/pages.mjs'

const $ = s => document.querySelector(s)
const NAMES = ['story', 'comic', 'de']
let D, now, base, cur = {}, undo = [], redo = [], stamp = '', hash = {}, pending = new Set(), busy = 0
let tongue = 'en', chosen = null, redraws = [], fine = new Set(), openPages = new Set()
try { fine = new Set(JSON.parse(localStorage.getItem('story.fine') ?? '[]')) } catch { }
const V = () => now.story, C = () => now.comic, DE = () => now.de

// ---------- documents ----------
async function load() {
	const r = await fetch('/api/story'); D = await r.json()
	if (!r.ok) throw new Error(D)
	now = D.now; base = D.base; hash = D.hash; stamp = D.stamp
	for (const n of NAMES) cur[n] = JSON.stringify(now[n])
	calls = null
}
/** Everything that changes something goes through here: it can be taken back and is written. */
function edit(fn, draw = true) {
	calls = null
	const used = new Set(texts().map(t => t.en))
	fn()
	calls = null
	// Nobody says it any more, here or in the scripts: its German goes too.
	const still = new Set(texts().map(t => t.en)), code = new Set(D.code)
	for (const t of used) if (!still.has(t) && !code.has(t)) delete DE()[t]
	const back = {}
	for (const n of NAMES) { const t = JSON.stringify(now[n]); if (t !== cur[n]) { back[n] = [cur[n], t]; cur[n] = t; pending.add(n) } }
	if (!Object.keys(back).length) return
	undo.push(back); if (undo.length > 80) undo.shift()
	redo = []; save(); draw ? render() : light()
}
function step(from, to, k) {
	const q = from.pop()
	if (!q) return
	for (const n in q) { cur[n] = q[n][k]; now[n] = JSON.parse(cur[n]); pending.add(n) }
	calls = null; to.push(q); save(); render()
}
let timer
function save() { clearTimeout(timer); timer = setTimeout(send, 250) }
async function send() {
	if (busy) return save()
	if (!pending.size) return
	busy++
	const l = [...pending]; pending.clear()
	try {
		const r = await fetch('/api/story', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ docs: Object.fromEntries(l.map(n => [n, now[n]])), from: hash }) })
		const d = await r.json()
		if (!r.ok) throw new Error(d)
		Object.assign(hash, d.hash); stamp = d.stamp; say('Saved')
	} catch (e) {
		say('Not saved: ' + e.message, true)
		if (/meanwhile/.test(e.message)) { await load(); undo = []; redo = []; render() } else l.forEach(n => pending.add(n))
	} finally { busy-- }
}
async function show(q) {
	if (pending.size || busy) { clearTimeout(timer); await send() }
	const r = await fetch('/api/show', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(q) })
	say(r.ok ? 'Asked the game. It has to run from the project, with a world loaded.' : 'That did not work', !r.ok)
}

// ---------- texts ----------
const isLines = v => Array.isArray(v) && v.length > 0 && v.every(l => Array.isArray(l) && l.length >= 2 && l.length <= 3 && typeof l[0] === 'string' && typeof l[1] === 'string' && V().characters[l[0]])
const TEXT = ['title', 'label', 'text', 'brief', 'detail', 'job', 'look']
let calls = null
/** Every text of story and comic that somebody reads: [{ en, where, go }]. */
function texts() {
	if (calls) return calls
	const out = [], add = (en, where, go) => { if (en) out.push({ en, where, go }) }
	for (const m of V().missions) {
		const go = 'm=' + m.id
		const walk = v => { if (isLines(v)) v.forEach(l => add(l[1], m.title, go)); else if (Array.isArray(v)) v.forEach(walk); else if (v && typeof v === 'object') for (const [k, q] of Object.entries(v)) if (typeof q === 'string') { if (TEXT.includes(k) || k === 'who') add(q, m.title, go) } else walk(q) }
		walk(m)
		const c = C().missions[m.id]
		if (c) { add(c.open, m.title, go); (c.meet ?? []).forEach(t => add(t, m.title, go)); Object.values(c.laid ?? {}).flat().forEach(q => q.panels.forEach(p => add(p.nar, m.title, go))) }
	}
	for (const [k, c] of Object.entries(V().characters)) { add(c.name, 'People', 'people'); add(c.card, 'People', 'people') }
	for (const f of Object.values(V().factions)) add(f.name, 'People', 'people')
	V().acts.forEach(a => add(a, 'Acts', 'prologue'))
	C().acts.forEach(a => a.lines.forEach(t => add(t, 'Acts', 'prologue')))
	C().prologue.forEach(q => q.panels.forEach(p => { add(p.nar, 'Prologue', 'prologue'); if (p.say) add(p.say[1], 'Prologue', 'prologue') }))
	return calls = out
}
/** Puts another English text for one: its German comes along, and what comic.json knows it by. put: writes the new one. */
function retell(old, neu, put) {
	if (old === neu) return
	const de = DE()
	const german = de[old]
	put(neu)
	if (german !== undefined && neu && !(neu in de)) {
		// In its old place, so that what belongs together stays together.
		const l = Object.entries(de)
		for (const k in de) delete de[k]
		for (const [k, v] of l) { de[k] = v; if (k === old) de[neu] = german }
	}
	if (C().still[old]) { C().still = Object.fromEntries(Object.entries(C().still).map(([k, v]) => [k === old ? neu : k, v])) }
	const i = C().aside.findIndex(a => old && old.startsWith(a))
	if (i >= 0 && !neu.startsWith(C().aside[i])) C().aside[i] = neu
}
const baseGerman = () => { const by = new Map(); for (const [k, v] of Object.entries(base.de)) if (!(k in DE())) by.set(v, k); return by }
/** What is wrong with a translation: '' if nothing. */
function flaw(en, de, old = baseGerman()) {
	if (de === undefined || de === '') return 'missing'
	const marks = t => (t.match(/%(?:\.\d+)?[sdf]|\{(?!car\}|[dD]e[rnm]\}|[eE]in(?:en)?\})[a-zA-Z][a-z]*\}/g) ?? []).sort().join(' ')
	if (marks(en) !== marks(de)) return `differs in ${[marks(en), marks(de)].map(t => t || 'nothing').join(' and ')}`
	if (!(en in base.de) && old.has(de) && !fine.has(en + '|' + de)) return 'is that of the old text'
	return ''
}
function both(en, put, { rows = 1, what = 'Text', none = '' } = {}) {
	const de = DE()[en], bad = en ? flaw(en, de) : ''
	const a = h('textarea', { rows, 'aria-label': what + ', English', placeholder: none || 'English', onchange: e => { const v = e.target.value.trim(); edit(() => retell(en, v, put)) } }); a.value = en ?? ''
	const b = h('textarea', { rows, 'aria-label': what + ', German', placeholder: 'German', class: bad === 'missing' ? 'none' : bad ? 'check' : '', disabled: !en, title: bad ? 'German ' + bad : '', onchange: e => { const v = e.target.value.trim(); if (bad && v) { fine.add(en + '|' + v) } edit(() => { if (v) DE()[en] = v; else delete DE()[en] }) } }); b.value = de ?? ''
	return h('div', {}, h('div', { class: 'two-tongues' }, a, b), bad && bad !== 'missing' ? h('div', { class: 'small', style: 'text-align:right' }, h('span', { class: 'soft' }, `German ${bad} `), /old text/.test(bad) ? h('button', { style: 'min-height:22px;padding:0 6px', onclick: () => { fine.add(en + '|' + de); try { localStorage.setItem('story.fine', JSON.stringify([...fine])) } catch { } render() } }, 'Still fits') : '') : '')
}
/** As the preview says it. */
const PUT = { en: { at: 'on Mill Road', car: 'red van' }, de: { at: 'in der Mühlstraße', der: 'der rote Transporter', den: 'den roten Transporter', dem: 'dem roten Transporter', ein: 'ein roter Transporter', einen: 'einen roten Transporter', car: 'roter Transporter' } }
const tr = t => tongue === 'de' ? DE()[t] ?? t : t
const said = t => tr(t).replace(/\{(\w+)\}/g, (all, k) => { const l = PUT[tongue][k.toLowerCase()]; return !l ? '[' + k + ']' : k[0] !== k[0].toLowerCase() ? l[0].toUpperCase() + l.slice(1) : l }).replace(/(^|\. )(on|in) (?=Mill|der M)/g, (_, a, b) => a + b[0].toUpperCase() + b.slice(1) + ' ')
const person = k => V().characters[k]?.name ?? k

// ---------- pictures ----------
const images = new Map()
function pic(n) {
	if (!images.has(n)) { const i = new Image(); images.set(n, null); if (D.pics.includes(n)) { i.onload = () => { images.set(n, i); clearTimeout(pic.t); pic.t = setTimeout(() => redraws.forEach(f => f()), 30) }; i.src = `/pic/${n}.webp` } }
	return images.get(n)
}
const places = () => D.pics.filter(p => /^[pt]-/.test(p)).map(p => p.startsWith('p-') ? p.slice(2) : p)
const moods = who => D.pics.filter(p => p.startsWith(`f-${who}-`)).map(p => p.slice(2))
const THING = { 't-phone': 'telephone', 't-radio': 'radio', 't-tape': 'tape', 't-letter': 'letter', 't-parcel': 'parcel', 't-photo': 'photo', 't-scanner': 'scanner', 't-bolt': 'bolt' }
const thumbs = (l, v, put, faces = false) => h('div', { class: 'thumbs' + (faces ? ' faces' : ''), role: 'group' }, l.map(n => h('button', { 'aria-pressed': String(n === v), title: n, onclick: () => put(n) }, h('img', { src: `/pic/${faces ? 'f-' + n : n.startsWith('t-') ? n : 'p-' + n}.webp`, alt: '', loading: 'lazy' }), faces ? n.split('-')[1] : THING[n] ?? n)))

// ---------- one sequence on its pages ----------
/** seq: { m, part, n, lines: () => the lines of the story, cast }; for the prologue { prologue: true }. */
const key = q => q.prologue ? 'prologue' : q.m.id + '/' + q.part + (q.part === 'at' ? q.n : '')
const slot = q => q.part + (q.part === 'at' ? q.n : '')
function layout(q) {
	if (q.prologue) return P.lay(C().prologue, [], C(), D.stage, said)
	const raw = q.lines(), how = { part: q.part, mission: q.m, n: q.n, cast: q.cast, raw: raw.map(l => l[1]) }
	return P.write(raw.map(l => ({ who: l[0], text: said(l[1]) })), how, C(), D.stage, said)
}
const laid = q => q.prologue ? C().prologue : C().missions[q.m.id]?.laid?.[slot(q)] ?? null
const whole = q => q.prologue || !!P.hand(C().missions[q.m.id] ?? {}, { part: q.part, n: q.n, raw: q.lines().map(l => l[1]) })
function comic(q) {
	const box = h('div'), pages = h('div', { class: 'pages' + (laid(q) ? ' edit' : '') })
	const list = layout(q)
	list.forEach((pg, i) => {
		const c = h('canvas', { width: 1600, height: 900, tabindex: 0, 'aria-label': `Page ${i + 1}: ` + pg.boxes.map(b => b.text).join(' ') }), ctx = c.getContext('2d')
		let placed
		const paint = () => { placed = P.place(ctx, pg, D.stage, w => tr(person(w))); const on = chosen?.key === key(q) ? pg.panels.findIndex(p => p.at && p.at[0] === chosen.at[0] && p.at[1] === chosen.at[1]) : -1; P.draw(ctx, pg, placed, D.stage, pic, 9, on < 0 ? null : on) }
		redraws.push(paint); paint()
		if (laid(q)) drag(c, ctx, pg, () => placed, paint, q)
		else c.onclick = () => play(list, i)
		const p = pg.from !== undefined && laid(q)?.[pg.from]
		pages.append(h('figure', {}, c, h('figcaption', {}, `Page ${i + 1}`, p ? [h('label', {}, h('input', { type: 'checkbox', checked: !!p.torn, style: 'min-height:16px', onchange: e => edit(() => { if (e.target.checked) p.torn = true; else delete p.torn }) }), 'torn, things go wrong'), h('button', { style: 'min-height:24px;padding:0 7px', onclick: () => edit(() => { p.panels.push({ in: p.panels.at(-1)?.in ?? 'street' }); chosen = { key: key(q), q, at: [pg.from, p.panels.length - 1] } }) }, 'Add a panel')] : '')))
	})
	const bar = h('div', { class: 'bar' }, h('button', { onclick: () => play(list, 0) }, 'Play here'),
		q.prologue ? '' : h('button', { onclick: () => show({ mission: q.m.id, part: q.part, n: q.n }) }, 'Show in the game'),
		q.prologue ? h('button', { onclick: () => edit(() => C().prologue.push({ panels: [{ in: 'street' }] })) }, 'Add a page')
			: laid(q) ? [h('button', { onclick: () => edit(() => laid(q).push({ panels: [{ in: 'street' }] })) }, 'Add a page'), h('button', { onclick: () => { if (confirm('Lay it out automatically again? What was done by hand is lost (Undo brings it back).')) edit(() => { const m = C().missions[q.m.id]; delete m.laid[slot(q)]; if (!Object.keys(m.laid).length) delete m.laid; chosen = null }) } }, 'Automatic again')]
				: h('button', { onclick: () => edit(() => { (C().missions[q.m.id].laid ??= {})[slot(q)] = P.asHand(list); chosen = { key: key(q), q, at: [0, 0] } }) }, 'Lay out by hand'),
		h('span', { class: 'soft small' }, laid(q) ? 'Click a panel. Drag a face or the picture; the wheel makes it larger.' : 'Laid out by the game from who speaks and where. Click a page to play it.'))
	if (laid(q) && !whole(q)) bar.append(h('p', { class: 'warn', style: 'flex-basis:100%' }, 'A line of the talk is on none of the pages laid out by hand. The game shows the automatic ones until it is.'))
	box.append(bar, pages)
	return box
}
function drag(c, ctx, pg, placed, paint, q) {
	const where = e => { const r = c.getBoundingClientRect(); return [(e.clientX - r.left) / r.width * 1600, (e.clientY - r.top) / r.height * 900] }
	const at = ([x, y]) => { for (let i = pg.panels.length - 1; i >= 0; i--) { const p = new Path2D(); placed().frames[i].poly.forEach((v, n) => n ? p.lineTo(...v) : p.moveTo(...v)); ctx.setTransform(1, 0, 0, 1, 0, 0); if (ctx.isPointInPath(p, x, y)) return i } return -1 }
	const source = i => { const a = pg.panels[i].at; return laid(q)[a[0]].panels[a[1]] }
	let hold = null
	const freeze = i => { const s = source(i), p = pg.panels[i]; if (s.face || !s.figs) { s.figs = p.figs.map(f => ({ who: f.pic.slice(2), x: +f.x.toFixed(3), y: f.y, k: f.k, ...(f.flip ? { flip: true } : {}) })); delete s.face; p.set = true } return s }
	c.addEventListener('pointerdown', e => {
		const w = where(e), i = at(w)
		if (i < 0) return
		const f = placed().frames[i], p = pg.panels[i]
		chosen = { key: key(q), q, at: p.at }
		let fig = -1
		p.figs.forEach((g, n) => { const o = P.figure(f, g); if (Math.hypot(w[0] - o.at[0], w[1] - o.at[1]) < o.head * 0.75) fig = n })
		hold = { i, fig, w, f, moved: false, x: p.figs[fig]?.x, y: p.figs[fig]?.y, mid: [...p.mid], scale: P.ground(f).a }
		c.setPointerCapture(e.pointerId); redraws.forEach(f => f()); inspector()
	})
	c.addEventListener('pointermove', e => {
		if (!hold) return
		const w = where(e), d = [w[0] - hold.w[0], w[1] - hold.w[1]], p = pg.panels[hold.i]
		if (!hold.moved && Math.hypot(...d) < 6) return
		hold.moved = true
		if (hold.fig >= 0) { const g = p.figs[hold.fig]; g.x = Math.round((hold.x + d[0] / hold.f.box.w) * 1000) / 1000; g.y = Math.round((hold.y + d[1] / hold.f.box.h) * 1000) / 1000 }
		else if (!p.place.startsWith('t-')) { p.mid = [Math.round(hold.mid[0] - d[0] / hold.scale), Math.round(hold.mid[1] - d[1] / hold.scale)]; p.fixed = true; p.wide = Math.round(hold.f.wide) }
		paint()
	})
	const put = () => {
		if (!hold) return
		const { i, fig, moved } = hold, p = pg.panels[i]; hold = null
		if (!moved) return
		edit(() => { if (fig >= 0) { const s = freeze(i); Object.assign(s.figs[fig], { x: p.figs[fig].x, y: p.figs[fig].y }) } else if (p.fixed) source(i).mid = [...p.mid, p.wide] })
	}
	c.addEventListener('pointerup', put); c.addEventListener('pointercancel', () => { hold = null })
	let later
	c.addEventListener('wheel', e => {
		if (!chosen || chosen.key !== key(q)) return
		const w = where(e), i = at(w)
		if (i < 0 || pg.panels[i].at.join() !== chosen.at.join()) return
		e.preventDefault()
		const p = pg.panels[i], f = placed().frames[i], by = e.deltaY > 0 ? 0.96 : 1.04
		let fig = -1
		p.figs.forEach((g, n) => { const o = P.figure(f, g); if (Math.hypot(w[0] - o.at[0], w[1] - o.at[1]) < o.head * 0.9) fig = n })
		if (fig >= 0) p.figs[fig].k = Math.round(Math.min(3, Math.max(0.15, p.figs[fig].k * by)) * 1000) / 1000
		else if (!p.place.startsWith('t-')) { p.wide = Math.round(Math.min(1600, Math.max(250, f.wide / by))); p.fixed = true }
		paint(); clearTimeout(later)
		later = setTimeout(() => edit(() => { if (fig >= 0) freeze(i).figs[fig].k = p.figs[fig].k; else if (p.fixed) source(i).mid = [...p.mid.map(Math.round), p.wide] }), 350)
	}, { passive: false })
	c.addEventListener('keydown', e => { if (e.key !== 'Enter' && e.key !== ' ') return; e.preventDefault(); const n = chosen?.key === key(q) ? pg.panels.findIndex(p => p.at.join() === chosen.at.join()) : -1; chosen = { key: key(q), q, at: pg.panels[(n + 1) % pg.panels.length].at }; redraws.forEach(f => f()); inspector() })
}
/** As one reads it in the game: a panel after the other, as long as its words take. */
let playing = 0
function play(list, from) {
	const e = $('#stage'), c = e.querySelector('canvas'), ctx = c.getContext('2d'), id = ++playing
	let i = from, n = 0, t
	const paint = () => { if (playing === id) P.draw(ctx, list[i], P.place(ctx, list[i], D.stage, w => tr(person(w))), D.stage, pic, n) }
	const next = () => {
		clearTimeout(t)
		if (playing !== id) return
		if (n < list[i].panels.length) n++; else if (i + 1 < list.length) { i++; n = 1 } else return stop()
		paint(); t = setTimeout(next, 1100 + list[i].boxes.filter(b => b.panel === n - 1).reduce((a, b) => a + b.text.length, 0) / 17 * 1000 + (n === list[i].panels.length ? 900 : 0))
	}
	const stop = () => { playing++; clearTimeout(t); e.classList.remove('on'); removeEventListener('keydown', press, true) }
	const press = k => { k.preventDefault(); k.stopPropagation(); k.key === 'Escape' ? stop() : next() }
	e.classList.add('on'); e.onclick = next; addEventListener('keydown', press, true); redraws.push(paint); next()
}
function inspector() {
	const e = $('#side')
	if (!e) return
	const q = chosen?.q, pages = q && laid(q), s = pages?.[chosen.at[0]]?.panels[chosen.at[1]]
	if (!s) { e.replaceChildren(h('h2', {}, 'No panel chosen'), h('p', { class: 'soft' }, 'Pages laid out by hand can be changed panel by panel: click one.'), h('p', { class: 'soft small' }, 'Conditions of a line: a mission or a flag that has to be done, !flag that must not, n>5 or n<6 for how often Mika refused. Several with commas.')); return }
	const [a, i] = chosen.at, list = pages[a].panels, set = fn => edit(fn), lines = q.lines?.() ?? []
	// What stands there now, also where nobody has said it yet.
	const seen = layout(q).flatMap(p => p.panels).find(p => p.at?.join() === chosen.at.join())
	const figs = () => { if (!s.figs) { s.figs = (seen?.figs ?? []).map(f => ({ who: f.pic.slice(2), x: +f.x.toFixed(3), y: f.y, k: f.k, ...(f.flip ? { flip: true } : {}) })); delete s.face } return s.figs }
	const shown = s.figs ?? seen?.figs.map(f => ({ who: f.pic.slice(2), x: f.x, y: f.y, k: f.k, flip: f.flip })) ?? []
	const people = Object.keys(V().characters).filter(k => D.pics.includes(`f-${k}-calm`))
	const num = (t, v, lo, hi, by, put) => h('label', { class: 'stack' }, t, h('input', { type: 'range', min: lo, max: hi, step: by, value: v, onchange: x => set(() => put(+x.target.value)) }))
	const go = (b, j) => { chosen = { ...chosen, at: [b, j] } }
	e.replaceChildren(h('div', {}, h('h2', {}, `Page ${a + 1}, panel ${i + 1}`),
		h('div', { class: 'chips' }, h('button', { disabled: !a && !i, onclick: () => set(() => { list.splice(i, 1); if (i) { list.splice(i - 1, 0, s); go(a, i - 1) } else { pages[a - 1].panels.push(s); go(a - 1, pages[a - 1].panels.length - 1); if (!list.length) pages.splice(a, 1) } }) }, 'Earlier'),
			h('button', { disabled: a === pages.length - 1 && i === list.length - 1, onclick: () => set(() => { list.splice(i, 1); if (i < list.length) { list.splice(i + 1, 0, s); go(a, i + 1) } else { pages[a + 1].panels.unshift(s); go(a + 1, 0); if (!list.length) { pages.splice(a, 1); go(a, 0) } } }) }, 'Later'),
			h('button', { disabled: list.length > 4, onclick: () => set(() => { list.splice(i + 1, 0, { in: s.in }); go(a, i + 1) }) }, 'New after it'),
			i ? h('button', { onclick: () => set(() => { pages.splice(a + 1, 0, { panels: list.splice(i) }); go(a + 1, 0) }) }, 'New page from here') : '',
			h('button', { disabled: pages.length === 1 && list.length === 1, onclick: () => set(() => { list.splice(i, 1); if (!list.length) pages.splice(a, 1); chosen = null }) }, 'Delete')),
		h('h3', {}, 'What is said'),
		q.prologue ? h('div', { class: 'stack' }, h('select', { 'aria-label': 'Who says it', onchange: x => set(() => { const w = x.target.value, t = s.say?.[1] ?? s.nar ?? ''; delete s.say; delete s.nar; if (w) s.say = [w, t]; else s.nar = t }) }, h('option', { value: '' }, 'Mika tells it'), Object.keys(V().characters).map(k => h('option', { value: k, selected: s.say?.[0] === k }, person(k)))), both(s.say ? s.say[1] : s.nar ?? '', v => { if (s.say) s.say[1] = v; else if (v) s.nar = v; else delete s.nar }, { rows: 2 }))
			: [h('div', { class: 'stack' }, h('select', { 'aria-label': 'Which line', onchange: x => set(() => { const v = x.target.value; if (v === '') { delete s.line; delete s.thought } else s.line = +v }) }, h('option', { value: '' }, 'nothing of the talk'), lines.map((l, n) => h('option', { value: n, selected: s.line === n }, `${n + 1}. ${person(l[0])}: ${l[1].slice(0, 44)}`))), s.line !== undefined ? h('label', { class: 'small' }, h('input', { type: 'checkbox', checked: !!s.thought, onchange: x => set(() => { if (x.target.checked) s.thought = true; else delete s.thought }) }), 'as a thought, without a name') : ''),
				h('h3', {}, 'What Mika thinks about it'), both(s.nar ?? '', v => { if (v) s.nar = v; else delete s.nar }, { rows: 2, none: 'Nothing' })],
		h('h3', {}, 'Where'), thumbs(places(), s.in, n => set(() => { s.in = n; delete s.mid })),
		s.in.startsWith('t-') ? '' : [h('label', { class: 'small', style: 'margin-top:6px' }, h('input', { type: 'checkbox', checked: !!s.dark, onchange: x => set(() => { if (x.target.checked) s.dark = true; else delete s.dark }) }), 'the lights are out'),
			num('How much of it one sees', seen?.wide ?? 1180, 250, 1600, 10, v => { s.mid = [...(s.mid ?? seen.mid).slice(0, 2).map(Math.round), v] }), s.mid ? h('button', { onclick: () => set(() => delete s.mid) }, 'As the game would') : '',
			D.stage.ground[s.in] ? [h('h3', {}, 'Small, in the place'), h('div', { class: 'chips' }, (s.far ?? []).map((w, n) => h('span', { class: 'chip' }, person(w), h('button', { 'aria-label': 'Remove', onclick: () => set(() => { s.far.splice(n, 1); if (!s.far.length) delete s.far }) }, '×'))), (s.far?.length ?? 0) < 4 ? h('select', { 'aria-label': 'Add somebody', onchange: x => set(() => (s.far ??= []).push(x.target.value)) }, h('option', { value: '' }, 'Add …'), Object.keys(V().characters).map(k => h('option', { value: k }, person(k)))) : '')] : ''],
		h('h3', {}, 'Large, in front'),
		shown.map((f, n) => { const who = f.who.split('-')[0], up = g => set(() => Object.assign(figs()[n], g)); return h('div', { class: 'step' }, h('div', { class: 'chips' }, h('select', { 'aria-label': 'Who', onchange: x => up({ who: x.target.value + '-calm' }) }, people.map(k => h('option', { value: k, selected: k === who }, person(k)))), h('button', { onclick: () => set(() => { const g = figs()[n]; if (g.flip) delete g.flip; else g.flip = true }) }, 'Mirror'), h('button', { onclick: () => set(() => { figs().splice(n, 1) }) }, 'Remove')), thumbs(moods(who), f.who, m => up({ who: m }), true), num('Size', f.k, 0.2, 2.5, 0.01, v => up({ k: v }))) }),
		shown.length < 3 ? h('button', { onclick: () => set(() => figs().push({ who: 'self-calm', x: shown.length ? 0.3 : 0.6, y: 0.44, k: 0.5 })) }, 'Add a figure') : ''))
}

// ---------- what is said ----------
const speakers = () => Object.keys(V().characters)
/** Lines of o[k]. Looking at them changes nothing: a list that is not there comes with the first line. */
function talk(o, k, { seq = null, name = 'Line' } = {}) {
	const list = o[k] ?? []
	// Pages laid out by hand know a line by its number.
	const move = fn => { if (seq && laid(seq)) for (const q of laid(seq)) for (const p of q.panels) if (p.line !== undefined) { const n = fn(p.line); if (n === null) { delete p.line; delete p.thought } else p.line = n } }
	const row = (l, i) => h('div', { class: 'line' }, h('select', { 'aria-label': `${name} ${i + 1}: who`, onchange: e => edit(() => l[0] = e.target.value) }, speakers().map(k => h('option', { value: k, selected: k === l[0] }, person(k)))),
		h('div', {}, both(l[1], v => l[1] = v, { what: `${name} ${i + 1}` }), h('div', { class: 'under' }, h('label', {}, 'only if', h('input', { value: l[2] ?? '', placeholder: 'always', 'aria-label': 'Condition', onchange: e => edit(() => { const v = e.target.value.replace(/\s/g, ''); if (v) l[2] = v; else l.length = 2 }) })),
			seq ? h('label', {}, h('input', { type: 'checkbox', style: 'min-height:16px', checked: C().aside.some(a => l[1].startsWith(a)), onchange: e => edit(() => { C().aside = C().aside.filter(a => !l[1].startsWith(a)); if (e.target.checked) C().aside.push(l[1]) }) }), 'only thought') : '')),
		h('div', { class: 'tools' }, h('button', { title: 'Up', 'aria-label': 'Up', disabled: !i, onclick: () => edit(() => { list.splice(i - 1, 0, ...list.splice(i, 1)); move(n => n === i ? i - 1 : n === i - 1 ? i : n) }) }, '↑'), h('button', { title: 'Down', 'aria-label': 'Down', disabled: i === list.length - 1, onclick: () => edit(() => { list.splice(i + 1, 0, ...list.splice(i, 1)); move(n => n === i ? i + 1 : n === i + 1 ? i : n) }) }, '↓'),
			h('button', { title: 'New line after it', 'aria-label': 'New line after it', onclick: () => edit(() => { list.splice(i + 1, 0, [l[0], 'New line.']); DE()['New line.'] ??= 'Neue Zeile.'; move(n => n > i ? n + 1 : n); onPage(i + 1) }) }, '+'), h('button', { title: 'Delete', 'aria-label': 'Delete', onclick: () => edit(() => { list.splice(i, 1); move(n => n === i ? null : n > i ? n - 1 : n) }) }, '×')))
	// Straight onto the pages laid out by hand, after the line before it.
	const onPage = n => { if (!seq || !laid(seq)) return; for (const q of laid(seq)) { const k = q.panels.findIndex(p => p.line === n - 1); if (k >= 0) { const b = structuredClone(q.panels[k]); delete b.nar; b.line = n; q.panels.splice(k + 1, 0, b); if (q.panels.length > 5) laid(seq).splice(laid(seq).indexOf(q) + 1, 0, { panels: q.panels.splice(3) }); return } } laid(seq).at(-1).panels.push({ in: 'street', line: n }) }
	return h('div', {}, list.map(row), list.length ? '' : h('button', { onclick: () => edit(() => { (o[k] ??= []).push(['dispatch', 'New line.']); DE()['New line.'] ??= 'Neue Zeile.' }) }, 'First line'))
}
function sequence(q) {
	const c = C().missions[q.m.id], k = key(q), on = openPages.has(k)
	if (!c) return ''
	if (!q.lines().length) return ''
	const opt = (l, v, none) => [h('option', { value: '' }, none), l.map(p => h('option', { value: p, selected: p === v }, THING['t-' + p] ?? p))]
	const place = (t, v, put) => h('label', { class: 'small' }, t, h('select', { onchange: e => edit(() => put(e.target.value)) }, opt(places().filter(p => !p.startsWith('t-')), v, 'where they usually are')))
	const cast = [...new Set(q.lines().map(l => l[0]))].filter(w => moods(w).length)
	const auto = laid(q) ? '' : h('div', { class: 'chips' },
		q.part === 'in' ? place('Place', c.in, v => { if (v) c.in = v; else delete c.in }) : q.part === 'out' ? place('Place', c.out, v => { if (v) c.out = v; else delete c.out }) : place('Place', c.at?.[q.n], v => { const l = c.at ??= []; while (l.length < q.n) l.push(l.at(-1) ?? 'street'); if (v) l[q.n] = v; else l.length = Math.min(l.length, q.n); if (!l.length) delete c.at }),
		q.part === 'in' ? h('label', { class: 'small' }, 'Last panel', h('select', { onchange: e => edit(() => { if (e.target.value) c.thing = e.target.value; else delete c.thing }) }, opt(Object.keys(THING).map(t => t.slice(2)), c.thing, 'who speaks'))) : '',
		h('label', { class: 'small' }, h('input', { type: 'checkbox', checked: (c.beat ?? []).includes(q.part), onchange: e => edit(() => { const l = new Set(c.beat ?? []); e.target.checked ? l.add(q.part) : l.delete(q.part); if (l.size) c.beat = [...l]; else delete c.beat }) }), 'torn page'),
		cast.filter(w => w !== 'self').map(w => h('label', { class: 'small' }, person(w), h('select', { onchange: e => edit(() => { const l = c.mood ??= {}; if (e.target.value) l[w] = e.target.value; else delete l[w]; if (!Object.keys(l).length) delete c.mood }) }, h('option', { value: '' }, 'usual face'), ['calm', 'hard', 'worn'].map(t => h('option', { value: t, selected: c.mood?.[w] === t }, t))))))
	const thought = laid(q) || q.part === 'out' ? '' : h('div', { class: 'stack' }, 'What Mika thinks first', q.part === 'in' ? both(c.open ?? '', v => c.open = v) : both(c.meet?.[q.n] ?? '', v => { const l = c.meet ??= []; while (l.length < q.n) l.push(''); l[q.n] = v; while (l.length && !l.at(-1)) l.pop(); if (!l.length) delete c.meet }, { none: 'Nothing' }))
	return h('details', { open: on, ontoggle: e => { if (e.target.open === openPages.has(k)) return; e.target.open ? openPages.add(k) : openPages.delete(k); render() } }, h('summary', {}, 'Comic pages', laid(q) ? ' · by hand' : ''), on ? [thought, auto, comic(q)] : '')
}

// ---------- a mission ----------
const SKIP = ['type', 'label', 'text', 'say', 'done', 'talk', 'scene', 'options', 'also', 'sub']
const LISTS = ['scene', 'talk', 'say', 'done'], LISTED = { say: 'Said at the start', done: 'Said when it is done', scene: 'The talk', talk: 'On the way' }
/** What steps of a type have anywhere in the story: field -> an example. */
function fieldsOf(type) { const out = {}; for (const m of V().missions) for (const s of calc.flat(m.steps)) if (s.type === type) for (const [k, v] of Object.entries(s)) if (k !== 'type') out[k] ??= v; return out }
const valuesOf = k => [...new Set(V().missions.flatMap(m => calc.flat(m.steps)).map(s => s[k]).filter(v => typeof v === 'string'))].sort()
function field(o, k, v) {
	const label = (...e) => h('label', {}, k.replace(/_/g, ' '), ...e), set = x => edit(() => o[k] = x), drop = h('button', { title: 'Without it', 'aria-label': `Without ${k}`, style: 'min-height:22px;padding:0 7px;align-self:start', onclick: e => { e.preventDefault(); edit(() => delete o[k]) } }, '×')
	if (typeof v === 'boolean') return h('label', { style: 'flex-direction:row;align-items:center' }, h('input', { type: 'checkbox', checked: v, onchange: e => edit(() => { if (e.target.checked) o[k] = true; else delete o[k] }) }), k)
	if (typeof v === 'number') return label(h('div', { style: 'display:flex;gap:4px' }, h('input', { type: 'number', step: 'any', value: v, onchange: e => { if (Number.isFinite(e.target.valueAsNumber)) set(e.target.valueAsNumber) } }), drop))
	if (Array.isArray(v) && v.length === 2 && v.every(n => typeof n === 'number')) return label(h('div', { style: 'display:flex;gap:4px' }, v.map((n, i) => h('input', { type: 'number', step: 'any', value: n, 'aria-label': `${k} ${i + 1}`, onchange: e => { if (Number.isFinite(e.target.valueAsNumber)) edit(() => v[i] = e.target.valueAsNumber) } })), drop))
	if (k === 'with' || k === 'faction') return label(h('select', { onchange: e => set(e.target.value) }, Object.entries(k === 'with' ? V().characters : V().factions).map(([i, c]) => h('option', { value: i, selected: i === v }, c.name))))
	if (Array.isArray(v) && v.every(q => typeof q === 'string')) {
		const all = k === 'guns' ? D.weapons : k === 'car' ? ['car', 'van', 'bus', 'truck', 'motorcycle', 'taxi'] : null
		return h('div', { class: 'stack' }, k, h('div', { class: 'chips' }, v.map((q, i) => h('span', { class: 'chip' }, q, h('button', { 'aria-label': 'Remove', disabled: v.length < 2, onclick: () => edit(() => v.splice(i, 1)) }, '×'))), all ? h('select', { 'aria-label': `Add to ${k}`, onchange: e => edit(() => v.push(e.target.value)) }, h('option', {}, 'Add …'), all.map(q => h('option', { value: q }, q))) : ''))
	}
	if (typeof v === 'string' && ['detail', 'job', 'look', 'who'].includes(k)) return h('div', { class: 'stack all' }, k, both(v, set, { what: k }))
	if (typeof v === 'string') { const l = valuesOf(k); return label(h('div', { style: 'display:flex;gap:4px' }, l.length && k !== 'color_car' ? h('select', { onchange: e => set(e.target.value) }, l.map(q => h('option', { value: q, selected: q === v }, q))) : h('input', { value: v, onchange: e => set(e.target.value) }), drop)) }
	return label(h('input', { value: JSON.stringify(v), onchange: e => { try { set(JSON.parse(e.target.value)) } catch { say('That is no JSON', true) } } }))
}
const FIRST = { near: [60, 200], label: 'New step', scene: () => [['self', 'New line.']], talk: () => [['self', 'New line.']], options: () => [{ text: 'Yes', steps: [], sets: [] }, { text: 'No', steps: [], sets: [] }], text: 'What now?' }
const MUST = { go: ['label', 'near'], do: ['what', 'label'], meet: ['label', 'with', 'near', 'scene'], ride: ['label', 'with', 'near', 'talk'], choice: ['text', 'options'], lose_heat: ['min', 'label'], survive: ['label', 'secs', 'n', 'faction', 'guns'], take_out: ['n', 'faction', 'guns', 'near', 'label'], steal: ['car', 'label'], deliver: ['label', 'near'], fetch: ['label', 'near', 'guards', 'faction', 'guns'], chase: ['label', 'near', 'hp', 'color_car'], tail: ['label', 'near', 'secs', 'color_car'], hack: ['label', 'n', 'near'], smash: ['what', 'n', 'label', 'near'], wreck: ['label', 'guards', 'faction', 'car', 'guns'] }
function fresh(type) {
	const all = fieldsOf(type), out = { type }
	for (const k of MUST[type] ?? Object.keys(all).filter(k => !['say', 'done'].includes(k))) { const f = FIRST[k]; out[k] = structuredClone(typeof f === 'function' ? f() : f ?? all[k]) }
	if (out.label && !(out.label in DE())) DE()[out.label] = 'Neuer Schritt'
	return out
}
function steps(m, o, top = true) {
	const list = o.steps ?? []
	const types = [...new Set(V().missions.flatMap(q => calc.flat(q.steps)).map(s => s.type))].sort()
	const adder = i => h('select', { 'aria-label': 'Add a step', onchange: e => edit(() => { shiftTalks(m, () => (o.steps ??= []).splice(i, 0, fresh(e.target.value))) }) }, h('option', { value: '' }, 'Add a step …'), types.map(t => h('option', { value: t }, t.replace('_', ' '))))
	return h('div', {}, list.map((s, i) => {
		const unused = Object.entries(fieldsOf(s.type)).filter(([k]) => !(k in s))
		const n = s.type === 'meet' && top ? m.steps.filter(q => q.type === 'meet').indexOf(s) : -1
		return h('section', { class: 'step' }, h('header', {}, h('b', {}, `${i + 1}. ${s.type.replace('_', ' ')}`), h('span', { class: 'push' }), h('div', { class: 'tools' }, h('button', { 'aria-label': 'Up', disabled: !i, onclick: () => edit(() => shiftTalks(m, () => list.splice(i - 1, 0, ...list.splice(i, 1)))) }, '↑'), h('button', { 'aria-label': 'Down', disabled: i === list.length - 1, onclick: () => edit(() => shiftTalks(m, () => list.splice(i + 1, 0, ...list.splice(i, 1)))) }, '↓'), h('button', { 'aria-label': 'Delete the step', disabled: top && list.length === 1, onclick: () => edit(() => shiftTalks(m, () => list.splice(i, 1))) }, '×'))),
			s.type === 'choice' ? h('div', { class: 'stack' }, 'The question', both(s.text, v => s.text = v)) : s.label !== undefined ? h('div', { class: 'stack' }, 'What is written at the top', both(s.label, v => s.label = v)) : '',
			h('div', { class: 'fields', style: 'margin-top:8px' }, Object.entries(s).filter(([k]) => !SKIP.includes(k)).map(([k, v]) => field(s, k, v)), s.type === 'meet' || s.also ? h('div', { class: 'stack' }, 'also there', h('div', { class: 'chips' }, (s.also ?? []).map((w, j) => h('span', { class: 'chip' }, person(w), h('button', { 'aria-label': 'Remove', onclick: () => edit(() => { s.also.splice(j, 1); if (!s.also.length) delete s.also }) }, '×'))), h('select', { 'aria-label': 'Add somebody', onchange: e => edit(() => (s.also ??= []).push(e.target.value)) }, h('option', {}, 'Add …'), speakers().map(k => h('option', { value: k }, person(k)))))) : ''),
			LISTS.filter(k => s[k]).map(k => [h('h3', {}, LISTED[k], k === 'scene' ? '' : h('button', { style: 'min-height:22px;padding:0 7px;margin-left:8px', 'aria-label': 'Without it', onclick: () => edit(() => delete s[k]), hidden: k === 'talk' }, '×')), talk(s, k, { seq: k === 'scene' && n >= 0 ? { m, part: 'at', n, cast: [s.with, ...(s.also ?? [])], lines: () => s.scene } : null })]),
			n >= 0 ? sequence({ m, part: 'at', n, cast: [s.with, ...(s.also ?? [])], lines: () => s.scene }) : '',
			(s.options ?? []).map((o, j) => h('section', { class: 'step' }, h('h3', { style: 'margin-top:0' }, `Answer ${j + 1}`), both(o.text, v => o.text = v), h('div', { class: 'fields', style: 'margin:8px 0' }, flags('It sets', o, 'sets'), standing('Standing', o, 'rep')), h('h3', {}, 'Said then'), talk(o, 'say'), h('h3', {}, 'Then'), steps(m, o, false), o.outro ? [h('h3', {}, 'Said at the end, instead'), talk(o, 'outro')] : '')),
			unused.length ? h('select', { 'aria-label': 'Add to this step', onchange: e => edit(() => { const k = e.target.value; s[k] = LISTS.includes(k) ? [['dispatch', 'New line.']] : structuredClone(unused.find(q => q[0] === k)[1]) }) }, h('option', { value: '' }, 'Add to this step …'), unused.map(([k]) => h('option', { value: k }, LISTED[k] ?? k))) : '')
	}), adder(list.length))
}
/** Pages and thoughts of a talk go where the talk goes. */
function shiftTalks(m, fn) {
	const before = m.steps.filter(s => s.type === 'meet')
	fn()
	const after = m.steps.filter(s => s.type === 'meet'), c = C().missions[m.id]
	if (!c || before.length === after.length && before.every((s, i) => s === after[i])) return
	const from = after.map(s => before.indexOf(s)), pick = l => l && from.map(i => i < 0 ? undefined : l[Math.min(i, l.length - 1)])
	const at = pick(c.at), meet = c.meet && from.map(i => i < 0 ? '' : c.meet[i] ?? '')
	if (at) { c.at = at.map(p => p ?? 'street'); if (!c.at.length) delete c.at }
	if (meet) { while (meet.length && !meet.at(-1)) meet.pop(); c.meet = meet; if (!meet.length) delete c.meet }
	if (c.laid) { const old = {}; for (const k of Object.keys(c.laid)) if (k.startsWith('at')) { old[k.slice(2)] = c.laid[k]; delete c.laid[k] } from.forEach((i, n) => { if (old[i]) c.laid['at' + n] = old[i] }); if (!Object.keys(c.laid).length) delete c.laid }
	chosen = null
}
function flags(t, o, k, missions = false) {
	const l = o[k] ?? [], known = [...new Set([...(missions ? V().missions.map(m => m.id) : []), ...calc.story(V().missions).flags])].filter(f => !l.includes(f) && f !== o.id), title = f => V().missions.find(m => m.id === f)?.title ?? f
	return h('div', { class: 'stack' }, t, h('div', { class: 'chips' }, l.map((f, i) => h('span', { class: 'chip' }, title(f), h('button', { 'aria-label': 'Remove', onclick: () => edit(() => { l.splice(i, 1); if (!l.length && k !== 'needs') delete o[k] }) }, '×'))),
		h('select', { 'aria-label': 'Add to: ' + t, onchange: e => { let v = e.target.value; if (v === '+') v = (prompt('Name of the flag: small letters, digits, _') ?? '').trim(); if (/^[a-z][a-z0-9_]*$/.test(v)) edit(() => (o[k] ??= []).push(v)); else render() } }, h('option', { value: '' }, 'Add …'), missions ? '' : h('option', { value: '+' }, 'a new flag'), known.sort((a, b) => title(a).localeCompare(title(b))).map(f => h('option', { value: f }, title(f))))))
}
function standing(t, o, k) {
	const r = o[k] ?? {}
	return h('div', { class: 'stack' }, t, h('div', { class: 'chips' }, Object.keys(r).map(f => h('span', { class: 'chip' }, V().factions[f].name, h('input', { type: 'number', value: r[f], style: 'width:58px;min-height:24px;padding:0 4px', 'aria-label': V().factions[f].name, onchange: e => edit(() => { const n = Math.round(e.target.valueAsNumber); if (n) r[f] = n; else { delete r[f]; if (!Object.keys(r).length && k !== 'rep') delete o[k] } }) }))),
		h('select', { 'aria-label': 'Add to: ' + t, onchange: e => edit(() => (o[k] ??= {})[e.target.value] = 1) }, h('option', {}, 'Add …'), Object.entries(V().factions).filter(([f]) => !(f in r)).map(([f, q]) => h('option', { value: f }, q.name)))))
}
function mission(m) {
	const c = C().missions[m.id], set = (k, v) => edit(() => { if (v === '' || v === false) delete m[k]; else m[k] = v })
	const after = V().missions.filter(q => q.needs.includes(m.id)), told = { m, part: 'in', lines: () => m.intro }, end = { m, part: 'out', lines: () => m.outro ?? [] }
	return [h('section', { class: 'box' }, h('div', { class: 'bar' }, h('h2', { style: 'margin:0' }, m.title), h('code', { class: 'soft small' }, m.id), h('span', { class: 'push' }), h('button', { onclick: () => { if (confirm('Begin it in the running game? What it needs counts as done in that world from then on.')) show({ do: 'play', mission: m.id }) } }, 'Play it in the game'), h('button', { onclick: () => copy(m) }, 'Copy'), h('button', { onclick: () => remove(m, after) }, 'Delete')),
		h('div', { class: 'fields' }, h('div', { class: 'stack all' }, 'Title', both(m.title, v => m.title = v)), h('div', { class: 'stack all' }, 'What the phone says it is about', both(m.brief ?? '', v => m.brief = v)),
			h('label', { class: 'all' }, 'Notes, nobody reads them in the game', (() => { const t = h('textarea', { onchange: e => edit(() => m.summary = e.target.value.trim()) }); t.value = m.summary ?? ''; return t })()),
			h('label', {}, 'From', h('select', { onchange: e => set('giver', e.target.value) }, speakers().map(k => h('option', { value: k, selected: k === m.giver }, person(k))))),
			h('label', {}, 'Act', h('select', { onchange: e => set('act', +e.target.value) }, V().acts.map((a, i) => h('option', { value: i + 1, selected: m.act === i + 1 }, `${i + 1} · ${a}`)))),
			h('label', {}, 'Reward, $', h('input', { type: 'number', value: m.reward, min: 0, onchange: e => { if (e.target.valueAsNumber >= 0) set('reward', Math.round(e.target.valueAsNumber)) } })),
			h('label', {}, 'Then at once', h('select', { onchange: e => set('chain', e.target.value) }, h('option', { value: '' }, 'nothing'), V().missions.filter(q => q !== m).map(q => h('option', { value: q.id, selected: q.id === m.chain }, q.title)))),
			h('label', { style: 'flex-direction:row;align-items:center' }, h('input', { type: 'checkbox', checked: !!m.optional, onchange: e => set('optional', e.target.checked) }), 'beside the story'),
			flags('Needs', m, 'needs', true), flags('Not after', m, 'unless', true), flags('It sets', m, 'sets'), standing('Standing it gives', m, 'rep'), standing('Asks for at least', m, 'min'), standing('At most', m, 'max')),
		after.length ? h('p', { class: 'small soft', style: 'margin-top:8px' }, 'Needed by: ', after.map((q, i) => [i ? ', ' : '', h('a', { href: '#m=' + q.id }, q.title)])) : ''),
	h('section', { class: 'box' }, h('h2', {}, 'The call'), talk(m, 'intro', { seq: told }), sequence(told), c ? '' : h('p', { class: 'small soft' }, 'Told in the dialog box, not on comic pages. ', m.lesson ? '' : h('button', { onclick: () => edit(() => { C().missions[m.id] = { open: 'The phone rang.' }; DE()['The phone rang.'] ??= 'Das Telefon klingelte.' }) }, 'Tell it on pages'))),
	h('section', { class: 'box' }, h('h2', {}, 'What there is to do'), steps(m, m)),
	h('section', { class: 'box' }, h('h2', {}, 'How it ends'), talk(m, 'outro', { seq: end }), sequence(end)),
	h('section', { class: 'box' }, h('h2', {}, 'If it goes wrong'), talk(m, 'gripe'))]
}
function add() {
	const id = (prompt('A name for the files: small letters, digits, _') ?? '').trim()
	if (!id) return
	if (!/^[a-z][a-z0-9_]*$/.test(id) || V().missions.some(m => m.id === id)) return say('Small letters, digits, _, and not taken yet', true)
	const at = V().missions.find(m => m.id === arg()), title = id[0].toUpperCase() + id.slice(1).replace(/_/g, ' ')
	edit(() => {
		const m = { id, act: at?.act ?? 1, title, giver: at?.giver ?? 'dispatch', needs: at ? [at.id] : ['first_fare'], reward: 500, rep: {}, summary: '', brief: 'Somebody has work.', intro: [['dispatch', 'New line.']], steps: [{ type: 'go', label: 'New step', near: [60, 200] }], outro: [['dispatch', 'New line.']], gripe: [], optional: true }
		V().missions.splice(at ? V().missions.indexOf(at) + 1 : V().missions.length, 0, m)
		C().missions[id] = { open: 'The phone rang.' }
		Object.assign(DE(), { 'The phone rang.': 'Das Telefon klingelte.', 'Somebody has work.': 'Jemand hat Arbeit.', 'New step': 'Neuer Schritt', 'New line.': 'Neue Zeile.', ...DE() })
	}, false)
	location.hash = 'm=' + id
}
function copy(m) {
	const id = (prompt('A name for the copy: small letters, digits, _', m.id + '_2') ?? '').trim()
	if (!id) return
	if (!/^[a-z][a-z0-9_]*$/.test(id) || V().missions.some(q => q.id === id)) return say('Small letters, digits, _, and not taken yet', true)
	edit(() => { V().missions.splice(V().missions.indexOf(m) + 1, 0, { ...structuredClone(m), id }); if (C().missions[m.id]) C().missions[id] = structuredClone(C().missions[m.id]) }, false)
	location.hash = 'm=' + id
}
function remove(m, after) {
	if (!confirm(`Delete “${m.title}”, what is said in it and its German?` + (after.length ? ` ${after.map(q => q.title).join(', ')} will need what this one needs.` : '') + ' The scripts may know it by name.')) return
	edit(() => { for (const q of V().missions) { if (q.needs.includes(m.id)) q.needs = [...new Set(q.needs.flatMap(n => n === m.id ? m.needs : [n]))]; if (q.unless) { q.unless = q.unless.filter(n => n !== m.id); if (!q.unless.length) delete q.unless } if (q.chain === m.id) delete q.chain } V().missions.splice(V().missions.indexOf(m), 1); delete C().missions[m.id] }, false)
	location.hash = 'm=' + (after[0]?.id ?? V().missions[0].id)
}

// ---------- the other pages ----------
function opening() {
	const q = { prologue: true }
	const act = (a, i) => { const c = h('canvas', { width: 1600, height: 900, 'aria-label': 'Title page of the act' }), ctx = c.getContext('2d'), pg = P.title(a.place, [(tongue === 'de' ? 'Akt ' : 'Act ') + (i + 1), tr(V().acts[i])], a.lines.map(said)); const paint = () => P.draw(ctx, pg, P.place(ctx, pg, D.stage, person), D.stage, pic); redraws.push(paint); paint()
		return h('section', { class: 'step' }, h('div', { class: 'stack' }, `Act ${i + 1}`, both(V().acts[i], v => V().acts[i] = v)), h('div', { class: 'pages' }, h('figure', {}, c), h('div', {}, a.lines.map((t, n) => h('div', { style: 'margin-bottom:6px' }, both(t, v => a.lines[n] = v))), thumbs(places().filter(p => !p.startsWith('t-')), a.place, n => edit(() => a.place = n))))) }
	return [h('section', { class: 'box' }, h('h2', {}, 'Prologue'), comic(q)), h('section', { class: 'box' }, h('h2', {}, 'How the acts begin'), C().acts.map(act))]
}
function people() {
	const lines = {}; for (const m of V().missions) { const walk = v => { if (isLines(v)) v.forEach(l => lines[l[0]] = (lines[l[0]] ?? 0) + 1); else if (v && typeof v === 'object') Object.values(v).forEach(walk) }; walk(m) }
	return [h('section', { class: 'box' }, h('h2', {}, 'People'), h('p', { class: 'soft' }, 'Names and what stands on the card in the scanner. Looks and voices belong to the game.'), Object.entries(V().characters).map(([k, c]) => h('div', { class: 'person' }, D.pics.includes(`f-${k}-calm`) ? h('img', { class: 'face', src: `/pic/f-${k}-${D.stage.moods[k] ?? 'calm'}.webp`, alt: '' }) : h('span'), h('div', {}, h('div', { class: 'soft small' }, `${k} · ${lines[k] ?? 0} lines`), both(c.name, v => c.name = v, { what: 'Name' }), c.card !== undefined ? h('div', { style: 'margin-top:6px' }, both(c.card, v => c.card = v, { what: 'Card' })) : '',
		h('div', { class: 'fields', style: 'margin-top:6px' }, h('label', { class: 'all' }, 'About them, nobody reads it in the game', (() => { const t = h('textarea', { onchange: e => edit(() => c.about = e.target.value.trim()) }); t.value = c.about ?? ''; return t })()), C().home[k] || D.pics.includes(`f-${k}-calm`) ? h('label', {}, 'Usually found', h('select', { onchange: e => edit(() => C().home[k] = e.target.value) }, places().filter(p => !p.startsWith('t-')).map(p => h('option', { value: p, selected: p === (C().home[k] ?? 'street') }, p)))) : ''))))),
	h('section', { class: 'box' }, h('h2', {}, 'Factions'), Object.values(V().factions).map(f => h('div', { style: 'margin-bottom:6px' }, both(f.name, v => f.name = v, { what: 'Name' }))))]
}
let filter = 'todo', find = ''
function translations() {
	const by = new Map(), old = baseGerman(), code = new Set(D.code)
	for (const t of texts()) if (!by.has(t.en)) by.set(t.en, t)
	const all = [...by.values(), ...Object.keys(DE()).filter(k => !by.has(k)).map(en => ({ en, where: code.has(en) ? 'Scripts' : 'Not found', code: true })), ...D.asked.filter(k => !(k in DE())).map(en => ({ en, where: 'Scripts', code: true }))]
	for (const t of all) t.bad = flaw(t.en, DE()[t.en], old)
	const L = { todo: ['To do', t => t.bad], story: ['Story', t => !t.code], code: ['Scripts', t => t.code && t.where === 'Scripts'], same: ['The same in both', t => t.en === DE()[t.en]], none: ['Not found anywhere', t => t.where === 'Not found'], all: ['All', () => true] }
	const box = h('div'), field = h('input', { type: 'search', placeholder: 'Search in both', value: find, 'aria-label': 'Search', oninput: e => { find = e.target.value; fill() } })
	const fill = () => {
		const w = find.toLowerCase(), hit = all.filter(L[filter][1]).filter(t => !w || t.en.toLowerCase().includes(w) || (DE()[t.en] ?? '').toLowerCase().includes(w))
		box.replaceChildren(h('p', { class: 'soft' }, `${hit.length} texts${hit.length > 150 ? ', the first 150' : ''}.${filter === 'none' ? ' Many of them are put together while the game runs. Not a list of what can go.' : ''}`), ...hit.slice(0, 150).map(t => {
			const g = h('textarea', { 'aria-label': 'German', class: t.bad === 'missing' ? 'none' : t.bad ? 'check' : '', onchange: e => { const v = e.target.value.trim(); if (v) fine.add(t.en + '|' + v); edit(() => { if (v) DE()[t.en] = v; else delete DE()[t.en] }, false); t.bad = flaw(t.en, DE()[t.en]); g.className = t.bad ? 'check' : '' } }); g.value = DE()[t.en] ?? ''
			return h('div', { style: 'border-top:1px solid var(--line);padding:6px 0' }, h('div', { class: 'two-tongues' }, h('div', {}, t.en, h('div', { class: 'small soft' }, t.go ? h('a', { href: '#' + t.go }, t.where) : t.where, t.bad ? h('span', { class: 'warn' }, ` · German ${t.bad}`) : '')), g))
		}))
	}
	fill()
	return h('section', { class: 'box' }, h('h2', {}, 'Translations'), h('div', { class: 'chips' }, Object.entries(L).map(([k, [t, f]]) => h('button', { 'aria-pressed': String(filter === k), style: filter === k ? 'border-color:var(--blue);background:var(--wash)' : '', onclick: () => { filter = k; render() } }, `${t} (${all.filter(f).length})`)), field), box)
}
function problems() {
	const out = [], add = (go, where, text) => out.push({ go, where, text }), by = new Map(V().missions.map(m => [m.id, m]))
	for (const [id, text] of calc.story(V().missions).problems) add('m=' + id, by.get(id).title, text)
	const old = baseGerman(), had = new Set()
	for (const t of texts()) { const f = flaw(t.en, DE()[t.en], old); if (f && !had.has(t.en)) { had.add(t.en); add(t.go, t.where, `“${t.en.slice(0, 60)}”: German ${f}`) } }
	for (const m of V().missions) {
		const go = 'm=' + m.id, bad = t => add(go, m.title, t)
		if (m.chain && !by.has(m.chain)) bad(`goes on with “${m.chain}”, which does not exist`)
		if (!m.intro.length) bad('begins without a word')
		for (const s of calc.flat(m.steps)) { if (s.type !== 'choice' && !s.label) bad(`a step (${s.type}) says nothing at the top`); if (s.with && !V().characters[s.with]) bad(`meets somebody who does not exist: ${s.with}`) }
		const c = C().missions[m.id]
		if (!c) { if (!m.lesson && !m.map) bad('has no comic pages'); continue }
		const seqs = [{ m, part: 'in', lines: () => m.intro }, { m, part: 'out', lines: () => m.outro ?? [] }, ...m.steps.filter(s => s.type === 'meet').map((s, n) => ({ m, part: 'at', n, cast: [s.with, ...(s.also ?? [])], lines: () => s.scene }))]
		for (const q of seqs) {
			if (!q.lines().length) continue
			if (laid(q) && !whole(q)) bad('has pages laid out by hand that miss a line')
			for (const p of layout(q)) for (const s of p.panels) for (const n of [s.pic, ...s.figs.map(f => f.pic), ...s.stand.map(f => f.pic)]) if (!D.pics.includes(n)) bad(`asks for a picture that is not there: ${n}`)
		}
	}
	return out
}
function trouble() {
	const l = problems()
	return h('section', { class: 'box' }, h('h2', {}, l.length ? `${l.length} things to look at` : 'Nothing to complain about'), h('table', {}, h('tbody', {}, l.map(p => h('tr', {}, h('th', { scope: 'row' }, h('a', { href: '#' + p.go }, p.where)), h('td', {}, p.text))))))
}

// ---------- the page ----------
const PAGES = [['missions', 'Missions'], ['prologue', 'Prologue and acts'], ['people', 'People'], ['translations', 'Translations'], ['problems', 'Problems']]
const arg = () => location.hash.startsWith('#m=') ? location.hash.slice(3) : null
const page = () => PAGES.some(p => '#' + p[0] === location.hash) ? location.hash.slice(1) : 'missions'
function light() {
	const n = NAMES.filter(k => JSON.stringify(base[k]) !== cur[k]).length
	$('#count').textContent = n ? `Changed since the last commit: ${NAMES.filter(k => JSON.stringify(base[k]) !== cur[k]).map(k => ({ story: 'story', comic: 'pages', de: 'German' })[k]).join(', ')}` : 'As committed'
	$('#undo').disabled = !undo.length; $('#redo').disabled = !redo.length
}
function render(top = false) {
	const p = page(), y = scrollY, side = $('.list')?.scrollTop ?? 0, focus = document.activeElement?.getAttribute?.('aria-label'), many = problems(), main = $('#main')
	redraws = []
	$('#nav').replaceChildren(...PAGES.map(([k, t]) => h('a', { href: '#' + k, 'aria-current': k === p ? 'page' : null }, t, k === 'problems' && many.length ? ` (${many.length})` : '')))
	main.className = 'story' + (p === 'missions' ? '' : p === 'prologue' ? ' two' : ' one')
	if (p === 'missions') {
		const m = V().missions.find(q => q.id === arg()) ?? V().missions.find(q => !q.lesson), bad = new Set(many.map(q => q.go)), lessons = V().missions.filter(q => q.lesson)
		const item = q => h('button', { 'aria-current': q === m ? 'true' : null, onclick: () => location.hash = 'm=' + q.id }, h('span', {}, q.title), bad.has('m=' + q.id) ? h('span', { class: 'badge', title: 'See problems' }, '!') : q.optional ? h('span', { class: 'soft small' }, 'side') : '')
		main.replaceChildren(h('div', { class: 'box list' }, h('button', { onclick: add, style: 'border-color:var(--line)' }, 'New mission'), V().acts.map((a, i) => [h('h3', {}, `${i + 1} · ${a}`), V().missions.filter(q => q.act === i + 1 && !q.lesson).map(item)]), h('h3', {}, 'Lessons'), lessons.map(item)), h('div', { style: 'min-width:0' }, mission(m)), h('aside', { id: 'side', class: 'box scroll' }))
	} else main.replaceChildren(h('div', { style: 'min-width:0' }, p === 'prologue' ? opening() : p === 'people' ? people() : p === 'translations' ? translations() : trouble()), ...(p === 'prologue' ? [h('aside', { id: 'side', class: 'box scroll' })] : []))
	inspector(); light()
	if ($('.list')) $('.list').scrollTop = side
	if (focus && top !== 'new') document.querySelector(`[aria-label="${CSS.escape(focus)}"]`)?.focus({ preventScroll: true })
	scrollTo(0, top === 'new' ? 0 : y)
}
$('#undo').onclick = () => step(undo, redo, 0); $('#redo').onclick = () => step(redo, undo, 1); $('#prologue').onclick = () => show({ do: 'prologue' })
$('#tongue').onchange = e => { tongue = e.target.value; render() }
addEventListener('keydown', e => { if (!(e.ctrlKey || e.metaKey) || e.key.toLowerCase() !== 'z' || /TEXTAREA|INPUT/.test(document.activeElement?.tagName)) return; e.preventDefault(); e.shiftKey ? step(redo, undo, 1) : step(undo, redo, 0) })
addEventListener('hashchange', () => { chosen = null; render('new') })
addEventListener('beforeunload', e => { if (pending.size || busy) e.preventDefault() })
await load()
await Promise.all([document.fonts.load('600 20px "Barlow Condensed"'), document.fonts.load('20px "League Gothic"')])
render('new')
setInterval(async () => { try { const s = await (await fetch('/api/stamp')).json(); if (s !== stamp && !busy && !pending.size && !/TEXTAREA|INPUT/.test(document.activeElement?.tagName)) { const had = NAMES.map(n => cur[n]).join(); await load(); if (NAMES.map(n => cur[n]).join() !== had) { undo = []; redo = []; say('The files have changed'); render() } } } catch { say('The server is gone: node tools/balance.mjs', true) } }, 2000)
