class_name TowerBuilder
extends Node3D

var _cranes: Array = []
var _flames: Array = []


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
	# Original Three.js CCW indices -> reversed via _add_tri_cw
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


func _append_solid_ring(st: SurfaceTool, inner_r: float, outer_r: float, y: float, segs: int = 48, thickness: float = 0.35) -> void:
	var yb := y - thickness
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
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

		# Outer rim
		_add_tri_cw(st, b_out0, b_out1, t_out1)
		_add_tri_cw(st, b_out0, t_out1, t_out0)
		# Inner rim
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

		# Top face (+Y CW)
		st.set_uv(Vector2(0, u0)); st.add_vertex(a)
		st.set_uv(Vector2(0, u1)); st.add_vertex(c)
		st.set_uv(Vector2(1, u0)); st.add_vertex(b)
		st.set_uv(Vector2(1, u0)); st.add_vertex(b)
		st.set_uv(Vector2(0, u1)); st.add_vertex(c)
		st.set_uv(Vector2(1, u1)); st.add_vertex(d)

		# Bottom face (-Y)
		st.set_uv(Vector2(0, u0)); st.add_vertex(ab)
		st.set_uv(Vector2(1, u0)); st.add_vertex(bb)
		st.set_uv(Vector2(0, u1)); st.add_vertex(cb)
		st.set_uv(Vector2(1, u0)); st.add_vertex(bb)
		st.set_uv(Vector2(1, u1)); st.add_vertex(db)
		st.set_uv(Vector2(0, u1)); st.add_vertex(cb)

		# Outer & inner side walls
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
	skip_fn: Callable = Callable()
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var r_in := radial_offset - thickness * 0.5
	var r_out := radial_offset + thickness * 0.5
	var count := ramp_pts.size()

	for i in range(count - 1):
		var p0 := ramp_pts[i]
		var p1 := ramp_pts[i + 1]
		var mid := (p0 + p1) * 0.5
		var t := float(i) / float(count)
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

	st.generate_normals()
	return st.commit()


