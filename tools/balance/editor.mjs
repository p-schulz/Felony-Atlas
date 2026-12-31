// The page of the balance editor. Everything on it comes out of balance/schema.json; a new value needs a line there and none here.
import { scan, set, numbers } from '/json-edit.mjs'
import * as calc from '/calc.mjs'

const $ = s => document.querySelector(s)
const h = (tag, a = {}, ...kids) => {
	const e = tag.startsWith('svg:') ? document.createElementNS('http://www.w3.org/2000/svg', tag.slice(4)) : document.createElement(tag)
	for (const [k, v] of Object.entries(a ?? {})) if (k.startsWith('on')) e.addEventListener(k.slice(2), v); else if (v === true) e.setAttribute(k, ''); else if (v !== false && v != null) e.setAttribute(k, v)
	e.append(...kids.flat(Infinity).filter(k => k != null && k !== false))
	return e
}
const num = (v, n = 1) => !Number.isFinite(v) ? 'never' : v >= 1000 ? Math.round(v).toLocaleString('en') : String(+v.toFixed(v >= 100 ? 0 : n))
const money = v => '$' + Math.round(v).toLocaleString('en')
const at = (o, path) => path.reduce((q, k) => q?.[k], o)

let D, now = {}, base = {}, whole = {}, stamp = '', undo = [], redo = [], derived = [], chosen = null, hard = 'NORMAL', busy = 0
const keep = (k, v) => { try { if (v === undefined) return JSON.parse(localStorage.getItem('balance.' + k)); localStorage.setItem('balance.' + k, JSON.stringify(v)) } catch { return null } }
const how = { ...calc.HOW, ...keep('how') }, work = { ...calc.WORK, ...keep('work') }

// ---------- values ----------
const id = (f, p) => f + '|' + p.join('|')
function take(d) {
	D = d; stamp = d.stamp; whole = {}
	for (const f in d.now) {
		now[f] = JSON.parse(d.now[f]); base[f] = JSON.parse(d.base[f])
		for (const [p, , w] of numbers(scan(d.now[f]))) if (w) whole[id(f, p)] = true
	}
}
async function load() { take(await (await fetch('/api/all')).json()) }
function changes() {
	const out = []
	for (const f in D.now) {
		if (D.now[f] === D.base[f]) continue
		const a = new Map(numbers(scan(D.base[f])).map(q => [q[0].join('|'), q])), b = new Map(numbers(scan(D.now[f])).map(q => [q[0].join('|'), q]))
		for (const [k, q] of b) if (a.get(k)?.[1] !== q[1]) out.push([f, q[0], a.get(k)?.[1] ?? null, q[1]])
		for (const [k, q] of a) if (!b.has(k)) out.push([f, q[0], q[1], null])
	}
	return out
}
/** edits: [file, path, value]. In the page at once, in the file right after. */
function apply(edits, note = true) {
	const back = []
	for (const [f, p, v] of edits) {
		const old = at(now[f], p) ?? null
		const text = set(D.now[f], p, v)
		if (text === D.now[f]) continue
		back.push([f, p, old, v]); D.now[f] = text; now[f] = JSON.parse(text)
	}
	if (!back.length) return
	if (note) { undo.push(back); redo = [] }
	send(back.map(([f, p, , v]) => [f, p, v])); top()
}
let queue = Promise.resolve()
function send(edits) {
	busy++
	queue = queue.then(async () => {
		const r = await fetch('/api/save', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ edits }) })
		const d = await r.json()
		if (!r.ok) throw new Error(d)
		stamp = d.stamp; say('Saved')
	}).catch(async e => { say('Not saved: ' + e.message, true); await load(); render() }).finally(() => busy--)
}
function step(from, to, back) {
	const q = from.pop()
	if (!q) return
	const l = q.map(([f, p, a, b]) => [f, p, back ? a : b])
	apply(l, false); to.push(q); render()
}
let quiet
function say(t, bad = false) { const e = $('#say'); e.textContent = t; e.className = bad ? 'on bad' : 'on'; clearTimeout(quiet); quiet = setTimeout(() => e.className = '', bad ? 6000 : 900) }

// ---------- how hard ----------
const preset = () => now.difficulty.presets[hard]
/** What a preset makes of a value; null: nothing. */
function effective(f, p, v) {
	const q = preset(), k = f + '/' + p.join('/')
	const by = /^weapons\/effects\/blast_player|^police\/shooting\/dmg$|^player\/health\/fall_per_m/.test(k) ? q.damage : /^police\/crimes\/|^police\/heat\/(lost|lost_far|call)$/.test(k) ? q.police
		: /^police\/heat\/fade/.test(k) ? 1e4 / q.police : /^work\/(shifts\/.*\/secs|phone\/.*\/(spare|first)|duty\/fetch_secs|rampage\/secs)$/.test(k) ? q.time : 100
	return by === 100 ? null : v * by / 100
}

