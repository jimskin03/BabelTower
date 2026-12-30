class_name EnvironmentBuilder
extends Node3D

var _clouds: Array = []
var _water_mat: StandardMaterial3D
var _dust: MultiMeshInstance3D
var _dust_high: MultiMeshInstance3D


func build(mats: Dictionary) -> void:
	_water_mat = mats.water_mat
	_build_terrain(mats.terrain_mat)
	_build_rocks_and_bushes(mats.terrain_mat)
	_build_rivers(mats.water_mat)
	_build_summit_clouds(mats.cloud_tex)
	_build_dust()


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
	var rock_mm := MultiMesh.new()
	rock_mm.transform_format = MultiMesh.TRANSFORM_3D
	rock_mm.use_colors = true
	rock_mm.mesh = rock_mesh
	rock_mm.instance_count = rock_count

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
			# Secondary grounded boulder clusters framing the valley approaches
			var a := fmod(float(i) * 2.6179, TAU)
			var d := 76.0 + rng.randf_range(0.0, 95.0)
			rx = cos(a) * d
			rz = sin(a) * d
		var ry := BabelMath.get_terrain_height(rx, rz)
		var sx := 0.85 + float(i % 5) * 0.55 + rng.randf_range(-0.15, 0.25)
		var sy := 0.42 + float(i % 3) * 0.32 + rng.randf_range(-0.06, 0.14)
		var sz := 0.75 + float(i % 4) * 0.48 + rng.randf_range(-0.15, 0.22)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.22, 0.22), float(i) * 1.3, rng.randf_range(-0.22, 0.22)))
		basis = basis.scaled(Vector3(sx, sy, sz))
		# Embed rock slightly below terrain surface so boulders sit grounded on slopes
		rock_mm.set_instance_transform(i, Transform3D(basis, Vector3(rx, ry + sy * 0.12 - 0.12, rz)))
		rock_mm.set_instance_color(i, rock_palette[i % rock_palette.size()])

		if i < 48:
			var cs := CollisionShape3D.new()
			var sp := SphereShape3D.new()
			sp.radius = maxf(sx, sz) * 0.76
			cs.shape = sp
			cs.position = Vector3(rx, ry + sy * 0.24, rz)
			body.add_child(cs)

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

	var bush_count := 42
	var bush_mm := MultiMesh.new()
	bush_mm.transform_format = MultiMesh.TRANSFORM_3D
	bush_mm.use_colors = true
	bush_mm.mesh = bush_mesh
	bush_mm.instance_count = bush_count
	for i in range(bush_count):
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
		var by := BabelMath.get_terrain_height(bx, bz)
		var s := 0.6 + float(i % 4) * 0.32 + rng.randf_range(-0.1, 0.18)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), float(i) * 1.1, rng.randf_range(-0.1, 0.1))).scaled(Vector3(s * 1.18, s * 0.72, s * 1.05))
		bush_mm.set_instance_transform(i, Transform3D(b, Vector3(bx, by + s * 0.28, bz)))
		bush_mm.set_instance_color(i, bush_palette[i % bush_palette.size()])

	var bush_mmi := MultiMeshInstance3D.new()
	bush_mmi.name = "ScrubBushes"
	bush_mmi.multimesh = bush_mm
	add_child(bush_mmi)


func _build_river_ribbon(pts: Array, width: float, mat: StandardMaterial3D) -> MeshInstance3D:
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
	return mi


func _build_rivers(water_mat: StandardMaterial3D) -> void:
	var left_pts := [
		Vector3(-340.0, -0.55, -110.0),
		Vector3(-245.0, -0.55, -18.0),
		Vector3(-185.0, -0.55, -52.0),
		Vector3(-142.0, -0.55, -8.0),
		Vector3(-116.0, -0.55, -62.0),
		Vector3(-165.0, -0.55, -140.0),
		Vector3(-240.0, -0.55, -210.0),
	]
	add_child(_build_river_ribbon(left_pts, 28.0, water_mat))

	var right_pts := [
		Vector3(114.0, -0.55, -72.0),
		Vector3(152.0, -0.55, -4.0),
		Vector3(212.0, -0.55, -36.0),
		Vector3(276.0, -0.55, 8.0),
		Vector3(345.0, -0.55, -52.0),
		Vector3(410.0, -0.55, -140.0),
	]
	add_child(_build_river_ribbon(right_pts, 30.0, water_mat))


func _build_summit_clouds(cloud_tex: Texture2D) -> void:
	# Multi-height drifting cloud banks around the summit wreath & distant horizon
	var configs := [
		# Summit storm-break wreath (warm amber on +X sun side, cool slate on -X storm side)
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
		# Distant lower/mid horizon cloud banks (keep clear of Kingdom of Heaven at y=144m)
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

	# Layer 1: sunlit golden dust motes drifting across the plaza & mid-tower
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

	# Layer 2: high wind-swept amber haze motes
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
