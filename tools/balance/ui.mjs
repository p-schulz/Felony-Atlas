// What both editors share.
const $ = s => document.querySelector(s)
export const h = (tag, a = {}, ...kids) => {
	const e = tag.startsWith('svg:') ? document.createElementNS('http://www.w3.org/2000/svg', tag.slice(4)) : document.createElement(tag)
	for (const [k, v] of Object.entries(a ?? {})) if (k.startsWith('on')) e.addEventListener(k.slice(2), v); else if (v === true) e.setAttribute(k, ''); else if (v !== false && v != null) e.setAttribute(k, v)
	e.append(...kids.flat(Infinity).filter(k => k != null && k !== false))
	return e
}
export function tip(text) { return { onpointermove: e => { const t = $('#tip'); t.textContent = text; t.style.whiteSpace = 'pre-line'; t.style.display = 'block'; t.style.left = Math.min(e.clientX + 14, innerWidth - 290) + 'px'; t.style.top = e.clientY + 14 + 'px' }, onpointerleave: () => $('#tip').style.display = 'none' } }
let quiet
export function say(t, bad = false) { const e = $('#say'); e.textContent = t; e.className = bad ? 'on bad' : 'on'; clearTimeout(quiet); quiet = setTimeout(() => e.className = '', bad ? 6000 : 900) }