// ---------- one value ----------
function cell(f, p, col, title) {
	const v = at(now[f], p)
	if (typeof v !== 'number') return ''
	const was = at(base[f], p), [name, unit, lo, hi, what] = col ?? [title, '', -Infinity, Infinity, '']
	const input = h('input', { class: 'v', type: 'number', step: 'any', value: v, 'data-id': id(f, p), 'aria-label': [title, name].filter(Boolean).join(', ') })
	const eff = h('span', { class: 'eff' })
	const look = () => {
		const n = at(now[f], p)
		input.classList.toggle('changed', n !== was); input.classList.toggle('off', n < lo || n > hi)
		const e = effective(f, p, n); eff.textContent = e === null ? '' : '→ ' + num(e, 3)
	}
	const put = n => { if (!Number.isFinite(n)) return; if (whole[id(f, p)]) n = Math.round(n); apply([[f, p, n]]); look(); follow(); if (chosen?.input === input) side() }
	const q = { f, p, name: [title, name].filter(Boolean).join(' · '), unit, lo, hi, what, was, input, put, look }
	input.addEventListener('focus', () => { chosen = q; side() })
	input.addEventListener('change', () => { put(input.valueAsNumber); input.value = at(now[f], p) })
	input.addEventListener('keydown', e => {
		if (e.key === 'Enter') { input.blur(); input.focus(); input.select() }
		if (e.key !== 'ArrowUp' && e.key !== 'ArrowDown') return
		e.preventDefault()
		const n = at(now[f], p), by = (whole[id(f, p)] ? 1 : 10 ** Math.floor(Math.log10(Math.abs(n) || 1) - 1)) * (e.shiftKey ? 10 : 1)
		put(+(n + (e.key === 'ArrowUp' ? by : -by)).toFixed(6)); input.value = at(now[f], p)
	})
	look()
	return h('span', { class: 'cell' }, input, eff)
}
function follow() { for (const f of derived) f() }
function live(make) { const box = h('div'); const f = () => box.replaceChildren(...[make()].flat(Infinity).filter(Boolean)); derived.push(f); f(); return box }
function side() {
	const q = chosen, e = $('#side')
	if (!q) { e.replaceChildren(h('h2', {}, 'No value chosen'), h('p', { class: 'soft' }, 'Click a number. Up and down change it, with Shift ten times as fast. What is changed goes into the file and into the game that runs.')); return }
	const g = D.schema.groups[q.f + '/' + q.p[0]], v = at(now[q.f], q.p), ref = q.was ?? v
	const span = Math.abs(ref) || 1, lo = Math.max(q.lo, ref < 0 ? ref - span : Math.min(0, ref)), hi = Math.min(q.hi, ref < 0 ? 0 : ref + 2 * span)
	const range = h('input', { type: 'range', min: lo, max: hi, step: whole[id(q.f, q.p)] ? 1 : (hi - lo) / 300, 'aria-label': 'Value' })
	range.value = v
	let from = null
	range.addEventListener('input', () => { from ??= at(now[q.f], q.p); const n = whole[id(q.f, q.p)] ? Math.round(+range.value) : +(+range.value).toPrecision(3); q.input.value = n; line.textContent = num(n, 4) + ' ' + q.unit; const keepText = D.now[q.f], keepDoc = now[q.f]; D.now[q.f] = set(D.now[q.f], q.p, n); now[q.f] = JSON.parse(D.now[q.f]); follow(); D.now[q.f] = keepText; now[q.f] = keepDoc })
	range.addEventListener('change', () => { from = null; q.put(+q.input.value); q.input.value = at(now[q.f], q.p) })
	const line = h('b', {}, num(v, 4) + ' ' + q.unit)
	const back = v !== q.was && q.was !== undefined
	e.replaceChildren(h('h2', {}, q.name), h('p', {}, line, back ? h('span', { class: 'soft' }, `  was ${num(q.was, 4)}, ${v > q.was ? '+' : ''}${q.was ? num((v / q.was - 1) * 100, 0) + ' %' : ''}`) : ''), range,
		...[q.what && h('p', { class: 'soft' }, q.what)].filter(Boolean),
		...[Number.isFinite(q.lo) && h('p', { class: 'small ' + (v < q.lo || v > q.hi ? 'warn' : 'soft') }, `Sensible: ${num(q.lo, 3)} to ${num(q.hi, 3)}`)].filter(Boolean),
		h('p', { class: 'small soft' }, { now: 'The running game takes it over at once.', new: 'Only for what is made from now on: new vehicles and people.', next: 'From the next job on.', start: 'From the next start of a world on.' }[q.f === 'story' ? 'start' : g?.live] ?? ''),
		h('p', { class: 'small soft' }, `${q.f}.json · ${q.p.join('/')}`),
		h('button', { disabled: !back, onclick: () => { q.put(q.was); q.input.value = at(now[q.f], q.p); q.look() } }, 'As committed'))
}

// ---------- tables ----------
const label = (g, r) => g.names?.[r] ?? D.schema.names[g.rows]?.[r] ?? D.schema.names.vehicle[r] ?? r
const head = (c, k) => h('th', { scope: 'col', title: c[4] }, c[0], c[1] ? h('div', { class: 'unit' }, c[1]) : '')
function group(paths) {
	const gs = paths.map(p => [p, D.schema.groups[p], p.split('/')]), [path, g, [f, k]] = gs[0]
	const v = now[f][k]
	const box = (wide, ...kids) => h('section', { class: 'box' + (wide ? ' wide' : '') }, h('h2', {}, g.title), g.about ? h('p', { class: 'soft' }, g.about) : '', ...kids)
	const table = (heads, rows) => h('div', { class: 'scroll' }, h('table', {}, heads && h('thead', {}, h('tr', {}, heads)), h('tbody', {}, rows)))
	if (g.kind === 'list') return box(false, table(null, Object.entries(g.cols).filter(([c]) => c in v).map(([c, col]) => h('tr', {}, h('th', { scope: 'row', title: col[4] }, col[0] || c),
		h('td', {}, typeof v[c] === 'object' ? h('div', { class: 'pair' }, Object.keys(v[c]).map(i => cell(f, [k, c, i], col, Array.isArray(v[c]) ? String(+i + 1) : label(g, i)))) : cell(f, [k, c], col)), h('td', { class: 'unit' }, col[1])))))
	if (g.kind === 'array') return box(false, h('div', { class: 'pair' }, v.map((_, i) => cell(f, [k, i], g.cols, g.title + ' ' + (i + 1)))), h('p', { class: 'unit' }, g.cols[1]))
	if (g.kind === 'columns') return box(false, table(null, Object.keys(v).map(r => h('tr', {}, h('th', { scope: 'row' }, label(g, r)), h('td', {}, h('div', { class: 'pair' }, v[r].map((_, i) => cell(f, [k, r, i], [g.title, ...g.cols, ''], label(g, r) + ' ' + (i + 1)))))))))
	if (g.kind === 'rows') return box(false, table(g.cols.map(c => head(c)), v.map((r, i) => h('tr', {}, r.map((_, j) => h('td', {}, cell(f, [k, i, j], g.cols[j], 'Row ' + (i + 1))))))))
	// Everything about the same rows side by side.
	const cols = gs.flatMap(([, q, [qf, qk]]) => q.kind === 'column' ? [[qf, r => [qk, r], q.cols]] : Object.entries(q.cols).map(([c, col]) => [qf, r => [qk, r, ...(q.kind === 'deep' && now[qf][qk][r]?.of ? ['of'] : []), c], col]))
	const rows = [...new Set(gs.flatMap(([, , [qf, qk]]) => Object.keys(now[qf][qk])))]
	return box(cols.length > 4, table([h('th'), ...cols.map(c => head(c[2]))], rows.map(r => h('tr', {}, h('th', { scope: 'row' }, label(g, r)), cols.map(([qf, p, col]) => h('td', {}, cell(qf, p(r), col, label(g, r))))))))
}
function groups(page) {
	const out = [], had = new Set()
	for (const [p, g] of Object.entries(D.schema.groups)) {
		if (g.page !== page || had.has(p)) continue
		const same = ['table', 'column'].includes(g.kind) && g.rows ? Object.entries(D.schema.groups).filter(([, q]) => q.page === page && q.rows === g.rows && ['table', 'column'].includes(q.kind)).map(q => q[0]) : [p]
		same.forEach(q => had.add(q)); out.push(group(same))
	}
	return h('div', { class: 'groups' }, out)
}

