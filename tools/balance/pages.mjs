// The comic pages as the game lays them out: godot/scripts/ui/pages.gd in JavaScript. write() is ComicPages._write and _lay,
// place() is _cut and _place, draw() is Frame. Shapes and places both take from story/stage.json. Whoever changes one of the
// two changes the other. Without what moves: rain, lightning, smoke, the city in the first panel.
const HEAD = 330, FACE = [500, 340], RED = '#c81814', BONE = '#f2ead8', INK = '#07060a'
export const W = 1600, H = 900
const clamp = (v, a, b) => Math.max(a, Math.min(b, v))
const pick = (l, i, other) => l?.length ? l[Math.min(i, l.length - 1)] : other

/** how: { part, mission, n, cast, raw }, lines: [{ who, text }] in the language of the preview. tr: a text of comic.json in it. */
export function write(lines, how, comic, stage, tr = t => t) {
	const m = comic.missions[how.mission?.id] ?? {}, part = how.part, cast = how.cast ?? []
	const laid = hand(m, how)
	if (laid) return lay(laid, lines, comic, stage, tr)
	const torn = (m.beat ?? []).includes(part), panels = [], out = []
	if (part === 'in') {
		let place = m.in ?? 'booth'
		if (['hospital', 'cellar', 'tower'].includes(place)) place = 'booth'
		const p = panel(place, m.open ? { nar: [tr(m.open)], own: m.open } : {}); crowd(p, ['self'], stage); panels.push(p)
	} else if (part === 'at') {
		const place = pick(m.at, how.n ?? 0, comic.home[cast[0] ?? 'self'] ?? 'street'), t = m.meet?.[how.n ?? 0]
		const p = panel(place, t ? { nar: [tr(t)], own: t } : {}); crowd(p, ['self', ...cast], stage); panels.push(p)
	} else if (part === 'out' && lines.length) {
		const p = panel(m.out ?? comic.home[lines[0].who] ?? 'street'); crowd(p, ['self'], stage); panels.push(p)
	}
	let last = '', turn = 0
	lines.forEach(({ who, text }, i) => {
		const plain = who === 'phone' || comic.aside.some(a => (how.raw?.[i] ?? '').startsWith(a))
		let place = comic.home[who] ?? 'street'
		if (part === 'in' && m.in) place = m.in
		else if (part === 'at' && (who === 'self' || cast.includes(who))) place = panels[0].place
		else if (part === 'say') place = pick(m.at, 99, comic.home[cast[0] ?? who] ?? place)
		else if (part === 'out' && m.out) place = m.out
		let p
		if (['phone', 'scanner', 'tape'].includes(who)) p = panel({ phone: 't-phone', scanner: 't-radio', tape: 't-tape' }[who])
		else if (part === 'in' && m.thing && i === lines.length - 1 && i > 0) p = panel('t-' + m.thing)
		else if (part === 'in' && who !== 'self' && who === last && !(turn % 2)) { p = panel('booth'); p.figs = [{ pic: 'f-self-ear', x: 0.34, y: 0.44, k: 0.56 }]; turn++ }
		else if (plain) {
			p = panel(comic.still?.[how.raw?.[i]] ?? place)
			if (p.pic !== 'p-' + place) ; else if (i % 2 && part !== 'say') crowd(p, ['self'], stage); else p.figs = [{ pic: 'f-self-side', x: 0.36, y: 0.44, k: 0.56 }]
		} else {
			p = panel(place)
			let mood = m.mood?.[who] ?? (text.includes('!') ? 'hard' : stage.moods[who] ?? 'calm')
			const here = part === 'in' || part === 'out' || part === 'at' && who !== 'self' && !cast.includes(who) ? [] : ['self', ...cast].filter(q => q !== who)
			if (who === 'tipster') mood = 'rim'
			let it = { pic: `f-${who}-${mood}` }
			const to = here.length ? who !== 'self' ? here[0] : here.includes(last) ? last : here[0] : ''
			if (who === last) Object.assign(it, { x: 0.5, y: 0.44, k: 0.92 })
			else if (!to || turn % 3 === 0) Object.assign(it, { x: i % 2 ? 0.42 : 0.58, y: 0.41, k: 0.52 })
			else if (turn % 3 === 1) { Object.assign(it, { x: 0.64, y: 0.40, k: 0.46 }); p.figs = [{ pic: `f-${to}-back`, x: 0.17, y: 0.62, k: 0.74, front: true }] }
			else { p.figs = [{ pic: `f-${to}-side`, x: 0.77, y: 0.44, k: 0.48, flip: true }]; it = { pic: `f-${who}-side`, x: 0.26, y: 0.42, k: 0.52 } }
			if (p.figs[0]?.front) p.figs.unshift(it); else p.figs.push(it)
			if (who !== last) turn++
		}
		p.line = i; p.thought = plain
		if (plain) p.nar = [text]; else p.say = [[who, text]]
		if (p.figs.length) p.mid = [[560, 1040, 800][i % 3], 480]
		panels.push(p); last = who
	})
	const many = Math.ceil(panels.length / 4.5)
	for (let i = 0, from = 0; i < many; i++) { const n = Math.floor((panels.length - from + many - i - 1) / (many - i)); out.push(page(panels.slice(from, from + n), torn && i === (part === 'in' ? 0 : many - 1), i)); from += n }
	return out
}
/** The pages laid out by hand, if every line is on them. */
export function hand(m, how) {
	const all = m.laid?.[how.part + (how.part === 'at' ? how.n ?? 0 : '')]
	if (!all) return null
	const on = new Set(all.flatMap(q => q.panels.map(l => l.line)))
	return (how.raw ?? []).every((_, i) => on.has(i)) ? all : null
}
export function lay(laid, lines, comic, stage, tr = t => t) {
	const out = []
	laid.forEach((q, a) => {
		const panels = q.panels.map((l, i) => {
			const p = drawn(l, i, stage, tr); p.at = [a, i]
			if (l.line !== undefined && lines[l.line]) { const s = lines[l.line]; if (l.thought || s.who === 'phone') p.nar.push(s.text); else p.say = [[s.who, s.text]] }
			return p
		})
		for (let i = 0; i < panels.length; i += 5) out.push(Object.assign(page(panels.slice(i, i + 5), q.torn ?? false, out.length), { from: a }))
	})
	return out
}
function drawn(l, nth, stage, tr) {
	const p = panel(l.in)
	crowd(p, l.far ?? [], stage)
	if (l.face) p.figs = [{ pic: 'f-' + l.face, x: nth % 2 ? 0.4 : 0.66, y: 0.46, k: 0.52 }]
	if (l.figs) { p.set = true; p.figs = l.figs.map(f => ({ pic: 'f-' + f.who, x: f.x, y: f.y, k: f.k, flip: f.flip ?? false })) }
	if (l.mid) { p.mid = l.mid.slice(0, 2); p.wide = l.mid[2]; p.fixed = true }
	p.dark = !!l.dark
	if (l.nar) p.nar = [tr(l.nar)]
	if (l.say) p.say = [[l.say[0], tr(l.say[1])]]
	return p
}
function panel(place, more = {}) { return { place, pic: place.startsWith('t-') ? place : 'p-' + place, figs: [], stand: [], far: [], nar: [], say: [], mid: [800, 500], wide: 1180, tilt: 0, ...more } }
function crowd(p, who, stage) {
	const g = stage.ground[p.place]
	if (!g || !who.length) return
	who.forEach((w, i) => p.stand.push({ pic: 's-' + (stage.far[w] ?? 'man'), x: g[0] + (i - (who.length - 1) / 2) * g[2] * 0.62, y: g[1] + i % 2 * 8, h: g[2] * (stage.far[w] === 'slim' ? 0.93 : 1) }))
	p.far = who; p.tall = g[2]; p.mid = [g[0], g[1] - g[2] * 0.72]
}
export function page(panels, torn, nth) {
	panels.forEach((p, i) => {
		p.torn = torn; p.over = torn || i === 3 && panels.length === 4 && nth === 0
		p.tilt = torn ? [-0.07, 0.06, 0.05, -0.05, 0.06][i] : 0
		const left = i % 2 === 0
		if (p.set) return
		if (p.figs.length === 1 && p.say.length) p.figs[0].x = left ? 0.63 : 0.37
		else if (p.figs.length === 2 && p.figs[1].front) { p.figs[0].x = left ? 0.64 : 0.36; p.figs[1].x = left ? 0.17 : 0.83 }
		for (const f of p.figs) if (!f.pic.endsWith('-side') && !f.front) f.flip = f.x < 0.5
	})
	return { panels, torn, nth, boxes: panels.flatMap((p, i) => [...p.nar.map(text => ({ panel: i, who: '', text })), ...p.say.map(([who, text]) => ({ panel: i, who, text }))]) }
}
export function title(place, words, lines) { return Object.assign(page([panel(place, { wide: 1600 })], false, 0), { title: words, boxes: lines.map((text, step) => ({ panel: 0, who: '', text, step })) }) }

