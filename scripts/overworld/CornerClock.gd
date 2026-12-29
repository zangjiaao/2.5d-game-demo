class_name CornerClock
extends RefCounted
## One continuous four-stop cycle shared across the tavern door.
const NAMES := ["清晨", "午后", "暮色", "深夜"]
const SUN := [Color("ffe1ae"), Color("fff2d7"), Color("ffc276"), Color("88acff")]
const TOP := [Color("647ca9"), Color("407bc2"), Color("302e60"), Color("080e26")]
const HORIZON := [Color("ffceb0"), Color("c9e8ff"), Color("f28b62"), Color("202e58")]
const ANGLES := [Vector3(-23, 52, 0), Vector3(-57, -12, 0),
		Vector3(-26, -54, 0), Vector3(-39, -18, 0)]
const DAYLIGHT := [0.77, 1.15, 0.65, 0.085]

static var phase := 0.0
static var target := -1.0
static var daylight := 0.77
static var tint := Color("ffe1ae")
static var lamps := 0.0
static var top := Color("647ca9")
static var horizon := Color("ffceb0")
static var angles := Vector3(-23, 52, 0)


static func advance(delta: float, cycle_seconds: float) -> void:
	if target >= 0.0:
		phase = move_toward(phase, target, delta / 1.6)
		if phase == target:
			target = -1.0
	else:
		phase += delta * 4.0 / cycle_seconds
	if phase >= 4.0 and target >= 4.0:
		target -= 4.0
	phase = fposmod(phase, 4.0)
	var i := floori(phase)
	var j := (i + 1) % 4
	var t := smoothstep(0.0, 1.0, phase - i)
	daylight = lerpf(DAYLIGHT[i], DAYLIGHT[j], t)
	lamps = 1.0 - smoothstep(0.62, 0.77, daylight)
	tint = SUN[i].lerp(SUN[j], t)
	top = TOP[i].lerp(TOP[j], t)
	horizon = HORIZON[i].lerp(HORIZON[j], t)
	angles = ANGLES[i].lerp(ANGLES[j], t)
