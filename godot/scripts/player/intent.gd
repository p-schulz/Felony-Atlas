class_name Intent
## What a driver or walker wants to do this frame, whatever it came from (keys, mouse, touch,
## controller, police).

var up := false
var down := false
var left := false
var right := false
var run := false
var brake := false
var face := NAN                    # on foot: turn toward this heading
var snap := false                  # ... at once (aiming)
var move := Vector2.ZERO           # on foot: walk this way whatever the heading (strafing)
var steer := NAN                   # driving: -1 (right) .. 1 (left)
var gas := 1.0                     # how far the pedals are down
var gas_down := 1.0

static func parked() -> Intent:
	var i := Intent.new()
	i.brake = true
	return i
