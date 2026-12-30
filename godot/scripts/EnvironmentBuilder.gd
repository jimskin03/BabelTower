class_name EnvironmentBuilder
extends Node3D

var _clouds: Array = []
var _water_mat: StandardMaterial3D
var _dust: MultiMeshInstance3D
var _dust_high: MultiMeshInstance3D
var _boats: Array = []
var _river_palms: Array = []
var _reeds_root: Node3D


func build(mats: Dictionary) -> void:
	_water_mat = mats.water_mat
	_build_terrain(mats.terrain_mat)
	_build_rocks_and_bushes(mats.terrain_mat)
	_build_rivers(mats)
	_build_summit_clouds(mats.cloud_tex)
	_build_dust()


func _is_market_or_avenue(x: float, z: float) -> bool:
	if absf(x) < 23.0 and z > 50.0 and z < 82.5:
		return true
	if absf(x) < 7.0 and z > 42.0 and z < 96.0:
		return true
	return false


func _add_box_col(parent: StaticBody3D, size: Vector3, pos: Vector3, yaw: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.position = pos
	cs.rotation = Vector3(0.0, yaw, 0.0)
	parent.add_child(cs)


func _add_cyl_col(parent: StaticBody3D, radius: float, height: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = radius
	cy.height = height
	cs.shape = cy
	cs.position = pos
	parent.add_child(cs)


func _build_terrain(terrain_mat: StandardMaterial3D) -> void:
	const SIZE := 900.0
	const GRID := 180
	const STEP := SIZE / float(GRID)
	const HALF := SIZE * 0.5
	const VERTS_PER_SIDE := GRID + 1

	var c_sand := Color(0.79, 0.66, 0.48)
	var c_road := Color(0.66, 0.53, 0.37)
	var c_rock := Color(0.48, 0.38, 0.29)
	var c_mud := Color(0.44, 0.36, 0.27)
	var c_wet := Color(0.32, 0.30, 0.26)
	var c_lush := Color(0.46, 0.49, 0.31)

	var positions := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	positions.resize(VERTS_PER_SIDE * VERTS_PER_SIDE)
	uvs.resize(VERTS_PER_SIDE * VERTS_PER_SIDE)
	colors.resize(VERTS_PER_SIDE * VERTS_PER_SIDE)

	var hm_data := PackedFloat32Array()
	hm_data.resize(VERTS_PER_SIDE * VERTS_PER_SIDE)

	for iz in range(VERTS_PER_SIDE):
		var z := -HALF + float(iz) * STEP
		for ix in range(VERTS_PER_SIDE):
			var x := -HALF + float(ix) * STEP
			var y := BabelMath.get_terrain_height(x, z)
			var idx := iz * VERTS_PER_SIDE + ix
			positions[idx] = Vector3(x, y, z)
			uvs[idx] = Vector2(float(ix) / float(GRID), float(iz) / float(GRID))
			hm_data[idx] = y / STEP

			var road := BabelMath.is_road_area(x, z)
			var col := c_sand
			var rock_factor := BabelMath.smoothstep_val(3.5, 13.0, y)
			col = col.lerp(c_rock, rock_factor * 0.65)
			var patch := BabelMath.fbm(x * 0.035, z * 0.035, 3)
			col = col.lerp(c_mud, maxf(0.0, (0.42 - patch) * 1.1))
			# Subtle fertile greening right along the damp riverbanks
			if y < 0.05 and y > -0.85 and absf(x) > 105.0:
				var lush_t := (1.0 - absf(y + 0.35) / 0.55)
				col = col.lerp(c_lush, clampf(lush_t * 0.45, 0.0, 0.45))
			col = col.lerp(c_road, road * 0.72)
			if y < -0.4:
				col = col.lerp(c_wet, BabelMath.smoothstep_val(-0.4, -1.8, y))
			colors[idx] = col

	indices.resize(GRID * GRID * 6)
	var ptr := 0
	for iz in range(GRID):
		for ix in range(GRID):
			var i00 := iz * VERTS_PER_SIDE + ix
			var i10 := i00 + 1
			var i01 := i00 + VERTS_PER_SIDE
			var i11 := i01 + 1
			# CW winding from +Y so normals point upward
			indices[ptr] = i00
			indices[ptr + 1] = i10
			indices[ptr + 2] = i01
			indices[ptr + 3] = i10
			indices[ptr + 4] = i11
			indices[ptr + 5] = i01
			ptr += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var st := SurfaceTool.new()
	var tmp_mesh := ArrayMesh.new()
	tmp_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	st.create_from(tmp_mesh, 0)
	st.generate_normals()
	var final_mesh := st.commit()

	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = final_mesh
	mi.material_override = terrain_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	# Uniformly scaled HeightMapShape3D for fast, exact terrain collision physics
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = VERTS_PER_SIDE
	hm.map_depth = VERTS_PER_SIDE
	hm.map_data = hm_data
	cs.shape = hm
	cs.scale = Vector3(STEP, STEP, STEP)
	body.add_child(cs)
	add_child(body)


func _build_rocks_and_bushes(terrain_mat: StandardMaterial3D) -> void:
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color.WHITE
	rock_mat.vertex_color_use_as_albedo = true
	rock_mat.normal_enabled = terrain_mat.normal_enabled
	rock_mat.normal_texture = terrain_mat.normal_texture
	rock_mat.normal_scale = 0.72
	rock_mat.roughness = 0.94
	rock_mat.metallic_specular = 0.14
	rock_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 1.9
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 5
	rock_mesh.material = rock_mat

	var rock_palette := [
		Color(0.56, 0.44, 0.31),
		Color(0.49, 0.38, 0.27),
		Color(0.62, 0.49, 0.35),
		Color(0.44, 0.35, 0.26),
	]

	var rock_count := 78
	var rock_transforms: Array = []
	var rock_colors: Array = []
	var body := StaticBody3D.new()
	body.name = "OverlookBoulders"
	body.collision_layer = 1
	body.collision_mask = 0

	var rng := RandomNumberGenerator.new()
	rng.seed = 4401

	for i in range(rock_count):
		var rx: float
		var rz: float
		if i < 48:
			var a := fmod(float(i) * 2.3999, TAU)
			var d := 8.0 + (float(i) / 48.0) * 46.0
			rx = 56.0 + cos(a) * d * 0.9
			rz = 114.0 + sin(a) * d * 0.7
		else:
			var a := fmod(float(i) * 2.6179, TAU)
			var d := 76.0 + rng.randf_range(0.0, 95.0)
			rx = cos(a) * d
			rz = sin(a) * d
		if _is_market_or_avenue(rx, rz):
			continue
		var ry := BabelMath.get_terrain_height(rx, rz)
		var sx := 0.85 + float(i % 5) * 0.55 + rng.randf_range(-0.15, 0.25)
		var sy := 0.42 + float(i % 3) * 0.32 + rng.randf_range(-0.06, 0.14)
		var sz := 0.75 + float(i % 4) * 0.48 + rng.randf_range(-0.15, 0.22)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.22, 0.22), float(i) * 1.3, rng.randf_range(-0.22, 0.22)))
		basis = basis.scaled_local(Vector3(sx, sy, sz))
		rock_transforms.append(Transform3D(basis, Vector3(rx, ry + sy * 0.12 - 0.12, rz)))
		rock_colors.append(rock_palette[i % rock_palette.size()])

		if i < 48:
			var cs := CollisionShape3D.new()
			var sp := SphereShape3D.new()
			sp.radius = maxf(sx, sz) * 0.76
			cs.shape = sp
			cs.position = Vector3(rx, ry + sy * 0.24, rz)
			body.add_child(cs)

	var rock_mm := MultiMesh.new()
	rock_mm.transform_format = MultiMesh.TRANSFORM_3D
	rock_mm.use_colors = true
	rock_mm.mesh = rock_mesh
	rock_mm.instance_count = rock_transforms.size()
	for i in range(rock_transforms.size()):
		rock_mm.set_instance_transform(i, rock_transforms[i])
		rock_mm.set_instance_color(i, rock_colors[i])

	var rock_mmi := MultiMeshInstance3D.new()
	rock_mmi.name = "OverlookBouldersMesh"
	rock_mmi.multimesh = rock_mm
	add_child(rock_mmi)
	add_child(body)

	# Scrub bushes with subtle dry-olive variation grounded into sand
	var bush_mat := StandardMaterial3D.new()
	bush_mat.albedo_color = Color.WHITE
	bush_mat.vertex_color_use_as_albedo = true
	bush_mat.roughness = 0.96
	bush_mat.metallic_specular = 0.08
	bush_mat.cull_mode = BaseMaterial3D.CULL_BACK
	var bush_mesh := SphereMesh.new()
	bush_mesh.radius = 0.9
	bush_mesh.height = 1.5
	bush_mesh.radial_segments = 7
	bush_mesh.rings = 4
	bush_mesh.material = bush_mat

	var bush_palette := [
		Color(0.35, 0.34, 0.20),
		Color(0.41, 0.37, 0.21),
		Color(0.28, 0.30, 0.18),
		Color(0.45, 0.38, 0.24),
	]

	var bush_transforms: Array = []
	var bush_colors: Array = []
	for i in range(42):
		var bx: float
		var bz: float
		if i < 24:
			bx = 42.0 + fmod(float(i) * 19.3, 52.0)
			bz = 92.0 + fmod(float(i) * 27.1, 44.0)
		else:
			var a := fmod(float(i) * 2.15, TAU)
			var d := 68.0 + rng.randf_range(0.0, 72.0)
			bx = cos(a) * d
			bz = sin(a) * d
		if _is_market_or_avenue(bx, bz):
			continue
		var by := BabelMath.get_terrain_height(bx, bz)
		var s := 0.6 + float(i % 4) * 0.32 + rng.randf_range(-0.1, 0.18)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), float(i) * 1.1, rng.randf_range(-0.1, 0.1))).scaled_local(Vector3(s * 1.18, s * 0.72, s * 1.05))
		bush_transforms.append(Transform3D(b, Vector3(bx, by + s * 0.24, bz)))
		bush_colors.append(bush_palette[i % bush_palette.size()])

	var bush_mm := MultiMesh.new()
	bush_mm.transform_format = MultiMesh.TRANSFORM_3D
	bush_mm.use_colors = true
	bush_mm.mesh = bush_mesh
	bush_mm.instance_count = bush_transforms.size()
	for i in range(bush_transforms.size()):
		bush_mm.set_instance_transform(i, bush_transforms[i])
		bush_mm.set_instance_color(i, bush_colors[i])

	var bush_mmi := MultiMeshInstance3D.new()
	bush_mmi.name = "ScrubBushes"
	bush_mmi.multimesh = bush_mm
	add_child(bush_mmi)