func _add_trimesh_collider(parent: StaticBody3D, mesh: ArrayMesh, cname: String, backface: bool = false) -> void:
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

	var static_body := StaticBody3D.new()
	static_body.name = "TowerStaticBody"
	static_body.collision_layer = 1
	static_body.collision_mask = 0
	add_child(static_body)

	# 1. Stepped battered walls, portals, windows, buttresses, cornices
	var wall_st := SurfaceTool.new()
	wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cornice_st := SurfaceTool.new()
	cornice_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var buttress_xforms: Array[Transform3D] = []
	var buttress_sizes: Array[Vector3] = []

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
				_append_battered_segment(wall_st, r_bot - 1.2, r_top, r_in, y0 + 6.4, h - 6.4, th0, th1)
				for edge in [th0 + 0.015, th1 - 0.015]:
					var jx := sin(edge) * (r_bot - 0.9)
					var jz := cos(edge) * (r_bot - 0.9)
					var jm := MeshInstance3D.new()
					var jb := BoxMesh.new()
					jb.size = Vector3(1.1, 6.8, 1.5)
					jm.mesh = jb
					jm.material_override = int_mat
					jm.position = Vector3(jx, y0 + 3.4, jz)
					jm.rotation.y = edge
					add_child(jm)
					_add_box_col(static_body, jb.size, jm.position, jm.rotation)

				var ax := sin(th_mid) * (r_bot - 0.8)
				var az := cos(th_mid) * (r_bot - 0.8)
				var hm := MeshInstance3D.new()
				var hb := BoxMesh.new()
				hb.size = Vector3(6.8, 1.35, r_bot - r_in + 0.4)
				hm.mesh = hb
				hm.material_override = ext_mat
				hm.position = Vector3(ax, y0 + 6.45, az)
				hm.rotation.y = th_mid
				add_child(hm)
				_add_box_col(static_body, hb.size, hm.position, hm.rotation)
			elif is_doorway:
				_append_battered_segment(wall_st, r_bot - 0.8, r_top, r_in, y0 + 4.8, h - 4.8, th0, th1)
			elif is_window:
				_append_battered_segment(wall_st, r_bot, lerpf(r_bot, r_top, 0.25), r_in, y0, 3.4, th0, th1)
				_append_battered_segment(wall_st, lerpf(r_bot, r_top, 0.65), r_top, r_in, y0 + 8.4, h - 8.4, th0, th1)
			else:
				_append_battered_segment(wall_st, r_bot, r_top, r_in, y0, h, th0, th1)

			var rib_step := 1 if t_idx == 0 else 2
			if i % rib_step == 0 and not is_portal:
				var r_mid := (r_bot + r_top) * 0.5 + 0.55
				var bx := sin(th0) * r_mid
				var bz := cos(th0) * r_mid
				var bw := 2.1 if t_idx == 0 else 1.55
				var bh := h * 0.96
				var bd := 1.9
				var b_rot := Vector3(0.14, th0, 0.0)
				var b_pos := Vector3(bx, y0 + h * 0.48, bz)
				var basis := Basis.from_euler(b_rot).scaled(Vector3(bw, bh, bd))
				buttress_xforms.append(Transform3D(basis, b_pos))
				buttress_sizes.append(Vector3(bw, bh, bd))
				_add_box_col(static_body, Vector3(bw, bh, bd), b_pos, b_rot)

		_append_solid_ring(cornice_st, r_in - 0.1, r_top + 0.65, y0 + h + 0.04, 48, 0.35)

	wall_st.generate_normals()
	var walls_mesh := wall_st.commit()
	var walls_mi := MeshInstance3D.new()
	walls_mi.name = "TowerWalls"
	walls_mi.mesh = walls_mesh
	walls_mi.material_override = ext_mat
	add_child(walls_mi)
	_add_trimesh_collider(static_body, walls_mesh, "TowerWallsCol", true)

	# Instanced buttresses
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	unit_box.material = ext_mat
	var b_mm := MultiMesh.new()
	b_mm.transform_format = MultiMesh.TRANSFORM_3D
	b_mm.mesh = unit_box
	b_mm.instance_count = buttress_xforms.size()
	for i in range(buttress_xforms.size()):
		b_mm.set_instance_transform(i, buttress_xforms[i])
	var b_mmi := MultiMeshInstance3D.new()
	b_mmi.name = "TowerButtresses"
	b_mmi.multimesh = b_mm
	add_child(b_mmi)

	# 2. Jagged twin-peaked summit crown + walkable summit deck
	_build_peak_cluster(static_body, ext_mat, -7.2, 1.5, 91.5, 20.5, 0.3)
	_build_peak_cluster(static_body, ext_mat, 7.8, -1.8, 91.5, 17.5, 1.8)
	_append_solid_ring(cornice_st, 4.2, 15.2, 92.1, 32, 0.4)

	# 3. Continuous Exterior Spiral Ramp (zero Z-fighting: retaining & bridge strictly BELOW deck!)
	var ramp_samples := 360
	var ramp_pts: Array[Vector3] = []
	for i in range(ramp_samples + 1):
		var t := float(i) / float(ramp_samples)
		var rp := BabelMath.get_ramp_point(t)
		ramp_pts.append(Vector3(rp.x, float(rp.y) + 0.14, rp.z))

	var ramp_deck_mesh := _build_solid_ribbon_mesh(ramp_pts, BabelMath.RAMP_WIDTH * 0.5, 0.22)
	var ramp_deck_mi := MeshInstance3D.new()
	ramp_deck_mi.name = "SpiralRampDeck"
	ramp_deck_mi.mesh = ramp_deck_mesh
	ramp_deck_mi.material_override = paver_mat
	add_child(ramp_deck_mi)
	_add_trimesh_collider(static_body, ramp_deck_mesh, "SpiralRampDeckCol", true)

	var parapet_mesh := _build_ramp_wall_mesh(
		ramp_pts, BabelMath.RAMP_WIDTH * 0.5 - 0.34, 1.15, "parapet", 0.72
	)
	var parapet_mi := MeshInstance3D.new()
	parapet_mi.name = "SpiralRampParapet"
	parapet_mi.mesh = parapet_mesh
	parapet_mi.material_override = ext_mat
	add_child(parapet_mi)
	_add_trimesh_collider(static_body, parapet_mesh, "SpiralRampParapetCol", true)

	var skip_portal := func(mid: Vector3, t: float) -> bool:
		var th := atan2(mid.x, mid.z)
		return t < 0.055 and absf(th) < 0.135

	var keep_portal := func(mid: Vector3, t: float) -> bool:
		var th := atan2(mid.x, mid.z)
		return not (t < 0.055 and absf(th) < 0.135)

	# Strictly below deck top (-0.18) and inset inside parapet edges (RAMP_WIDTH - 0.24)
	var retain_mesh := _build_ramp_wall_mesh(
		ramp_pts, -0.10, -0.18, "retain", BabelMath.RAMP_WIDTH - 0.24, skip_portal
	)
	var retain_mi := MeshInstance3D.new()
	retain_mi.name = "SpiralRampRetaining"
	retain_mi.mesh = retain_mesh
	retain_mi.material_override = ext_mat
	add_child(retain_mi)
	_add_trimesh_collider(static_body, retain_mesh, "SpiralRampRetainingCol", true)

	var bridge_mesh := _build_ramp_wall_mesh(
		ramp_pts, -0.10, -0.18, "bridge", BabelMath.RAMP_WIDTH - 0.24, keep_portal
	)
	var bridge_mi := MeshInstance3D.new()
	bridge_mi.name = "SpiralRampPortalBridge"
	bridge_mi.mesh = bridge_mesh
	bridge_mi.material_override = ext_mat
	add_child(bridge_mi)
	_add_trimesh_collider(static_body, bridge_mesh, "SpiralRampBridgeCol", true)

	# Ground approach wedge
	var wedge_pts: Array[Vector3] = [
		Vector3(sin(BabelMath.RAMP_START_THETA + 0.18) * 45.2, 0.05, cos(BabelMath.RAMP_START_THETA + 0.18) * 45.2),
		Vector3(sin(BabelMath.RAMP_START_THETA) * 45.2, 0.16, cos(BabelMath.RAMP_START_THETA) * 45.2),
	]
	var wedge_mesh := _build_solid_ribbon_mesh(wedge_pts, BabelMath.RAMP_WIDTH * 0.52, 0.22)
	var wedge_mi := MeshInstance3D.new()
	wedge_mi.name = "RampWedge"
	wedge_mi.mesh = wedge_mesh
	wedge_mi.material_override = paver_mat
	add_child(wedge_mi)
	_add_trimesh_collider(static_body, wedge_mesh, "RampWedgeCol", true)

	# 4. Grand Atrium & Multi-level Interior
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

	# Central dais
	_add_cylinder_mesh_and_col(static_body, int_mat, 7.2, 7.8, 0.75, Vector3(0.0, 0.4, 0.0))
	_add_cylinder_mesh_and_col(static_body, paver_mat, 4.4, 4.9, 0.85, Vector3(0.0, 1.1, 0.0))
	for m in range(6):
		var r := 1.65 - float(m) * 0.24
		var mini := MeshInstance3D.new()
		var mc := CylinderMesh.new()
		mc.top_radius = r - 0.1
		mc.bottom_radius = r
		mc.height = 0.42
		mc.radial_segments = 16
		mini.mesh = mc
		mini.material_override = ext_mat
		mini.position = Vector3(0.0, 1.7 + float(m) * 0.4, 0.0)
		add_child(mini)

	# 16-pillar colonnade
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

		_add_cylinder_mesh_and_col(static_body, int_mat, 1.18, 1.38, 13.4, Vector3(px, 8.1, pz), 14)

		var cap := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(3.3, 1.3, 3.3)
		cap.mesh = cb
		cap.material_override = ext_mat
		cap.position = Vector3(px, 15.35, pz)
		cap.rotation.y = a
		add_child(cap)

		if i % 2 == 0:
			_add_torch(bronze_mat, Vector3(sin(a) * (col_radius - 2.3), 0.08, cos(a) * (col_radius - 2.3)))

	for side in [-4.2, 4.2]:
		_add_torch(bronze_mat, Vector3(side, 0.05, 44.2))
		_add_torch(bronze_mat, Vector3(side, 0.08, 32.5))

	# Upper interior ring galleries
	var gallery_levels := [
		{"y": 16.05, "inner": 18.8, "outer": 31.0},
		{"y": 30.05, "inner": 16.8, "outer": 26.8},
		{"y": 44.05, "inner": 14.2, "outer": 22.8},
		{"y": 57.05, "inner": 11.8, "outer": 19.0},
		{"y": 69.05, "inner": 9.6, "outer": 15.4},
	]
	for gi in range(gallery_levels.size()):
		var gl: Dictionary = gallery_levels[gi]
		_append_solid_ring(cornice_st, gl.inner, gl.outer, gl.y, 48, 0.35)

		# Inner balustrade torus
		var rail := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = gl.inner + 0.05
		tm.outer_radius = gl.inner + 0.72
		tm.rings = 32
		tm.ring_segments = 6
		rail.mesh = tm
		rail.material_override = int_mat
		rail.position = Vector3(0.0, gl.y + 0.9, 0.0)
		add_child(rail)

		if gi < 3:
			for i in range(12):
				var a := float(i) / 12.0 * TAU
				var cx: float = sin(a) * (float(gl.inner) + 2.0)
				var cz: float = cos(a) * (float(gl.inner) + 2.0)
				_add_cylinder_mesh_and_col(static_body, int_mat, 0.75, 0.88, 13.6, Vector3(cx, gl.y + 6.8, cz), 10)

	cornice_st.generate_normals()
	var cornice_mesh := cornice_st.commit()
	var cornice_mi := MeshInstance3D.new()
	cornice_mi.name = "CornicesAndGalleries"
	cornice_mi.mesh = cornice_mesh
	cornice_mi.material_override = paver_mat
	add_child(cornice_mi)
	_add_trimesh_collider(static_body, cornice_mesh, "CornicesAndGalleriesCol", true)

	# 3 interior curved stone staircases
	_build_curved_staircase(static_body, paver_mat, 0.1, 16.1, 29.8, 0.45, 2.05, 4.0)
	_build_curved_staircase(static_body, paver_mat, 16.1, 30.1, 25.4, 2.35, 3.85, 3.6)
	_build_curved_staircase(static_body, paver_mat, 30.1, 44.1, 21.6, 4.15, 5.55, 3.4)

	# Hoist beams & ropes inside central oculus
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.24, 0.18, 0.12)
	rope_mat.roughness = 0.95
	for i in range(6):
		var by := 22.0 + float(i) * 11.5
		var blen := 36.0 - float(i) * 3.8
		var beam := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(blen, 0.85, 0.85)
		beam.mesh = bb
		beam.material_override = wood_mat
		beam.position = Vector3(0.0, by, 0.0)
		beam.rotation.y = float(i) * 0.95
		add_child(beam)

		var rope := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = 0.08
		rc.bottom_radius = 0.08
		rc.height = by * 0.65
		rc.radial_segments = 6
		rope.mesh = rc
		rope.material_override = rope_mat
		rope.position = Vector3(cos(float(i) * 1.4) * 5.5, by - by * 0.325, sin(float(i) * 1.4) * 5.5)
		add_child(rope)

	# Volumetric sunbeams
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.albedo_color = Color(1.0, 0.84, 0.59, 0.05)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for b in range(3):
		var sm := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 5.5 + float(b) * 2.0
		sc.bottom_radius = 13.5 + float(b) * 3.0
		sc.height = 98.0
		sc.radial_segments = 20
		sm.mesh = sc
		sm.material_override = beam_mat
		sm.position = Vector3(-4.0 + float(b) * 5.0, 44.0, -2.0 + float(b) * 3.0)
		sm.rotation = Vector3(-0.14, 0.0, 0.22)
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sm)

	# 5. Instanced Scaffolding
	_build_scaffolding(wood_mat)

	# 6. Wooden Jib Cranes
	var crane_placements := [
		{"pos": Vector3(-32.2, 30.0, 10.2), "yaw": -1.15, "scale": 1.05},
		{"pos": Vector3(-23.0, 57.0, 6.5), "yaw": -1.45, "scale": 0.95},
		{"pos": Vector3(26.2, 44.0, 11.4), "yaw": 1.18, "scale": 1.0},
		{"pos": Vector3(20.6, 57.0, 10.2), "yaw": 1.05, "scale": 0.92},
		{"pos": Vector3(16.2, 69.0, 8.6), "yaw": 0.92, "scale": 0.85},
		{"pos": Vector3(-14.8, 69.0, 10.8), "yaw": -0.92, "scale": 0.88},
		{"pos": Vector3(10.5, 92.0, 4.0), "yaw": 0.65, "scale": 0.85},
		{"pos": Vector3(-9.5, 92.0, -4.2), "yaw": -2.1, "scale": 0.82},
		{"pos": Vector3(2.0, 81.0, -14.8), "yaw": 3.1, "scale": 0.9},
	]
	for idx in range(crane_placements.size()):
		var cp: Dictionary = crane_placements[idx]
		_add_crane(static_body, wood_mat, ext_mat, rope_mat, cp.pos, cp.yaw, cp.scale, float(idx) * 1.17)


