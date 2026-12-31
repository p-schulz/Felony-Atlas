// What follows from the values, with the formulas of the game. Where each one stands is written beside it; whoever
// changes it there changes it here. It assumes a player who hits and drives as calculated.
const up = (n, by) => Math.ceil(n / by - 1e-9)

/** Weapons.strike, Classic.shot, Classic.blow: hits and seconds until somebody armed is down, until a vehicle burns. */
export function weapon(d, id, share = 1, car = 'car') {
	const W = d.weapons, w = W.weapons[id], hp = d.vehicles.health[car], price = W.prices[id]
	const out = { id, price, rounds: w.load }
	const blast = { rocket: W.blasts.rocket, grenade: W.blasts.grenade, firework: W.blasts.firework }[id]
	if (blast) { out.person = 1; out.vehicle = up(hp, blast.dmg) }
	else if (id === 'fist') {
		// Two punches and a kick, again and again.
		const pattern = [W.blows.punch, W.blows.punch, W.blows.kick], takes = W.fists.takes + W.fists.takes_more / 2
		let sum = 0, n = 0, t = 0
		while (sum < takes && n < 200) { sum += pattern[n % 3][0]; t += n % 3 === 2 ? 0.62 : 0.36; n++ }
		out.person = n; out.personSecs = t - (n % 3 === 0 ? 0.62 : 0.36); out.vehicle = up(hp, w.dmg)
	} else if (w.dmg === undefined) return out
	else if (w.load === -1 && id !== 'pistol') { out.person = up(W.fists.takes + W.fists.takes_more / 2, W.blows.bat[0]); out.vehicle = up(hp, w.dmg) }
	else {
		// Pellets that hit the same one push harder: three of them count.
		const pellets = w.pellets ?? 1, push = w.power * (0.6 + 0.4 * Math.min(3, pellets))
		out.person = id === 'flame' ? 1 : up(d.police.shooting.hits, push >= 0.7 ? 2 : 1)
		out.vehicle = up(hp, w.dmg * pellets)
	}
	for (const k of ['person', 'vehicle']) {
		out[k] = up(out[k], share)
		if (out[k + 'Secs'] === undefined || share < 1) out[k + 'Secs'] = (out[k] - 1) * w.cool
	}
	if (w.load > 0 && price) out.perVehicle = out.vehicle / w.load * price
	return out
}
/** PlayerBody._drive on a straight, dry road: seconds to a speed, the speed it settles at, metres to a stop. */
export function drive(d, type, stage = 0) {
	const s = d.vehicles.driving[type], u = d.vehicles.upgrades
	const can = ['car', 'van', 'bus', 'truck', 'motorcycle'].includes(type), n = can ? stage : 0
	const pull = s.acc * (1 + u.engine.pull * n), vmax = s.vmax * (1 + u.engine.pace * n), dt = 1 / 60
	const out = { type, to50: null, to100: null, curve: [] }
	let v = 0
	for (let i = 0; i < 60 * 60; i++) {
		if (i % 30 === 0) out.curve.push([i * dt, v * 3.6])
		v += pull * (1 - v / vmax) * dt; v -= v * 0.02 * dt
		if (out.to50 === null && v * 3.6 >= 50) out.to50 = (i + 1) * dt
		if (out.to100 === null && v * 3.6 >= 100) out.to100 = (i + 1) * dt
	}
	out.top = pull / (pull / vmax + 0.02) * 3.6
	const from = Math.min(50 / 3.6, out.top / 3.6)
	out.stop = s.brake ? from * from / 2 / s.brake : null
	return out
}
/** Classic.bump: how often a vehicle hits a wall at that speed before it burns. 0.8: the player's own takes less. */
export function walls(d, type, kmh, armour = 0, dents = 0) {
	const each = Math.max(0, kmh / 3.6 - d.vehicles.damage.soft) * d.vehicles.damage.dent * 0.8 * Math.max(0.05, 1 + d.vehicles.upgrades.armour.hurt * armour) * (1 + d.player.skills.drive.of.dents * dents)
	return each > 0 ? up(d.vehicles.health[type], each) : Infinity
}
/** Skills.update, Skills.more: hours of play to every level. how: what somebody does in an hour. */
export const HOW = { speed: 13, driving: 35, running: 10, blows: 30, hits: 90, cells: 25 }
export function skills(d, how = HOW) {
	const p = d.player.practice, m = p.m_per_point
	const hour = { drive: how.speed >= p.brisk ? how.driving * 60 * how.speed / m.drive : 0, foot: how.running * 60 * d.player.moves.run / m.foot + how.blows * p.blow, shoot: how.hits * p.hit, scan: how.cells * p.cell }
	return Object.fromEntries(Object.entries(hour).map(([k, n]) => [k, { hour: n, hours: d.player.levels.map(x => n > 0 ? x / n : Infinity) }]))
}
/** What a minute of work brings. m/s on the way there and seconds that belong to no way are the player's. */
export const WORK = { car: 10, foot: 4, idle: 20, row: 3, level: 5 }
export function income(d, w = WORK) {
	const out = [], P = d.work.phone, S = d.work.shifts, R = d.work.duty, E = d.work.endless
	const add = (id, name, pay, secs, note) => out.push({ id, name, pay, secs, perMin: pay / secs * 60, note })
	const ten = n => Math.round(n / 10) * 10
	add('parcel', 'Courier run', ten(P.courier.base + 360 * P.courier.per_m), 360 / w.car + w.idle, '360 m, the usual way')
	add('car', 'Car delivery', ten(P.delivery.base + 250 * P.delivery.per_m), 100 / w.foot + 250 / w.car + w.idle, '100 m on foot, 250 m driving')
	add('run', 'Checkpoint run', ten(P.checkpoints.base + 390 * P.checkpoints.per_m), 390 / w.car + w.idle, 'Three times 130 m')
	const row = k => 1 + S[k].row * Math.min(w.row, 10), way = 420 * 1.3
	add('taxi', 'Taxi', (S.taxi.base + way * S.taxi.per_m) * row('taxi') + Math.max(0, way / S.taxi.pace + S.taxi.secs - way / w.car) * R.tip * 0.7, (200 + way) / w.car + w.idle, 'Fare of 550 m, calm enough for most of the tip')
	add('medic', 'Ambulance', (S.medic.base + way * S.medic.per_m) * row('medic'), (200 + way) / w.car + w.idle, 'Patient over 550 m')
	add('police', 'Vigilante', S.police.alive * row('police'), 75 + w.idle, 'Arrested after 75 s')
	add('fire', 'Fire brigade', (S.fire.base + 40) * row('fire'), 300 / w.car + 45 + w.idle, '300 m, 45 s of water')
	add('patrol', 'Police patrol', Object.values({ a: d.work.cases.stop.pay, b: d.work.cases.chase.pay, c: d.work.cases.robbery.pay }).reduce((a, b) => a + b) / 3 * (1 + d.work.patrol.row * Math.min(w.row, 4)), 90 + w.idle, 'A mix of stop, chase and robbery')
	add('endless', `Work without end, level ${w.level}`, ten(E.base + 2 * E.per_step + w.level * E.per_level), 2 * Math.min(E.far + E.far_more, E.far + w.level * E.far_per_level) * 0.8 / w.car + 50 + w.idle, 'Two steps')
	const H = d.money.holdup
	add('holdup', 'Hold-up: pharmacy', d.money.tills.medic * H.most * (H.varies[0] + H.varies[1]) / 2, H.most * H.every + d.police.heat.lost + 40, 'To the last step, and getting away')
	const B = d.money.heist
	add('heist', 'Bank, loud, alone', B.loud * B.per_s, B.loud + 420, 'With what it takes before: seven minutes')
	add('race', 'Street race, stake $100', 100 * (d.work.race.wins[0] - 1), d.work.race.points * 170 / d.work.race_classes.car[0] + w.idle, 'Won, stake taken off')
	return out
}
/** What a day in the city brings without doing anything. */
export function idle(d, minutes = 24) {
	return Object.entries(d.money.businesses).flatMap(([k, l]) => l.map(cost => ({ id: k, cost, day: Math.round(cost * d.money.business.pays / 10) * 10, back: 1 / d.money.business.pays * minutes / 60 })))
}
export function things(d) {
	const P = d.money.prices, out = [['Snack', d.money.services.snack.price], ['Body armour', P.vest], ['New paint', P.paint], ['Hiring a helper', d.money.crew.hire], ...Object.entries(d.weapons.prices).map(([k, v]) => ['w:' + k, v]),
		...Object.entries(d.vehicles.upgrades).flatMap(([k, u]) => [['u:' + k + ', all three stages', u.cost * 7]]), ['Cheapest safe house', Math.min(...d.money.homes)], ['Dearest safe house', Math.max(...d.money.homes)], ['Cheapest business', Math.min(...d.money.businesses.firm)], ['Dearest business', Math.max(...d.money.businesses.depot)]]
	return out.sort((a, b) => a[1] - b[1])
}
/** Classic.crime: stars after one deed after the other. seen: police watch. */
export function heat(d, deeds, seen, hard = 1) {
	const C = d.police.crimes, H = d.police.heat, LOUD = ['cannon', 'explosive', 'arson', 'wreck', 'police', 'robbery']
	let h = 0
	return deeds.map(k => {
		if (!seen && k !== 'police' && Math.floor(h) === 0 && !LOUD.includes(k)) h = Math.max(h, Math.min(H.unseen, h + C[k] * hard))
		else h = Math.min(5.99, h + (k === 'police' || !seen ? C[k] : Math.max(C[k] * H.seen, k === 'carjack' ? H.least_carjack : H.least)) * hard)
		return h
	})
}
/** Seconds from the last look of the police to no star at all. */
export function calm(d, stars, unknown = false, hard = 1) {
	const H = d.police.heat, k = unknown ? H.unknown : 1
	return (unknown ? H.lost_far : H.lost) * hard + Math.max(0, stars - 1) / H.fade / k * hard + Math.min(1, stars) / H.fade_last / k * hard
}
/** Story.offers: which missions can be reached, in which order, and what is in the purse by then. */
export function story(missions) {
	const by = new Map(missions.map(m => [m.id, m])), done = new Set(), order = [], sets = new Set()
	const flags = new Set(missions.flatMap(m => [...(m.sets ?? []), ...flat(m.steps).flatMap(s => (s.options ?? []).flatMap(o => o.sets ?? []))]))
	for (let turn = true; turn;) {
		turn = false
		for (const m of missions) {
			if (done.has(m.id) || !m.needs.every(n => done.has(n) || flags.has(n) && (sets.has(n) || !by.has(n)))) continue
			done.add(m.id); order.push(m); turn = true
			for (const s of m.sets ?? []) sets.add(s)
		}
	}
	const problems = []
	for (const m of missions) {
		for (const n of [...m.needs, ...(m.unless ?? [])]) if (!by.has(n) && !flags.has(n)) problems.push([m.id, `asks for "${n}", which nothing sets`])
		if (!done.has(m.id)) problems.push([m.id, 'cannot be reached'])
		if (m.unless?.some(n => ancestors(by, m.id).has(n))) problems.push([m.id, 'is closed by a mission it needs'])
	}
	return { order, problems, standing: standing(missions), flags }
}
export const flat = steps => steps.flatMap(s => [s, ...(s.options ?? []).flatMap(o => flat(o.steps ?? []))])
export function ancestors(by, id, seen = new Set()) {
	for (const n of by.get(id)?.needs ?? []) if (!seen.has(n)) { seen.add(n); ancestors(by, n, seen) }
	return seen
}
/** For every mission that asks for standing: what the missions before it are sure to give, and what all could. */
export function standing(missions) {
	const by = new Map(missions.map(m => [m.id, m])), out = []
	const max = f => missions.reduce((n, m) => n + Math.max(0, m.rep?.[f] ?? 0) + flat(m.steps).reduce((a, s) => a + Math.max(0, ...(s.options ?? []).map(o => o.rep?.[f] ?? 0)), 0), 0)
	for (const m of missions) for (const [f, n] of Object.entries(m.min ?? {})) {
		const before = [...ancestors(by, m.id)].reduce((a, id) => a + (by.get(id)?.rep?.[f] ?? 0), 0)
		out.push({ id: m.id, faction: f, needs: n, sure: before, most: max(f) - Math.max(0, m.rep?.[f] ?? 0) })
	}
	return out
}
/** Roughly how long one takes: ways, waiting, people in the way. */
export function minutes(m, w = WORK) {
	let t = 30
	for (const s of m.steps) {
		if (s.near) t += (s.near[0] + s.near[1]) / 2 * 1.3 / w.car
		else if (s.spot && !Array.isArray(s.spot[0])) t += 300 / w.car
		t += (s.secs ?? 0) + (s.type === 'lose_heat' ? 45 : s.type === 'chase' || s.type === 'tail' ? 60 : s.type === 'meet' ? 25 : 10) + ((s.guards ?? 0) + (['take_out', 'survive'].includes(s.type) ? s.n ?? 0 : 0)) * 6
	}
	return t / 60
}
