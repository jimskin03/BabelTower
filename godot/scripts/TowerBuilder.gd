class_name TowerBuilder
extends Node3D

var _cranes: Array = []
var _flames: Array = []
var _embers: Array = []
var _atrium_beams: Array = []

# Dynamic 5-minute construction cycle groups
# Each tier entry: { visual: Node3D, body: StaticBody3D, y0: float, h: float, idx: int }
var _tier_groups: Array = []
var _ramp_slices: Array = []
var _summit_visual: Node3D
var _summit_body: StaticBody3D
var _scaffolding_groups: Array = []
var _crane_groups: Array = []
var _construction_ring: Node3D
var _ring_segments: Array = []
var _construction_dust: Array = []
var _summit_bridge_vis: Node3D
var _summit_bridge_body: StaticBody3D

var current_progress: float = 1.0
var current_build_height: float = 92.1
var current_built_ramp_t: float = 1.0

const RAMP_MAX_T := 1.0265
const RAMP_END_Y := 91.96 # deck top = 91.96 + 0.14 = 92.10 (flush with SummitDeck!)


func _get_ramp_pt(t: float) -> Dictionary:
	# Keeps theta & y identical to BabelMath for t <= 0.88 so WP4 & physics tests stay exact,
	# widens radial envelope smoothly so NO tier wall/cornice/buttress blocks the ramp deck,
	# and climbs smoothly up to SummitDeck (y=92.10) exiting just left of Golden Stairway entry.
	var total_angle := BabelMath.RAMP_TOTAL_TURNS * TAU
	var theta := BabelMath.RAMP_START_THETA - t * total_angle

	var y := 0.0
	if t < 0.044:
		y = (t / 0.044) * 7.6
	elif t <= 0.88:
		var u := (t - 0.044) / (1.0 - 0.044)
		y = 7.6 + u * (BabelMath.RAMP_MAX_HEIGHT - 7.6)
	else:
		var y_88 := 7.6 + ((0.88 - 0.044) / (1.0 - 0.044)) * (BabelMath.RAMP_MAX_HEIGHT - 7.6)
		var v := clampf((t - 0.88) / (RAMP_MAX_T - 0.88), 0.0, 1.0)
		y = lerpf(y_88, RAMP_END_Y, v)

	var rt := clampf(t, 0.0, 1.0)
	var r := lerpf(45.2, 18.6, pow(rt, 0.96))
	return {
		"theta": theta,
		"y": y,
		"r": r,
		"x": sin(theta) * r,
		"z": cos(theta) * r,
	}


func _add_tri_cw(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uv_scale: float = 0.1) -> void:
	st.set_uv(Vector2(a.x + a.z, a.y) * uv_scale); st.add_vertex(a)
	st.set_uv(Vector2(c.x + c.z, c.y) * uv_scale); st.add_vertex(c)
	st.set_uv(Vector2(b.x + b.z, b.y) * uv_scale); st.add_vertex(b)


func _append_battered_segment(
	st: SurfaceTool,
	r_out_bot: float,
	r_out_top: float,
	r_in: float,
	y0: float,
	h: float,
	th0: float,
	th1: float
) -> void:
	var c0 := cos(th0)
	var s0 := sin(th0)
	var c1 := cos(th1)
	var s1 := sin(th1)
	var y1 := y0 + h

	var v := [
		Vector3(s0 * r_in, y0, c0 * r_in),
		Vector3(s0 * r_out_bot, y0, c0 * r_out_bot),
		Vector3(s1 * r_out_bot, y0, c1 * r_out_bot),
		Vector3(s1 * r_in, y0, c1 * r_in),
		Vector3(s0 * r_in, y1, c0 * r_in),
		Vector3(s0 * r_out_top, y1, c0 * r_out_top),
		Vector3(s1 * r_out_top, y1, c1 * r_out_top),
		Vector3(s1 * r_in, y1, c1 * r_in),
	]
	var tris := [
		[1, 2, 6], [1, 6, 5], # outer
		[3, 0, 4], [3, 4, 7], # inner
		[4, 5, 6], [4, 6, 7], # top
		[0, 3, 2], [0, 2, 1], # bottom
		[0, 1, 5], [0, 5, 4], # side 0
		[2, 3, 7], [2, 7, 6], # side 1
	]
	for t in tris:
		_add_tri_cw(st, v[t[0]], v[t[1]], v[t[2]])


func _append_solid_ring(
	st: SurfaceTool,
	inner_r: float,
	outer_r: float,
	y: float,
	segs: int = 48,
	thickness: float = 0.35,
	skip_ang_min: float = 0.0,
	skip_ang_max: float = -1.0,
	r_cut_min: float = 0.0,
	r_cut_max: float = 0.0
) -> void:
	var has_cut := skip_ang_max > skip_ang_min and r_cut_max > r_cut_min
	if not has_cut:
		_append_solid_ring_band(st, inner_r, outer_r, y, segs, thickness, 0.0, -1.0)
		return
	# Emit unbroken inner walkway, cutout stairwell band, and unbroken outer wall-tie band
	if r_cut_min > inner_r + 0.05:
		_append_solid_ring_band(st, inner_r, r_cut_min, y, segs, thickness, 0.0, -1.0)
	_append_solid_ring_band(st, r_cut_min, r_cut_max, y, segs, thickness, skip_ang_min, skip_ang_max)
	if outer_r > r_cut_max + 0.05:
		_append_solid_ring_band(st, r_cut_max, outer_r, y, segs, thickness, 0.0, -1.0)


func _append_solid_ring_band(
	st: SurfaceTool,
	inner_r: float,
	outer_r: float,
	y: float,
	segs: int,
	thickness: float,
	skip_ang_min: float,
	skip_ang_max: float
) -> void:
	var yb := y - thickness
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		if skip_ang_max > skip_ang_min:
			var amid := fposmod((a0 + a1) * 0.5, TAU)
			if amid >= skip_ang_min and amid <= skip_ang_max:
				continue
		var t_in0 := Vector3(sin(a0) * inner_r, y, cos(a0) * inner_r)
		var t_out0 := Vector3(sin(a0) * outer_r, y, cos(a0) * outer_r)
		var t_in1 := Vector3(sin(a1) * inner_r, y, cos(a1) * inner_r)
		var t_out1 := Vector3(sin(a1) * outer_r, y, cos(a1) * outer_r)

		var b_in0 := Vector3(sin(a0) * inner_r, yb, cos(a0) * inner_r)
		var b_out0 := Vector3(sin(a0) * outer_r, yb, cos(a0) * outer_r)
		var b_in1 := Vector3(sin(a1) * inner_r, yb, cos(a1) * inner_r)
		var b_out1 := Vector3(sin(a1) * outer_r, yb, cos(a1) * outer_r)

		# Top face (+Y CW)
		st.set_uv(Vector2(t_in0.x, t_in0.z) * 0.12); st.add_vertex(t_in0)
		st.set_uv(Vector2(t_out1.x, t_out1.z) * 0.12); st.add_vertex(t_out1)
		st.set_uv(Vector2(t_out0.x, t_out0.z) * 0.12); st.add_vertex(t_out0)
		st.set_uv(Vector2(t_in0.x, t_in0.z) * 0.12); st.add_vertex(t_in0)
		st.set_uv(Vector2(t_in1.x, t_in1.z) * 0.12); st.add_vertex(t_in1)
		st.set_uv(Vector2(t_out1.x, t_out1.z) * 0.12); st.add_vertex(t_out1)

		# Bottom face (-Y)
		st.set_uv(Vector2(b_in0.x, b_in0.z) * 0.12); st.add_vertex(b_in0)
		st.set_uv(Vector2(b_out0.x, b_out0.z) * 0.12); st.add_vertex(b_out0)
		st.set_uv(Vector2(b_out1.x, b_out1.z) * 0.12); st.add_vertex(b_out1)
		st.set_uv(Vector2(b_in0.x, b_in0.z) * 0.12); st.add_vertex(b_in0)
		st.set_uv(Vector2(b_out1.x, b_out1.z) * 0.12); st.add_vertex(b_out1)
		st.set_uv(Vector2(b_in1.x, b_in1.z) * 0.12); st.add_vertex(b_in1)

		# Outer & inner rim
		_add_tri_cw(st, b_out0, b_out1, t_out1)
		_add_tri_cw(st, b_out0, t_out1, t_out0)
		_add_tri_cw(st, b_in1, b_in0, t_in0)
		_add_tri_cw(st, b_in1, t_in0, t_in1)