func _build_river_ribbon(pts: Array, width: float, mat: StandardMaterial3D) -> Curve3D:
	var curve := Curve3D.new()
	for p in pts:
		curve.add_point(p)

	var segs := 64
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var left_pts: Array[Vector3] = []
	var right_pts: Array[Vector3] = []
	var length := curve.get_baked_length()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var p := curve.sample_baked(t * length)
		var p_next := curve.sample_baked(minf(length, (t + 0.01) * length))
		var tan := (p_next - p)
		tan.y = 0.0
		if tan.length_squared() < 0.0001:
			tan = Vector3(1, 0, 0)
		tan = tan.normalized()
		var perp := Vector3(-tan.z, 0.0, tan.x)
		var w := width * (0.85 + sin(t * PI * 3.0) * 0.22)
		left_pts.append(p - perp * (w * 0.5))
		right_pts.append(p + perp * (w * 0.5))

	for i in range(segs):
		var t0 := float(i) / float(segs) * 8.0
		var t1 := float(i + 1) / float(segs) * 8.0
		var l0 := left_pts[i]
		var r0 := right_pts[i]
		var l1 := left_pts[i + 1]
		var r1 := right_pts[i + 1]
		# CW winding facing +Y
		st.set_uv(Vector2(0, t0)); st.add_vertex(l0)
		st.set_uv(Vector2(0, t1)); st.add_vertex(l1)
		st.set_uv(Vector2(1, t0)); st.add_vertex(r0)

		st.set_uv(Vector2(1, t0)); st.add_vertex(r0)
		st.set_uv(Vector2(0, t1)); st.add_vertex(l1)
		st.set_uv(Vector2(1, t1)); st.add_vertex(r1)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return curve