// ---------- pictures ----------
/** rows: [name, value, before, measured, note]. */
function bars(rows, show, title) {
	const most = Math.max(...rows.flatMap(r => [r[1], r[2] ?? 0, r[3] ?? 0]).filter(Number.isFinite), 1e-9) * 1.02
	return h('div', { class: 'bars', role: 'group', 'aria-label': title }, rows.map(([n, v, was, real, note]) => {
		const hint = [n, show(v), was != null && Math.abs(was - v) > 1e-6 ? 'before: ' + show(was) : '', real != null ? 'measured: ' + show(real) : '', note].filter(Boolean).join('\n')
		return [h('span', {}, n), h('span', { class: 't', ...tip(hint) }, h('span', { class: 'b', style: `width:${Number.isFinite(v) ? v / most * 100 : 100}%` }), was != null && Math.abs(was - v) > 1e-6 && Number.isFinite(was) ? h('span', { class: 'was', style: `left:${was / most * 100}%` }) : '', real != null ? h('span', { class: 'real', style: `left:${real / most * 100}%` }) : ''), h('span', { class: 'l' }, show(v))]
	}))
}
const key = real => h('div', { class: 'key' }, h('span', {}, h('i', { style: 'background:var(--blue)' }), 'worked out'), h('span', {}, h('i', { class: 'was' }), 'as committed, where it differs'), real ? h('span', {}, h('i', { class: 'real' }), 'measured while playing') : '')
function tip(text) { return { onpointermove: e => { const t = $('#tip'); t.textContent = text; t.style.whiteSpace = 'pre-line'; t.style.display = 'block'; t.style.left = Math.min(e.clientX + 14, innerWidth - 290) + 'px'; t.style.top = e.clientY + 14 + 'px' }, onpointerleave: () => $('#tip').style.display = 'none' } }
const SERIES = ['var(--blue)', 'var(--s2)', 'var(--s3)']
/** series: [name, [[x, y] ...]]; at most three. */
function lines(series, x, y, title, hint) {
	const W = 640, H = 230, L = 52, B = 26, R = 110
	const mx = Math.max(...series.flatMap(s => s[1].map(p => p[0]))) || 1, my = Math.max(...series.flatMap(s => s[1].map(p => p[1]))) * 1.05 || 1
	const X = v => L + v / mx * (W - L - R), Y = v => H - B - v / my * (H - B - 10)
	const svg = h('svg:svg', { viewBox: `0 0 ${W} ${H}`, role: 'img', 'aria-label': title, style: `max-width:${W}px;width:100%` })
	for (let i = 0; i <= 4; i++) { const v = my / 1.05 * i / 4; svg.append(h('svg:line', { class: 'grid', x1: L, x2: W - R, y1: Y(v), y2: Y(v) }), h('svg:text', { x: L - 6, y: Y(v) + 4, 'text-anchor': 'end' }, y(v))) }
	for (let i = 0; i <= 5; i++) svg.append(h('svg:text', { x: X(mx * i / 5), y: H - 8, 'text-anchor': 'middle' }, x(mx * i / 5)))
	const ends = series.map(([n, l], i) => ({ n, i, y: Y(l.at(-1)[1]) })).sort((a, b) => a.y - b.y)
	ends.forEach((e, i) => { if (i && e.y - ends[i - 1].y < 14) e.y = ends[i - 1].y + 14 })
	series.forEach(([, l], i) => svg.append(h('svg:polyline', { points: l.map(p => X(p[0]) + ',' + Y(p[1])).join(' '), fill: 'none', stroke: SERIES[i], 'stroke-width': 2 })))
	for (const e of ends) svg.append(h('svg:circle', { cx: W - R + 8, cy: e.y, r: 4, fill: SERIES[e.i] }), h('svg:text', { class: 'name', x: W - R + 16, y: e.y + 4 }, e.n))
	const cross = h('svg:line', { class: 'grid', y1: 10, y2: H - B, x1: -9, x2: -9 })
	svg.append(cross)
	svg.addEventListener('pointermove', e => {
		const r = svg.getBoundingClientRect(), v = Math.max(0, Math.min(mx, ((e.clientX - r.left) / r.width * W - L) / (W - L - R) * mx))
		cross.setAttribute('x1', X(v)); cross.setAttribute('x2', X(v))
		const near = series.map(([n, l]) => [n, l.reduce((a, b) => Math.abs(b[0] - v) < Math.abs(a[0] - v) ? b : a)])
		tip([hint?.(near[0][1]) ?? x(near[0][1][0]), ...near.map(([n, p]) => `${n}: ${y(p[1])}`)].join('\n')).onpointermove(e)
	})
	svg.addEventListener('pointerleave', () => $('#tip').style.display = 'none')
	return svg
}
const grid = (heads, rows) => h('div', { class: 'scroll' }, h('table', {}, h('thead', {}, h('tr', {}, heads.map((t, i) => h('th', { scope: 'col', style: i ? 'text-align:right' : '' }, t)))), h('tbody', {}, rows.map(r => h('tr', {}, r.map((c, i) => i ? h('td', { class: 'n' }, c) : h('th', { scope: 'row' }, c)))))))
function assume(o, name, fields) {
	return h('div', { class: 'chips' }, fields.map(([k, t, u]) => h('label', { class: 'small' }, t, h('input', { class: 'v', type: 'number', step: 'any', value: o[k], style: 'width:62px', onchange: e => { if (Number.isFinite(e.target.valueAsNumber)) { o[k] = e.target.valueAsNumber; keep(name, o); follow() } } }), h('span', { class: 'unit' }, u))))
}
const W = k => D.schema.names.weapon[k] ?? k, V = k => D.schema.names.vehicle[k] ?? k
const part = k => D.schema.groups['vehicles/upgrades'].names[k]

