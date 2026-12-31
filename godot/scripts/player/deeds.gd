class_name Deed
## What people can do after an animated clip (PedBody.play). The numbers are `Clip` in core/src/world/motions.h.

enum { NONE = 0, TALK = 5, ARMS, NO, YES, PHONE, RAIL, DANCE, FIX, SEATED, SEAT_TALK, SIT_DOWN, SIT_UP, JAB, CROSS, THROW, HIT_CHEST, HIT_HEAD, PICK_UP, GATHER, USE, RELOAD, OPEN, EAT, ROLL, CLIMB }

## How long each takes in the game, s. The others go on until something else comes.
const SECS := { YES: 2.5, SIT_DOWN: 1.3, SIT_UP: 1.03, HIT_CHEST: 0.33, HIT_HEAD: 0.43, PICK_UP: 0.6, GATHER: 1.1, USE: 0.8, RELOAD: 1.2, OPEN: 1.2, EAT: 1.33, ROLL: 0.85, CLIMB: 0.6 }

## Someone does something once. Libraries from before 1.5 do not know how.
static func play(q: PedBody, n: int, secs := 0.0) -> void:
	if q and q.has_method("play"): q.play(n, secs if secs > 0.0 else SECS.get(n, 0.0))
static func of(q: PedBody) -> int: return q.playing() if q.has_method("playing") else 0
## The player, on foot and with both feet on the ground.
static func me(n: int) -> void:
	var p := Game.player
	if p and p.mode == PlayerBody.FOOT and not p.air and not p.swim and p.climbs <= 0.0: play(p.ped, n)