func _sample_river(curve: Curve3D, width: float, t: float) -> Dictionary:
	var length := curve.get_baked_length()
	var p := curve.sample_baked(clampf(t, 0.0, 1.0) * length)
	var p_next := curve.sample_baked(minf(length, clampf(t + 0.01, 0.0, 1.0) * length))
	var tan := p_next - p
	tan.y = 0.0
	if tan.length_squared() < 0.0001:
		tan = Vector3(1, 0, 0)
	tan = tan.normalized()
	var perp := Vector3(-tan.z, 0.0, tan.x)
	var w := width * (0.85 + sin(t * PI * 3.0) * 0.22)
	return {"pos": p, "tan": tan, "perp": perp, "half_w": w * 0.5}


func _build_rivers(mats: Dictionary) -> void:
	var left_pts := [
		Vector3(-340.0, -0.55, -110.0),
		Vector3(-245.0, -0.55, -18.0),
		Vector3(-185.0, -0.55, -52.0),
		Vector3(-142.0, -0.55, -8.0),
		Vector3(-116.0, -0.55, -62.0),
		Vector3(-165.0, -0.55, -140.0),
		Vector3(-240.0, -0.55, -210.0),
	]
	var left_curve := _build_river_ribbon(left_pts, 28.0, mats.water_mat)

	var right_pts := [
		Vector3(114.0, -0.55, -72.0),
		Vector3(152.0, -0.55, -4.0),
		Vector3(212.0, -0.55, -36.0),
		Vector3(276.0, -0.55, 8.0),
		Vector3(345.0, -0.55, -52.0),
		Vector3(410.0, -0.55, -140.0),
	]
	var right_curve := _build_river_ribbon(right_pts, 30.0, mats.water_mat)

	_build_riverbank_life(left_curve, 28.0, right_curve, 30.0, mats)