// ---------- what follows from the values ----------
let stage = 0, target = 'car', share = 60, deeds = ['shot', 'knockdown', 'carjack'], doing = 'endless'
const real = () => {
	const l = D.measured, sum = (get) => l.reduce((a, s) => { for (const [k, v] of Object.entries(get(s) ?? {})) a[k] = typeof v === 'object' ? Object.fromEntries(Object.keys({ ...a[k], ...v }).map(q => [q, (a[k]?.[q] ?? 0) + (v[q] ?? 0)])) : (a[k] ?? 0) + v; return a }, {})
	return { secs: l.reduce((a, s) => a + s.secs, 0), jobs: sum(s => s.jobs), earned: sum(s => s.earned), spent: sum(s => s.spent), ends: sum(s => s.ends), guns: sum(s => s.guns), skills: sum(s => s.skills), stars: [0, 1, 2, 3, 4, 5].map(i => l.reduce((a, s) => a + (s.stars?.[i] ?? 0), 0)), hurt: l.reduce((a, s) => a + (s.hurt ?? 0), 0) }
}
const select = (o, v, on) => { const s = h('select', { onchange: e => { on(e.target.value); follow() } }, Object.entries(o).map(([k, t]) => h('option', { value: k, selected: k === String(v) }, t))); return s }
function incomes(rows) {
	const was = new Map(calc.income(base, work).map(q => [q.id, q.perMin])), m = real().jobs
	const got = q => { const j = m[q.id]; return j?.secs > 0 && j.done ? j.money / j.secs * 60 : null }
	const l = calc.income(now, work).sort((a, b) => b.perMin - a.perMin)
	return [key(l.some(q => got(q) !== null)), bars(l.map(q => [q.name, q.perMin, was.get(q.id), got(q), `${money(q.pay)} in ${num(q.secs, 0)} s. ${q.note}`]), v => money(v), 'Dollars a minute by kind of work')]
}
const incomeBox = () => h('section', { class: 'box' }, h('h2', {}, 'Worked out: dollars a minute'), assume(work, 'work', [['car', 'Driving through town', 'm/s'], ['foot', 'on foot', 'm/s'], ['idle', 'lost in between', 's'], ['row', 'in a row', ''], ['level', 'level of endless work', '']]), live(incomes))
const PICTURES = {
	vehicles: () => [h('section', { class: 'box' }, h('h2', {}, 'Worked out'), h('div', { class: 'chips' }, h('label', {}, 'Upgrades', select({ 0: 'none', 1: 'first stage', 2: 'second', 3: 'third' }, stage, v => stage = +v))),
		live(() => [grid(['', 'To 50 km/h', 'To 100 km/h', 'Really reaches', 'Stops from 50', 'Into a wall at 50', 'at 80'], Object.keys(now.vehicles.driving).filter(k => !['heli'].includes(k)).map(k => { const q = calc.drive(now, k, stage), s = v => v === null ? '–' : num(v) + ' s'; return [V(k), s(q.to50), s(q.to100), num(q.top, 0) + ' km/h', q.stop === null ? '–' : num(q.stop) + ' m', k.endsWith('boat') ? '–' : num(calc.walls(now, k, 50, stage), 0) + ' ×', k.endsWith('boat') ? '–' : num(calc.walls(now, k, 80, stage), 0) + ' ×'] })),
			h('h3', {}, 'Speed over time, foot down'), lines(['motorcycle', 'car', 'truck'].map(k => [V(k), calc.drive(now, k, stage).curve]), v => num(v, 0) + ' s', v => num(v, 0) + ' km/h', 'Speed over time')]))],
	weapons: () => [h('section', { class: 'box' }, h('h2', {}, 'Worked out'), h('div', { class: 'chips' }, h('label', {}, 'Against', select(Object.fromEntries(Object.keys(now.vehicles.health).map(k => [k, V(k)])), target, v => target = v)), h('label', {}, 'Of a hundred shots hit', h('input', { class: 'v', type: 'number', min: 1, max: 100, value: share, onchange: e => { share = Math.min(100, Math.max(1, e.target.valueAsNumber || 100)); follow() } }))),
		live(() => {
			const l = Object.keys(now.weapons.weapons).map(k => calc.weapon(now, k, share / 100, target)).filter(q => q.vehicle), was = Object.fromEntries(l.map(q => [q.id, calc.weapon(base, q.id, share / 100, target)]))
			return [h('h3', {}, `Seconds until a ${V(target).toLowerCase()} burns`), key(), bars(l.filter(q => q.vehicleSecs > 0).sort((a, b) => a.vehicleSecs - b.vehicleSecs).map(q => [W(q.id), q.vehicleSecs, was[q.id].vehicleSecs, null, q.vehicle + ' hits']), v => num(v) + ' s', 'Seconds until it burns'),
				grid(['', 'Armed person: shots', 'seconds', 'Vehicle: shots', 'seconds', 'Boxes', 'Rounds cost'], l.map(q => [W(q.id), q.person, num(q.personSecs, 2), q.vehicle, num(q.vehicleSecs, 2), q.rounds > 0 ? num(q.vehicle / q.rounds) : '–', q.perVehicle ? money(q.perVehicle) : '–']))]
		}))],
	police: () => [h('section', { class: 'box' }, h('h2', {}, 'Worked out: stars'), h('p', { class: 'soft' }, 'One deed after the other, without a pause. Click to add, click below to take out.'),
		h('div', { class: 'chips' }, Object.entries(D.schema.groups['police/crimes'].names).map(([k, t]) => h('button', { onclick: () => { deeds.push(k); follow() } }, '+ ' + t))),
		live(() => {
			const q = preset().police / 100, name = D.schema.groups['police/crimes'].names, a = calc.heat(now, deeds, true, q), b = calc.heat(now, deeds, false, q), last = l => l.at(-1) ?? 0
			return [grid(['', 'Police watch', 'Nobody watches'], deeds.map((k, i) => [h('button', { onclick: () => { deeds.splice(i, 1); follow() } }, name[k] + ' ×'), num(a[i], 2), num(b[i], 2)])),
				h('p', {}, `Out of sight until all is forgotten: ${num(calc.calm(now, last(a), false, q), 0)} s, with another car or jacket ${num(calc.calm(now, last(a), true, q), 0)} s.`),
				h('p', { class: 'soft' }, `A hit costs ${num(now.police.shooting.dmg * preset().damage / 100)} of 100: ${Math.ceil(100 / (now.police.shooting.dmg * preset().damage / 100))} hits. At 10 m on foot ${num(Math.min(now.police.shooting.most, Math.max(now.police.shooting.least, now.police.shooting.near - 10 * now.police.shooting.per_m)) * 100, 0)} of 100 shots hit.`)]
		}))],
	player: () => [h('section', { class: 'box' }, h('h2', {}, 'Worked out: hours to every level'), h('p', { class: 'soft' }, 'What somebody does in an hour of play. A guess, until you measure it.'), assume(how, 'how', [['driving', 'Driving', 'min'], ['speed', 'at', 'm/s'], ['running', 'running', 'min'], ['blows', 'blows', ''], ['hits', 'hits', ''], ['cells', 'cells of the scanner', '']]),
		live(() => { const s = calc.skills(now, how), n = D.schema.groups['player/skills'].names, m = real(), l = calc.skills(base, how); return [key(m.secs > 600), grid(['', 'Points an hour', '1', '2', '3', '4', '5'], Object.entries(s).map(([k, q]) => [n[k], num(q.hour, 0), ...q.hours.map(v => num(v) + ' h')])), h('h3', {}, 'Hours to the last level'), bars(Object.entries(s).map(([k, q]) => [n[k], q.hours.at(-1), l[k].hours.at(-1), m.secs > 600 && m.skills[k] > 0 ? now.player.levels.at(-1) / (m.skills[k] / m.secs * 3600) : null]), v => num(v) + ' h', 'Hours to the last level')] }))],
	money: () => [incomeBox(), h('section', { class: 'box' }, h('h2', {}, 'Worked out: how long one works for it'), h('div', { class: 'chips' }, h('label', {}, 'Doing', select(Object.fromEntries(calc.income(now, work).map(q => [q.id, q.name])), doing, v => doing = v))),
		live(() => { const a = calc.income(now, work).find(q => q.id === doing).perMin, b = calc.income(base, work).find(q => q.id === doing).perMin, was = new Map(calc.things(base)); const name = t => t.replace(/^w:(.*)$/, (_, k) => W(k)).replace(/^u:(\w+)/, (_, k) => part(k)); return [key(), bars(calc.things(now).map(([t, v]) => [name(t), v / a, was.get(t) / b, null, money(v)]), v => num(v) + ' min', 'Minutes of work for everything on sale'), h('p', { class: 'soft' }, `A business has paid for itself after ${num(calc.idle(now)[0].back)} h, with days of 24 minutes and nobody attacking it.`)] }))],
	work: () => [incomeBox()],
	difficulty: () => [h('section', { class: 'box' }, h('h2', {}, 'Worked out'), live(() => grid(['', 'Hits by the police until down', 'Fall that kills', 'Three shots and one down, seen', 'Until forgotten', 'Courier run, 360 m'], Object.entries(now.difficulty.presets).map(([k, q]) => { const b = now.player.health, s = calc.heat(now, ['shot', 'shot', 'shot', 'knockdown'], true, q.police / 100).at(-1), c = now.work.phone.courier; return [D.schema.groups['difficulty/presets'].names[k], Math.ceil(100 / (now.police.shooting.dmg * q.damage / 100)), num(b.fall + 100 / (b.fall_per_m * q.damage / 100)) + ' m', num(s, 1) + ' stars', num(calc.calm(now, s, false, q.police / 100), 0) + ' s', num((360 / c.pace + c.spare) * q.time / 100, 0) + ' s'] }))))],
}

