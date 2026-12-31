// Changes single numbers in a JSON text and leaves every other character where it was, so that a commit shows what was
// tuned and nothing else. "38.0" stays a number with a point, "38" stays whole: the game tells them apart.
export function scan(text) {
	let i = 0
	const space = () => { while (/\s/.test(text[i] ?? '')) i++ }
	const string = () => {
		const from = i++
		while (text[i] !== '"') { if (i >= text.length) throw new Error('A text without an end'); i += text[i] === '\\' ? 2 : 1 }
		return JSON.parse(text.slice(from, ++i))
	}
	const value = () => {
		space()
		const start = i, c = text[i]
		if (c === '{' || c === '[') {
			const node = { kind: c === '{' ? 'object' : 'array', start, parts: new Map() }
			i++; space()
			if (text[i] === (c === '{' ? '}' : ']')) { node.end = ++i; return node }
			for (let n = 0; ; n++) {
				space()
				const at = i
				const key = c === '{' ? string() : n
				if (c === '{') { space(); if (text[i++] !== ':') throw new Error('No colon at ' + i) }
				const part = value()
				part.from = at
				node.parts.set(String(key), part)
				space()
				const next = text[i++]
				if (next === ',') continue
				if (next !== (c === '{' ? '}' : ']')) throw new Error('No comma at ' + i)
				node.end = i
				return node
			}
		}
		if (c === '"') { string(); return { kind: 'string', start, end: i } }
		const m = /^(-?\d+(\.\d+)?([eE][-+]?\d+)?|true|false|null)/.exec(text.slice(i, i + 40))
		if (!m) throw new Error('Not JSON at ' + i)
		i += m[0].length
		return { kind: /\d/.test(m[0]) ? 'number' : 'word', start, end: i, token: m[0], whole: /^-?\d+$/.test(m[0]) }
	}
	const root = value()
	space()
	if (i !== text.length) throw new Error('Something after the end')
	return root
}
export function find(root, path) {
	let n = root
	for (const k of path) { n = n?.parts?.get(String(k)); if (!n) return null }
	return n
}
export function token(v, whole) {
	if (typeof v !== 'number' || !Number.isFinite(v)) throw new Error('Not a number: ' + v)
	if (whole) return String(Math.round(v))
	const t = String(+v.toFixed(6))
	if (t.includes('e')) throw new Error('Too small or too large: ' + v)
	return t.includes('.') ? t : t + '.0'
}
/** Sets one number. A key that is not there yet is added to its object; null takes one out again. */
export function set(text, path, v) {
	const root = scan(text), n = find(root, path)
	if (n) {
		if (n.kind !== 'number') throw new Error('No number at ' + path.join('/'))
		if (v !== null) return text.slice(0, n.start) + token(v, n.whole) + text.slice(n.end)
		const home = find(root, path.slice(0, -1))
		if (home.kind !== 'object') throw new Error('Only out of an object: ' + path.join('/'))
		const all = [...home.parts.values()], k = all.indexOf(n)
		if (all.length === 1) return text.slice(0, home.start) + '{}' + text.slice(home.end)
		return k ? text.slice(0, all[k - 1].end) + text.slice(n.end) : text.slice(0, n.from) + text.slice(all[1].from)
	}
	if (v === null) return text
	const home = find(root, path.slice(0, -1)), key = JSON.stringify(String(path.at(-1)))
	if (home?.kind !== 'object') throw new Error('Nothing at ' + path.join('/'))
	const t = `${key}: ${Number.isInteger(v) ? v : token(v)}`
	if (!home.parts.size) return text.slice(0, home.start) + `{ ${t} }` + text.slice(home.end)
	const end = [...home.parts.values()].at(-1).end
	return text.slice(0, end) + ', ' + t + text.slice(end)
}
/** Every number in it: [path, value, whole]. */
export function numbers(node, path = [], out = []) {
	if (node.kind === 'number') out.push([path, Number(node.token), node.whole])
	for (const [k, p] of node.parts ?? []) numbers(p, [...path, k], out)
	return out
}