func _build_riverbank_life(left_curve: Curve3D, left_w: float, right_curve: Curve3D, right_w: float, mats: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "RiverbankLife"
	add_child(root)

	var body := StaticBody3D.new()
	body.name = "RiverbankStaticBody"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)

	var wood_mat: StandardMaterial3D = mats.wood_mat
	var paver_mat: StandardMaterial3D = mats.paver_mat
	var bronze_mat: StandardMaterial3D = mats.bronze_mat

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.70, 0.57, 0.42)
	stone_mat.albedo_texture = paver_mat.albedo_texture
	stone_mat.normal_enabled = paver_mat.normal_enabled
	stone_mat.normal_texture = paver_mat.normal_texture
	stone_mat.normal_scale = 0.58
	stone_mat.roughness = 0.91
	stone_mat.metallic_specular = 0.14
	stone_mat.uv1_triplanar = true
	stone_mat.uv1_scale = Vector3(0.22, 0.22, 0.22)
	stone_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var reed_stalk_mat := StandardMaterial3D.new()
	reed_stalk_mat.albedo_color = Color(0.27, 0.40, 0.18)
	reed_stalk_mat.roughness = 0.90
	reed_stalk_mat.metallic_specular = 0.08
	reed_stalk_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var reed_plume_mat := StandardMaterial3D.new()
	reed_plume_mat.albedo_color = Color(0.58, 0.46, 0.24)
	reed_plume_mat.roughness = 0.95
	reed_plume_mat.metallic_specular = 0.07
	reed_plume_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var bitumen_mat := StandardMaterial3D.new()
	bitumen_mat.albedo_color = Color(0.14, 0.12, 0.10)
	bitumen_mat.roughness = 0.84
	bitumen_mat.metallic_specular = 0.18
	bitumen_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var boat_reed_mat := StandardMaterial3D.new()
	boat_reed_mat.albedo_color = Color(0.66, 0.52, 0.29)
	boat_reed_mat.roughness = 0.95
	boat_reed_mat.metallic_specular = 0.08
	boat_reed_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.72, 0.30)

	var palm_bark := StandardMaterial3D.new()
	palm_bark.albedo_color = Color(0.42, 0.31, 0.20)
	palm_bark.albedo_texture = wood_mat.albedo_texture
	palm_bark.normal_enabled = wood_mat.normal_enabled
	palm_bark.normal_texture = wood_mat.normal_texture
	palm_bark.normal_scale = 0.78
	palm_bark.roughness = 0.95
	palm_bark.uv1_triplanar = true
	palm_bark.uv1_scale = Vector3(0.45, 0.65, 0.45)
	palm_bark.cull_mode = BaseMaterial3D.CULL_BACK

	var frond_a := StandardMaterial3D.new(); frond_a.albedo_color = Color(0.24, 0.40, 0.18); frond_a.roughness = 0.86; frond_a.metallic_specular = 0.10; frond_a.cull_mode = BaseMaterial3D.CULL_DISABLED
	var frond_b := StandardMaterial3D.new(); frond_b.albedo_color = Color(0.30, 0.46, 0.21); frond_b.roughness = 0.85; frond_b.metallic_specular = 0.10; frond_b.cull_mode = BaseMaterial3D.CULL_DISABLED
	var frond_c := StandardMaterial3D.new(); frond_c.albedo_color = Color(0.38, 0.44, 0.20); frond_c.roughness = 0.88; frond_c.metallic_specular = 0.09; frond_c.cull_mode = BaseMaterial3D.CULL_DISABLED
	var date_mat := StandardMaterial3D.new(); date_mat.albedo_color = Color(0.44, 0.24, 0.10); date_mat.roughness = 0.72; date_mat.cull_mode = BaseMaterial3D.CULL_BACK
	var frond_mats := [frond_a, frond_b, frond_c]

	# 1. Stepped warm stone embankments on city-facing river bends
	var rivers := [
		{"curve": left_curve, "w": left_w, "emb_ts": [0.46, 0.50, 0.54, 0.58, 0.62], "dock_ts": [0.50, 0.62], "bank_sign": 1.0, "palm_ts": [0.22, 0.30, 0.38, 0.44, 0.56, 0.68, 0.74, 0.80, 0.86]},
		{"curve": right_curve, "w": right_w, "emb_ts": [0.16, 0.20, 0.24, 0.28, 0.32], "dock_ts": [0.20, 0.32], "bank_sign": -1.0, "palm_ts": [0.08, 0.14, 0.26, 0.36, 0.42, 0.50, 0.58, 0.66, 0.76]},
	]

	var stalk_list: Array = []
	var plume_list: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7731

	for ri in range(rivers.size()):
		var rv: Dictionary = rivers[ri]
		var curve: Curve3D = rv.curve
		var rw: float = float(rv.w)
		var b_sgn: float = float(rv.bank_sign)

		# Stepped stone embankment blocks along the city-facing quay
		for et in rv.emb_ts:
			var s := _sample_river(curve, rw, float(et))
			var dir_out: Vector3 = s.perp * b_sgn
			var yaw := atan2((s.tan as Vector3).x, (s.tan as Vector3).z)
			var bank_pos: Vector3 = (s.pos as Vector3) + dir_out * (float(s.half_w) * 0.92)
			# Lower wet step & upper promenade step
			for step_i in range(2):
				var step_pos := bank_pos + dir_out * (float(step_i) * 1.45)
				var top_y := -0.15 + float(step_i) * 0.55
				var blk := MeshInstance3D.new()
				var bbm := BoxMesh.new(); bbm.size = Vector3(1.85, 1.35, 8.8)
				blk.mesh = bbm; blk.material_override = stone_mat
				blk.position = Vector3(step_pos.x, top_y - 0.675, step_pos.z)
				blk.rotation.y = yaw
				root.add_child(blk)
				_add_box_col(body, bbm.size, blk.position, yaw)

		# 2 weathered wooden river jetties/docks per river + moored crescent boats beside each!
		for di in range(rv.dock_ts.size()):
			var dt := float(rv.dock_ts[di])
			var s := _sample_river(curve, rw, dt)
			var dir_out: Vector3 = s.perp * b_sgn
			var dir_in: Vector3 = -dir_out # Points out into the river
			var dock_yaw := atan2(dir_in.x, dir_in.z)
			var bank_edge: Vector3 = (s.pos as Vector3) + dir_out * (float(s.half_w) * 0.88)
			var deck_center := bank_edge + dir_in * 4.4
			deck_center.y = -0.05

			_build_wooden_jetty(root, body, deck_center, dock_yaw, wood_mat, bronze_mat, glow_mat, boat_reed_mat)

			# Moored traditional Mesopotamian reed/wooden river boat floating right next to jetty
			var boat_pos: Vector3 = deck_center + dir_in * 2.2 + (s.tan as Vector3) * (3.2 if di % 2 == 0 else -3.2)
			boat_pos.y = -0.46
			var boat_yaw := atan2((s.tan as Vector3).x, (s.tan as Vector3).z)
			_build_reed_boat(root, body, boat_pos, boat_yaw, bitumen_mat, boat_reed_mat, wood_mat, float(ri * 2 + di) * 1.4)

		# Extra floating boat mid-river for living silhouette
		var mid_s := _sample_river(curve, rw, 0.36 if ri == 0 else 0.46)
		var mid_pos: Vector3 = mid_s.pos
		mid_pos.y = -0.46
		var mid_yaw := atan2((mid_s.tan as Vector3).x, (mid_s.tan as Vector3).z) + 0.18
		_build_reed_boat(root, body, mid_pos, mid_yaw, bitumen_mat, boat_reed_mat, wood_mat, 4.2 + float(ri) * 1.7)

		# Riverbank sculpted Date Palm groves (using shared SettlementBuilder.add_date_palm)
		for pi in range(rv.palm_ts.size()):
			var pt := float(rv.palm_ts[pi])
			var s := _sample_river(curve, rw, pt)
			var side_sgn := b_sgn if pi % 3 != 0 else -b_sgn
			var p_pos: Vector3 = (s.pos as Vector3) + (s.perp as Vector3) * side_sgn * (float(s.half_w) * 1.05 + rng.randf_range(2.2, 7.8))
			var py := BabelMath.get_terrain_height(p_pos.x, p_pos.z)
			if py < -0.35:
				py = -0.15
			var h := 7.8 + float(pi % 4) * 1.5
			var lean_a := atan2(-side_sgn * (s.perp as Vector3).x, -side_sgn * (s.perp as Vector3).z) + rng.randf_range(-0.4, 0.4)
			var crown := SettlementBuilder.add_date_palm(root, body, Vector3(p_pos.x, py, p_pos.z), h, lean_a, 1.0 + rng.randf_range(0.0, 0.7), palm_bark, frond_mats, date_mat, ri * 20 + pi)
			_river_palms.append({"node": crown, "phase": float(ri * 10 + pi) * 0.91})

		# Lush reed & papyrus clusters along both wet shorelines (avoiding dock decks)
		for ci in range(46):
			var ct := 0.06 + float(ci) / 46.0 * 0.88
			var skip_dock := false
			for dt in rv.dock_ts:
				if absf(ct - float(dt)) < 0.035:
					skip_dock = true
					break
			if skip_dock:
				continue
			var s := _sample_river(curve, rw, ct)
			var side_sgn := 1.0 if ci % 2 == 0 else -1.0
			var base_p: Vector3 = (s.pos as Vector3) + (s.perp as Vector3) * side_sgn * (float(s.half_w) * rng.randf_range(0.76, 1.02))
			var by := BabelMath.get_terrain_height(base_p.x, base_p.z)
			var root_y := clampf(by, -0.78, -0.15)
			var stalks := 4 + (ci % 3)
			for si in range(stalks):
				var ox := rng.randf_range(-1.1, 1.1)
				var oz := rng.randf_range(-1.1, 1.1)
				var sh := rng.randf_range(1.65, 3.15)
				var tilt_x := rng.randf_range(-0.18, 0.18)
				var tilt_z := rng.randf_range(-0.18, 0.18)
				var b := Basis.from_euler(Vector3(tilt_x, rng.randf_range(0.0, TAU), tilt_z))
				var s_pos := Vector3(base_p.x + ox, root_y + sh * 0.44, base_p.z + oz)
				stalk_list.append(Transform3D(b.scaled_local(Vector3(0.08, sh, 0.08)), s_pos))
				# Plume tip on taller stalks
				if si % 2 == 0:
					var tip_pos := s_pos + b * Vector3(0.0, sh * 0.52, 0.0)
					plume_list.append(Transform3D(b.scaled_local(Vector3(0.16, 0.42, 0.16)), tip_pos))

	# Batch all river reeds into two fast MultiMeshes
	_reeds_root = Node3D.new()
	_reeds_root.name = "RiverReeds"
	root.add_child(_reeds_root)

	var stalk_mesh := CylinderMesh.new(); stalk_mesh.top_radius = 0.35; stalk_mesh.bottom_radius = 0.55; stalk_mesh.height = 1.0; stalk_mesh.radial_segments = 5; stalk_mesh.material = reed_stalk_mat
	var smm := MultiMesh.new(); smm.transform_format = MultiMesh.TRANSFORM_3D; smm.mesh = stalk_mesh; smm.instance_count = stalk_list.size()
	for i in range(stalk_list.size()):
		smm.set_instance_transform(i, stalk_list[i])
	var smmi := MultiMeshInstance3D.new(); smmi.multimesh = smm; smmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reeds_root.add_child(smmi)

	var plume_mesh := SphereMesh.new(); plume_mesh.radius = 0.5; plume_mesh.height = 1.0; plume_mesh.radial_segments = 5; plume_mesh.rings = 3; plume_mesh.material = reed_plume_mat
	var pmm := MultiMesh.new(); pmm.transform_format = MultiMesh.TRANSFORM_3D; pmm.mesh = plume_mesh; pmm.instance_count = plume_list.size()
	for i in range(plume_list.size()):
		pmm.set_instance_transform(i, plume_list[i])
	var pmmi := MultiMeshInstance3D.new(); pmmi.multimesh = pmm; pmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reeds_root.add_child(pmmi)