func _build_solid_ribbon_mesh(points: Array[Vector3], half_width: float, thickness: float = 0.22) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner_arr: Array[Vector3] = []
	var outer_arr: Array[Vector3] = []
	var acc_arr: Array[float] = []
	var acc := 0.0

	for i in range(points.size()):
		var p := points[i]
		if i > 0:
			acc += p.distance_to(points[i - 1])
		var prev_p := points[maxi(0, i - 1)]
		var next_p := points[mini(points.size() - 1, i + 1)]
		var tan := next_p - prev_p
		tan.y = 0.0
		if tan.length_squared() < 0.0001:
			tan = Vector3(1, 0, 0)
		tan = tan.normalized()
		var perp := Vector3(-tan.z, 0.0, tan.x)
		inner_arr.append(p - perp * half_width)
		outer_arr.append(p + perp * half_width)
		acc_arr.append(acc / 6.5)

	var thick := Vector3(0.0, thickness, 0.0)
	for i in range(points.size() - 1):
		var a := inner_arr[i]
		var b := outer_arr[i]
		var c := inner_arr[i + 1]
		var d := outer_arr[i + 1]
		var ab := a - thick
		var bb := b - thick
		var cb := c - thick
		var db := d - thick
		var u0 := acc_arr[i]
		var u1 := acc_arr[i + 1]

		st.set_uv(Vector2(0, u0)); st.add_vertex(a)
		st.set_uv(Vector2(0, u1)); st.add_vertex(c)
		st.set_uv(Vector2(1, u0)); st.add_vertex(b)
		st.set_uv(Vector2(1, u0)); st.add_vertex(b)
		st.set_uv(Vector2(0, u1)); st.add_vertex(c)
		st.set_uv(Vector2(1, u1)); st.add_vertex(d)

		st.set_uv(Vector2(0, u0)); st.add_vertex(ab)
		st.set_uv(Vector2(1, u0)); st.add_vertex(bb)
		st.set_uv(Vector2(0, u1)); st.add_vertex(cb)
		st.set_uv(Vector2(1, u0)); st.add_vertex(bb)
		st.set_uv(Vector2(1, u1)); st.add_vertex(db)
		st.set_uv(Vector2(0, u1)); st.add_vertex(cb)

		_add_tri_cw(st, bb, db, d)
		_add_tri_cw(st, bb, d, b)
		_add_tri_cw(st, cb, ab, a)
		_add_tri_cw(st, cb, a, c)

	st.generate_normals()
	return st.commit()


