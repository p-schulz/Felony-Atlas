#!/usr/bin/env node
// The editors for balance and story: node tools/balance.mjs [port], then http://127.0.0.1:8777. No packages.
// It listens on this computer only and writes nothing but numbers in godot/balance/*.json, the story (godot/story/story.json,
// comic.json), its German (godot/lang/de.json) and the variants in tools/balance/variants. See docs/balance.md, docs/story-editor.md
import http from 'node:http'
import fs from 'node:fs'
import path from 'node:path'
import { execFileSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import crypto from 'node:crypto'
import { set, scan, reprint } from './balance/json-edit.mjs'

const root = path.resolve(process.env.BALANCE_ROOT ?? path.join(path.dirname(fileURLToPath(import.meta.url)), '..'))
const here = path.join(path.dirname(fileURLToPath(import.meta.url)), 'balance')
const port = Number(process.argv[2] ?? 8777)
const NAMES = ['vehicles', 'weapons', 'police', 'player', 'money', 'work', 'people', 'difficulty']
const FILES = Object.fromEntries([...NAMES.map(n => [n, `godot/balance/${n}.json`]), ['story', 'godot/story/story.json']])
const PAGE = { '/': ['editor.html', 'text/html'], '/editor.mjs': ['editor.mjs', 'text/javascript'], '/story': ['story.html', 'text/html'], '/story.mjs': ['story.mjs', 'text/javascript'], '/pages.mjs': ['pages.mjs', 'text/javascript'], '/ui.mjs': ['ui.mjs', 'text/javascript'], '/style.css': ['style.css', 'text/css'], '/calc.mjs': ['calc.mjs', 'text/javascript'], '/json-edit.mjs': ['json-edit.mjs', 'text/javascript'] }
// Whole documents, and how each is written: see reprint().
const TEXTS = { story: ['godot/story/story.json', { unit: '  ' }], comic: ['godot/story/comic.json', { lean: 220 }], de: ['godot/lang/de.json', {}] }
const FONTS = { 'barlow.woff2': 'ui/barlow-condensed-600.woff2', 'gothic.woff2': 'league-gothic.woff2' }
const variants = path.join(root, 'tools/balance/variants'), measured = path.join(root, 'tools/balance/measured')

const read = f => fs.readFileSync(path.join(root, FILES[f]), 'utf8')
function committed(f) {
	try { return execFileSync('git', ['-C', root, 'show', 'HEAD:' + FILES[f]], { encoding: 'utf8', maxBuffer: 1 << 26, stdio: ['ignore', 'pipe', 'ignore'] }) } catch { return null }
}
const list = dir => fs.existsSync(dir) ? fs.readdirSync(dir).filter(f => f.endsWith('.json')).sort() : []
const parsed = file => { try { return JSON.parse(fs.readFileSync(file, 'utf8')) } catch { return null } }
/** All of a file at once: the game must never see half of it. */
function write(file, text) { fs.writeFileSync(file + '.tmp', text); fs.renameSync(file + '.tmp', file) }
const stamp = () => [...Object.values(FILES), TEXTS.comic[0], TEXTS.de[0]].map(f => { try { return fs.statSync(path.join(root, f)).mtimeMs } catch { return 0 } }).join() + list(measured).length + list(variants).length
const safe = n => typeof n === 'string' && /^[\p{L}\p{N}][\p{L}\p{N} _-]{0,40}$/u.test(n)

function all() {
	const now = {}, base = {}
	for (const f in FILES) { now[f] = read(f); base[f] = committed(f) ?? now[f] }
	return { now, base, schema: parsed(path.join(root, 'godot/balance/schema.json')), stamp: stamp(),
		variants: Object.fromEntries(list(variants).map(f => [f.slice(0, -5), parsed(path.join(variants, f))]).filter(q => q[1])),
		measured: list(measured).slice(-200).map(f => parsed(path.join(measured, f))).filter(Boolean) }
}
/** edits: [[file, path, number or null]]. All of them or none. */
function save(edits) {
	const texts = {}
	for (const [f, at, v] of edits) {
		if (!Object.hasOwn(FILES, f) || !Array.isArray(at) || !at.length) throw new Error('No such value')
		texts[f] = set(texts[f] ?? read(f), at, v)
	}
	for (const f in texts) scan(texts[f])
	for (const f in texts) write(path.join(root, FILES[f]), texts[f])
}
const sum = t => crypto.createHash('sha1').update(t).digest('hex')
const whole = n => fs.readFileSync(path.join(root, TEXTS[n][0]), 'utf8')
/** What the scripts say: every text in quotes, and those handed to tr(). */
function code() {
	const all = new Set(), asked = new Set(), dir = path.join(root, 'godot/scripts')
	const un = t => { try { return JSON.parse('"' + t.replace(/\\'/g, "'") + '"') } catch { return t } }
	for (const f of fs.existsSync(dir) ? fs.readdirSync(dir, { recursive: true }) : []) {
		if (!String(f).endsWith('.gd')) continue
		const t = fs.readFileSync(path.join(dir, String(f)), 'utf8')
		for (const m of t.matchAll(/"((?:[^"\\\n]|\\.)*)"/g)) all.add(un(m[1]))
		for (const m of t.matchAll(/\b(?:tr|Lang\.t)\("((?:[^"\\\n]|\\.)*)"\)/g)) if (/\p{L}/u.test(m[1])) asked.add(un(m[1]))
	}
	return [all, asked]
}
function tale() {
	const now = {}, base = {}, hash = {}
	for (const n in TEXTS) {
		now[n] = whole(n); hash[n] = sum(now[n])
		try { base[n] = JSON.parse(execFileSync('git', ['-C', root, 'show', 'HEAD:' + TEXTS[n][0]], { encoding: 'utf8', maxBuffer: 1 << 26, stdio: ['ignore', 'pipe', 'ignore'] })) } catch { base[n] = JSON.parse(now[n]) }
		now[n] = JSON.parse(now[n])
	}
	const [all, asked] = code(), dir = path.join(root, 'godot/assets/comic')
	return { now, base, hash, stage: parsed(path.join(root, 'godot/story/stage.json')), pics: fs.readdirSync(dir).filter(f => f.endsWith('.webp')).map(f => f.slice(0, -5)),
		code: Object.keys(now.de).filter(k => all.has(k)), asked: [...asked].filter(k => !(k in now.de)), weapons: Object.keys(parsed(path.join(root, 'godot/balance/weapons.json')).weapons) }
}
/** docs: whole documents; from: the checksums of the files they were made of. If one is another by now, nothing is written. */
function tell(docs, from) {
	const out = {}
	for (const n in docs) {
		if (!Object.hasOwn(TEXTS, n)) throw new Error('No such file')
		const text = whole(n), d = docs[n]
		if (sum(text) !== from?.[n]) throw new Error('The file has changed meanwhile')
		if (n === 'de' && !Object.values(d).every(v => typeof v === 'string')) throw new Error('Texts only')
		if (n === 'comic' && !['home', 'still', 'aside', 'acts', 'prologue', 'missions'].every(k => d[k] && typeof d[k] === 'object')) throw new Error('Not all of it')
		if (n === 'story') {
			if (!['title', 'player', 'factions', 'characters', 'acts', 'missions'].every(k => d[k])) throw new Error('Not all of it')
			const ids = d.missions.map(m => m.id)
			if (new Set(ids).size !== ids.length || !ids.every(i => /^[a-z][a-z0-9_]*$/.test(i))) throw new Error('Names of missions: small letters, digits, _, each only once')
			for (const m of d.missions) if (typeof m.title !== 'string' || !d.characters[m.giver] || !m.steps?.length || ['needs', 'intro', 'steps'].some(k => !Array.isArray(m[k])) || typeof m.rep !== 'object' || typeof m.reward !== 'number') throw new Error(`Mission ${m.id} is not complete`)
		}
		out[n] = reprint(text, d, TEXTS[n][1])
	}
	for (const n in out) write(path.join(root, TEXTS[n][0]), out[n])
	return Object.fromEntries(Object.entries(out).map(([n, t]) => [n, sum(t)]))
}
/** Asks the running game (godot/scripts/game/rehearsal.gd) to show something. */
function show(q) {
	fs.mkdirSync(measured, { recursive: true })
	write(path.join(measured, 'show.txt'), JSON.stringify({ at: Date.now() / 1000, do: ['play', 'prologue'].includes(q.do) ? q.do : 'pages', mission: String(q.mission ?? ''), part: String(q.part ?? 'in'), n: Number(q.n) || 0 }))
}
const server = http.createServer((q, a) => {
	const send = (code, body, type = 'application/json') => { a.writeHead(code, { 'Content-Type': type + (/^(text|application)/.test(type) ? '; charset=utf-8' : ''), 'Cache-Control': /^(image|font)/.test(type) ? 'max-age=600' : 'no-store', 'Content-Security-Policy': "default-src 'self'; style-src 'self' 'unsafe-inline'", 'X-Content-Type-Options': 'nosniff' }); a.end(body) }
	// Only this page may talk to it, not one from elsewhere that happens to be open in the same browser.
	const own = [`127.0.0.1:${server.address().port}`, `localhost:${server.address().port}`]
	if (!own.includes(q.headers.host)) return send(403, '"Not from here"')
	const url = new URL(q.url, 'http://x')
	if (q.method === 'GET') {
		if (Object.hasOwn(PAGE, url.pathname)) return send(200, fs.readFileSync(path.join(here, PAGE[url.pathname][0])), PAGE[url.pathname][1])
		const pic = /^\/pic\/([a-z0-9-]+)\.webp$/.exec(url.pathname), type = Object.hasOwn(FONTS, url.pathname.slice(6)) && url.pathname.startsWith('/font/')
		try {
			if (pic) return send(200, fs.readFileSync(path.join(root, 'godot/assets/comic', pic[1] + '.webp')), 'image/webp')
			if (type) return send(200, fs.readFileSync(path.join(root, 'godot/assets/fonts', FONTS[url.pathname.slice(6)])), 'font/woff2')
			if (url.pathname === '/api/story') return send(200, JSON.stringify({ ...tale(), stamp: stamp() }))
			if (url.pathname === '/api/all') return send(200, JSON.stringify(all()))
			if (url.pathname === '/api/stamp') return send(200, JSON.stringify(stamp()))
		} catch (e) { return send(500, JSON.stringify(e.message)) }
		return send(404, '"Nothing here"')
	}
	if (q.method !== 'POST' || !own.some(h => q.headers.origin === 'http://' + h) || !q.headers['content-type']?.startsWith('application/json')) return send(403, '"Not from here"')
	let body = ''
	q.setEncoding('utf8')
	q.on('data', d => { body += d; if (body.length > 5e6) q.destroy() })
	q.on('end', () => {
		try {
			const d = JSON.parse(body)
			if (url.pathname === '/api/save') { save(d.edits); return send(200, JSON.stringify({ stamp: stamp() })) }
			if (url.pathname === '/api/story') { const hash = tell(d.docs, d.from); return send(200, JSON.stringify({ hash, stamp: stamp() })) }
			if (url.pathname === '/api/show') { show(d); return send(200, '{}') }
			if (url.pathname === '/api/variant') {
				if (!safe(d.name)) throw new Error('Letters, digits, spaces, _ and -')
				const file = path.join(variants, d.name + '.json')
				if (d.edits === null) fs.rmSync(file, { force: true })
				else { fs.mkdirSync(variants, { recursive: true }); write(file, '{\n\t"note": ' + JSON.stringify(String(d.note ?? '')) + ',\n\t"edits": [\n' + d.edits.map(e => '\t\t' + JSON.stringify([String(e[0]), e[1], e[2] === null ? null : Number(e[2])])).join(',\n') + '\n\t]\n}\n') }
				return send(200, JSON.stringify({ stamp: stamp() }))
			}
			send(404, '"Nothing here"')
		} catch (e) { send(400, JSON.stringify(e.message)) }
	})
})
server.on('error', e => { console.error(e.code === 'EADDRINUSE' ? `Port ${port} is taken. Another one: node tools/balance.mjs ${port + 1}` : e.message); process.exit(1) })
server.listen(port, '127.0.0.1', () => console.log(`Balance: http://127.0.0.1:${server.address().port}\nStory:   http://127.0.0.1:${server.address().port}/story\nCtrl+C ends it. A game started from the project follows within a second.`))