func _build_wooden_jetty(parent: Node3D, body: StaticBody3D, pos: Vector3, yaw: float, wood_mat: StandardMaterial3D, bronze_mat: StandardMaterial3D, glow_mat: StandardMaterial3D, reed_mat: StandardMaterial3D) -> void:
	var g := Node3D.new()
	g.name = "WoodenRiverJetty"
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)

	# Walkable solid timber plank deck (3.4m wide x 9.6m long extending out over river)
	var deck_size := Vector3(3.4, 0.24, 9.6)
	var deck := MeshInstance3D.new()
	var dbm := BoxMesh.new(); dbm.size = deck_size
	deck.mesh = dbm; deck.material_override = wood_mat
	g.add_child(deck)
	_add_box_col(body, deck_size, pos, yaw)

	# Driven riverbed pilings & mooring bollards
	for sx in [-1.52, 1.52]:
		for sz in [-4.0, -1.3, 1.4, 4.1]:
			var pil := MeshInstance3D.new()
			var pcm := CylinderMesh.new(); pcm.top_radius = 0.14; pcm.bottom_radius = 0.16; pcm.height = 3.2; pcm.radial_segments = 7
			pil.mesh = pcm; pil.material_override = wood_mat
			pil.position = Vector3(sx, -0.55, sz)
			g.add_child(pil)
			var wp := pos + Vector3(sx, -0.55, sz).rotated(Vector3.UP, yaw)
			_add_cyl_col(body, 0.17, 3.2, wp)

	# Dock lantern post on riverward tip
	var lp := MeshInstance3D.new()
	var lpm := CylinderMesh.new(); lpm.top_radius = 0.08; lpm.bottom_radius = 0.10; lpm.height = 2.6; lpm.radial_segments = 6
	lp.mesh = lpm; lp.material_override = wood_mat
	lp.position = Vector3(1.48, 1.35, 4.4)
	g.add_child(lp)
	var lb := MeshInstance3D.new()
	var lbm := CylinderMesh.new(); lbm.top_radius = 0.12; lbm.bottom_radius = 0.14; lbm.height = 0.30; lbm.radial_segments = 6
	lb.mesh = lbm; lb.material_override = glow_mat
	lb.position = Vector3(1.48, 2.75, 4.4)
	g.add_child(lb)
	var lc := MeshInstance3D.new()
	var lcm := CylinderMesh.new(); lcm.top_radius = 0.02; lcm.bottom_radius = 0.18; lcm.height = 0.14; lcm.radial_segments = 6
	lc.mesh = lcm; lc.material_override = bronze_mat
	lc.position = Vector3(1.48, 2.95, 4.4)
	g.add_child(lc)

	# Dockside supply crate & reed basket
	var crate := MeshInstance3D.new()
	var cbm := BoxMesh.new(); cbm.size = Vector3(0.82, 0.72, 0.82)
	crate.mesh = cbm; crate.material_override = wood_mat
	crate.position = Vector3(-0.92, 0.48, -1.8)
	g.add_child(crate)
	var cwp := pos + Vector3(-0.92, 0.48, -1.8).rotated(Vector3.UP, yaw)
	_add_box_col(body, cbm.size, cwp, yaw)

	var basket := MeshInstance3D.new()
	var bcm := CylinderMesh.new(); bcm.top_radius = 0.34; bcm.bottom_radius = 0.26; bcm.height = 0.56; bcm.radial_segments = 9
	basket.mesh = bcm; basket.material_override = reed_mat
	basket.position = Vector3(-1.02, 0.40, -0.7)
	g.add_child(basket)


