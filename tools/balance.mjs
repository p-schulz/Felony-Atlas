#!/usr/bin/env node
// The balance editor: node tools/balance.mjs [port], then http://127.0.0.1:8777. No packages.
// It listens on this computer only and writes nothing but numbers in godot/balance/*.json and godot/story/story.json,
// and the variants in tools/balance/variants. What it means: docs/balance.md
import http from 'node:http'
import fs from 'node:fs'
import path from 'node:path'
import { execFileSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import { set, scan } from './balance/json-edit.mjs'

const root = path.resolve(process.env.BALANCE_ROOT ?? path.join(path.dirname(fileURLToPath(import.meta.url)), '..'))
const here = path.join(path.dirname(fileURLToPath(import.meta.url)), 'balance')
const port = Number(process.argv[2] ?? 8777)
const NAMES = ['vehicles', 'weapons', 'police', 'player', 'money', 'work', 'people', 'difficulty']
const FILES = Object.fromEntries([...NAMES.map(n => [n, `godot/balance/${n}.json`]), ['story', 'godot/story/story.json']])
const PAGE = { '/': ['editor.html', 'text/html'], '/editor.mjs': ['editor.mjs', 'text/javascript'], '/calc.mjs': ['calc.mjs', 'text/javascript'], '/json-edit.mjs': ['json-edit.mjs', 'text/javascript'] }
const variants = path.join(root, 'tools/balance/variants'), measured = path.join(root, 'tools/balance/measured')

const read = f => fs.readFileSync(path.join(root, FILES[f]), 'utf8')
function committed(f) {
	try { return execFileSync('git', ['-C', root, 'show', 'HEAD:' + FILES[f]], { encoding: 'utf8', maxBuffer: 1 << 26, stdio: ['ignore', 'pipe', 'ignore'] }) } catch { return null }
}
const list = dir => fs.existsSync(dir) ? fs.readdirSync(dir).filter(f => f.endsWith('.json')).sort() : []
const parsed = file => { try { return JSON.parse(fs.readFileSync(file, 'utf8')) } catch { return null } }
/** All of a file at once: the game must never see half of it. */
function write(file, text) { fs.writeFileSync(file + '.tmp', text); fs.renameSync(file + '.tmp', file) }
const stamp = () => Object.values(FILES).map(f => { try { return fs.statSync(path.join(root, f)).mtimeMs } catch { return 0 } }).join() + list(measured).length + list(variants).length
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
const server = http.createServer((q, a) => {
	const send = (code, body, type = 'application/json') => { a.writeHead(code, { 'Content-Type': type + '; charset=utf-8', 'Cache-Control': 'no-store', 'Content-Security-Policy': "default-src 'self'; style-src 'self' 'unsafe-inline'", 'X-Content-Type-Options': 'nosniff' }); a.end(body) }
	// Only this page may talk to it, not one from elsewhere that happens to be open in the same browser.
	const own = [`127.0.0.1:${server.address().port}`, `localhost:${server.address().port}`]
	if (!own.includes(q.headers.host)) return send(403, '"Not from here"')
	const url = new URL(q.url, 'http://x')
	if (q.method === 'GET') {
		if (Object.hasOwn(PAGE, url.pathname)) return send(200, fs.readFileSync(path.join(here, PAGE[url.pathname][0])), PAGE[url.pathname][1])
		try {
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
server.listen(port, '127.0.0.1', () => console.log(`Balance editor: http://127.0.0.1:${server.address().port}\nCtrl+C ends it. A game started from the project follows within a second.`))