// ---------- missions ----------
const FIELDS = { near: ['Distance', 'm', 0, 2000, 'From, to'], n: ['Number', '', 1, 200, ''], secs: ['Time', 's', 1, 900, ''], guards: ['Guards', '', 0, 20, ''], hp: ['Health', '', 10, 5000, 'Of the car to be stopped'], pace: ['Pace', 'm/s', 1, 40, 'Time given: way through this'], extra: ['And', 's', 0, 600, ''], heat: ['Heat', 'stars', 0, 5, 'Where police come into it'], min: ['Heat', 'stars', 0, 5, 'At least, before it can be lost'], r: ['Reach', 'm', 1, 60, 'So close counts'], bonus: ['Bonus', '$', 0, 10000, ''], least: ['At least', 's', 0, 900, ''], alarm: ['Alarm', 'share', 0, 1, ''], peak: ['Heat at most', 'stars', 0, 5, ''], pay: ['Pays', '$/s', 0, 2000, ''], clean: ['Undamaged', '', 0, 1, ''], pace_mps: ['Pace', 'm/s', 1, 40, 'Of the one followed'] }
let act = '', open = null
function missions() {
	const all = now.story.missions, by = new Map(all.map((m, i) => [m.id, i])), F = now.story.factions
	const title = id => all[by.get(id)]?.title ?? id ?? 'Start'
	const stats = live(() => {
		const q = calc.story(now.story.missions), w = calc.story(base.story.missions), sum = l => { let t = 0, s = 0; return l.map(m => [t += calc.minutes(m, work), s += m.reward]) }
		const a = sum(q.order), b = sum(w.order), t = a.at(-1), same = JSON.stringify(a) === JSON.stringify(b)
		return [h('p', {}, `${q.order.length} of ${all.length} missions can be reached. Together ${money(t[1])}, by a rough guess in ${num(t[0] / 60)} hours without looking left or right.`), ...q.problems.map(([m, p]) => h('p', { class: 'warn' }, `${title(m)} ${p}.`)),
			lines([['Purse', [[0, 0], ...a]], ...(same ? [] : [['as committed', [[0, 0], ...b]]])], v => num(v / 60) + ' h', money, 'Money over the course of the story', p => title(q.order[a.findIndex(x => x[0] === p[0])]?.id) ),
			q.standing.length ? [h('h3', {}, 'Missions that ask for standing'), grid(['', 'With', 'Asks', 'Sure before it', 'Possible at most'], q.standing.map(s => [title(s.id), F[s.faction].name, s.needs, h('span', { class: s.sure < s.needs ? 'warn' : '' }, s.sure + (s.sure < s.needs ? ' – needs odd jobs' : '')), s.most]))] : '']
	})
	const row = i => {
		const m = all[i], p = ['missions', i]
		const per = live(() => num(now.story.missions[i].reward / calc.minutes(now.story.missions[i], work), 0))
		const more = open === m.id && h('tr', {}, h('td', { colspan: 9 }, h('p', { class: 'soft' }, m.summary), h('p', { class: 'small' }, 'Needs: ', m.needs.map(title).join(', ') || 'nothing', m.unless ? h('span', {}, ' · not after: ', m.unless.map(title).join(', ')) : ''), steps(m.steps, [...p, 'steps'])))
		return [h('tr', { id: 'm-' + m.id }, h('th', { scope: 'row' }, h('button', { 'aria-expanded': String(open === m.id), onclick: () => { open = open === m.id ? null : m.id; render(true) } }, m.title)), h('td', {}, m.act), h('td', { class: 'small' }, now.story.characters[m.giver]?.name ?? m.giver), h('td', { class: 'small soft' }, m.optional ? 'side' : ''), h('td', {}, cell('story', [...p, 'reward'], ['Reward', '$', 0, 50000, ''], m.title)), h('td', { class: 'n' }, num(calc.minutes(m, work))), h('td', { class: 'n' }, per),
			h('td', {}, Object.keys(m.rep).map(f => h('div', { class: 'pair' }, cell('story', [...p, 'rep', f], [F[f].name, '', -10, 10, 'Standing it gives'], m.title), h('span', { class: 'unit' }, F[f].name)))),
			h('td', {}, Object.keys(m.min ?? {}).map(f => h('div', { class: 'pair' }, cell('story', [...p, 'min', f], [F[f].name, '', -10, 30, 'Standing it asks for'], m.title), h('span', { class: 'unit' }, F[f].name))))), more]
	}
	const steps = (l, p) => h('table', {}, h('tbody', {}, l.map((s, i) => [h('tr', {}, h('th', { scope: 'row' }, `${i + 1}. ${s.label ?? s.text ?? s.type}`), h('td', { class: 'small soft' }, s.type), Object.keys(FIELDS).filter(k => typeof s[k] === 'number' || k === 'near' && Array.isArray(s.near)).map(k => h('td', {}, h('div', { class: 'unit' }, FIELDS[k][0] + (FIELDS[k][1] ? ', ' + FIELDS[k][1] : '')), h('div', { class: 'pair' }, k === 'near' ? s.near.map((_, j) => cell('story', [...p, i, 'near', j], FIELDS.near, s.label)) : cell('story', [...p, i, k], FIELDS[k], s.label))))),
		...(s.options ?? []).map((o, j) => h('tr', {}, h('td', { colspan: 12 }, h('b', { class: 'small' }, '“' + o.text + '”'), Object.keys(o.rep ?? {}).map(f => [' ', cell('story', [...p, i, 'options', j, 'rep', f], [F[f].name, '', -10, 10, 'Standing it gives'], o.text), h('span', { class: 'unit' }, ' ' + F[f].name)]), steps(o.steps ?? [], [...p, i, 'options', j, 'steps']))))])))
	const shown = all.map((_, i) => i).filter(i => act === '' || String(all[i].act) === act)
	return [h('section', { class: 'box' }, h('h2', {}, 'The story'), stats), h('section', { class: 'box' }, h('h2', {}, 'What needs what'), h('p', { class: 'soft' }, 'Left to right. Dashed: beside the story. Click one to see what it needs and what needs it.'), graph(all)),
		h('section', { class: 'box' }, h('h2', {}, 'All missions'), h('div', { class: 'chips' }, h('label', {}, 'Act ', h('select', { onchange: e => { act = e.target.value; render(true) } }, h('option', { value: '' }, 'all'), now.story.acts.map((a, i) => h('option', { value: i + 1, selected: act === String(i + 1) }, `${i + 1} · ${typeof a === 'string' ? a : a.title}`))))),
			h('div', { class: 'scroll' }, h('table', {}, h('thead', {}, h('tr', {}, ['Mission', 'Act', 'From', '', 'Reward', 'About min', '$ a min', 'Standing it gives', 'Standing it asks'].map(t => h('th', { scope: 'col' }, t)))), h('tbody', {}, shown.map(row)))))]
}
function graph(all) {
	const by = new Map(all.map(m => [m.id, m])), depth = new Map()
	const deep = id => { if (!depth.has(id)) { depth.set(id, 0); depth.set(id, Math.max(-1, ...by.get(id).needs.filter(n => by.has(n)).map(deep)) + 1) } return depth.get(id) }
	all.forEach(m => deep(m.id))
	const cols = []
	for (const m of all) (cols[depth.get(m.id)] ??= []).push(m)
	const pos = new Map(), W = 150, H = 22, GX = 44, GY = 8
	cols.forEach((l, x) => { l.sort((a, b) => mean(a) - mean(b)); l.forEach((m, y) => pos.set(m.id, [x * (W + GX) + 4, y * (H + GY) + 4])) })
	function mean(m) { const l = m.needs.map(n => pos.get(n)?.[1]).filter(v => v !== undefined); return l.length ? l.reduce((a, b) => a + b) / l.length : 0 }
	const w = cols.length * (W + GX), t = Math.max(...cols.map(c => c.length)) * (H + GY) + 8
	const before = open && by.has(open) ? calc.ancestors(by, open) : null, after = open ? new Set(all.filter(m => calc.ancestors(by, m.id).has(open)).map(m => m.id)) : null
	const on = id => !open || id === open || before?.has(id) || after?.has(id)
	const svg = h('svg:svg', { width: w, height: t, role: 'group', 'aria-label': 'Which mission needs which. The same is in the table below.' })
	for (const m of all) for (const n of m.needs) if (pos.has(n)) { const [a, b] = pos.get(n), [c, d] = pos.get(m.id); svg.append(h('svg:path', { class: 'edge' + (open && on(n) && on(m.id) ? ' on' : ''), d: `M${a + W},${b + H / 2} C${a + W + 24},${b + H / 2} ${c - 24},${d + H / 2} ${c},${d + H / 2}` })) }
	for (const m of all) { const [x, y] = pos.get(m.id); const g = h('svg:g', { class: 'node' + (m.optional ? ' opt' : '') + (m.id === open ? ' on' : '') + (on(m.id) ? '' : ' dim'), tabindex: 0, role: 'button', 'aria-label': m.title, onclick: () => { open = open === m.id ? null : m.id; act = ''; render(true) }, onkeydown: e => { if (e.key === 'Enter') { open = open === m.id ? null : m.id; act = ''; render(true) } } }, h('svg:rect', { x, y, width: W, height: H, rx: 4 }), h('svg:text', { x: x + 7, y: y + 15 }, m.title.length > 22 ? m.title.slice(0, 21) + '…' : m.title), h('svg:title', {}, `${m.title}, act ${m.act}, ${money(m.reward)}`)); svg.append(g) }
	return h('div', { class: 'scroll' }, svg)
}

