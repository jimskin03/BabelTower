class_name BabelMath
extends RefCounted

const EYE_HEIGHT := 1.75
const RAMP_START_THETA := 1.42
const RAMP_TOTAL_TURNS := 5.15
const RAMP_MAX_HEIGHT := 89.0
const RAMP_WIDTH := 5.4

const TIERS := [
	{"y0": 0.0, "h": 16.0, "r_bot": 42.6, "r_top": 40.4, "r_inner": 34.4, "segs": 36, "portals": [0.0, PI * 0.5, PI, -PI * 0.5], "is_base": true, "windows_every": 0, "doorways": []},
	{"y0": 16.0, "h": 14.0, "r_bot": 38.0, "r_top": 35.8, "r_inner": 30.2, "segs": 32, "portals": [], "is_base": false, "windows_every": 2, "doorways": [0.0, PI, PI * 0.5, -PI * 0.5]},
	{"y0": 30.0, "h": 14.0, "r_bot": 33.4, "r_top": 31.3, "r_inner": 26.0, "segs": 28, "portals": [], "is_base": false, "windows_every": 2, "doorways": [0.0, PI, PI * 0.5, -PI * 0.5]},
	{"y0": 44.0, "h": 13.0, "r_bot": 28.9, "r_top": 27.0, "r_inner": 22.0, "segs": 24, "portals": [], "is_base": false, "windows_every": 2, "doorways": [0.0, PI]},
	{"y0": 57.0, "h": 12.0, "r_bot": 24.6, "r_top": 22.8, "r_inner": 18.2, "segs": 22, "portals": [], "is_base": false, "windows_every": 2, "doorways": []},
	{"y0": 69.0, "h": 12.0, "r_bot": 20.6, "r_top": 18.9, "r_inner": 14.6, "segs": 20, "portals": [], "is_base": false, "windows_every": 2, "doorways": []},
	{"y0": 81.0, "h": 11.0, "r_bot": 16.9, "r_top": 15.2, "r_inner": 11.4, "segs": 16, "portals": [], "is_base": false, "windows_every": 2, "doorways": []},
]


static func hash2(x: float, z: float) -> float:
	var s := sin(x * 127.1 + z * 311.7) * 43758.5453123
	return s - floor(s)


static func noise2(x: float, z: float) -> float:
	var ix := floorf(x)
	var iz := floorf(z)
	var fx := x - ix
	var fz := z - iz
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uz := fz * fz * (3.0 - 2.0 * fz)
	var a := hash2(ix, iz)
	var b := hash2(ix + 1.0, iz)
	var c := hash2(ix, iz + 1.0)
	var d := hash2(ix + 1.0, iz + 1.0)
	return a + (b - a) * ux + (c - a) * uz + (a - b - c + d) * ux * uz


static func fbm(x: float, z: float, octaves: int = 4) -> float:
	var v := 0.0
	var amp := 0.5
	var freq := 1.0
	for _i in range(octaves):
		v += noise2(x * freq, z * freq) * amp
		freq *= 2.02
		amp *= 0.5
	return v