/** What the automatic layout does, written down so that one can go on from there: the pages for comic.json. */
export function asHand(pages) {
	return pages.map(q => ({ ...(q.torn ? { torn: true } : {}), panels: q.panels.map(p => ({ in: p.place, ...(p.far.length ? { far: p.far } : {}),
		...(p.figs.length ? { figs: p.figs.map(f => ({ who: f.pic.slice(2), x: +f.x.toFixed(3), y: f.y, k: f.k, ...(f.flip ? { flip: true } : {}) })) } : {}),
		...(!p.stand.length && !p.place.startsWith('t-') && (p.mid[0] !== 800 || p.mid[1] !== 500 || p.wide !== 1180) ? { mid: [...p.mid, p.wide] } : {}), ...(p.dark ? { dark: true } : {}),
		...(p.own ? { nar: p.own } : {}), ...(p.line !== undefined ? { line: p.line } : {}), ...(p.thought ? { thought: true } : {}) })) }))
}

// ---------- where it is ----------
const UNIT = Math.min(W, H * 1.6) / 1600
export function place(ctx, pg, stage, name) {
	const n = pg.panels.length
	const quads = pg.title ? [[[-30, -30], [1630, -30], [1630, 930], [-30, 930]]] : pg.torn && stage.torn[n] ? stage.torn[n] : n === 4 && pg.nth % 2 ? stage.two_rows : stage.calm[n]
	const frames = pg.panels.map((spec, i) => {
		const q = quads[i], a = [Math.max(q[0][0], q[3][0], 0), Math.max(q[0][1], q[1][1], 0)], b = [Math.min(q[1][0], q[2][0], W), Math.min(q[2][1], q[3][1], H)]
		const poly = pg.torn ? tear(q, i) : q, xs = poly.map(v => v[0]), ys = poly.map(v => v[1])
		const box = { x: Math.min(...xs), y: Math.min(...ys), w: Math.max(...xs) - Math.min(...xs), h: Math.max(...ys) - Math.min(...ys) }
		const wide = spec.stand.length && !spec.fixed ? clamp(spec.tall / 0.42 * box.w / box.h, 500, 1600) : spec.wide
		return { spec, poly, box, wide, inner: [a[0], a[1], b[0] - a[0], b[1] - a[1]] }
	})
	const boxes = pg.boxes.map(b => box(ctx, pg, frames[b.panel], b, name))
	return { frames, boxes }
}
function tear(q, seed) {
	let s = seed * 97 + 13
	const rnd = () => (s = (s * 16807 + 11) % 2147483647) / 2147483647, out = []
	q.forEach((a, i) => {
		const b = q[(i + 1) % 4], d = [b[0] - a[0], b[1] - a[1]], len = Math.hypot(...d), n = Math.max(2, Math.round(len / (74 * UNIT)))
		out.push(a)
		for (let k = 1; k < n; k++) { const t = (k + rnd() * 0.5 - 0.25) / n, side = (4 + rnd() * 13) * UNIT * (k % 2 ? 1 : -1); out.push([a[0] + d[0] * t + d[1] / len * side, a[1] + d[1] * t - d[0] / len * side]) }
	})
	return out
}
export const font = px => `600 ${px}px "Barlow Condensed", sans-serif`
function box(ctx, pg, f, b, name) {
	const u = UNIT, safe = [14 * u, 14 * u, W - 28 * u, H - 28 * u], g = 16 * u
	const x0 = Math.max(f.inner[0] + g, safe[0]), y0 = Math.max(f.inner[1] + g, safe[1]), x1 = Math.min(f.inner[0] + f.inner[2] - g, safe[0] + safe[2]), y1 = Math.min(f.inner[1] + f.inner[3] - g, safe[1] + safe[3])
	const rw = x1 - x0, rh = y1 - y0, pad = [16 * u, 10 * u]
	let px = Math.max(15, 27 * u), lines, high
	for (let i = 0; i < 12; i++) {
		ctx.font = font(px); lines = ['']
		const most = Math.min(rw, px * 19) - 2 * pad[0]
		for (const w of b.text.split(' ')) { const t = lines.at(-1) ? lines.at(-1) + ' ' + w : w; if (ctx.measureText(t).width > most && lines.at(-1)) lines.push(w); else lines[lines.length - 1] = t }
		high = lines.length * px * 1.12
		if (high + px < rh * (pg.title ? 0.24 : 0.5)) break
		px *= 0.93
	}
	ctx.font = font(px)
	let w = Math.ceil(Math.max(...lines.map(l => ctx.measureText(l).width))) + 2 * pad[0], h = high + 2 * pad[1]
	const who = b.who ? name(b.who).toUpperCase() : ''
	if (who) { h += px * 0.95; ctx.font = font(px * 0.72); w = Math.max(w, ctx.measureText(who).width + 2 * pad[0]) }
	let x = x0, y = y0
	if (who) { x = b.panel % 2 ? x1 - w : x0; y = y1 - h } else if (b.step !== undefined) { x = x0 + (rw - w) * (0.04 + 0.3 * b.step); y = y0 + rh * (0.56 + 0.135 * b.step) }
	x = clamp(x, safe[0], Math.max(safe[0], safe[0] + safe[2] - w)); y = clamp(y, safe[1], Math.max(safe[1], safe[1] + safe[3] - h))
	return { ...b, x, y, w, h, px, lines, name: who, pad }
}

