class_name Livery
extends RefCounted
## What police, ambulances and fire brigade look like, by the country of the map: the sheet on their
## vehicles (tools/build-liveries.py), the lamps on the roof, and what the people wear.
## The names, crests and exact patterns of real services stay out of it on purpose.

enum { RED_BLUE, BLUE, RED }       # lamps
const LIKE := { "ca": "us", "mx": "us", "nz": "au", "ie": "gb", "li": "ch", "lu": "de", "be": "nl", "mc": "fr", "sm": "it", "va": "it", "pt": "es", "ad": "es", "dk": "no", "fi": "se", "is": "no", "cz": "pl", "sk": "pl" }
## Lamps of the police and of the others; [jacket, trousers, cap or helmet, band, badge on the back]
## of police, medics and fire fighters. 0 as band or badge: none.
const LOOKS := {
	"de": [BLUE, BLUE, [0x1c2a4c, 0x161c2c, 0x1c2a4c, 0, 0xc9ced4], [0xc42020, 0xc42020, 0, 0xd8dc50, 0xf2f2f2], [0x23262e, 0x23262e, 0xd2de3a, 0xe6e04a, 0]],
	"at": [BLUE, BLUE, [0x1a2338, 0x1a2338, 0x8a1c22, 0, 0xc9ced4], [0xc42020, 0xc42020, 0, 0xd8dcdc, 0xf2f2f2], [0x2c3a34, 0x2c3a34, 0xd2de3a, 0xe6e04a, 0]],
	"ch": [BLUE, BLUE, [0x20304e, 0x181e2e, 0x20304e, 0xe06a1e, 0xc9ced4], [0xe6d22a, 0x20304e, 0, 0xd8dcdc, 0x20304e], [0x8c1c18, 0x23262e, 0xe2c92c, 0xe6e04a, 0]],
	"fr": [BLUE, BLUE, [0x18223e, 0x18223e, 0x18223e, 0, 0xe8eaec], [0xe8eaec, 0x1c2a56, 0, 0x2a54a8, 0x2a54a8], [0x1c2236, 0x1c2236, 0xc9ced2, 0xc42020, 0]],
	"it": [BLUE, BLUE, [0x86a6c8, 0x56627a, 0x1c2a56, 0, 0], [0xe05a1a, 0xe05a1a, 0, 0xd8dcdc, 0x20489a], [0x24262c, 0x24262c, 0x1a1c20, 0xe6e04a, 0]],
	"es": [BLUE, BLUE, [0x16203a, 0x16203a, 0x16203a, 0, 0xc9ced4], [0xe2d02a, 0x1c2a4c, 0, 0xd8dcdc, 0x1c2a4c], [0x2c3040, 0x2c3040, 0xe2c92c, 0xe6e04a, 0]],
	"nl": [BLUE, BLUE, [0x16181e, 0x16181e, 0x16181e, 0xd6e23a, 0xd6e23a], [0xd6e23a, 0x1c3f7a, 0, 0xd8dcdc, 0x1c3f7a], [0x23262e, 0x23262e, 0xe2c92c, 0xe6e04a, 0]],
	"gb": [BLUE, BLUE, [0xd6e23a, 0x14161c, 0x14161c, 0xd8dcdc, 0x1c2a56], [0x1e5a3a, 0x1e5a3a, 0, 0, 0xe8eaec], [0xb8904e, 0xb8904e, 0xe2c92c, 0xe6e04a, 0]],
	"se": [BLUE, BLUE, [0x161e34, 0x161e34, 0x161e34, 0, 0xc9ced4], [0xd6e23a, 0x1e5a3a, 0, 0xd8dcdc, 0x1e5a3a], [0x2a2c33, 0x2a2c33, 0xe2c92c, 0xe6e04a, 0]],
	"no": [BLUE, BLUE, [0x161a26, 0x161a26, 0x161a26, 0xd6e23a, 0xc9ced4], [0xc42020, 0xd6e23a, 0, 0xd8dcdc, 0xf2f2f2], [0x2a2c33, 0x2a2c33, 0xe8eaec, 0xe6e04a, 0]],
	"pl": [BLUE, BLUE, [0x1a2238, 0x1a2238, 0x1a2238, 0, 0xe8eaec], [0xc42020, 0xc42020, 0, 0xd8dcdc, 0xf2f2f2], [0x23262e, 0x23262e, 0xc42020, 0xe6e04a, 0]],
	"us": [RED_BLUE, RED, [0x171d33, 0x171d33, 0x171d33, 0, 0], [0xe8eaec, 0x1a2238, 0, 0, 0x1a2238], [0xb08a50, 0xb08a50, 0x1c1c1e, 0xe6e04a, 0]],
	"jp": [RED, RED, [0x8fb0d4, 0x1c2a4c, 0x1c2a4c, 0, 0], [0xa9b6bf, 0xa9b6bf, 0, 0x2a54a8, 0x2a54a8], [0xe0641e, 0xe0641e, 0xe8eaec, 0xd8dcdc, 0]],
	"au": [RED_BLUE, RED_BLUE, [0x7d9cc4, 0x1a2238, 0x1a2238, 0, 0], [0x1d5e58, 0x1d5e58, 0, 0xd8dcdc, 0xe8eaec], [0xd8c23a, 0xd8c23a, 0xe8eaec, 0xd8dcdc, 0]],
	"int": [RED_BLUE, BLUE, [0x22345e, 0x1b2233, 0x22345e, 0, 0], [0xe0561f, 0x34405a, 0, 0xd8dcdc, 0xf2f2f2], [0x2a2c33, 0x24262c, 0xd8dc3a, 0xe6e04a, 0]],
}

## The look of a country (ISO code): its own, a neighbour's, or the one that fits everywhere.
static func of(country: String) -> String:
	var c: String = LIKE.get(country, country)
	return c if LOOKS.has(c) else "int"
## As OsmAgentView.set_livery() takes it.
static func numbers(look: String) -> PackedInt32Array:
	var q: Array = LOOKS[look]
	var out := PackedInt32Array([1, q[0], q[1]])
	for i in 3: out.append_array(PackedInt32Array(q[2 + i]))
	return out