static func smoothstep_val(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func get_terrain_height(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	if r < 48.0:
		return 0.0

	var basin_mask := smoothstep_val(46.0, 85.0, r)
	var h := (fbm(x * 0.018, z * 0.018, 4) - 0.5) * 1.4 * basin_mask

	var dx1 := x - 86.0
	var dz1 := z - 124.0
	var ridge_dist := sqrt((dx1 * 0.85) * (dx1 * 0.85) + (dz1 * 0.92) * (dz1 * 0.92))
	var ridge := maxf(0.0, 1.0 - ridge_dist / 56.0)
	h += pow(ridge, 1.8) * 16.5

	var dx2 := x - 26.0
	var dz2 := z - 156.0
	var shoulder_dist := sqrt((dx2 * 0.68) * (dx2 * 0.68) + (dz2 * 0.95) * (dz2 * 0.95))
	var shoulder := maxf(0.0, 1.0 - shoulder_dist / 46.0)
	h += pow(shoulder, 1.6) * 15.0

	var ridge_rough := smoothstep_val(1.0, 6.0, ridge * 16.5)
	h += (fbm(x * 0.085, z * 0.085, 3) - 0.45) * 2.4 * ridge_rough

	var river_left_z := -28.0 + sin(x * 0.015) * 32.0 + (x + 150.0) * 0.12
	var d_river_l := absf(z - river_left_z)
	if x < -105.0:
		var carve := (1.0 - smoothstep_val(10.0, 26.0, d_river_l)) * smoothstep_val(-105.0, -140.0, x)
		h = h * (1.0 - carve * 0.85) - carve * 2.1

	var river_right_z := -24.0 + sin((x - 115.0) * 0.016) * 34.0 - (x - 150.0) * 0.1
	var d_river_r := absf(z - river_right_z)
	if x > 108.0:
		var carve := (1.0 - smoothstep_val(11.0, 28.0, d_river_r)) * smoothstep_val(108.0, 145.0, x)
		h = h * (1.0 - carve * 0.85) - carve * 2.1

	if r > 195.0:
		var hill_mask := smoothstep_val(195.0, 390.0, r)
		var n := fbm(x * 0.0055 + 11.3, z * 0.0055 - 4.7, 4)
		var mesa := minf(0.68, n) / 0.68
		h += (pow(mesa, 1.6) * 34.0 + n * 16.0) * hill_mask

	return h


static func is_road_area(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var ring := absf(r - 68.0)
	var ring_factor := 1.0 - smoothstep_val(3.5, 9.5, ring)

	var curve_x := 18.0 - pow((z - 52.0) * 0.024, 2.0) * 18.0
	var approach_factor := 0.0
	if z > 36.0 and z < 138.0:
		approach_factor = 1.0 - smoothstep_val(4.0, 11.0, absf(x - curve_x))

	var portal_track := 0.0
	if z > 38.0 and z < 96.0:
		portal_track = 1.0 - smoothstep_val(3.5, 8.5, absf(x))

	var kiln_track := 0.0
	if x < -12.0 and x > -115.0 and z > 20.0 and z < 115.0:
		kiln_track = 1.0 - smoothstep_val(4.0, 10.0, absf(z - (66.0 + sin(x * 0.04) * 14.0)))

	return maxf(maxf(ring_factor * 0.85, approach_factor * 0.9), maxf(portal_track * 0.9, kiln_track * 0.78))


static func get_ramp_point(t: float) -> Dictionary:
	var total_angle := RAMP_TOTAL_TURNS * TAU
	var theta := RAMP_START_THETA - t * total_angle

	var y := 0.0
	if t < 0.044:
		y = (t / 0.044) * 7.6
	else:
		var u := (t - 0.044) / (1.0 - 0.044)
		y = 7.6 + u * (RAMP_MAX_HEIGHT - 7.6)

	var r := lerpf(45.2, 16.0, pow(t, 0.92))
	return {
		"theta": theta,
		"y": y,
		"r": r,
		"x": sin(theta) * r,
		"z": cos(theta) * r,
	}


static func normalize_angle_diff(a: float, b: float) -> float:
	var d := a - b
	while d > PI:
		d -= TAU
	while d < -PI:
		d += TAU
	return absf(d)


static func get_waypoints() -> Array:
	var rp := get_ramp_point(0.35)
	var rp_look := get_ramp_point(0.39)
	var outer_offset := 1.15
	var rx: float = sin(float(rp.theta)) * (float(rp.r) + outer_offset)
	var rz: float = cos(float(rp.theta)) * (float(rp.r) + outer_offset)
	var lx: float = sin(float(rp_look.theta)) * (float(rp_look.r) + 2.4)
	var lz: float = cos(float(rp_look.theta)) * (float(rp_look.r) + 2.4)

	return [
		{
			"name": "Overlook Ridge",
			"pos": Vector3(26.0, get_terrain_height(26.0, 152.0) + 0.05, 152.0),
			"look_at": Vector3(-4.0, 42.0, 0.0),
		},
		{
			"name": "Kilns & Construction Yard",
			"pos": Vector3(-22.0, get_terrain_height(-22.0, 108.0) + 0.05, 108.0),
			"look_at": Vector3(-28.0, 16.0, 26.0),
		},
		{
			"name": "Inside Tower — Grand Atrium",
			"pos": Vector3(5.8, 0.75, 29.0),
			"look_at": Vector3(-2.0, 24.0, -14.0),
		},
		{
			"name": "Mid-Tower Spiral Ramp",
			"pos": Vector3(rx, rp.y + 0.25, rz),
			"look_at": Vector3(lx, rp_look.y + 1.8, lz),
		},
		{
			"name": "Cloud-Wrapped Summit",
			"pos": Vector3(0.0, 92.25, 11.4),
			"look_at": Vector3(10.0, 82.0, 72.0),
		},
	]


static func compute_zone_name(pos: Vector3) -> String:
	var r := sqrt(pos.x * pos.x + pos.z * pos.z)
	var y := pos.y + EYE_HEIGHT
	if y > 88.0 and r < 22.0:
		return "Cloud-Wrapped Summit"
	if r < 34.8 and y < 15.5:
		return "Inside Tower — Grand Atrium"
	if r < 31.2 and y >= 15.5 and y < 29.5:
		return "Inside Tower — Gallery Tier 2"
	if r < 27.2 and y >= 29.5 and y < 43.5:
		return "Inside Tower — Gallery Tier 3"
	if r < 23.0 and y >= 43.5 and y < 56.5:
		return "Inside Tower — Gallery Tier 4"
	if r < 49.0 and y >= 1.5 and y <= 90.0:
		var tier := clampi(int(floorf(y / 13.5)) + 1, 1, 7)
		return "Exterior — Spiral Ramp (Tier %d)" % tier
	if r < 54.0 and y < 3.5:
		return "Tower Base & Portals"
	if pos.x > 22.0 and pos.z > 98.0:
		return "Overlook Ridge"
	if pos.x < -20.0 and pos.z > 30.0:
		return "Kilns & Construction Yard"
	if r > 130.0:
		return "Mesopotamian Plains & River"
	return "Babylonian Construction Yard"