// ---------- measured ----------
const FROM = { jobs: 'Jobs on the phone', duty: 'Shifts', beat: 'Police patrol', story: 'Missions', holdup: 'Hold-ups', trade: 'Businesses, car buyer', goods: 'Trade', war: 'Districts', race: 'Races', tour: 'City challenge', finds: 'Packages, rampages', sights: 'Sights', stunts: 'Stunts', rivals: 'Rivals', shops: 'Shops', crew: 'Helpers', cameras: 'Tickets', gifts: 'Presents', daily: 'Task of the day', heist: 'Bank', places: 'Shops', classic: 'Hospital, bail', fuel: 'Fuel', feats: 'Cheats', turf: 'Friends', other: 'Other' }
function played() {
	const m = real(), hrs = m.secs / 3600, guns = Object.entries(m.guns).filter(([, g]) => g.shots)
	if (!D.measured.length) return h('section', { class: 'box' }, h('h2', {}, 'Nothing measured yet'), h('p', {}, 'Start the game from the project with developer mode on and play. Every 20 seconds it writes down what earned and cost money, how long jobs and stars last and what hits. It stays on this computer, in tools/balance/measured.'))
	const per = o => Object.entries(o).sort((a, b) => b[1] - a[1]).map(([k, v]) => [FROM[k] ?? k, v / hrs, null, null, money(v) + ' in all'])
	const jobs = Object.entries(m.jobs).filter(([, j]) => j.done || j.failed).sort((a, b) => (b[1].done + b[1].failed) - (a[1].done + a[1].failed)), name = Object.fromEntries(calc.income(now, work).map(q => [q.id, q.name]).concat(now.story.missions.map(q => [q.id, q.title])))
	return [h('section', { class: 'box' }, h('h2', {}, `${D.measured.length} ${D.measured.length === 1 ? 'sitting' : 'sittings'}, ${num(m.secs / 3600)} h`), h('p', {}, `An hour: down ${num((m.ends.knockout ?? 0) / hrs)}×, arrested ${num((m.ends.arrest ?? 0) / hrs)}×, drowned ${num((m.ends.drowned ?? 0) / hrs)}×.`),
		h('button', { onclick: () => { const h1 = v => Math.round(v / hrs); if (m.skills.shoot) how.hits = h1(m.skills.shoot / now.player.practice.hit); if (m.skills.scan) how.cells = h1(m.skills.scan / now.player.practice.cell); if (m.skills.drive) { how.driving = Math.max(1, h1(m.skills.drive * now.player.practice.m_per_point.drive / how.speed / 60)) } keep('how', how); say('Page “Player and skills” now reckons with it') } }, 'Reckon skills with this')),
		h('section', { class: 'box' }, h('h2', {}, 'Earned an hour'), bars(per(m.earned), money, 'Earned an hour')), h('section', { class: 'box' }, h('h2', {}, 'Spent an hour'), bars(per(m.spent), money, 'Spent an hour')),
		h('section', { class: 'box' }, h('h2', {}, 'Time with stars'), bars(m.stars.map((v, i) => [i === 1 ? '1 star' : i + ' stars', v / m.secs * 100, null, null, num(v / 60) + ' min']), v => num(v) + ' %', 'Share of time by stars')),
		h('section', { class: 'box' }, h('h2', {}, 'Jobs'), grid(['', 'Done', 'Failed', 'Seconds each', 'Pays each', '$ a minute'], jobs.map(([k, j]) => { const n = j.done + j.failed; return [name[k] ?? k, j.done, j.failed, num(j.secs / n, 0), j.done ? money(j.money / j.done) : '–', j.secs ? money(j.money / j.secs * 60) : '–'] }))),
		h('section', { class: 'box' }, h('h2', {}, 'Weapons'), guns.length ? grid(['', 'Shots', 'Hits', 'Of a hundred'], guns.map(([k, g]) => [W(k), g.shots, g.hits, num(g.hits / g.shots * 100, 0)])) : h('p', { class: 'soft' }, 'Not a shot.'))]
}

