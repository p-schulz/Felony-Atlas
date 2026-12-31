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