func _build_ramp_wall_mesh(
	ramp_pts: Array[Vector3],
	radial_offset: float,
	top_offset: float,
	bottom_mode: String,
	thickness: float,
	t_offset: float = 0.0,
	t_scale: float = 1.0,
	skip_fn: Callable = Callable()
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var r_in := radial_offset - thickness * 0.5
	var r_out := radial_offset + thickness * 0.5
	var count := ramp_pts.size()
	var added := 0

	for i in range(count - 1):
		var p0 := ramp_pts[i]
		var p1 := ramp_pts[i + 1]
		var mid := (p0 + p1) * 0.5
		var t := t_offset + (float(i) / float(maxi(1, count - 1))) * t_scale
		if skip_fn.is_valid() and skip_fn.call(mid, t):
			continue

		var rv0 := Vector3(p0.x, 0.0, p0.z).normalized()
		var rv1 := Vector3(p1.x, 0.0, p1.z).normalized()

		var y_top0 := p0.y + top_offset
		var y_top1 := p1.y + top_offset
		var y_bot0 := 0.0
		var y_bot1 := 0.0
		if bottom_mode == "parapet":
			y_bot0 = p0.y - 0.16
			y_bot1 = p1.y - 0.16
		elif bottom_mode == "retain":
			y_bot0 = 0.0 if t < 0.055 else maxf(0.0, p0.y - 10.5)
			y_bot1 = 0.0 if t < 0.055 else maxf(0.0, p1.y - 10.5)
		elif bottom_mode == "bridge":
			y_bot0 = p0.y - 0.85
			y_bot1 = p1.y - 0.85

		var v := [
			Vector3(p0.x + rv0.x * r_out, y_bot0, p0.z + rv0.z * r_out),
			Vector3(p1.x + rv1.x * r_out, y_bot1, p1.z + rv1.z * r_out),
			Vector3(p1.x + rv1.x * r_out, y_top1, p1.z + rv1.z * r_out),
			Vector3(p0.x + rv0.x * r_out, y_top0, p0.z + rv0.z * r_out),
			Vector3(p0.x + rv0.x * r_in, y_bot0, p0.z + rv0.z * r_in),
			Vector3(p1.x + rv1.x * r_in, y_bot1, p1.z + rv1.z * r_in),
			Vector3(p1.x + rv1.x * r_in, y_top1, p1.z + rv1.z * r_in),
			Vector3(p0.x + rv0.x * r_in, y_top0, p0.z + rv0.z * r_in),
		]
		var tris := [
			[0, 1, 2], [0, 2, 3],
			[5, 4, 7], [5, 7, 6],
			[3, 2, 6], [3, 6, 7],
			[4, 5, 1], [4, 1, 0],
		]
		for tr in tris:
			_add_tri_cw(st, v[tr[0]], v[tr[1]], v[tr[2]])
		added += 1

	if added == 0:
		return null
	st.generate_normals()
	return st.commit()


func _add_trimesh_collider(parent: StaticBody3D, mesh: ArrayMesh, cname: String, backface: bool = false) -> void:
	if mesh == null:
		return
	var shape := mesh.create_trimesh_shape()
	if shape == null:
		return
	shape.backface_collision = backface
	var cs := CollisionShape3D.new()
	cs.name = cname
	cs.shape = shape
	parent.add_child(cs)


func _add_box_col(parent: StaticBody3D, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.position = pos
	cs.rotation = rot
	parent.add_child(cs)


func _add_cyl_col(parent: StaticBody3D, radius: float, height: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = radius
	cy.height = height
	cs.shape = cy
	cs.position = pos
	parent.add_child(cs)


func build(mats: Dictionary) -> void:
	var ext_mat: StandardMaterial3D = mats.ext_mat
	var int_mat: StandardMaterial3D = mats.int_mat
	var paver_mat: StandardMaterial3D = mats.paver_mat
	var wood_mat: StandardMaterial3D = mats.wood_mat
	var bronze_mat: StandardMaterial3D = mats.bronze_mat

	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.24, 0.18, 0.12)
	rope_mat.roughness = 0.95

	var static_body := StaticBody3D.new()
	static_body.name = "TowerStaticBody"
	static_body.collision_layer = 1
	static_body.collision_mask = 0
	add_child(static_body)

	# 1. Stepped battered tiers (each tier has its own visual Node3D anchored at y0 + own StaticBody3D)
	var gallery_by_tier := {
		1: {"y": 16.05, "inner": 18.8, "outer": 31.0, "has_cols": true, "col_r": 20.6, "cut_a0": 1.38, "cut_a1": 2.15, "cut_r0": 25.5, "cut_r1": 29.7},
		2: {"y": 30.05, "inner": 15.6, "outer": 26.8, "has_cols": true, "col_r": 17.2, "cut_a0": 3.22, "cut_a1": 3.98, "cut_r0": 21.9, "cut_r1": 25.7},
		3: {"y": 44.05, "inner": 14.2, "outer": 22.8, "has_cols": true, "col_r": 16.2, "cut_a0": 4.92, "cut_a1": 5.68, "cut_r0": 18.0, "cut_r1": 21.8},
		4: {"y": 57.05, "inner": 11.8, "outer": 19.0, "has_cols": false, "col_r": 0.0, "cut_a0": 0.0, "cut_a1": -1.0, "cut_r0": 0.0, "cut_r1": 0.0},
		5: {"y": 69.05, "inner": 9.6, "outer": 15.4, "has_cols": false, "col_r": 0.0, "cut_a0": 0.0, "cut_a1": -1.0, "cut_r0": 0.0, "cut_r1": 0.0},
	}

	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	unit_box.material = ext_mat

	for t_idx in range(BabelMath.TIERS.size()):
		var tier: Dictionary = BabelMath.TIERS[t_idx]
		var segs: int = tier.segs
		var d_theta := TAU / float(segs)
		var y0: float = tier.y0
		var h: float = tier.h
		var r_bot: float = tier.r_bot
		var r_top: float = tier.r_top
		var r_in: float = tier.r_inner
		var is_base: bool = tier.is_base
		var portals: Array = tier.portals
		var doorways: Array = tier.doorways
		var windows_every: int = tier.windows_every

		var t_vis := Node3D.new()
		t_vis.name = "TierVisual_%d" % t_idx
		t_vis.position = Vector3(0.0, y0, 0.0)
		add_child(t_vis)

		var t_body := StaticBody3D.new()
		t_body.name = "TierBody_%d" % t_idx
		t_body.position = Vector3(0.0, y0, 0.0)
		t_body.collision_layer = 1
		t_body.collision_mask = 0
		add_child(t_body)

		var wall_st := SurfaceTool.new()
		wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cornice_st := SurfaceTool.new()
		cornice_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var buttress_xforms: Array[Transform3D] = []

		for i in range(segs):
			var th0 := float(i) * d_theta
			var th1 := float(i + 1) * d_theta
			var th_mid := (th0 + th1) * 0.5

			var is_portal := false
			if is_base:
				for pa in portals:
					if BabelMath.normalize_angle_diff(th_mid, pa) < d_theta * 0.62:
						is_portal = true
						break

			var is_doorway := false
			if not is_base and doorways.size() > 0:
				for da in doorways:
					if BabelMath.normalize_angle_diff(th_mid, da) < d_theta * 0.58:
						is_doorway = true
						break

			var is_window := (not is_base) and (not is_doorway) and (windows_every > 0) and (i % windows_every == 0)

			if is_portal:
				_append_battered_segment(wall_st, r_bot - 1.2, r_top, r_in, 6.4, h - 6.4, th0, th1)
				for edge in [th0 + 0.015, th1 - 0.015]:
					var jx := sin(edge) * (r_bot - 1.35)
					var jz := cos(edge) * (r_bot - 1.35)
					var jm := MeshInstance3D.new()
					var jb := BoxMesh.new()
					jb.size = Vector3(1.1, 6.8, 1.5)
					jm.mesh = jb
					jm.material_override = int_mat
					jm.position = Vector3(jx, 3.4, jz)
					jm.rotation.y = edge
					t_vis.add_child(jm)
					_add_box_col(t_body, jb.size, jm.position, jm.rotation)

				# Keep portal lintel flush inside the outer wall so it NEVER blocks the exterior spiral ramp!
				var lintel_d := r_bot - r_in - 0.6
				var lintel_r := (r_bot + r_in) * 0.5 - 0.3
				var ax := sin(th_mid) * lintel_r
				var az := cos(th_mid) * lintel_r
				var hm := MeshInstance3D.new()
				var hb := BoxMesh.new()
				hb.size = Vector3(6.8, 1.35, lintel_d)
				hm.mesh = hb
				hm.material_override = ext_mat
				hm.position = Vector3(ax, 6.45, az)
				hm.rotation.y = th_mid
				t_vis.add_child(hm)
				_add_box_col(t_body, hb.size, hm.position, hm.rotation)
			elif is_doorway:
				_append_battered_segment(wall_st, r_bot - 0.8, r_top, r_in, 4.8, h - 4.8, th0, th1)
			elif is_window:
				_append_battered_segment(wall_st, r_bot, lerpf(r_bot, r_top, 0.25), r_in, 0.0, 3.4, th0, th1)
				_append_battered_segment(wall_st, lerpf(r_bot, r_top, 0.65), r_top, r_in, 8.4, h - 8.4, th0, th1)
			else:
				_append_battered_segment(wall_st, r_bot, r_top, r_in, 0.0, h, th0, th1)

			var rib_step := 1 if t_idx == 0 else 2
			if i % rib_step == 0 and not is_portal and not is_doorway:
				var r_mid := (r_bot + r_top) * 0.5 + 0.10
				var bx := sin(th0) * r_mid
				var bz := cos(th0) * r_mid
				var bw := 2.0 if t_idx == 0 else 1.45
				var bh := h * 0.96
				var bd := 1.45
				# Negative X tilt leans the buttress top INWARD to hug the battered wall
				var b_rot := Vector3(-0.14, th0, 0.0)
				var b_pos := Vector3(bx, h * 0.48, bz)
				var basis := Basis.from_euler(b_rot).scaled(Vector3(bw, bh, bd))
				buttress_xforms.append(Transform3D(basis, b_pos))
				_add_box_col(t_body, Vector3(bw, bh, bd), b_pos, b_rot)

		_append_solid_ring(cornice_st, r_in - 0.1, r_top + 0.65, h + 0.04, 48, 0.35)

		if gallery_by_tier.has(t_idx):
			var gl: Dictionary = gallery_by_tier[t_idx]
			var ly := 0.05
			_append_solid_ring(
				cornice_st,
				float(gl.inner),
				float(gl.outer),
				ly,
				64,
				0.35,
				float(gl.cut_a0),
				float(gl.cut_a1),
				float(gl.cut_r0),
				float(gl.cut_r1)
			)

			var rail := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = gl.inner + 0.05
			tm.outer_radius = gl.inner + 0.72
			tm.rings = 32
			tm.ring_segments = 6
			rail.mesh = tm
			rail.material_override = int_mat
			rail.position = Vector3(0.0, ly + 0.9, 0.0)
			t_vis.add_child(rail)
			var rail_shape := tm.create_trimesh_shape()
			if rail_shape != null:
				rail_shape.backface_collision = true
				var rcs := CollisionShape3D.new()
				rcs.name = "GalleryBalustradeCol_%d" % t_idx
				rcs.shape = rail_shape
				rcs.position = rail.position
				t_body.add_child(rcs)

			if bool(gl.has_cols):
				var col_rad: float = float(gl.col_r)
				for i in range(12):
					var a := float(i) / 12.0 * TAU
					var cx: float = sin(a) * col_rad
					var cz: float = cos(a) * col_rad
					_add_cylinder_mesh_and_col(t_vis, t_body, int_mat, 0.72, 0.82, 13.6, Vector3(cx, ly + 6.8, cz), 10)

		# Interior hoist beam & rope per upper tier
		if t_idx >= 1:
			var blen := 36.0 - float(t_idx - 1) * 3.8
			var beam := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(blen, 0.85, 0.85)
			beam.mesh = bb
			beam.material_override = wood_mat
			beam.position = Vector3(0.0, 6.0, 0.0)
			beam.rotation.y = float(t_idx - 1) * 0.95
			t_vis.add_child(beam)
			_add_box_col(t_body, bb.size, beam.position, beam.rotation)

			var rope := MeshInstance3D.new()
			var rc := CylinderMesh.new()
			rc.top_radius = 0.08
			rc.bottom_radius = 0.08
			rc.height = minf(12.0, h * 0.95)
			rc.radial_segments = 6
			rope.mesh = rc
			rope.material_override = rope_mat
			rope.position = Vector3(cos(float(t_idx) * 1.4) * 5.5, 0.5, sin(float(t_idx) * 1.4) * 5.5)
			t_vis.add_child(rope)

		wall_st.generate_normals()
		var walls_mesh := wall_st.commit()
		var walls_mi := MeshInstance3D.new()
		walls_mi.name = "TowerWalls_%d" % t_idx
		walls_mi.mesh = walls_mesh
		walls_mi.material_override = ext_mat
		t_vis.add_child(walls_mi)
		_add_trimesh_collider(t_body, walls_mesh, "TowerWallsCol_%d" % t_idx, true)

		cornice_st.generate_normals()
		var cornice_mesh := cornice_st.commit()
		var cornice_mi := MeshInstance3D.new()
		cornice_mi.name = "Cornice_%d" % t_idx
		cornice_mi.mesh = cornice_mesh
		cornice_mi.material_override = paver_mat
		t_vis.add_child(cornice_mi)
		_add_trimesh_collider(t_body, cornice_mesh, "CorniceCol_%d" % t_idx, true)

		if not buttress_xforms.is_empty():
			var b_mm := MultiMesh.new()
			b_mm.transform_format = MultiMesh.TRANSFORM_3D
			b_mm.mesh = unit_box
			b_mm.instance_count = buttress_xforms.size()
			for i in range(buttress_xforms.size()):
				b_mm.set_instance_transform(i, buttress_xforms[i])
			var b_mmi := MultiMeshInstance3D.new()
			b_mmi.name = "Buttresses_%d" % t_idx
			b_mmi.multimesh = b_mm
			t_vis.add_child(b_mmi)

		# Curved stone staircases attached to their owning tier (shifted inside upper-tier walls, ending with a flush lip!)
		if t_idx == 0:
			_build_curved_staircase(t_vis, t_body, paver_mat, 0.08, 16.08, 27.6, 0.45, 2.02, 3.6)
		elif t_idx == 1:
			_build_curved_staircase(t_vis, t_body, paver_mat, 0.05, 14.08, 23.8, 2.35, 3.88, 3.2)
		elif t_idx == 2:
			_build_curved_staircase(t_vis, t_body, paver_mat, 0.05, 14.08, 19.9, 4.15, 5.55, 3.2)

		_tier_groups.append({
			"visual": t_vis,
			"body": t_body,
			"y0": y0,
			"h": h,
			"idx": t_idx,
		})

	# 2. Jagged twin-peaked summit crown + walkable summit deck
	_summit_visual = Node3D.new()
	_summit_visual.name = "SummitVisual"
	_summit_visual.position = Vector3(0.0, 91.5, 0.0)
	add_child(_summit_visual)

	_summit_body = StaticBody3D.new()
	_summit_body.name = "SummitBody"
	_summit_body.position = Vector3(0.0, 91.5, 0.0)
	_summit_body.collision_layer = 1
	_summit_body.collision_mask = 0
	add_child(_summit_body)

	# Kept cleanly inside r <= 13.8m so Golden Stairway (r=16.5) & landing bridges are 100% unobstructed!
	_build_peak_cluster(_summit_visual, _summit_body, ext_mat, -6.0, 1.0, 0.0, 20.5, 0.3)
	_build_peak_cluster(_summit_visual, _summit_body, ext_mat, 6.2, -1.2, 0.0, 17.5, 1.8)
	var sum_st := SurfaceTool.new()
	sum_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_solid_ring(sum_st, 4.2, 15.2, 0.6, 32, 0.4)
	sum_st.generate_normals()
	var sum_mesh := sum_st.commit()
	var sum_mi := MeshInstance3D.new()
	sum_mi.name = "SummitDeck"
	sum_mi.mesh = sum_mesh
	sum_mi.material_override = paver_mat
	_summit_visual.add_child(sum_mi)
	_add_trimesh_collider(_summit_body, sum_mesh, "SummitDeckCol", true)

	# 3. Continuous Exterior Spiral Ramp split into 7 buildable height slices (zero Z-fighting!)
	var skip_portal := func(mid: Vector3, t: float) -> bool:
		var th := atan2(mid.x, mid.z)
		return t < 0.055 and absf(th) < 0.135

	var keep_portal := func(mid: Vector3, t: float) -> bool:
		var th := atan2(mid.x, mid.z)
		return not (t < 0.055 and absf(th) < 0.135)

	var slice_bounds := [0.0, 0.145, 0.285, 0.445, 0.595, 0.735, 0.875, RAMP_MAX_T]
	for si in range(7):
		var t_a: float = slice_bounds[si]
		var t_b: float = slice_bounds[si + 1] + (0.002 if si == 6 else 0.0)
		var samples := 64 if si == 6 else 54
		var pts: Array[Vector3] = []
		var deck_pts: Array[Vector3] = []
		var y_min := 999.0
		for i in range(samples + 1):
			var tt := lerpf(t_a, t_b, float(i) / float(samples))
			var rp := _get_ramp_pt(tt)
			var ry := float(rp.y) + 0.14
			if ry < y_min:
				y_min = ry
			var p := Vector3(rp.x, ry, rp.z)
			pts.append(p)
			# Extend walkable deck slightly inward so there is zero slot/gap against the tower wall
			var rv := Vector3(rp.x, 0.0, rp.z).normalized()
			deck_pts.append(p - rv * 0.6)

		var r_vis := Node3D.new()
		r_vis.name = "RampSliceVisual_%d" % si
		add_child(r_vis)

		var r_body := StaticBody3D.new()
		r_body.name = "RampSliceBody_%d" % si
		r_body.collision_layer = 1
		r_body.collision_mask = 0
		add_child(r_body)

		var deck_mesh := _build_solid_ribbon_mesh(deck_pts, BabelMath.RAMP_WIDTH * 0.5 + 0.6, 0.22)
		var deck_mi := MeshInstance3D.new()
		deck_mi.name = "SpiralRampDeck_%d" % si
		deck_mi.mesh = deck_mesh
		deck_mi.material_override = paver_mat
		r_vis.add_child(deck_mi)
		_add_trimesh_collider(r_body, deck_mesh, "SpiralRampDeckCol_%d" % si, true)

		var parapet_mesh := _build_ramp_wall_mesh(pts, BabelMath.RAMP_WIDTH * 0.5 - 0.34, 1.15, "parapet", 0.72, t_a, t_b - t_a)
		if parapet_mesh != null:
			var p_mi := MeshInstance3D.new()
			p_mi.mesh = parapet_mesh
			p_mi.material_override = ext_mat
			r_vis.add_child(p_mi)
			_add_trimesh_collider(r_body, parapet_mesh, "SpiralRampParapetCol_%d" % si, true)

		var retain_mesh := _build_ramp_wall_mesh(pts, -0.35, -0.18, "retain", BabelMath.RAMP_WIDTH + 0.30, t_a, t_b - t_a, skip_portal)
		if retain_mesh != null:
			var rt_mi := MeshInstance3D.new()
			rt_mi.mesh = retain_mesh
			rt_mi.material_override = ext_mat
			r_vis.add_child(rt_mi)
			_add_trimesh_collider(r_body, retain_mesh, "SpiralRampRetainCol_%d" % si, true)

		var bridge_mesh := _build_ramp_wall_mesh(pts, -0.35, -0.18, "bridge", BabelMath.RAMP_WIDTH + 0.30, t_a, t_b - t_a, keep_portal)
		if bridge_mesh != null:
			var br_mi := MeshInstance3D.new()
			br_mi.mesh = bridge_mesh
			br_mi.material_override = ext_mat
			r_vis.add_child(br_mi)
			_add_trimesh_collider(r_body, bridge_mesh, "SpiralRampBridgeCol_%d" % si, true)

		_ramp_slices.append({
			"visual": r_vis,
			"body": r_body,
			"t_a": t_a,
			"t_b": t_b,
			"idx": si,
		})

	# Summit Ramp Landing Bridge connecting ramp end (t=RAMP_MAX_T, y=92.10, r=18.6) -> SummitDeck (r=13.0)
	var end_rp := _get_ramp_pt(RAMP_MAX_T)
	var end_th: float = float(end_rp.theta)
	var end_y: float = float(end_rp.y) + 0.14
	_summit_bridge_vis = Node3D.new()
	_summit_bridge_vis.name = "SummitLandingBridgeVis"
	add_child(_summit_bridge_vis)
	_summit_bridge_body = StaticBody3D.new()
	_summit_bridge_body.name = "SummitLandingBridgeBody"
	_summit_bridge_body.collision_layer = 1
	_summit_bridge_body.collision_mask = 0
	add_child(_summit_bridge_body)

	# Summit Ramp Landing Bridge connecting ramp INNER edge (r=16.0) straight onto SummitDeck (r=12.4)
	# Stopped at r=16.2 so its side NEVER blocks climbers arriving along the final ascending ramp curve!
	var sb_len := 4.4
	var sb_w := 5.2
	var sb_mid_r := 14.3
	var sb_pos := Vector3(sin(end_th) * sb_mid_r, end_y - 0.18, cos(end_th) * sb_mid_r)
	var sb_rot := Vector3(0.0, end_th, 0.0)
	var sb_mi := MeshInstance3D.new()
	var sb_bx := BoxMesh.new()
	sb_bx.size = Vector3(sb_w, 0.32, sb_len)
	sb_mi.mesh = sb_bx
	sb_mi.material_override = paver_mat
	sb_mi.position = sb_pos
	sb_mi.rotation = sb_rot
	_summit_bridge_vis.add_child(sb_mi)
	_add_box_col(_summit_bridge_body, sb_bx.size, sb_pos, sb_rot)

	# End-stop parapet closing the ramp beyond end_th (local X = -sb_w*0.5) cleanly
	var perp_dir := Vector3(cos(end_th), 0.0, -sin(end_th))
	var cap_pos := Vector3(sin(end_th) * 18.6, end_y + 0.52, cos(end_th) * 18.6) - perp_dir * 1.8
	var cap_mi := MeshInstance3D.new()
	var cap_bx := BoxMesh.new()
	cap_bx.size = Vector3(0.65, 1.15, 5.8)
	cap_mi.mesh = cap_bx
	cap_mi.material_override = ext_mat
	cap_mi.position = cap_pos
	cap_mi.rotation = sb_rot
	_summit_bridge_vis.add_child(cap_mi)
	_add_box_col(_summit_bridge_body, cap_bx.size, cap_pos, sb_rot)

	# Ground approach wedge (always visible)
	var wedge_pts: Array[Vector3] = [
		Vector3(sin(BabelMath.RAMP_START_THETA + 0.22) * 45.2, 0.02, cos(BabelMath.RAMP_START_THETA + 0.22) * 45.2),
		Vector3(sin(BabelMath.RAMP_START_THETA) * 45.2, 0.14, cos(BabelMath.RAMP_START_THETA) * 45.2),
	]
	var wedge_mesh := _build_solid_ribbon_mesh(wedge_pts, BabelMath.RAMP_WIDTH * 0.52, 0.22)
	var wedge_mi := MeshInstance3D.new()
	wedge_mi.name = "RampWedge"
	wedge_mi.mesh = wedge_mesh
	wedge_mi.material_override = paver_mat
	add_child(wedge_mi)
	_add_trimesh_collider(static_body, wedge_mesh, "RampWedgeCol", true)

	# 4. Grand Atrium & Floor (always built)
	var atrium_floor := CylinderMesh.new()
	atrium_floor.top_radius = 35.6
	atrium_floor.bottom_radius = 35.6
	atrium_floor.height = 0.3
	atrium_floor.radial_segments = 48
	var af_mi := MeshInstance3D.new()
	af_mi.name = "AtriumFloor"
	af_mi.mesh = atrium_floor
	af_mi.material_override = paver_mat
	af_mi.position = Vector3(0.0, -0.07, 0.0)
	add_child(af_mi)
	_add_cyl_col(static_body, 35.6, 0.3, Vector3(0.0, -0.07, 0.0))

	_add_cylinder_mesh_and_col(self, static_body, int_mat, 7.2, 7.8, 0.75, Vector3(0.0, 0.4, 0.0))
	_add_cylinder_mesh_and_col(self, static_body, paver_mat, 4.4, 4.9, 0.85, Vector3(0.0, 1.1, 0.0))
	for m in range(6):
		var r := 1.65 - float(m) * 0.24
		_add_cylinder_mesh_and_col(self, static_body, ext_mat, r - 0.1, r, 0.42, Vector3(0.0, 1.7 + float(m) * 0.4, 0.0), 16)

	var col_radius := 21.5
	for i in range(16):
		var a := float(i) / 16.0 * TAU
		var px := sin(a) * col_radius
		var pz := cos(a) * col_radius

		var plinth := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(3.2, 1.5, 3.2)
		plinth.mesh = pb
		plinth.material_override = int_mat
		plinth.position = Vector3(px, 0.75, pz)
		plinth.rotation.y = a
		add_child(plinth)
		_add_box_col(static_body, pb.size, plinth.position, plinth.rotation)

		_add_cylinder_mesh_and_col(self, static_body, int_mat, 1.18, 1.38, 13.4, Vector3(px, 8.1, pz), 14)

		var cap := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(3.3, 1.3, 3.3)
		cap.mesh = cb
		cap.material_override = ext_mat
		cap.position = Vector3(px, 15.35, pz)
		cap.rotation.y = a
		add_child(cap)
		_add_box_col(static_body, cb.size, cap.position, cap.rotation)

		if i % 2 == 0:
			_add_torch(bronze_mat, Vector3(sin(a) * (col_radius - 2.3), 0.08, cos(a) * (col_radius - 2.3)))

	for side in [-4.2, 4.2]:
		_add_torch(bronze_mat, Vector3(side, 0.05, 44.2))
		_add_torch(bronze_mat, Vector3(side, 0.08, 32.5))

	# Soft feathered volumetric sunbeams inside atrium (cap_top/bottom=false + heaven_ray.gdshader)
	# Scaled dynamically inside set_build_progress() so they NEVER protrude out of half-built walls!
	var beam_shader := load("res://shaders/heaven_ray.gdshader") as Shader
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = beam_shader
	beam_mat.set_shader_parameter("ray_color", Color(1.0, 0.84, 0.56, 1.0))
	beam_mat.set_shader_parameter("intensity", 0.085)
	beam_mat.set_shader_parameter("edge_softness", 3.0)
	beam_mat.set_shader_parameter("shimmer_strength", 0.18)
	beam_mat.set_shader_parameter("time_speed", 0.32)
	for b in range(3):
		var sm := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 4.2 + float(b) * 1.4
		sc.bottom_radius = 10.5 + float(b) * 2.2
		sc.height = 86.0
		sc.radial_segments = 24
		sc.cap_top = false
		sc.cap_bottom = false
		sm.mesh = sc
		sm.material_override = beam_mat
		sm.position = Vector3(-3.5 + float(b) * 4.2, 43.0, -1.5 + float(b) * 2.4)
		sm.rotation = Vector3(-0.12, 0.0, 0.18)
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sm)
		_atrium_beams.append(sm)

	# 5. Tier-linked Scaffolding
	_build_scaffolding(wood_mat)

	# 6. Wooden Jib Cranes linked to tier height (angled cleanly so booms NEVER poke into the spiral ramp!)
	var crane_placements := [
		{"pos": Vector3(-32.2, 30.0, 10.2), "yaw": -1.15, "scale": 0.98, "tier": 1},
		{"pos": Vector3(-23.0, 57.0, 6.5), "yaw": -1.45, "scale": 0.92, "tier": 3},
		{"pos": Vector3(26.2, 44.0, 11.4), "yaw": 2.15, "scale": 0.95, "tier": 2},
		{"pos": Vector3(20.6, 57.0, 10.2), "yaw": 1.05, "scale": 0.88, "tier": 3},
		{"pos": Vector3(16.2, 69.0, 8.6), "yaw": 0.92, "scale": 0.85, "tier": 4},
		{"pos": Vector3(-14.8, 69.0, 10.8), "yaw": -0.92, "scale": 0.86, "tier": 4},
		{"pos": Vector3(10.5, 92.0, 4.0), "yaw": 0.65, "scale": 0.85, "tier": 6},
		{"pos": Vector3(-9.5, 92.0, -4.2), "yaw": -2.1, "scale": 0.82, "tier": 6},
		{"pos": Vector3(2.0, 81.0, -14.8), "yaw": 3.1, "scale": 0.88, "tier": 5},
	]
	for idx in range(crane_placements.size()):
		var cp: Dictionary = crane_placements[idx]
		_add_crane(wood_mat, ext_mat, rope_mat, cp.pos, cp.yaw, cp.scale, float(idx) * 1.17, int(cp.tier))

	# 7. Active Rising Construction Ring (timber work deck + stone dust puffs at current frontier)
	_build_construction_ring(wood_mat)


func _build_construction_ring(wood_mat: StandardMaterial3D) -> void:
	_construction_ring = Node3D.new()
	_construction_ring.name = "ActiveConstructionRing"
	add_child(_construction_ring)

	var plank_mat := wood_mat.duplicate() as StandardMaterial3D
	plank_mat.albedo_color = Color(0.58, 0.42, 0.25)
	var rail_mat := wood_mat.duplicate() as StandardMaterial3D
	rail_mat.albedo_color = Color(0.46, 0.32, 0.18)

	var planks := 16
	var plank_bx := BoxMesh.new()
	plank_bx.size = Vector3(5.0, 0.34, 2.3)
	var rail_bx := BoxMesh.new()
	rail_bx.size = Vector3(5.2, 0.18, 0.18)
	var post_bx := BoxMesh.new()
	post_bx.size = Vector3(0.22, 1.85, 0.22)

	for i in range(planks):
		var a := float(i) / float(planks) * TAU
		var seg := Node3D.new()
		seg.rotation.y = a
		seg.position = Vector3(sin(a), 0.15, cos(a))

		var p := MeshInstance3D.new()
		p.mesh = plank_bx
		p.material_override = plank_mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.add_child(p)

		# Outer timber guardrail + twin upright framing posts
		var rail := MeshInstance3D.new()
		rail.mesh = rail_bx
		rail.material_override = rail_mat
		rail.position = Vector3(0.0, 1.15, 1.08)
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.add_child(rail)

		for sx in [-2.1, 2.1]:
			var post := MeshInstance3D.new()
			post.mesh = post_bx
			post.material_override = rail_mat
			post.position = Vector3(sx, 0.65, 1.08)
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			seg.add_child(post)

		_construction_ring.add_child(seg)
		_ring_segments.append({"node": seg, "angle": a})

	var dust_mat := StandardMaterial3D.new()
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.albedo_color = Color(0.92, 0.80, 0.62, 0.24)
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 1.65
	puff_mesh.height = 1.85
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 4
	for i in range(16):
		var a := float(i) / 16.0 * TAU
		var dm := MeshInstance3D.new()
		dm.mesh = puff_mesh
		dm.material_override = dust_mat
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_construction_ring.add_child(dm)
		_construction_dust.append({
			"node": dm,
			"angle": a,
			"phase": float(i) * 0.59,
			"speed": 0.26 + float(i % 3) * 0.07,
			"rad_off": 1.0 + float(i % 2) * 0.9,
		})


func _build_peak_cluster(
	parent: Node3D,
	body: StaticBody3D,
	mat: StandardMaterial3D,
	cx: float,
	cz: float,
	base_y: float,
	peak_h: float,
	seed_off: float
) -> void:
	for i in range(14):
		var a := float(i) / 14.0 * TAU + seed_off
		var dist := 1.6 + float(i % 3) * 1.45
		var w := 2.6 + float(i % 4) * 0.65
		var d := 2.4 + float(i % 3) * 0.6
		var h := peak_h * (0.45 + 0.55 * absf(sin(float(i) * 1.7 + seed_off)))
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(w, h, d)
		mi.mesh = bx
		mi.material_override = mat
		mi.position = Vector3(cx + cos(a) * dist, base_y + h * 0.5, cz + sin(a) * dist)
		mi.rotation.y = a
		parent.add_child(mi)
		_add_box_col(body, bx.size, mi.position, mi.rotation)


func _add_cylinder_mesh_and_col(
	parent: Node3D,
	body: StaticBody3D,
	mat: StandardMaterial3D,
	top_r: float,
	bot_r: float,
	height: float,
	pos: Vector3,
	segs: int = 20
) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	_add_cyl_col(body, maxf(top_r, bot_r), height, pos)


func _build_curved_staircase(
	parent: Node3D,
	body: StaticBody3D,
	mat: StandardMaterial3D,
	y_start: float,
	y_end: float,
	radius: float,
	th_start: float,
	th_end: float,
	width: float
) -> void:
	var steps := 36
	var pts: Array[Vector3] = []
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var th := lerpf(th_start, th_end, t)
		var y := lerpf(y_start, y_end, t)
		pts.append(Vector3(sin(th) * radius, y, cos(th) * radius))
	# Flush flat exit lip extending across the gallery floor edge so feet glide onto the gallery with zero snag
	var th_lip := th_end + 0.22
	pts.append(Vector3(sin(th_lip) * radius, y_end, cos(th_lip) * radius))

	var deck_mesh := _build_solid_ribbon_mesh(pts, width * 0.5, 0.22)
	var deck_mi := MeshInstance3D.new()
	deck_mi.mesh = deck_mesh
	deck_mi.material_override = mat
	parent.add_child(deck_mi)
	_add_trimesh_collider(body, deck_mesh, "CurvedStairCol", true)

	var riser_mesh := BoxMesh.new()
	riser_mesh.size = Vector3(width, 0.55, 1.3)
	riser_mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = riser_mesh
	mm.instance_count = steps
	for i in range(steps):
		var p := pts[i]
		var pn := pts[i + 1]
		var mid := Vector3((p.x + pn.x) * 0.5, (p.y + pn.y) * 0.5 - 0.35, (p.z + pn.z) * 0.5)
		var dir := (pn - p)
		dir.y = 0.0
		var yaw := atan2(dir.x, dir.z)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), mid))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	parent.add_child(mmi)