// ---------- what has changed ----------
function where(f, p) {
	if (f === 'story') { const m = now.story.missions[p[1]] ?? {}; return ['Mission: ' + m.title, p.slice(2).join(' ')] }
	const g = D.schema.groups[f + '/' + p[0]], c = g?.kind === 'list' ? g.cols[p[1]]?.[0] : g?.kind === 'column' ? label(g, p[1]) : g?.rows ? label(g, p[1]) + ' · ' + (g.cols[p.at(-1)]?.[0] ?? +p.at(-1) + 1) : String(+p.at(-1) + 1)
	return [g?.title ?? f, c]
}
function changed() {
	const l = changes(), name = h('input', { placeholder: 'Name', 'aria-label': 'Name of the variant', maxlength: 40 }), note = h('input', { placeholder: 'What it tries', 'aria-label': 'What it tries', style: 'flex:1;min-width:160px' })
	const post = async (body, then) => { const r = await fetch('/api/variant', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) }); const d = await r.json(); if (!r.ok) return say(d, true); await load(); render(); say(then) }
	const back = () => l.map(([f, p, was]) => [f, p, was])
	return [h('section', { class: 'box' }, h('h2', {}, l.length ? `${l.length} values differ from the last commit` : 'Everything as in the last commit'), l.length ? h('button', { onclick: () => { apply(back()); render() } }, 'All back') : '',
		h('div', { class: 'scroll' }, h('table', {}, h('tbody', {}, l.map(([f, p, was, v]) => { const [a, b] = where(f, p); return h('tr', {}, h('th', { scope: 'row' }, a), h('td', {}, b), h('td', { class: 'n soft' }, was === null ? 'new' : num(was, 4)), h('td', { class: 'n' }, h('b', {}, v === null ? 'gone' : num(v, 4))), h('td', { class: 'n soft' }, was && v !== null ? `${v > was ? '+' : ''}${num((v / was - 1) * 100, 0)} %` : ''), h('td', {}, h('button', { onclick: () => { apply([[f, p, was]]); render() } }, 'Back'))) }))))),
		h('section', { class: 'box' }, h('h2', {}, 'Variants'), h('p', { class: 'soft' }, 'A variant is everything that differs now, under a name. Trying one takes the present changes back first; Undo brings them again.'),
			h('form', { class: 'chips', onsubmit: e => { e.preventDefault(); post({ name: name.value.trim(), note: note.value.trim(), edits: l.map(([f, p, , v]) => [f, p, v]) }, 'Kept') } }, name, note, h('button', { disabled: !l.length }, 'Keep these changes')),
			h('table', {}, h('tbody', {}, Object.entries(D.variants).map(([n, q]) => h('tr', {}, h('th', { scope: 'row' }, n), h('td', { class: 'soft' }, q.note), h('td', { class: 'n' }, q.edits.length + ' values'), h('td', {}, h('button', { onclick: () => {
				const all = new Map(back().map(e => [id(e[0], e[1]), e])); for (const e of q.edits) all.set(id(e[0], e[1]), e)
				try { apply([...all.values()]); render(); say(`“${n}” is on`) } catch (x) { say(`Does not fit any more: ${x.message}`, true) } } }, 'Try'), ' ', h('button', { onclick: () => { if (confirm(`Delete the variant “${n}”?`)) post({ name: n, edits: null }, 'Deleted') } }, 'Delete')))))))]
}
function search(t) {
	const words = t.toLowerCase().split(/\s+/).filter(Boolean), out = []
	for (const f in now) for (const [p] of numbers(scan(D.now[f]))) {
		if (f === 'story' && p[0] !== 'missions') continue
		const [a, b] = where(f, p), g = D.schema.groups[f + '/' + p[0]], text = `${a} ${b} ${f} ${p.join(' ')} ${g?.about ?? ''}`.toLowerCase()
		if (!words.every(w => text.includes(w))) continue
		const col = f === 'story' ? FIELDS[p.at(-1)] ?? FIELDS[p.at(-2)] ?? ['', '', -1e4, 1e5, ''] : g.kind === 'list' ? g.cols[p[1]] : g.kind === 'column' || g.kind === 'array' ? g.cols : g.kind === 'columns' ? ['', ...g.cols, ''] : g.kind === 'rows' ? g.cols[p[2]] : g.cols[p.at(-1)]
		out.push(h('tr', {}, h('th', { scope: 'row' }, a), h('td', {}, b), h('td', {}, cell(f, p, col, a + ' ' + b)), h('td', { class: 'unit' }, col[1])))
		if (out.length >= 200) break
	}
	return h('section', { class: 'box' }, h('h2', {}, `${out.length}${out.length >= 200 ? ' or more' : ''} values with “${t}”`), h('div', { class: 'scroll' }, h('table', {}, h('tbody', {}, out))))
}