// ---------- drawing ----------
export function ground(f) {
	const { box: b, spec: s } = f, a = b.w / b.h
	let wide = f.wide * (s.tilt ? 0.86 : 1)
	wide = Math.min(wide, Math.min(1600, 1000 * a) * (s.tilt ? 0.86 : 1))
	const half = [wide / 2 * (s.tilt ? 1.16 : 1), wide / a / 2 * (s.tilt ? 1.16 : 1)]
	const mid = [clamp(s.mid[0], half[0], Math.max(half[0], 1600 - half[0])), clamp(s.mid[1], half[1], Math.max(half[1], 1000 - half[1]))]
	return new DOMMatrix().translate(b.x + b.w / 2, b.y + b.h / 2).rotate(s.tilt * 180 / Math.PI).scale(b.w / wide).translate(-mid[0], -mid[1])
}
export function figure(f, g) {
	const { box: b, spec: s } = f, side = g.pic.endsWith('-side') && s.figs.length > 1
	const head = Math.min(g.k * (side ? 0.88 : 1) * b.h, g.k * (side ? 0.72 : 1.15) * b.w), u = head / HEAD
	const x = side ? 0.5 + (g.x - 0.5) * clamp(1.9 - 0.6 * b.w / b.h, 1, 1.4) : g.x
	const at = [b.x + x * b.w, b.y + Math.max(g.y * b.h, b.h - (1200 - FACE[1]) * u)]
	return { m: new DOMMatrix().translate(...at).rotate(s.tilt * 1.4 * 180 / Math.PI).scale(g.flip ? -u : u, u).translate(-FACE[0], -FACE[1]), at, head }
}
/** pic: name -> image, or null as long as it is not there. shown: how many panels one sees. */
export function draw(ctx, pg, placed, stage, pic, shown = 9, mark = null) {
	const base = ctx.getTransform()
	ctx.fillStyle = INK; ctx.fillRect(0, 0, W, H)
	placed.frames.forEach((f, i) => {
		if (i >= shown) return
		const s = f.spec, path = new Path2D()
		f.poly.forEach((v, n) => n ? path.lineTo(...v) : path.moveTo(...v)); path.closePath()
		const put = (name, m, x, y, w, h) => { const t = pic(name); if (!t) return; ctx.setTransform(base.multiply(m)); ctx.drawImage(t, x, y, w, h); ctx.setTransform(base) }
		if (s.over) { ctx.strokeStyle = INK; ctx.lineWidth = 34 * UNIT; ctx.stroke(path) }
		ctx.save(); ctx.clip(path)
		const g = ground(f)
		put(s.pic, g, 0, 0, 1600, 1000)
		if (s.dark) { ctx.fillStyle = 'rgb(0 0 0 / .67)'; ctx.fill(path) }
		const lamp = stage.neon[s.place]
		if (lamp && !s.dark && !pg.title) put('n-bar', g, ...lamp)
		for (const q of s.stand) put(q.pic, g, q.x - q.h * 0.217, q.y - q.h * 1.067, q.h * 0.433, q.h * 1.1)
		for (const q of s.figs) put(q.pic, figure(f, q).m, 0, 0, 1000, 1200)
		ctx.restore()
		ctx.strokeStyle = mark === i ? '#338ced' : BONE; ctx.lineWidth = (mark === i ? 10 : s.torn ? 5 : 4) * UNIT; if (!pg.title || mark === i) ctx.stroke(path)
	})
	if (pg.title) {
		const fit = px => { ctx.font = `${px}px "League Gothic", Impact, sans-serif`; return ctx.measureText(pg.title.at(-1)).width }
		let px = 190 * UNIT; while (fit(px) > W * 0.86) px *= 0.94
		const y = H * 0.2, h = px * 1.22
		ctx.fillStyle = 'rgb(7 6 10 / .92)'; ctx.fillRect(0, y, W, h)
		for (const [at, t, c] of [[0.05, 5, RED], [0.1, 2, BONE]]) for (const low of [0, 1]) { ctx.fillStyle = c; ctx.fillRect(0, y + (low ? h * (1 - at) : h * at), W, t * UNIT) }
		ctx.fillStyle = BONE; ctx.fillText(pg.title.at(-1), W * 0.07, y + h * 0.5 + px * 0.36)
		if (pg.title.length > 1) { const s = px * 0.34; ctx.font = `${s}px "League Gothic", Impact, sans-serif`; const w = ctx.measureText(pg.title[0]).width; ctx.fillStyle = RED; ctx.fillRect(W * 0.07 - 12, y - s * 1.1, w + 24, s * 1.3); ctx.fillStyle = BONE; ctx.fillText(pg.title[0], W * 0.07, y - s * 0.1) }
	}
	for (const b of placed.boxes) {
		if (b.panel >= shown) continue
		const g = 4 * UNIT
		ctx.fillStyle = INK; ctx.fillRect(b.x - g, b.y - g, b.w + 2 * g, b.h + 2 * g)
		ctx.fillStyle = b.who ? BONE : RED; ctx.fillRect(b.x, b.y, b.w, b.h)
		let y = b.y + b.pad[1]
		if (b.who) { ctx.font = font(b.px * 0.72); ctx.fillStyle = RED; ctx.fillText(b.name, b.x + b.pad[0], y + b.px * 0.66); y += b.px * 0.95 }
		ctx.font = font(b.px); ctx.fillStyle = b.who ? INK : BONE
		b.lines.forEach((l, i) => ctx.fillText(l, b.x + b.pad[0], y + b.px * (0.9 + 1.12 * i)))
	}
}