func _build_reed_boat(parent: Node3D, body: StaticBody3D, pos: Vector3, yaw: float, bitumen_mat: StandardMaterial3D, reed_mat: StandardMaterial3D, wood_mat: StandardMaterial3D, phase: float) -> void:
	var g := Node3D.new()
	g.name = "MesopotamianRiverBoat"
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)

	# Dark bitumen-sealed lower hull
	var hull := MeshInstance3D.new()
	var hbm := BoxMesh.new(); hbm.size = Vector3(1.45, 0.52, 4.2)
	hull.mesh = hbm; hull.material_override = bitumen_mat
	hull.position.y = 0.14
	g.add_child(hull)

	# Woven reed gunwales along both sides
	var side_m := BoxMesh.new(); side_m.size = Vector3(0.24, 0.42, 4.0)
	for sx in [-0.72, 0.72]:
		var side := MeshInstance3D.new()
		side.mesh = side_m; side.material_override = reed_mat
		side.position = Vector3(sx, 0.46, 0.0)
		g.add_child(side)

	# Curved upturned reed prow & stern horns (classic Mesopotamian silhouette)
	for sz in [-1.0, 1.0]:
		var prow := MeshInstance3D.new()
		var pm := CylinderMesh.new(); pm.top_radius = 0.14; pm.bottom_radius = 0.52; pm.height = 1.65; pm.radial_segments = 8
		prow.mesh = pm; prow.material_override = reed_mat
		prow.position = Vector3(0.0, 0.62, sz * 2.38)
		prow.rotation.x = sz * 0.72
		g.add_child(prow)

	# Cross-thwart seats & stowed wooden oar
	var seat_m := BoxMesh.new(); seat_m.size = Vector3(1.38, 0.10, 0.34)
	for tz in [-0.95, 0.0, 0.95]:
		var seat := MeshInstance3D.new()
		seat.mesh = seat_m; seat.material_override = wood_mat
		seat.position = Vector3(0.0, 0.46, tz)
		g.add_child(seat)

	var oar := MeshInstance3D.new()
	var om := CylinderMesh.new(); om.top_radius = 0.04; om.bottom_radius = 0.04; om.height = 3.2; om.radial_segments = 6
	oar.mesh = om; oar.material_override = wood_mat
	oar.position = Vector3(0.32, 0.58, 0.1)
	oar.rotation.x = PI * 0.5
	g.add_child(oar)

	_add_box_col(body, Vector3(1.65, 0.68, 5.2), pos + Vector3(0.0, 0.25, 0.0), yaw)
	_boats.append({"node": g, "base_y": pos.y, "phase": phase})