// ---------- whole documents ----------
const same = (a, b) => a === b || a && b && typeof a === 'object' && typeof b === 'object' && Array.isArray(a) === Array.isArray(b) && Object.keys(a).length === Object.keys(b).length && Object.keys(a).every(k => Object.hasOwn(b, k) && same(a[k], b[k]))
/**
 * The text of a document after changes: what is as it was keeps every character, the rest is written in the style around it.
 * lean: a new object goes on one line if it is no longer than this (0: never).
 */
export function reprint(text, doc, { unit = '\t', lean = 0 } = {}) {
	const old = JSON.parse(text)
	const flat = v => Array.isArray(v) ? '[' + v.map(flat).join(', ') + ']' : v && typeof v === 'object' ? Object.keys(v).length ? '{ ' + Object.entries(v).map(([k, q]) => JSON.stringify(k) + ': ' + flat(q)).join(', ') + ' }' : '{}' : JSON.stringify(v)
	const fresh = (v, pad) => {
		if (!v || typeof v !== 'object' || !Object.keys(v).length) return JSON.stringify(v)
		if (lean && flat(v).length <= lean) return flat(v)
		const list = Array.isArray(v), inner = Object.entries(v).map(([k, q]) => pad + unit + (list ? '' : JSON.stringify(k) + ': ') + fresh(q, pad + unit))
		return (list ? '[' : '{') + '\n' + inner.join(',\n') + '\n' + pad + (list ? ']' : '}')
	}
	const go = (node, was, v, pad) => {
		if (same(was, v)) return text.slice(node.start, node.end)
		if (typeof v === 'number' && node.kind === 'number') return node.whole || !Number.isInteger(v) ? JSON.stringify(v) : v + '.0'
		const list = Array.isArray(v)
		if (!v || typeof v !== 'object' || node.kind !== (list ? 'array' : 'object') || !node.parts.size) return fresh(v, pad)
		const many = text.slice(node.start + 1, [...node.parts.values()][0].from).includes('\n')
		const deep = many ? /[^\n]*$/.exec(text.slice(node.start + 1, [...node.parts.values()][0].from))[0] : pad
		let parts
		if (list) {
			// Equal ones are found again wherever they are now; one between two found neighbours is the old one, changed.
			const at = v.map(() => -1), used = new Set()
			let a = 0, b = 0
			while (a < v.length && a < was.length && same(was[a], v[a])) { at[a] = a; used.add(a); a++ }
			while (b < v.length - a && b < was.length - a && same(was[was.length - 1 - b], v[v.length - 1 - b])) { at[v.length - 1 - b] = was.length - 1 - b; used.add(was.length - 1 - b); b++ }
			for (let i = a; i < v.length - b; i++) { const k = was.findIndex((q, n) => !used.has(n) && same(q, v[i])); if (k >= 0) { at[i] = k; used.add(k) } }
			for (let i = a; i < v.length - b; i++) if (at[i] < 0) { const k = i && at[i - 1] >= 0 ? at[i - 1] + 1 : i; if (k < was.length && !used.has(k)) { at[i] = k; used.add(k) } }
			parts = v.map((q, i) => at[i] >= 0 ? go(node.parts.get(String(at[i])), was[at[i]], q, deep) : fresh(q, deep))
		} else parts = Object.entries(v).map(([k, q]) => JSON.stringify(k) + ': ' + (node.parts.has(k) ? go(node.parts.get(k), was[k], q, deep) : fresh(q, deep)))
		if (!parts.length) return list ? '[]' : '{}'
		return many ? (list ? '[' : '{') + '\n' + parts.map(p => deep + p).join(',\n') + '\n' + pad + (list ? ']' : '}') : list ? '[' + parts.join(', ') + ']' : '{ ' + parts.join(', ') + ' }'
	}
	const root = scan(text)
	const out = text.slice(0, root.start) + go(root, old, doc, '') + text.slice(root.end)
	if (!same(JSON.parse(out), doc)) throw new Error('Could not be written')
	return out
}