func _build_peak_cluster(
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
		var dist := 2.0 + float(i % 3) * 2.2
		var w := 3.2 + float(i % 4) * 1.1
		var d := 2.8 + float(i % 3) * 1.0
		var h := peak_h * (0.45 + 0.55 * absf(sin(float(i) * 1.7 + seed_off)))
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(w, h, d)
		mi.mesh = bx
		mi.material_override = mat
		mi.position = Vector3(cx + cos(a) * dist, base_y + h * 0.5, cz + sin(a) * dist)
		mi.rotation.y = a
		add_child(mi)
		_add_box_col(body, bx.size, mi.position, mi.rotation)


func _add_cylinder_mesh_and_col(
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
	add_child(mi)
	_add_cyl_col(body, maxf(top_r, bot_r), height, pos)


func _build_curved_staircase(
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

	var deck_mesh := _build_solid_ribbon_mesh(pts, width * 0.5, 0.22)
	var deck_mi := MeshInstance3D.new()
	deck_mi.mesh = deck_mesh
	deck_mi.material_override = mat
	add_child(deck_mi)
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
	add_child(mmi)


func _add_torch(bronze_mat: StandardMaterial3D, pos: Vector3) -> void:
	var g := Node3D.new()
	g.position = pos

	var stand := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.28; sc.bottom_radius = 0.42; sc.height = 1.25; sc.radial_segments = 8
	stand.mesh = sc
	stand.material_override = bronze_mat
	stand.position.y = 0.62
	g.add_child(stand)

	var bowl := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.62; bc.bottom_radius = 0.32; bc.height = 0.38; bc.radial_segments = 10
	bowl.mesh = bc
	bowl.material_override = bronze_mat
	bowl.position.y = 1.35
	g.add_child(bowl)

	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.70, 0.36)
	var flame := MeshInstance3D.new()
	var fc := CylinderMesh.new()
	fc.top_radius = 0.0; fc.bottom_radius = 0.32; fc.height = 0.95; fc.radial_segments = 7
	flame.mesh = fc
	flame.material_override = flame_mat
	flame.position.y = 1.85
	g.add_child(flame)
	_flames.append(flame)
	add_child(g)


func _build_scaffolding(wood_mat: StandardMaterial3D) -> void:
	var specs := [
		{"theta": -0.58, "r": 43.2, "y": 0.0, "levels": 9, "w": 12.5, "d": 3.4},
		{"theta": 0.92, "r": 43.2, "y": 0.0, "levels": 7, "w": 11.5, "d": 3.4},
		{"theta": 0.68, "r": 34.4, "y": 26.0, "levels": 7, "w": 11.0, "d": 3.2},
		{"theta": -0.92, "r": 34.0, "y": 30.0, "levels": 7, "w": 10.0, "d": 3.2},
		{"theta": 0.18, "r": 24.4, "y": 55.0, "levels": 8, "w": 16.0, "d": 3.2},
		{"theta": -0.35, "r": 24.4, "y": 57.0, "levels": 7, "w": 13.0, "d": 3.0},
		{"theta": 0.85, "r": 24.2, "y": 56.0, "levels": 7, "w": 12.0, "d": 3.0},
		{"theta": -1.15, "r": 22.8, "y": 62.0, "levels": 7, "w": 11.0, "d": 2.9},
		{"theta": 2.2, "r": 23.0, "y": 58.0, "levels": 7, "w": 12.0, "d": 3.0},
		{"theta": -2.5, "r": 22.6, "y": 60.0, "levels": 6, "w": 12.0, "d": 3.0},
		{"theta": -0.15, "r": 16.2, "y": 80.0, "levels": 8, "w": 13.5, "d": 3.0},
		{"theta": 0.72, "r": 16.0, "y": 80.0, "levels": 8, "w": 12.0, "d": 2.9},
		{"theta": -1.02, "r": 16.0, "y": 81.0, "levels": 7, "w": 11.0, "d": 2.8},
		{"theta": 1.85, "r": 15.8, "y": 82.0, "levels": 7, "w": 11.0, "d": 2.8},
		{"theta": -2.4, "r": 15.8, "y": 81.0, "levels": 7, "w": 12.0, "d": 2.8},
	]
	var xforms: Array[Transform3D] = []
	for s in specs:
		var th: float = s.theta
		var cx: float = sin(th) * float(s.r)
		var cz: float = cos(th) * float(s.r)
		var y_bot: float = s.y
		var levels: int = s.levels
		var w: float = s.w
		var d: float = s.d
		var level_h := 3.6
		var total_h := float(levels) * level_h
		var cos_y := cos(th)
		var sin_y := sin(th)

		var to_w := func(lx: float, ly: float, lz: float) -> Vector3:
			return Vector3(cx + lx * cos_y + lz * sin_y, y_bot + ly, cz - lx * sin_y + lz * cos_y)

		for i in range(4):
			var lx := -w * 0.5 + (float(i) / 3.0) * w
			for lz in [-d * 0.5, d * 0.5]:
				var b := Basis.from_euler(Vector3(0.0, th, 0.0)).scaled(Vector3(0.22, total_h + 1.2, 0.22))
				xforms.append(Transform3D(b, to_w.call(lx, total_h * 0.5, lz)))

		for l in range(1, levels + 1):
			var ly := float(l) * level_h
			for lz in [-(d * 0.5 + 0.13), (d * 0.5 + 0.13)]:
				var b := Basis.from_euler(Vector3(0.0, th, 0.0)).scaled(Vector3(w + 0.5, 0.18, 0.16))
				xforms.append(Transform3D(b, to_w.call(0.0, ly, lz)))
			for i in range(3):
				var lx := -w * 0.5 + ((float(i) + 0.5) / 3.0) * w
				var z_ang := 0.72 if (i + l) % 2 == 0 else -0.72
				var b := Basis.from_euler(Vector3(0.0, th, z_ang)).scaled(Vector3(w / 3.0 * 1.38, 0.12, 0.10))
				xforms.append(Transform3D(b, to_w.call(lx, ly - level_h * 0.5, d * 0.5 + 0.25)))
			if l % 2 == 0 or l == levels:
				var b := Basis.from_euler(Vector3(0.0, th, 0.0)).scaled(Vector3(w + 0.15, 0.14, d + 0.06))
				xforms.append(Transform3D(b, to_w.call(0.0, ly + 0.16, 0.0)))

	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = wood_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Scaffolding"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _add_crane(
	body: StaticBody3D,
	wood_mat: StandardMaterial3D,
	stone_mat: StandardMaterial3D,
	rope_mat: StandardMaterial3D,
	pos: Vector3,
	yaw: float,
	s: float,
	phase: float
) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	g.scale = Vector3.ONE * s

	var mast := MeshInstance3D.new()
	var mb := BoxMesh.new(); mb.size = Vector3(0.65, 11.5, 0.65)
	mast.mesh = mb
	mast.material_override = wood_mat
	mast.position.y = 5.75
	g.add_child(mast)
	_add_box_col(body, mb.size * s, pos + Vector3(0, 5.75 * s, 0), Vector3(0, yaw, 0))

	var boom := MeshInstance3D.new()
	var bb := BoxMesh.new(); bb.size = Vector3(0.45, 0.55, 14.5)
	boom.mesh = bb
	boom.material_override = wood_mat
	boom.position = Vector3(0.0, 12.2, 4.4)
	boom.rotation.x = -0.58
	g.add_child(boom)

	var pendulum := Node3D.new()
	pendulum.position = Vector3(0.0, 16.0, 10.3)

	var rope := MeshInstance3D.new()
	var rc := CylinderMesh.new(); rc.top_radius = 0.06; rc.bottom_radius = 0.06; rc.height = 12.5; rc.radial_segments = 6
	rope.mesh = rc
	rope.material_override = rope_mat
	rope.position.y = -6.25
	pendulum.add_child(rope)

	var blk := MeshInstance3D.new()
	var bkb := BoxMesh.new(); bkb.size = Vector3(1.7, 1.15, 1.4)
	blk.mesh = bkb
	blk.material_override = stone_mat
	blk.position.y = -12.8
	pendulum.add_child(blk)

	g.add_child(pendulum)
	add_child(g)
	_cranes.append({"node": pendulum, "phase": phase})


func update(elapsed: float) -> void:
	for c in _cranes:
		var node: Node3D = c.node
		node.rotation.z = sin(elapsed * 0.85 + c.phase) * 0.055
		node.rotation.x = cos(elapsed * 0.62 + c.phase) * 0.038
	for i in range(_flames.size()):
		var f: MeshInstance3D = _flames[i]
		var fl := 0.88 + sin(elapsed * 9.5 + float(i) * 2.1) * 0.14 + cos(elapsed * 17.3 + float(i)) * 0.07
		f.scale = Vector3(fl, 0.85 + sin(elapsed * 12.1 + float(i)) * 0.22, fl)