func _build_summit_clouds(cloud_tex: Texture2D) -> void:
	var configs := [
		{"x": -26.0, "y": 80.0, "z": 18.0, "s": 46.0, "op": 0.50, "col": Color(0.72, 0.75, 0.82)},
		{"x": -18.0, "y": 88.0, "z": 12.0, "s": 48.0, "op": 0.56, "col": Color(0.84, 0.83, 0.84)},
		{"x": -30.0, "y": 73.0, "z": 8.0,  "s": 42.0, "op": 0.44, "col": Color(0.62, 0.66, 0.74)},
		{"x": -12.0, "y": 95.0, "z": 6.0,  "s": 40.0, "op": 0.38, "col": Color(0.90, 0.86, 0.82)},
		{"x": 20.0,  "y": 88.0, "z": 10.0, "s": 36.0, "op": 0.42, "col": Color(0.98, 0.86, 0.68)},
		{"x": -20.0, "y": 96.0, "z": -10.0,"s": 46.0, "op": 0.48, "col": Color(0.78, 0.79, 0.83)},
		{"x": 14.0,  "y": 101.0,"z": -14.0,"s": 42.0, "op": 0.42, "col": Color(0.98, 0.87, 0.70)},
		{"x": -32.0, "y": 84.0, "z": -12.0,"s": 46.0, "op": 0.46, "col": Color(0.62, 0.65, 0.72)},
		{"x": 24.0,  "y": 94.0, "z": -2.0, "s": 36.0, "op": 0.36, "col": Color(0.98, 0.85, 0.66)},
		{"x": -24.0, "y": 69.0, "z": 24.0, "s": 34.0, "op": 0.32, "col": Color(0.70, 0.72, 0.78)},
		{"x": 16.0,  "y": 76.0, "z": -18.0,"s": 40.0, "op": 0.38, "col": Color(0.95, 0.84, 0.67)},
		{"x": -14.0, "y": 106.0,"z": 0.0,  "s": 38.0, "op": 0.38, "col": Color(0.88, 0.85, 0.82)},
		{"x": -180.0, "y": 54.0, "z": -160.0, "s": 96.0, "op": 0.32, "col": Color(0.64, 0.66, 0.74)},
		{"x": -120.0, "y": 62.0, "z": -220.0, "s": 110.0,"op": 0.30, "col": Color(0.72, 0.70, 0.74)},
		{"x": -40.0,  "y": 66.0, "z": -250.0, "s": 105.0,"op": 0.28, "col": Color(0.86, 0.76, 0.66)},
		{"x": 85.0,   "y": 60.0, "z": -235.0, "s": 108.0,"op": 0.32, "col": Color(0.98, 0.80, 0.56)},
		{"x": 185.0,  "y": 56.0, "z": -175.0, "s": 102.0,"op": 0.34, "col": Color(0.98, 0.78, 0.54)},
		{"x": 220.0,  "y": 64.0, "z": -60.0,  "s": 94.0, "op": 0.26, "col": Color(0.96, 0.82, 0.60)},
		{"x": -225.0, "y": 60.0, "z": -35.0,  "s": 92.0, "op": 0.28, "col": Color(0.60, 0.64, 0.72)},
	]

	for i in range(configs.size()):
		var cfg: Dictionary = configs[i]
		var sp := Sprite3D.new()
		sp.texture = cloud_tex
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.transparent = true
		sp.no_depth_test = false
		var c: Color = cfg.col
		c.a = cfg.op
		sp.modulate = c
		sp.pixel_size = cfg.s / 100.0
		sp.position = Vector3(cfg.x, cfg.y, cfg.z)
		add_child(sp)
		var is_horizon := i >= 12
		_clouds.append({
			"node": sp,
			"base_x": cfg.x,
			"base_y": cfg.y,
			"base_z": cfg.z,
			"amp_x": 10.5 if is_horizon else 4.4,
			"amp_y": 1.6 if is_horizon else 1.0,
			"speed": (0.055 if is_horizon else 0.13) + float(i % 5) * 0.025,
			"phase": float(i) * 1.37,
		})