// ---------- the page ----------
const pages = () => [...D.schema.pages, ['missions', 'Missions'], ['measured', 'Measured'], ['changes', 'Changes and variants']]
const page = () => pages().some(p => p[0] === location.hash.slice(1)) ? location.hash.slice(1) : 'vehicles'
function top() {
	const n = changes().length
	$('#count').textContent = n ? `${n} changed` : 'As committed'; $('#undo').disabled = !undo.length; $('#redo').disabled = !redo.length
}
function render(stay = false) {
	const p = page(), y = scrollY, find = $('#search').value.trim(), held = chosen && id(chosen.f, chosen.p)
	derived = []
	$('#nav').replaceChildren(...pages().map(([k, t]) => h('a', { href: '#' + k, 'aria-current': k === p && !find ? 'page' : null }, t)))
	$('#page').replaceChildren(...[find ? search(find) : p === 'missions' ? missions() : p === 'measured' ? played() : p === 'changes' ? changed() : [groups(p), PICTURES[p]?.() ?? []]].flat(Infinity).filter(Boolean))
	chosen = null; side(); top()
	if (held) { const e = document.querySelector(`[data-id="${CSS.escape(held)}"]`); if (e && stay !== 'new') e.focus({ preventScroll: true }) }
	if (stay !== 'new') scrollTo(0, y); else scrollTo(0, 0)
}
$('#undo').onclick = () => step(undo, redo, true); $('#redo').onclick = () => step(redo, undo, false)
addEventListener('keydown', e => { if (!(e.ctrlKey || e.metaKey) || e.key.toLowerCase() !== 'z') return; e.preventDefault(); document.activeElement?.blur(); e.shiftKey ? step(redo, undo, false) : step(undo, redo, true) })
addEventListener('hashchange', () => { $('#search').value = ''; render('new') })
let wait
$('#search').oninput = () => { clearTimeout(wait); wait = setTimeout(() => render(), 200) }
await load()
$('#hard').replaceChildren(...Object.keys(now.difficulty.presets).map(k => h('option', { value: k, selected: k === hard }, D.schema.groups['difficulty/presets'].names[k])))
$('#hard').onchange = e => { hard = e.target.value; render() }
render('new')
// Somebody else writes these files too: an editor, git, the game its measurements.
setInterval(async () => { try { const s = await (await fetch('/api/stamp')).json(); if (s !== stamp && !busy) { const had = JSON.stringify(D.now); await load(); if (JSON.stringify(D.now) !== had) { undo = []; redo = []; say('The files have changed') } render() } } catch { say('The server is gone: node tools/balance.mjs', true) } }, 2000)