func _add_torch(bronze_mat: StandardMaterial3D, pos: Vector3) -> void:
	var g := Node3D.new()
	g.position = pos

	# Solid collider for bronze brazier pedestal, stand & bowl
	var t_body := StaticBody3D.new()
	t_body.name = "BrazierBody"
	t_body.collision_layer = 1
	t_body.collision_mask = 0
	g.add_child(t_body)
	_add_cyl_col(t_body, 0.56, 0.20, Vector3(0.0, 0.10, 0.0))
	_add_cyl_col(t_body, 0.40, 1.15, Vector3(0.0, 0.72, 0.0))
	_add_cyl_col(t_body, 0.66, 0.40, Vector3(0.0, 1.40, 0.0))

	# Stepped bronze pedestal base
	var base := MeshInstance3D.new()
	var bsc := CylinderMesh.new()
	bsc.top_radius = 0.44; bsc.bottom_radius = 0.56; bsc.height = 0.20; bsc.radial_segments = 8
	base.mesh = bsc
	base.material_override = bronze_mat
	base.position.y = 0.10
	g.add_child(base)

	var stand := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.28; sc.bottom_radius = 0.40; sc.height = 1.15; sc.radial_segments = 8
	stand.mesh = sc
	stand.material_override = bronze_mat
	stand.position.y = 0.72
	g.add_child(stand)

	var bowl := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.66; bc.bottom_radius = 0.30; bc.height = 0.40; bc.radial_segments = 10
	bowl.mesh = bc
	bowl.material_override = bronze_mat
	bowl.position.y = 1.40
	g.add_child(bowl)

	# Glowing ember bed inside bowl
	var ember_bed_mat := StandardMaterial3D.new()
	ember_bed_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_bed_mat.albedo_color = Color(0.95, 0.36, 0.08)
	var bed := MeshInstance3D.new()
	var ebc := CylinderMesh.new()
	ebc.top_radius = 0.48; ebc.bottom_radius = 0.42; ebc.height = 0.12; ebc.radial_segments = 8
	bed.mesh = ebc
	bed.material_override = ember_bed_mat
	bed.position.y = 1.56
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(bed)

	# Soft multi-layered organic flame tongues (no rigid sharp cones!)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.48, 0.14, 0.62)
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flame_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var outer_sp := SphereMesh.new()
	outer_sp.radius = 0.28; outer_sp.height = 0.88; outer_sp.radial_segments = 8; outer_sp.rings = 6
	var flame := MeshInstance3D.new()
	flame.mesh = outer_sp
	flame.material_override = flame_mat
	flame.position = Vector3(0.0, 1.92, 0.0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(flame)

	# Secondary asymmetric licking flame wisps
	var wisp_mat := StandardMaterial3D.new()
	wisp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wisp_mat.albedo_color = Color(1.0, 0.62, 0.18, 0.52)
	wisp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wisp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	wisp_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var wisp_sp := SphereMesh.new()
	wisp_sp.radius = 0.17; wisp_sp.height = 0.68; wisp_sp.radial_segments = 7; wisp_sp.rings = 5
	var wisps: Array[MeshInstance3D] = []
	for wi in range(2):
		var wm := MeshInstance3D.new()
		wm.mesh = wisp_sp
		wm.material_override = wisp_mat
		var side := -0.16 if wi == 0 else 0.15
		wm.position = Vector3(side, 1.88 + float(wi) * 0.06, 0.08 if wi == 0 else -0.09)
		wm.rotation.z = 0.18 if wi == 0 else -0.20
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(wm)
		wisps.append(wm)

	# Inner bright golden core glow nestled near the embers
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.88, 0.48, 0.78)
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	core_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var core_sp := SphereMesh.new()
	core_sp.radius = 0.18; core_sp.height = 0.48; core_sp.radial_segments = 7; core_sp.rings = 5
	var core := MeshInstance3D.new()
	core.mesh = core_sp
	core.material_override = core_mat
	core.position = Vector3(0.0, 1.76, 0.0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(core)

	# Lightweight rising spark/ember motes
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.055; spark_mesh.height = 0.11; spark_mesh.radial_segments = 4; spark_mesh.rings = 3
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(1.0, 0.72, 0.28, 0.85)
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var torch_phase := float(_flames.size()) * 1.37
	for k in range(3):
		var sp := MeshInstance3D.new()
		sp.mesh = spark_mesh
		sp.material_override = spark_mat
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(sp)
		_embers.append({
			"node": sp,
			"phase": torch_phase + float(k) * 0.34,
			"drift_ang": float(k) * 2.1 + torch_phase,
		})

	_flames.append({"outer": flame, "core": core, "wisps": wisps, "phase": torch_phase})
	add_child(g)


func _build_scaffolding(wood_mat: StandardMaterial3D) -> void:
	# Placed safely OUTSIDE the exterior spiral ramp parapet (zero ramp obstruction!)
	# with solid timber poles grounded down to y=0.0 and solid platforms/ledgers.
	var specs := [
		{"theta": -0.58, "y": 0.0, "levels": 9, "w": 12.0, "d": 3.2, "tier": 0},
		{"theta": 0.92, "y": 0.0, "levels": 7, "w": 11.0, "d": 3.2, "tier": 0},
		{"theta": 0.68, "y": 26.0, "levels": 7, "w": 10.5, "d": 3.0, "tier": 1},
		{"theta": -0.92, "y": 30.0, "levels": 7, "w": 10.0, "d": 3.0, "tier": 2},
		{"theta": 0.18, "y": 55.0, "levels": 8, "w": 14.0, "d": 3.0, "tier": 3},
		{"theta": -0.35, "y": 57.0, "levels": 7, "w": 12.0, "d": 2.9, "tier": 4},
		{"theta": 0.85, "y": 56.0, "levels": 7, "w": 11.5, "d": 2.9, "tier": 4},
		{"theta": -1.15, "y": 62.0, "levels": 7, "w": 10.5, "d": 2.8, "tier": 4},
		{"theta": 2.2, "y": 58.0, "levels": 7, "w": 11.5, "d": 2.9, "tier": 4},
		{"theta": -2.5, "y": 60.0, "levels": 6, "w": 11.5, "d": 2.9, "tier": 4},
		{"theta": -0.15, "y": 80.0, "levels": 8, "w": 12.5, "d": 2.8, "tier": 6},
		{"theta": 0.72, "y": 80.0, "levels": 8, "w": 11.5, "d": 2.8, "tier": 6},
		{"theta": -1.02, "y": 81.0, "levels": 7, "w": 10.5, "d": 2.8, "tier": 6},
		{"theta": 1.85, "y": 82.0, "levels": 7, "w": 10.5, "d": 2.8, "tier": 6},
		{"theta": -2.4, "y": 81.0, "levels": 7, "w": 11.5, "d": 2.8, "tier": 6},
	]
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = wood_mat

	for si in range(specs.size()):
		var s: Dictionary = specs[si]
		var th: float = s.theta
		var y_bot: float = s.y
		var levels: int = s.levels
		var w: float = s.w
		var d: float = s.d
		# Compute exact spiral ramp radius at scaffold base height and sit cleanly outside parapet (+0.7m gap)
		var t_base := 0.0
		if y_bot > 0.1:
			t_base = clampf(0.044 + (y_bot - 7.6) / (BabelMath.RAMP_MAX_HEIGHT - 7.6) * (1.0 - 0.044), 0.0, 1.0)
		var ramp_r_at_base: float = float(_get_ramp_pt(t_base).r)
		var r: float = ramp_r_at_base + BabelMath.RAMP_WIDTH * 0.5 + d * 0.5 + 0.70

		var cx: float = sin(th) * r
		var cz: float = cos(th) * r
		var level_h := 3.6
		var total_h := float(levels) * level_h
		var cos_y := cos(th)
		var sin_y := sin(th)

		var scaf_body := StaticBody3D.new()
		scaf_body.name = "ScaffoldBody_%d" % si
		scaf_body.collision_layer = 1
		scaf_body.collision_mask = 0
		add_child(scaf_body)

		var xforms: Array[Transform3D] = []
		var to_w := func(lx: float, ly: float, lz: float) -> Vector3:
			return Vector3(cx + lx * cos_y + lz * sin_y, y_bot + ly, cz - lx * sin_y + lz * cos_y)

		var pole_rot := Vector3(0.0, th, 0.0)
		for i in range(4):
			var lx := -w * 0.5 + (float(i) / 3.0) * w
			for lz in [-d * 0.5, d * 0.5]:
				var pole_h := total_h + 1.2 + y_bot
				var pole_cy := (total_h + 1.2 - y_bot) * 0.5
				var p_pos: Vector3 = to_w.call(lx, pole_cy, lz)
				var b := Basis.from_euler(pole_rot).scaled(Vector3(0.24, pole_h, 0.24))
				xforms.append(Transform3D(b, p_pos))
				_add_box_col(scaf_body, Vector3(0.24, pole_h, 0.24), p_pos, pole_rot)

		for l in range(1, levels + 1):
			var ly := float(l) * level_h
			for lz in [-(d * 0.5 + 0.13), (d * 0.5 + 0.13)]:
				var l_pos: Vector3 = to_w.call(0.0, ly, lz)
				var b := Basis.from_euler(pole_rot).scaled(Vector3(w + 0.5, 0.18, 0.16))
				xforms.append(Transform3D(b, l_pos))
				_add_box_col(scaf_body, Vector3(w + 0.5, 0.18, 0.16), l_pos, pole_rot)
			for i in range(3):
				var lx := -w * 0.5 + ((float(i) + 0.5) / 3.0) * w
				var z_ang := 0.72 if (i + l) % 2 == 0 else -0.72
				var b := Basis.from_euler(Vector3(0.0, th, z_ang)).scaled(Vector3(w / 3.0 * 1.38, 0.12, 0.10))
				xforms.append(Transform3D(b, to_w.call(lx, ly - level_h * 0.5, d * 0.5 + 0.25)))
			if l % 2 == 0 or l == levels:
				var pf_pos: Vector3 = to_w.call(0.0, ly + 0.16, 0.0)
				var b := Basis.from_euler(pole_rot).scaled(Vector3(w + 0.15, 0.16, d + 0.06))
				xforms.append(Transform3D(b, pf_pos))
				_add_box_col(scaf_body, Vector3(w + 0.15, 0.16, d + 0.06), pf_pos, pole_rot)

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = box
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Scaffold_%d" % si
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_scaffolding_groups.append({"node": mmi, "body": scaf_body, "tier": int(s.tier)})


func _add_crane(
	wood_mat: StandardMaterial3D,
	stone_mat: StandardMaterial3D,
	rope_mat: StandardMaterial3D,
	pos: Vector3,
	yaw: float,
	s: float,
	phase: float,
	tier_idx: int
) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	g.scale = Vector3.ONE * s

	var c_body := StaticBody3D.new()
	c_body.name = "CraneBody"
	c_body.collision_layer = 1
	c_body.collision_mask = 0
	g.add_child(c_body)

	var mast := MeshInstance3D.new()
	var mb := BoxMesh.new(); mb.size = Vector3(0.65, 11.5, 0.65)
	mast.mesh = mb
	mast.material_override = wood_mat
	mast.position.y = 5.75
	g.add_child(mast)
	_add_box_col(c_body, mb.size, mast.position, mast.rotation)

	var boom := MeshInstance3D.new()
	var bb := BoxMesh.new(); bb.size = Vector3(0.45, 0.55, 14.5)
	boom.mesh = bb
	boom.material_override = wood_mat
	boom.position = Vector3(0.0, 12.2, 4.4)
	boom.rotation.x = -0.58
	g.add_child(boom)
	_add_box_col(c_body, bb.size, boom.position, boom.rotation)

	# Diagonal timber brace + rear stone counterweight for authentic jib-crane silhouette
	var strut := MeshInstance3D.new()
	var sb := BoxMesh.new(); sb.size = Vector3(0.32, 0.32, 5.8)
	strut.mesh = sb
	strut.material_override = wood_mat
	strut.position = Vector3(0.0, 9.6, 2.3)
	strut.rotation.x = -0.78
	g.add_child(strut)
	_add_box_col(c_body, sb.size, strut.position, strut.rotation)

	var cw := MeshInstance3D.new()
	var cwb := BoxMesh.new(); cwb.size = Vector3(1.1, 1.3, 1.1)
	cw.mesh = cwb
	cw.material_override = stone_mat
	cw.position = Vector3(0.0, 8.6, -1.6)
	g.add_child(cw)
	var cw_col := CollisionShape3D.new()
	var cw_bx := BoxShape3D.new()
	cw_bx.size = cwb.size
	cw_col.shape = cw_bx
	cw_col.position = cw.position
	c_body.add_child(cw_col)

	# Rotating wooden pulley sheave at boom tip
	var pulley := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.52; pm.bottom_radius = 0.52; pm.height = 0.24; pm.radial_segments = 12
	pulley.mesh = pm
	pulley.material_override = wood_mat
	pulley.position = Vector3(0.0, 15.85, 10.2)
	pulley.rotation.z = PI * 0.5
	g.add_child(pulley)
	var pul_col := CollisionShape3D.new()
	var pul_cy := CylinderShape3D.new()
	pul_cy.radius = 0.52
	pul_cy.height = 0.24
	pul_col.shape = pul_cy
	pul_col.position = pulley.position
	pul_col.rotation = pulley.rotation
	c_body.add_child(pul_col)

	var pendulum := Node3D.new()
	pendulum.position = Vector3(0.0, 15.85, 10.3)

	var rope := MeshInstance3D.new()
	var rc := CylinderMesh.new(); rc.top_radius = 0.06; rc.bottom_radius = 0.06; rc.height = 1.0; rc.radial_segments = 6
	rope.mesh = rc
	rope.material_override = rope_mat
	rope.scale = Vector3(1.0, 12.2, 1.0)
	rope.position.y = -6.1
	pendulum.add_child(rope)

	var blk := MeshInstance3D.new()
	var bkb := BoxMesh.new(); bkb.size = Vector3(1.7, 1.15, 1.4)
	blk.mesh = bkb
	blk.material_override = stone_mat
	blk.position.y = -12.6
	pendulum.add_child(blk)

	g.add_child(pendulum)
	add_child(g)
	_cranes.append({"node": pendulum, "phase": phase, "blk": blk, "rope": rope, "pulley": pulley, "cw": cw, "cw_col": cw_col})
	_crane_groups.append({"node": g, "body": c_body, "tier": tier_idx})


func set_build_progress(progress: float, strike_collapse: float = 0.0) -> void:
	current_progress = clampf(progress, 0.0, 1.0)
	var eff := current_progress * (1.0 - clampf(strike_collapse, 0.0, 1.0))

	# Tier 0 (base, y=0..16m) always stands firm
	var max_y := 16.0
	var max_built_tier := 0

	for tg in _tier_groups:
		var idx: int = int(tg.idx)
		var vis: Node3D = tg.visual
		var body: StaticBody3D = tg.body
		if idx == 0:
			vis.visible = true
			vis.scale = Vector3.ONE
			body.collision_layer = 1
			continue

		# Tiers 1..6 rise smoothly across eff in [0.0..0.94]
		var span_a := float(idx - 1) / 6.0 * 0.94
		var span_b := float(idx) / 6.0 * 0.94
		var local_t := clampf((eff - span_a) / maxf(0.001, span_b - span_a), 0.0, 1.0)
		var eased := local_t * local_t * (3.0 - 2.0 * local_t)

		if local_t <= 0.005:
			vis.visible = false
			body.collision_layer = 0
		else:
			vis.visible = true
			vis.scale = Vector3(1.0, maxf(0.02, eased), 1.0)
			body.collision_layer = 1 if local_t >= 0.35 else 0
			var top_y: float = float(tg.y0) + float(tg.h) * eased
			if top_y > max_y:
				max_y = top_y
			max_built_tier = maxi(max_built_tier, idx)

	# Summit crown & deck rises during final stretch [0.88..1.0]
	var summit_ready := false
	if _summit_visual != null and _summit_body != null:
		var s_t := clampf((eff - 0.88) / 0.12, 0.0, 1.0)
		if s_t <= 0.005:
			_summit_visual.visible = false
			_summit_body.collision_layer = 0
		else:
			_summit_visual.visible = true
			_summit_visual.scale = Vector3(1.0, maxf(0.05, s_t), 1.0)
			_summit_body.collision_layer = 1 if s_t >= 0.4 else 0
			if s_t >= 0.99:
				max_y = 92.1
				summit_ready = true

	if _summit_bridge_vis != null and _summit_bridge_body != null:
		_summit_bridge_vis.visible = summit_ready
		_summit_bridge_body.collision_layer = 1 if summit_ready else 0

	# Spiral ramp slices match tier growth
	var max_rt := 0.145
	for rs in _ramp_slices:
		var si: int = int(rs.idx)
		var rvis: Node3D = rs.visual
		var rbody: StaticBody3D = rs.body
		if si == 0:
			rvis.visible = true
			rbody.collision_layer = 1
			continue
		var need_p := float(si - 1) / 6.0 * 0.94
		var built := eff >= need_p
		rvis.visible = built
		rbody.collision_layer = 1 if built else 0
		if built:
			max_rt = maxf(max_rt, float(rs.t_b))

	# Show scaffolding & cranes only on built/active tiers (and toggle their solid colliders cleanly!)
	for sg in _scaffolding_groups:
		var n: Node3D = sg.node
		var sb: StaticBody3D = sg.body
		var t_req: int = int(sg.tier)
		var vis := (t_req == 0) or (t_req <= max_built_tier and eff < 0.995)
		if eff >= 0.995 and t_req >= 6:
			# Hide high summit scaffolding once tower reaches radiant completion
			vis = false
		n.visible = vis
		if sb != null:
			sb.collision_layer = 1 if vis else 0

	for cg in _crane_groups:
		var n: Node3D = cg.node
		var cb: StaticBody3D = cg.body
		var t_req: int = int(cg.tier)
		var vis := (t_req <= max_built_tier + 1) and (eff < 0.995 or t_req < 5)
		n.visible = vis
		if cb != null:
			cb.collision_layer = 1 if vis else 0

	current_build_height = max_y
	current_built_ramp_t = clampf(max_rt, 0.145, 1.0)

	# Clamp soft atrium sunbeams strictly inside the current built tower height
	var beam_h := clampf(max_y * 0.90, 12.0, 86.0)
	var beam_scale_y := beam_h / 86.0
	for bi in range(_atrium_beams.size()):
		var bm: Node3D = _atrium_beams[bi]
		bm.scale = Vector3(1.0, beam_scale_y, 1.0)
		bm.position.y = beam_h * 0.5
		bm.visible = strike_collapse < 0.75

	# Position active construction ring right at the current rising top edge
	if _construction_ring != null:
		var active := eff < 0.995 and strike_collapse < 0.05
		_construction_ring.visible = active
		if active:
			var r_top := lerpf(40.5, 15.8, clampf((max_y - 16.0) / 76.0, 0.0, 1.0))
			_construction_ring.position = Vector3(0.0, max_y, 0.0)
			for rs in _ring_segments:
				var p: Node3D = rs.node
				var a: float = float(rs.angle)
				p.position = Vector3(sin(a) * r_top, 0.15, cos(a) * r_top)


func update(elapsed: float) -> void:
	for c in _cranes:
		var node: Node3D = c.node
		var phase: float = c.phase
		var hoist_wave := sin(elapsed * 0.48 + phase)
		var hoist_offset := hoist_wave * 2.15
		var rope_len := 11.4 + hoist_offset
		node.rotation.z = sin(elapsed * 0.78 + phase) * 0.048
		node.rotation.x = cos(elapsed * 0.56 + phase) * 0.032
		var rope: Node3D = c.rope
		rope.scale = Vector3(1.0, rope_len, 1.0)
		rope.position.y = -rope_len * 0.5
		var blk: Node3D = c.blk
		blk.position.y = -(rope_len + 0.55)
		var pulley: Node3D = c.pulley
		pulley.rotation.x = hoist_wave * 4.2
		var cw: Node3D = c.cw
		cw.position.y = 8.6 - hoist_offset * 0.35
		var cw_col: CollisionShape3D = c.cw_col
		if cw_col != null:
			cw_col.position.y = cw.position.y

	for f_info in _flames:
		var f_out: MeshInstance3D = f_info.outer
		var f_core: MeshInstance3D = f_info.core
		var wisps: Array = f_info.wisps
		var ph: float = float(f_info.phase)
		var fl := 0.90 + sin(elapsed * 9.5 + ph) * 0.12 + cos(elapsed * 17.3 + ph) * 0.06
		var fh := 0.92 + sin(elapsed * 11.4 + ph) * 0.18 + cos(elapsed * 19.2 + ph * 0.7) * 0.07
		f_out.scale = Vector3(fl, fh, fl)
		f_out.rotation.z = sin(elapsed * 5.8 + ph) * 0.12
		f_out.rotation.x = cos(elapsed * 4.9 + ph * 1.3) * 0.09
		var cl := 0.88 + sin(elapsed * 13.5 + ph * 1.1) * 0.14
		f_core.scale = Vector3(cl, 0.90 + sin(elapsed * 15.1 + ph) * 0.15, cl)
		for wi in range(wisps.size()):
			var wm: MeshInstance3D = wisps[wi]
			var wph := ph + float(wi) * 2.4
			var ws := 0.82 + sin(elapsed * (10.2 + float(wi) * 2.1) + wph) * 0.24
			wm.scale = Vector3(0.88 + cos(elapsed * 8.7 + wph) * 0.14, ws, 0.88 + sin(elapsed * 9.1 + wph) * 0.14)
			wm.position.y = 1.88 + sin(elapsed * 11.0 + wph) * 0.08
			wm.rotation.z = (0.18 if wi == 0 else -0.20) + sin(elapsed * 6.5 + wph) * 0.16

	for em in _embers:
		var sp: Node3D = em.node
		var ph: float = float(em.phase)
		var ang: float = float(em.drift_ang)
		var cycle := fposmod(elapsed * 0.58 + ph, 1.0)
		var rad := 0.12 + cycle * 0.34
		sp.position = Vector3(sin(ang + cycle * 2.5) * rad, 1.72 + cycle * 2.35, cos(ang + cycle * 2.5) * rad)
		sp.scale = Vector3.ONE * maxf(0.1, (1.0 - cycle) * 1.15)

	if _construction_ring != null and _construction_ring.visible:
		var r_top := lerpf(40.5, 15.8, clampf((current_build_height - 16.0) / 76.0, 0.0, 1.0))
		for d in _construction_dust:
			var dm: Node3D = d.node
			var a: float = float(d.angle) + elapsed * 0.07
			var ph: float = float(d.phase)
			var spd: float = float(d.speed)
			var rad_off: float = float(d.rad_off)
			var cycle := fposmod(elapsed * spd + ph, 1.0)
			dm.position = Vector3(sin(a) * (r_top + rad_off), 0.35 + cycle * 4.4, cos(a) * (r_top + rad_off))
			var sc := lerpf(0.65, 2.05, cycle) * (1.0 - maxf(0.0, cycle - 0.72) * 2.0)
			dm.scale = Vector3.ONE * maxf(0.25, sc)