func _build_dust() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2101

	var count := 360
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.20, 0.20, 0.20)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.84, 0.56, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in range(count):
		var pos := Vector3(rng.randf_range(-95.0, 95.0), rng.randf_range(1.5, 78.0), rng.randf_range(-95.0, 95.0))
		var sc := rng.randf_range(0.65, 1.35)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc, sc)), pos))

	_dust = MultiMeshInstance3D.new()
	_dust.name = "AtmosphericDust"
	_dust.multimesh = mm
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust)

	var hi_count := 160
	var hi_mesh := BoxMesh.new()
	hi_mesh.size = Vector3(0.28, 0.28, 0.28)
	var hi_mat := StandardMaterial3D.new()
	hi_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hi_mat.albedo_color = Color(0.98, 0.86, 0.66, 0.28)
	hi_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hi_mesh.material = hi_mat

	var hi_mm := MultiMesh.new()
	hi_mm.transform_format = MultiMesh.TRANSFORM_3D
	hi_mm.mesh = hi_mesh
	hi_mm.instance_count = hi_count
	for i in range(hi_count):
		var pos := Vector3(rng.randf_range(-130.0, 130.0), rng.randf_range(38.0, 118.0), rng.randf_range(-130.0, 130.0))
		hi_mm.set_instance_transform(i, Transform3D(Basis(), pos))

	_dust_high = MultiMeshInstance3D.new()
	_dust_high.name = "HighWindDust"
	_dust_high.multimesh = hi_mm
	_dust_high.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust_high)


func update(elapsed: float) -> void:
	for c in _clouds:
		var node: Sprite3D = c.node
		node.position.x = c.base_x + sin(elapsed * c.speed + c.phase) * c.amp_x
		node.position.y = c.base_y + cos(elapsed * c.speed * 0.7 + c.phase) * c.amp_y
	if _water_mat:
		_water_mat.roughness = 0.16 + sin(elapsed * 0.9) * 0.03
		_water_mat.uv1_offset = Vector3(elapsed * 0.024, elapsed * 0.055, 0.0)
	if _dust:
		_dust.rotation.y = elapsed * 0.011
		_dust.position.y = sin(elapsed * 0.22) * 1.4
	if _dust_high:
		_dust_high.rotation.y = -elapsed * 0.007
		_dust_high.position.y = cos(elapsed * 0.18) * 1.8
	for bt in _boats:
		var bn: Node3D = bt.node
		var ph: float = float(bt.phase)
		bn.position.y = float(bt.base_y) + sin(elapsed * 1.35 + ph) * 0.06
		bn.rotation.z = sin(elapsed * 1.05 + ph * 0.8) * 0.032
		bn.rotation.x = cos(elapsed * 0.85 + ph * 1.1) * 0.018
	for rp in _river_palms:
		var cr: Node3D = rp.node
		var ph: float = float(rp.phase)
		cr.rotation.z = sin(elapsed * 0.92 + ph) * 0.030
		cr.rotation.x = cos(elapsed * 0.68 + ph * 1.3) * 0.022
