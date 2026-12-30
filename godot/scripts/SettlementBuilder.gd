class_name SettlementBuilder
extends Node3D

const PLAZA_CENTER_X := 0.0
const PLAZA_CENTER_Z := 66.0
const PLAZA_HALF_W := 19.5
const PLAZA_HALF_D := 13.0
const PLAZA_Y := 0.20

var _smoke: Array = []
var _flames: Array = []
var _banners: Array = []
var _palm_crowns: Array = []
var _fountain_water_mat: StandardMaterial3D
var _fountain_drops: Array = []
var _market_lights: Array = []
var _lantern_glow_mat: StandardMaterial3D


func _add_box_col(parent: StaticBody3D, size: Vector3, pos: Vector3, yaw: float = 0.0, pitch: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.position = pos
	cs.rotation = Vector3(pitch, yaw, 0.0)
	parent.add_child(cs)


func _add_cyl_col(parent: StaticBody3D, radius: float, height: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = radius
	cy.height = height
	cs.shape = cy
	cs.position = pos
	parent.add_child(cs)


func _make_striped_awning_mat(col_a: Color, col_b: Color, seed_val: int) -> StandardMaterial3D:
	const SIZE := 128
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for y in range(SIZE):
		var weave_y := 0.96 + 0.08 * sin(float(y) * 1.15)
		for x in range(SIZE):
			var stripe := int(floor(float(x) / 16.0)) % 2
			var base: Color = col_a if stripe == 0 else col_b
			# Thin gold/cream border thread along stripe edge
			var mod_x := x % 16
			if mod_x == 0 or mod_x == 15:
				base = base.lerp(Color(0.86, 0.72, 0.34), 0.45)
			var weave_x := 0.95 + 0.08 * sin(float(x) * 1.35)
			var grain := rng.randf_range(0.95, 1.04)
			var f := weave_x * weave_y * grain
			img.set_pixel(x, y, Color(
				clampf(base.r * f, 0.0, 1.0),
				clampf(base.g * f, 0.0, 1.0),
				clampf(base.b * f, 0.0, 1.0),
				1.0
			))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.94
	mat.metallic = 0.0
	mat.metallic_specular = 0.08
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


func _make_carpet_mat(primary: Color, accent: Color, border: Color, seed_val: int) -> StandardMaterial3D:
	const SIZE := 128
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for y in range(SIZE):
		for x in range(SIZE):
			var u := float(x) / float(SIZE)
			var v := float(y) / float(SIZE)
			var edge := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			var col := primary
			if edge < 0.08:
				col = border
			elif edge < 0.12:
				col = accent
			elif edge < 0.16:
				col = primary.darkened(0.18)
			else:
				var cx := absf(u - 0.5)
				var cy := absf(v - 0.5)
				var d := cx + cy
				if absf(d - 0.22) < 0.04 or d < 0.08:
					col = accent
				elif (int(floor(u * 16.0)) + int(floor(v * 16.0))) % 2 == 0 and d > 0.28:
					col = border.lerp(primary, 0.45)
			var g := rng.randf_range(0.92, 1.06)
			img.set_pixel(x, y, Color(
				clampf(col.r * g, 0.0, 1.0),
				clampf(col.g * g, 0.0, 1.0),
				clampf(col.b * g, 0.0, 1.0),
				1.0
			))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.96
	mat.metallic_specular = 0.06
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


func _make_palette_materials(mats: Dictionary) -> Dictionary:
	var lapis := StandardMaterial3D.new()
	lapis.albedo_color = Color(0.10, 0.27, 0.56)
	lapis.roughness = 0.30
	lapis.metallic = 0.08
	lapis.metallic_specular = 0.44
	lapis.cull_mode = BaseMaterial3D.CULL_BACK

	var turquoise := StandardMaterial3D.new()
	turquoise.albedo_color = Color(0.14, 0.49, 0.54)
	turquoise.roughness = 0.32
	turquoise.metallic = 0.06
	turquoise.metallic_specular = 0.42
	turquoise.cull_mode = BaseMaterial3D.CULL_BACK

	var limestone := StandardMaterial3D.new()
	limestone.albedo_color = Color(0.78, 0.71, 0.57)
	limestone.albedo_texture = (mats.paver_mat as StandardMaterial3D).albedo_texture
	limestone.normal_enabled = true
	limestone.normal_texture = (mats.paver_mat as StandardMaterial3D).normal_texture
	limestone.normal_scale = 0.48
	limestone.roughness = 0.86
	limestone.metallic_specular = 0.16
	limestone.uv1_triplanar = true
	limestone.uv1_scale = Vector3(0.28, 0.28, 0.28)
	limestone.cull_mode = BaseMaterial3D.CULL_BACK

	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.88, 0.68, 0.24)
	gold.roughness = 0.32
	gold.metallic = 0.78
	gold.metallic_specular = 0.52
	gold.cull_mode = BaseMaterial3D.CULL_BACK

	var avenue_stone := StandardMaterial3D.new()
	avenue_stone.albedo_color = Color(0.74, 0.56, 0.38)
	avenue_stone.albedo_texture = (mats.paver_mat as StandardMaterial3D).albedo_texture
	avenue_stone.normal_enabled = true
	avenue_stone.normal_texture = (mats.paver_mat as StandardMaterial3D).normal_texture
	avenue_stone.normal_scale = 0.56
	avenue_stone.roughness = 0.90
	avenue_stone.metallic_specular = 0.14
	avenue_stone.uv1_triplanar = true
	avenue_stone.uv1_scale = Vector3(0.19, 0.19, 0.19)
	avenue_stone.cull_mode = BaseMaterial3D.CULL_BACK

	var dark_curb := StandardMaterial3D.new()
	dark_curb.albedo_color = Color(0.46, 0.36, 0.26)
	dark_curb.albedo_texture = (mats.ext_mat as StandardMaterial3D).albedo_texture
	dark_curb.normal_enabled = true
	dark_curb.normal_texture = (mats.ext_mat as StandardMaterial3D).normal_texture
	dark_curb.normal_scale = 0.62
	dark_curb.roughness = 0.93
	dark_curb.metallic_specular = 0.14
	dark_curb.uv1_triplanar = true
	dark_curb.uv1_scale = Vector3(0.24, 0.24, 0.24)
	dark_curb.cull_mode = BaseMaterial3D.CULL_BACK

	var reed_mat := StandardMaterial3D.new()
	reed_mat.albedo_color = Color(0.68, 0.55, 0.31)
	reed_mat.roughness = 0.96
	reed_mat.metallic_specular = 0.08
	reed_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var sack_mat := StandardMaterial3D.new()
	sack_mat.albedo_color = Color(0.62, 0.51, 0.35)
	sack_mat.roughness = 0.97
	sack_mat.metallic_specular = 0.06
	sack_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var fabric_crimson := StandardMaterial3D.new()
	fabric_crimson.albedo_color = Color(0.58, 0.14, 0.16)
	fabric_crimson.roughness = 0.93
	fabric_crimson.metallic_specular = 0.08
	fabric_crimson.cull_mode = BaseMaterial3D.CULL_BACK

	var fabric_saffron := StandardMaterial3D.new()
	fabric_saffron.albedo_color = Color(0.84, 0.60, 0.14)
	fabric_saffron.roughness = 0.93
	fabric_saffron.metallic_specular = 0.08
	fabric_saffron.cull_mode = BaseMaterial3D.CULL_BACK

	var fabric_lapis := StandardMaterial3D.new()
	fabric_lapis.albedo_color = Color(0.13, 0.30, 0.58)
	fabric_lapis.roughness = 0.92
	fabric_lapis.metallic_specular = 0.08
	fabric_lapis.cull_mode = BaseMaterial3D.CULL_BACK

	var fabric_cream := StandardMaterial3D.new()
	fabric_cream.albedo_color = Color(0.86, 0.78, 0.62)
	fabric_cream.roughness = 0.95
	fabric_cream.metallic_specular = 0.07
	fabric_cream.cull_mode = BaseMaterial3D.CULL_BACK

	var palm_bark := StandardMaterial3D.new()
	palm_bark.albedo_color = Color(0.42, 0.31, 0.20)
	palm_bark.albedo_texture = (mats.wood_mat as StandardMaterial3D).albedo_texture
	palm_bark.normal_enabled = true
	palm_bark.normal_texture = (mats.wood_mat as StandardMaterial3D).normal_texture
	palm_bark.normal_scale = 0.78
	palm_bark.roughness = 0.95
	palm_bark.metallic_specular = 0.10
	palm_bark.uv1_triplanar = true
	palm_bark.uv1_scale = Vector3(0.45, 0.65, 0.45)
	palm_bark.cull_mode = BaseMaterial3D.CULL_BACK

	var palm_frond_a := StandardMaterial3D.new()
	palm_frond_a.albedo_color = Color(0.24, 0.40, 0.18)
	palm_frond_a.roughness = 0.86
	palm_frond_a.metallic_specular = 0.10
	palm_frond_a.cull_mode = BaseMaterial3D.CULL_DISABLED

	var palm_frond_b := StandardMaterial3D.new()
	palm_frond_b.albedo_color = Color(0.30, 0.46, 0.21)
	palm_frond_b.roughness = 0.85
	palm_frond_b.metallic_specular = 0.10
	palm_frond_b.cull_mode = BaseMaterial3D.CULL_DISABLED

	var palm_frond_c := StandardMaterial3D.new()
	palm_frond_c.albedo_color = Color(0.38, 0.44, 0.20)
	palm_frond_c.roughness = 0.88
	palm_frond_c.metallic_specular = 0.09
	palm_frond_c.cull_mode = BaseMaterial3D.CULL_DISABLED

	var date_mat := StandardMaterial3D.new()
	date_mat.albedo_color = Color(0.44, 0.24, 0.10)
	date_mat.roughness = 0.72
	date_mat.metallic_specular = 0.22
	date_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var tablet_mat := StandardMaterial3D.new()
	tablet_mat.albedo_color = Color(0.68, 0.56, 0.42)
	tablet_mat.roughness = 0.92
	tablet_mat.metallic_specular = 0.12
	tablet_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var lantern_glow := StandardMaterial3D.new()
	lantern_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lantern_glow.albedo_color = Color(1.0, 0.72, 0.30)
	lantern_glow.cull_mode = BaseMaterial3D.CULL_BACK
	_lantern_glow_mat = lantern_glow

	var bread_mat := StandardMaterial3D.new()
	bread_mat.albedo_color = Color(0.76, 0.56, 0.29)
	bread_mat.roughness = 0.94
	bread_mat.metallic_specular = 0.08
	bread_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var spout_water := (mats.water_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
	spout_water.roughness = 0.14
	spout_water.uv1_scale = Vector3(1.5, 2.0, 1.0)
	_fountain_water_mat = spout_water

	var awnings := [
		_make_striped_awning_mat(Color(0.74, 0.29, 0.16), Color(0.90, 0.80, 0.60), 11),
		_make_striped_awning_mat(Color(0.11, 0.29, 0.56), Color(0.84, 0.66, 0.24), 22),
		_make_striped_awning_mat(Color(0.85, 0.61, 0.15), Color(0.47, 0.25, 0.13), 33),
		_make_striped_awning_mat(Color(0.58, 0.14, 0.18), Color(0.88, 0.78, 0.58), 44),
	]
	var carpets := [
		_make_carpet_mat(Color(0.56, 0.14, 0.16), Color(0.86, 0.66, 0.24), Color(0.12, 0.26, 0.48), 55),
		_make_carpet_mat(Color(0.12, 0.28, 0.52), Color(0.86, 0.66, 0.24), Color(0.62, 0.20, 0.14), 66),
		_make_carpet_mat(Color(0.66, 0.36, 0.15), Color(0.90, 0.80, 0.58), Color(0.32, 0.14, 0.12), 77),
	]

	return {
		"lapis": lapis,
		"turquoise": turquoise,
		"limestone": limestone,
		"gold": gold,
		"avenue_stone": avenue_stone,
		"dark_curb": dark_curb,
		"reed": reed_mat,
		"sack": sack_mat,
		"fabric_crimson": fabric_crimson,
		"fabric_saffron": fabric_saffron,
		"fabric_lapis": fabric_lapis,
		"fabric_cream": fabric_cream,
		"palm_bark": palm_bark,
		"palm_frond_a": palm_frond_a,
		"palm_frond_b": palm_frond_b,
		"palm_frond_c": palm_frond_c,
		"date_mat": date_mat,
		"tablet_mat": tablet_mat,
		"lantern_glow": lantern_glow,
		"bread_mat": bread_mat,
		"awnings": awnings,
		"carpets": carpets,
	}


func build(mats: Dictionary) -> void:
	var adobe_mat: StandardMaterial3D = mats.adobe_mat
	var brick_mat: StandardMaterial3D = mats.brick_mat
	var wood_mat: StandardMaterial3D = mats.wood_mat
	var tent_mat: StandardMaterial3D = mats.tent_mat
	var puddle_mat: StandardMaterial3D = mats.puddle_mat
	var cloud_tex: Texture2D = mats.cloud_tex
	var pal := _make_palette_materials(mats)

	var static_body := StaticBody3D.new()
	static_body.name = "SettlementStaticBody"
	static_body.collision_layer = 1
	static_body.collision_mask = 0
	add_child(static_body)

	# 1. Grand Babylonian Market Plaza (paving, fountain, 12 stalls, obelisks, braziers, banners, courtyard walls)
	_build_market_plaza(static_body, mats, pal)

	# 2. Lush oasis wells, irrigation troughs & 30 sculpted date palm trees
	_build_wells_and_troughs(static_body, mats, pal)
	_build_settlement_palms(static_body, pal)

	# 3. Beehive brick kilns & smoke plumes
	_build_kilns(static_body, adobe_mat, cloud_tex)

	# 4. Upgraded mud-brick village houses (roof parapets, beam ends, window alcoves, lanterns, ladders)
	_build_village_houses(static_body, adobe_mat, wood_mat, pal)

	# 5. Tents, timber log piles, brick stacks, carts (clear of the Market Plaza!)
	for ts in [
		{"x": -34.0, "z": 78.0, "yaw": 0.4},
		{"x": -28.0, "z": 88.0, "yaw": -0.2},
		{"x": -46.0, "z": 62.0, "yaw": 0.9},
		{"x": 34.0, "z": 72.0, "yaw": -0.5},
		{"x": -12.0, "z": 98.0, "yaw": 0.25},
	]:
		_add_tent(static_body, wood_mat, tent_mat, ts.x, ts.z, ts.yaw)

	for lp in [
		{"x": -44.0, "z": 82.0, "yaw": 0.35},
		{"x": -38.0, "z": 88.0, "yaw": 0.42},
		{"x": -31.0, "z": 52.0, "yaw": -0.15},
		{"x": 30.0, "z": 55.0, "yaw": 0.85},
	]:
		_add_log_pile(static_body, wood_mat, lp.x, lp.z, lp.yaw)

	var stacks := [
		Vector2(-50.0, 72.0), Vector2(-53.0, 66.0), Vector2(-28.0, 56.0),
		Vector2(28.0, 50.0), Vector2(36.0, 48.0), Vector2(-64.0, 58.0),
	]
	for i in range(stacks.size()):
		var sp: Vector2 = stacks[i]
		var sy := BabelMath.get_terrain_height(sp.x, sp.y)
		var h := 1.6 + float(i % 3) * 0.55
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(3.8, h, 2.4)
		mi.mesh = bm
		mi.material_override = brick_mat if i % 2 == 0 else adobe_mat
		mi.position = Vector3(sp.x, sy + h * 0.5 - 0.12, sp.y)
		mi.rotation.y = float(i) * 0.45
		add_child(mi)
		_add_box_col(static_body, bm.size, mi.position, mi.rotation.y)

	for cs in [
		{"x": -4.0, "z": 92.0, "yaw": 0.2},
		{"x": -25.0, "z": 81.0, "yaw": 1.1},
		{"x": 26.0, "z": 78.0, "yaw": -0.6},
		{"x": 34.0, "z": 56.0, "yaw": 1.45},
		{"x": -32.0, "z": 64.0, "yaw": 0.7},
		{"x": -56.0, "z": 48.0, "yaw": 0.1},
	]:
		_add_cart(static_body, wood_mat, cs.x, cs.z, cs.yaw)

	# 6. Secondary courtyard arches tying kiln yard & eastern quarter to the bazaar
	_build_courtyard_arch(static_body, adobe_mat, wood_mat, pal, -35.0, 62.0, PI * 0.5)
	_build_courtyard_arch(static_body, adobe_mat, wood_mat, pal, 36.0, 56.0, PI * 0.5)

	# 7. Reflective clay-pit puddles (outside market plaza)
	for pd in [
		{"x": -41.0, "z": 66.0, "rx": 5.5, "rz": 3.4},
		{"x": -29.0, "z": 73.0, "rx": 3.4, "rz": 2.2},
		{"x": -52.0, "z": 56.0, "rx": 4.4, "rz": 2.8},
	]:
		var py := BabelMath.get_terrain_height(pd.x, pd.z)
		var pm := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.0; cm.bottom_radius = 1.0; cm.height = 0.04; cm.radial_segments = 20
		pm.mesh = cm
		pm.material_override = puddle_mat
		pm.position = Vector3(pd.x, py + 0.05, pd.z)
		pm.scale = Vector3(pd.rx, 1.0, pd.rz)
		pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pm)


# ---------------------------------------------------------------------------
# 1. GRAND BABYLONIAN MARKET PLAZA
# ---------------------------------------------------------------------------

func _add_plaza_slab(parent: Node3D, body: StaticBody3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	_add_box_col(body, size, pos)


func _build_market_plaza(body: StaticBody3D, mats: Dictionary, pal: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "BabylonianMarketPlaza"
	add_child(root)

	var paver_mat: StandardMaterial3D = mats.paver_mat
	var wood_mat: StandardMaterial3D = mats.wood_mat
	var bronze_mat: StandardMaterial3D = mats.bronze_mat
	var adobe_mat: StandardMaterial3D = mats.adobe_mat
	var brick_mat: StandardMaterial3D = mats.brick_mat
	var ceramic_mat: StandardMaterial3D = mats.ceramic_mat
	var avenue_mat: StandardMaterial3D = pal.avenue_stone
	var curb_mat: StandardMaterial3D = pal.dark_curb

	# Non-overlapping coplanar paving layout (physically impossible to Z-fight!)
	# Top surface of all plaza slabs is exactly PLAZA_Y (0.20), sunk down to y = -0.40 (height 0.60)
	var slab_h := 0.60
	var slab_cy := PLAZA_Y - slab_h * 0.5
	# Central avenue runner: x in [-3.2, +3.2] (width 6.4), z in [53.0, 79.0] (depth 26.0)
	_add_plaza_slab(root, body, Vector3(6.4, slab_h, 26.0), Vector3(0.0, slab_cy, PLAZA_CENTER_Z), avenue_mat)
	# West court: x in [-19.5, -3.2] (width 16.3)
	_add_plaza_slab(root, body, Vector3(16.3, slab_h, 26.0), Vector3(-11.35, slab_cy, PLAZA_CENTER_Z), paver_mat)
	# East court: x in [+3.2, +19.5] (width 16.3)
	_add_plaza_slab(root, body, Vector3(16.3, slab_h, 26.0), Vector3(11.35, slab_cy, PLAZA_CENTER_Z), paver_mat)

	# Stepped outer skirt / border curb sitting lower at y = 0.08 (wider perimeter 40.6 x 27.2)
	var skirt_h := 0.48
	var skirt_cy := 0.08 - skirt_h * 0.5
	_add_plaza_slab(root, body, Vector3(40.6, skirt_h, 0.7), Vector3(0.0, skirt_cy, 52.65), curb_mat)
	_add_plaza_slab(root, body, Vector3(40.6, skirt_h, 0.7), Vector3(0.0, skirt_cy, 79.35), curb_mat)
	_add_plaza_slab(root, body, Vector3(0.7, skirt_h, 26.0), Vector3(-19.85, skirt_cy, PLAZA_CENTER_Z), curb_mat)
	_add_plaza_slab(root, body, Vector3(0.7, skirt_h, 26.0), Vector3(19.85, skirt_cy, PLAZA_CENTER_Z), curb_mat)

	# Smooth sloped entry aprons on all 4 cardinal avenues so player glides onto PLAZA_Y=0.20 effortlessly
	var ramp_specs := [
		{"pos": Vector3(0.0, 0.02, 52.15), "size": Vector3(8.8, 0.24, 1.9), "pitch": -0.14, "yaw": 0.0},
		{"pos": Vector3(0.0, 0.02, 79.85), "size": Vector3(8.8, 0.24, 1.9), "pitch": 0.14, "yaw": 0.0},
		{"pos": Vector3(-20.35, 0.02, 66.0), "size": Vector3(5.2, 0.24, 1.9), "pitch": -0.14, "yaw": PI * 0.5},
		{"pos": Vector3(20.35, 0.02, 66.0), "size": Vector3(5.2, 0.24, 1.9), "pitch": 0.14, "yaw": PI * 0.5},
	]
	for rs in ramp_specs:
		var rm := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = rs.size
		rm.mesh = bm; rm.material_override = avenue_mat
		rm.position = rs.pos
		rm.rotation = Vector3(rs.pitch, rs.yaw, 0.0)
		root.add_child(rm)
		_add_box_col(body, rs.size, rs.pos, rs.yaw, rs.pitch)

	# Subtle Ishtar lapis paving inlays bordering the central avenue (non-overlapping top raised slightly by 0.035m? Better: flush low 0.025m trim bars along x = ±3.2)
	for sx in [-3.2, 3.2]:
		for seg in [58.0, 74.0]:
			var bar := MeshInstance3D.new()
			var bb := BoxMesh.new(); bb.size = Vector3(0.28, 0.05, 8.2)
			bar.mesh = bb; bar.material_override = pal.lapis
			bar.position = Vector3(sx, PLAZA_Y + 0.01, seg)
			root.add_child(bar)

	# Central Market Fountain at (0.0, 0.20, 66.0)
	_build_market_fountain(root, body, pal, Vector3(0.0, PLAZA_Y, PLAZA_CENTER_Z))

	# 12 Ornate Babylonian Bazaar Stalls (EXACT coordinates shared with @npc-interact in #27!)
	var stalls := [
		# West row (yaw = +PI/2, facing East)
		{"x": -14.0, "z": 58.0, "yaw": 1.5708, "awn": 0, "kind": "spices"},
		{"x": -14.0, "z": 63.5, "yaw": 1.5708, "awn": 1, "kind": "pottery"},
		{"x": -14.0, "z": 69.0, "yaw": 1.5708, "awn": 3, "kind": "carpets"},
		{"x": -14.0, "z": 74.5, "yaw": 1.5708, "awn": 2, "kind": "bronze"},
		# East row (yaw = -PI/2, facing West)
		{"x": 14.0, "z": 58.0, "yaw": -1.5708, "awn": 2, "kind": "dates"},
		{"x": 14.0, "z": 63.5, "yaw": -1.5708, "awn": 1, "kind": "tablets"},
		{"x": 14.0, "z": 69.0, "yaw": -1.5708, "awn": 3, "kind": "silks"},
		{"x": 14.0, "z": 74.5, "yaw": -1.5708, "awn": 0, "kind": "perfume"},
		# North flanking stalls (yaw = 0.0, facing South)
		{"x": -7.8, "z": 56.5, "yaw": 0.0, "awn": 0, "kind": "bread"},
		{"x": 7.8, "z": 56.5, "yaw": 0.0, "awn": 3, "kind": "wine"},
		# South flanking stalls (yaw = PI, facing North)
		{"x": -7.8, "z": 75.5, "yaw": 3.1416, "awn": 1, "kind": "gems"},
		{"x": 7.8, "z": 75.5, "yaw": 3.1416, "awn": 2, "kind": "baskets"},
	]
	for i in range(stalls.size()):
		var st: Dictionary = stalls[i]
		_build_market_stall(root, body, mats, pal, st, i)

	# 2 Carved Limestone Babylonian Obelisks with gold-inlaid caps flanking northern avenue
	_build_obelisk(root, body, pal, Vector3(-4.8, PLAZA_Y, 54.0))
	_build_obelisk(root, body, pal, Vector3(4.8, PLAZA_Y, 54.0))

	# 2 Bronze Entrance Braziers flanking southern avenue
	_build_market_brazier(root, body, bronze_mat, pal.gold, Vector3(-4.8, PLAZA_Y, 78.0), 0.0)
	_build_market_brazier(root, body, bronze_mat, pal.gold, Vector3(4.8, PLAZA_Y, 78.0), 1.9)

	# 8 Dyed Babylonian Pennants / Banners on timber poles
	var banner_specs := [
		{"pos": Vector3(-5.8, PLAZA_Y, 78.0), "yaw": 0.15, "mat": pal.fabric_lapis},
		{"pos": Vector3(5.8, PLAZA_Y, 78.0), "yaw": -0.15, "mat": pal.fabric_crimson},
		{"pos": Vector3(-18.2, PLAZA_Y, 54.5), "yaw": 0.4, "mat": pal.fabric_saffron},
		{"pos": Vector3(18.2, PLAZA_Y, 54.5), "yaw": -0.4, "mat": pal.fabric_lapis},
		{"pos": Vector3(-18.2, PLAZA_Y, 77.5), "yaw": 0.6, "mat": pal.fabric_crimson},
		{"pos": Vector3(18.2, PLAZA_Y, 77.5), "yaw": -0.6, "mat": pal.fabric_saffron},
		{"pos": Vector3(-6.2, BabelMath.get_terrain_height(-6.2, 48.0), 48.0), "yaw": 0.0, "mat": pal.fabric_lapis},
		{"pos": Vector3(6.2, BabelMath.get_terrain_height(6.2, 48.0), 48.0), "yaw": 0.0, "mat": pal.fabric_crimson},
	]
	for bi in range(banner_specs.size()):
		var bs: Dictionary = banner_specs[bi]
		_build_banner_pole(root, body, wood_mat, pal.gold, bs.mat, bs.pos, bs.yaw, float(bi) * 0.9)

	# Crenellated mud-brick courtyard walls & arched alleyways framing the bazaar flanks
	_build_plaza_walls(root, body, adobe_mat, brick_mat, wood_mat, pal)

	# Corner market props (baskets, amphorae, grain sacks, rolled rugs)
	var extra_clusters := [
		Vector3(-17.0, PLAZA_Y, 60.8), Vector3(-17.0, PLAZA_Y, 71.8),
		Vector3(17.0, PLAZA_Y, 60.8), Vector3(17.0, PLAZA_Y, 71.8),
		Vector3(-11.2, PLAZA_Y, 54.8), Vector3(11.2, PLAZA_Y, 54.8),
		Vector3(-11.2, PLAZA_Y, 77.2), Vector3(11.2, PLAZA_Y, 77.2),
	]
	for ci in range(extra_clusters.size()):
		var cp: Vector3 = extra_clusters[ci]
		_add_amphora_prop(root, ceramic_mat if ci % 2 == 0 else pal.lapis, cp + Vector3(-0.35, 0.0, 0.2), 1.1)
		_add_basket_prop(root, pal.reed, cp + Vector3(0.45, 0.0, -0.15), 0.36, 0.42)
		_add_sack_prop(root, pal.sack, cp + Vector3(0.05, 0.0, 0.48), 0.30, 0.56)
		_add_cyl_col(body, 0.55, 0.9, cp + Vector3(0.0, 0.45, 0.1))

	# Warm golden-amber lights illuminating the bustling bazaar (compact count for WebGL2!)
	var light_defs := [
		[Vector3(0.0, PLAZA_Y + 3.6, 66.0), 1.85, 22.0],
		[Vector3(-12.2, PLAZA_Y + 3.0, 61.0), 1.45, 16.0],
		[Vector3(-12.2, PLAZA_Y + 3.0, 71.5), 1.45, 16.0],
		[Vector3(12.2, PLAZA_Y + 3.0, 61.0), 1.45, 16.0],
		[Vector3(12.2, PLAZA_Y + 3.0, 71.5), 1.45, 16.0],
		[Vector3(0.0, PLAZA_Y + 2.8, 78.0), 1.40, 14.0],
	]
	for ld in light_defs:
		var pl := OmniLight3D.new()
		pl.position = ld[0]
		pl.light_color = Color(1.0, 0.68, 0.30)
		pl.light_energy = ld[1]
		pl.omni_range = ld[2]
		pl.omni_attenuation = 1.6
		root.add_child(pl)
		_market_lights.append({"light": pl, "base": float(ld[1])})


func _build_market_fountain(parent: Node3D, body: StaticBody3D, pal: Dictionary, pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = "MarketFountain"
	g.position = pos
	parent.add_child(g)

	# Stepped octagonal stone apron
	var base := MeshInstance3D.new()
	var bcm := CylinderMesh.new(); bcm.top_radius = 2.85; bcm.bottom_radius = 3.05; bcm.height = 0.22; bcm.radial_segments = 8
	base.mesh = bcm; base.material_override = pal.dark_curb
	base.position.y = 0.11
	g.add_child(base)

	# Outer lapis-trimmed carved stone basin wall (built from 8 solid segments around hollow center)
	var wall_r := 2.40
	var wall_seg_w := 2.02
	var wall_bm := BoxMesh.new(); wall_bm.size = Vector3(wall_seg_w, 0.68, 0.44)
	var cap_bm := BoxMesh.new(); cap_bm.size = Vector3(wall_seg_w + 0.08, 0.12, 0.56)
	var tile_bm := BoxMesh.new(); tile_bm.size = Vector3(wall_seg_w - 0.16, 0.16, 0.06)
	for i in range(8):
		var a := float(i) / 8.0 * TAU
		var px := sin(a) * wall_r
		var pz := cos(a) * wall_r
		var seg := MeshInstance3D.new()
		seg.mesh = wall_bm; seg.material_override = pal.limestone
		seg.position = Vector3(px, 0.50, pz); seg.rotation.y = a
		g.add_child(seg)
		var cap := MeshInstance3D.new()
		cap.mesh = cap_bm; cap.material_override = pal.dark_curb
		cap.position = Vector3(px, 0.88, pz); cap.rotation.y = a
		g.add_child(cap)
		var tile := MeshInstance3D.new()
		tile.mesh = tile_bm; tile.material_override = pal.lapis
		tile.position = Vector3(sin(a) * (wall_r + 0.22), 0.54, cos(a) * (wall_r + 0.22))
		tile.rotation.y = a
		g.add_child(tile)

	# Dark pool floor & shimmering water surface (separated cleanly by 0.42m — zero Z-fighting)
	var pool_floor := MeshInstance3D.new()
	var pfcm := CylinderMesh.new(); pfcm.top_radius = 2.22; pfcm.bottom_radius = 2.22; pfcm.height = 0.08; pfcm.radial_segments = 8
	pool_floor.mesh = pfcm; pool_floor.material_override = pal.turquoise
	pool_floor.position.y = 0.24
	g.add_child(pool_floor)

	var water := MeshInstance3D.new()
	var wcm := CylinderMesh.new(); wcm.top_radius = 2.20; wcm.bottom_radius = 2.20; wcm.height = 0.04; wcm.radial_segments = 16
	water.mesh = wcm; water.material_override = _fountain_water_mat
	water.position.y = 0.68
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(water)

	# Tiered central spout pedestal with two saucer bowls & gold finial
	var shaft := MeshInstance3D.new()
	var scm := CylinderMesh.new(); scm.top_radius = 0.26; scm.bottom_radius = 0.44; scm.height = 1.95; scm.radial_segments = 10
	shaft.mesh = scm; shaft.material_override = pal.limestone
	shaft.position.y = 1.25
	g.add_child(shaft)

	var bowl1 := MeshInstance3D.new()
	var b1m := CylinderMesh.new(); b1m.top_radius = 0.96; b1m.bottom_radius = 0.34; b1m.height = 0.28; b1m.radial_segments = 12
	bowl1.mesh = b1m; bowl1.material_override = pal.limestone
	bowl1.position.y = 1.48
	g.add_child(bowl1)

	var bowl1_water := MeshInstance3D.new()
	var b1wm := CylinderMesh.new(); b1wm.top_radius = 0.86; b1wm.bottom_radius = 0.86; b1wm.height = 0.03; b1wm.radial_segments = 12
	bowl1_water.mesh = b1wm; bowl1_water.material_override = _fountain_water_mat
	bowl1_water.position.y = 1.63
	bowl1_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(bowl1_water)

	var bowl2 := MeshInstance3D.new()
	var b2m := CylinderMesh.new(); b2m.top_radius = 0.56; b2m.bottom_radius = 0.22; b2m.height = 0.22; b2m.radial_segments = 12
	bowl2.mesh = b2m; bowl2.material_override = pal.gold
	bowl2.position.y = 2.18
	g.add_child(bowl2)

	var finial := MeshInstance3D.new()
	var fm := SphereMesh.new(); fm.radius = 0.16; fm.height = 0.36; fm.radial_segments = 10; fm.rings = 6
	finial.mesh = fm; finial.material_override = pal.gold
	finial.position.y = 2.42
	g.add_child(finial)

	# Animated rising water spray droplets
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.albedo_color = Color(0.68, 0.90, 0.95, 0.72)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var drop_mesh := SphereMesh.new(); drop_mesh.radius = 0.06; drop_mesh.height = 0.14; drop_mesh.radial_segments = 6; drop_mesh.rings = 4
	for di in range(12):
		var dm := MeshInstance3D.new()
		dm.mesh = drop_mesh; dm.material_override = drop_mat
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(dm)
		_fountain_drops.append({
			"node": dm,
			"angle": float(di) / 12.0 * TAU,
			"phase": float(di) * 0.29,
			"tier": di % 2,
		})

	# Solid cylinder colliders matching basin & pedestal
	_add_cyl_col(body, 2.65, 0.96, pos + Vector3(0.0, 0.48, 0.0))
	_add_cyl_col(body, 0.92, 2.45, pos + Vector3(0.0, 1.25, 0.0))


func _build_market_stall(parent: Node3D, body: StaticBody3D, mats: Dictionary, pal: Dictionary, cfg: Dictionary, idx: int) -> void:
	var wood_mat: StandardMaterial3D = mats.wood_mat
	var bronze_mat: StandardMaterial3D = mats.bronze_mat
	var ceramic_mat: StandardMaterial3D = mats.ceramic_mat
	var awn_mat: StandardMaterial3D = pal.awnings[int(cfg.awn) % pal.awnings.size()]
	var carpet_mat: StandardMaterial3D = pal.carpets[idx % pal.carpets.size()]

	var sx: float = float(cfg.x)
	var sz: float = float(cfg.z)
	var yaw: float = float(cfg.yaw)

	var g := Node3D.new()
	g.name = "MarketStall_%d_%s" % [idx, str(cfg.kind)]
	g.position = Vector3(sx, PLAZA_Y, sz)
	g.rotation.y = yaw
	parent.add_child(g)

	# 4 corner cedar posts (front shorter for sloped awning)
	var posts := [
		{"x": -1.78, "z": -1.20, "h": 3.35},
		{"x": 1.78, "z": -1.20, "h": 3.35},
		{"x": -1.78, "z": 1.05, "h": 2.85},
		{"x": 1.78, "z": 1.05, "h": 2.85},
	]
	for p in posts:
		var pm := MeshInstance3D.new()
		var pcm := CylinderMesh.new(); pcm.top_radius = 0.09; pcm.bottom_radius = 0.11; pcm.height = p.h; pcm.radial_segments = 8
		pm.mesh = pcm; pm.material_override = wood_mat
		pm.position = Vector3(p.x, p.h * 0.5 - 0.04, p.z)
		g.add_child(pm)
		# Bronze collar ring near top of post
		var ring := MeshInstance3D.new()
		var rcm := CylinderMesh.new(); rcm.top_radius = 0.115; rcm.bottom_radius = 0.115; rcm.height = 0.10; rcm.radial_segments = 8
		ring.mesh = rcm; ring.material_override = bronze_mat
		ring.position = Vector3(p.x, p.h - 0.36, p.z)
		g.add_child(ring)
		# Solid post collider in world space
		var wp := Vector3(sx, PLAZA_Y + p.h * 0.5, sz) + Vector3(p.x, 0.0, p.z).rotated(Vector3.UP, yaw)
		_add_cyl_col(body, 0.13, p.h, wp)

	# Timber crossbars & side rafters
	var back_beam := MeshInstance3D.new()
	var bbm := BoxMesh.new(); bbm.size = Vector3(3.82, 0.14, 0.14)
	back_beam.mesh = bbm; back_beam.material_override = wood_mat
	back_beam.position = Vector3(0.0, 3.28, -1.20)
	g.add_child(back_beam)

	var front_beam := MeshInstance3D.new()
	front_beam.mesh = bbm; front_beam.material_override = wood_mat
	front_beam.position = Vector3(0.0, 2.78, 1.05)
	g.add_child(front_beam)

	var rafter_bm := BoxMesh.new(); rafter_bm.size = Vector3(0.11, 0.12, 2.90)
	for rx in [-1.78, 0.0, 1.78]:
		var rf := MeshInstance3D.new()
		rf.mesh = rafter_bm; rf.material_override = wood_mat
		rf.position = Vector3(rx, 3.04, -0.05)
		rf.rotation.x = 0.21
		g.add_child(rf)

	# Striped woven cloth awning (closed thin box slab with CULL_BACK — zero flicker or missing underside!)
	var awning := MeshInstance3D.new()
	var abm := BoxMesh.new(); abm.size = Vector3(4.12, 0.08, 3.16)
	awning.mesh = abm; awning.material_override = awn_mat
	awning.position = Vector3(0.0, 3.12, -0.04)
	awning.rotation.x = 0.21
	g.add_child(awning)

	# Decorative front & back valance skirt flaps
	var front_val := MeshInstance3D.new()
	var fvbm := BoxMesh.new(); fvbm.size = Vector3(4.12, 0.28, 0.05)
	front_val.mesh = fvbm; front_val.material_override = awn_mat
	front_val.position = Vector3(0.0, 2.66, 1.48)
	g.add_child(front_val)

	# Back tapestry drapery behind the merchant (clear behind standing position z = -0.45)
	var back_drape := MeshInstance3D.new()
	var bdbm := BoxMesh.new(); bdbm.size = Vector3(3.25, 1.85, 0.06)
	back_drape.mesh = bdbm; back_drape.material_override = carpet_mat
	back_drape.position = Vector3(0.0, 2.15, -1.24)
	g.add_child(back_drape)

	# Low wooden rear display shelf
	var rear_shelf := MeshInstance3D.new()
	var rsbm := BoxMesh.new(); rsbm.size = Vector3(3.10, 0.10, 0.42)
	rear_shelf.mesh = rsbm; rear_shelf.material_override = wood_mat
	rear_shelf.position = Vector3(0.0, 1.06, -1.04)
	g.add_child(rear_shelf)

	# Solid wooden merchant counter at local z in [+0.33, +1.11], top at local y = 1.02 (world y = 1.22)
	var counter_size := Vector3(3.40, 1.00, 0.78)
	var counter := MeshInstance3D.new()
	var cbm := BoxMesh.new(); cbm.size = counter_size
	counter.mesh = cbm; counter.material_override = wood_mat
	counter.position = Vector3(0.0, 0.50, 0.72)
	g.add_child(counter)

	var top_ledge := MeshInstance3D.new()
	var tlbm := BoxMesh.new(); tlbm.size = Vector3(3.56, 0.08, 0.90)
	top_ledge.mesh = tlbm; top_ledge.material_override = pal.dark_curb
	top_ledge.position = Vector3(0.0, 1.01, 0.72)
	g.add_child(top_ledge)

	# Patterned woven runner draped down front of counter (offset +0.03m from counter face — zero Z-fighting)
	var runner := MeshInstance3D.new()
	var rbm := BoxMesh.new(); rbm.size = Vector3(1.85, 0.74, 0.04)
	runner.mesh = rbm; runner.material_override = carpet_mat
	runner.position = Vector3(0.0, 0.56, 1.13)
	g.add_child(runner)

	# Solid counter physics collider!
	var c_wpos := Vector3(sx, PLAZA_Y + 0.52, sz) + Vector3(0.0, 0.0, 0.72).rotated(Vector3.UP, yaw)
	_add_box_col(body, Vector3(3.56, 1.06, 0.90), c_wpos, yaw)

	# Hanging brass lantern from front beam
	var lan_rope := MeshInstance3D.new()
	var lrcm := CylinderMesh.new(); lrcm.top_radius = 0.015; lrcm.bottom_radius = 0.015; lrcm.height = 0.34; lrcm.radial_segments = 6
	lan_rope.mesh = lrcm; lan_rope.material_override = bronze_mat
	lan_rope.position = Vector3(1.38 if idx % 2 == 0 else -1.38, 2.58, 1.05)
	g.add_child(lan_rope)
	var lan_body := MeshInstance3D.new()
	var lbcm := CylinderMesh.new(); lbcm.top_radius = 0.09; lbcm.bottom_radius = 0.11; lbcm.height = 0.24; lbcm.radial_segments = 6
	lan_body.mesh = lbcm; lan_body.material_override = pal.lantern_glow
	lan_body.position = Vector3(1.38 if idx % 2 == 0 else -1.38, 2.34, 1.05)
	g.add_child(lan_body)
	var lan_cap := MeshInstance3D.new()
	var lccm := CylinderMesh.new(); lccm.top_radius = 0.02; lccm.bottom_radius = 0.14; lccm.height = 0.10; lccm.radial_segments = 6
	lan_cap.mesh = lccm; lan_cap.material_override = bronze_mat
	lan_cap.position = Vector3(1.38 if idx % 2 == 0 else -1.38, 2.48, 1.05)
	g.add_child(lan_cap)

	# Populate unique curated goods atop counter (local y = 1.05)
	_populate_stall_goods(g, str(cfg.kind), ceramic_mat, bronze_mat, wood_mat, pal)


func _populate_stall_goods(g: Node3D, kind: String, ceramic_mat: StandardMaterial3D, bronze_mat: StandardMaterial3D, wood_mat: StandardMaterial3D, pal: Dictionary) -> void:
	var cy := 1.05
	match kind:
		"spices":
			var spice_cols := [
				Color(0.86, 0.58, 0.10), Color(0.74, 0.18, 0.12),
				Color(0.90, 0.36, 0.10), Color(0.48, 0.14, 0.24),
				Color(0.66, 0.48, 0.18),
			]
			for i in range(5):
				var bx := -1.15 + float(i) * 0.58
				_add_basket_prop(g, ceramic_mat, Vector3(bx, cy, 0.72), 0.24, 0.15)
				var mound := MeshInstance3D.new()
				var mm := CylinderMesh.new(); mm.top_radius = 0.03; mm.bottom_radius = 0.21; mm.height = 0.22; mm.radial_segments = 10
				var sm := StandardMaterial3D.new(); sm.albedo_color = spice_cols[i]; sm.roughness = 0.96; sm.metallic_specular = 0.05
				mound.mesh = mm; mound.material_override = sm
				mound.position = Vector3(bx, cy + 0.20, 0.72)
				g.add_child(mound)
			_add_sack_prop(g, pal.sack, Vector3(-1.1, 0.0, 1.38), 0.28, 0.52)
		"pottery":
			for i in range(4):
				var mat: StandardMaterial3D = pal.lapis if i % 2 == 0 else (pal.turquoise if i == 1 else ceramic_mat)
				_add_amphora_prop(g, mat, Vector3(-1.12 + float(i) * 0.72, cy, 0.68), 0.68 + float(i % 2) * 0.22)
			_add_amphora_prop(g, pal.lapis, Vector3(1.15, 0.0, 1.42), 1.15)
			_add_amphora_prop(g, ceramic_mat, Vector3(0.75, 0.0, 1.48), 0.92)
		"carpets":
			for row in range(2):
				for col in range(3 - row):
					var roll := MeshInstance3D.new()
					var rcm := CylinderMesh.new(); rcm.top_radius = 0.13; rcm.bottom_radius = 0.13; rcm.height = 1.55; rcm.radial_segments = 10
					roll.mesh = rcm; roll.material_override = pal.carpets[(row + col) % pal.carpets.size()]
					roll.position = Vector3(-0.35 + float(col) * 0.30 + float(row) * 0.15, cy + 0.13 + float(row) * 0.23, 0.72)
					roll.rotation = Vector3(0.0, 0.0, PI * 0.5)
					g.add_child(roll)
			# Standing rolled rug beside counter
			var upright := MeshInstance3D.new()
			var ucm := CylinderMesh.new(); ucm.top_radius = 0.16; ucm.bottom_radius = 0.16; ucm.height = 1.65; ucm.radial_segments = 10
			upright.mesh = ucm; upright.material_override = pal.carpets[0]
			upright.position = Vector3(-1.35, 0.82, 1.28)
			g.add_child(upright)
		"bronze":
			for i in range(3):
				var ingot := MeshInstance3D.new()
				var ibm := BoxMesh.new(); ibm.size = Vector3(0.42, 0.14, 0.22)
				ingot.mesh = ibm; ingot.material_override = bronze_mat
				ingot.position = Vector3(-1.05 + float(i) * 0.52, cy + 0.07, 0.74)
				g.add_child(ingot)
			_add_amphora_prop(g, bronze_mat, Vector3(0.68, cy, 0.68), 0.76)
			_add_amphora_prop(g, pal.gold, Vector3(1.18, cy, 0.76), 0.56)
		"dates":
			for i in range(4):
				_add_basket_prop(g, pal.reed, Vector3(-1.08 + float(i) * 0.72, cy, 0.72), 0.27, 0.22)
				var dates := MeshInstance3D.new()
				var dm := SphereMesh.new(); dm.radius = 0.22; dm.height = 0.18; dm.radial_segments = 8; dm.rings = 4
				dates.mesh = dm; dates.material_override = pal.date_mat if i % 2 == 0 else pal.bread_mat
				dates.position = Vector3(-1.08 + float(i) * 0.72, cy + 0.22, 0.72)
				g.add_child(dates)
		"tablets":
			for i in range(6):
				var tab := MeshInstance3D.new()
				var tbm := BoxMesh.new(); tbm.size = Vector3(0.32, 0.06, 0.40)
				tab.mesh = tbm; tab.material_override = pal.tablet_mat
				var stack_h := float(i % 3) * 0.065
				tab.position = Vector3(-1.05 + float(i / 2) * 0.85, cy + 0.04 + stack_h, 0.68 + float(i % 2) * 0.14)
				tab.rotation.y = float(i) * 0.22
				g.add_child(tab)
			var seal_tray := MeshInstance3D.new()
			var sbm := BoxMesh.new(); sbm.size = Vector3(0.62, 0.05, 0.36)
			seal_tray.mesh = sbm; seal_tray.material_override = pal.lapis
			seal_tray.position = Vector3(1.02, cy + 0.03, 0.72)
			g.add_child(seal_tray)
		"silks":
			var f_mats := [pal.fabric_crimson, pal.fabric_lapis, pal.fabric_saffron, pal.fabric_cream]
			for i in range(4):
				var bolt := MeshInstance3D.new()
				var bcm := CylinderMesh.new(); bcm.top_radius = 0.11; bcm.bottom_radius = 0.11; bcm.height = 0.88; bcm.radial_segments = 10
				bolt.mesh = bcm; bolt.material_override = f_mats[i]
				bolt.position = Vector3(-1.12 + float(i) * 0.34, cy + 0.42, 0.68)
				bolt.rotation.x = 0.12
				g.add_child(bolt)
				var folded := MeshInstance3D.new()
				var fbm := BoxMesh.new(); fbm.size = Vector3(0.46, 0.10, 0.34)
				folded.mesh = fbm; folded.material_override = f_mats[(i + 1) % 4]
				folded.position = Vector3(0.65, cy + 0.05 + float(i) * 0.105, 0.74)
				folded.rotation.y = float(i) * 0.08
				g.add_child(folded)
		"perfume":
			var v_mats := [pal.gold, pal.turquoise, pal.lapis, pal.fabric_cream, bronze_mat]
			for i in range(5):
				_add_amphora_prop(g, v_mats[i], Vector3(-1.05 + float(i) * 0.52, cy, 0.72), 0.40 + float(i % 2) * 0.16)
			var burner := MeshInstance3D.new()
			var bcm := CylinderMesh.new(); bcm.top_radius = 0.18; bcm.bottom_radius = 0.12; bcm.height = 0.28; bcm.radial_segments = 8
			burner.mesh = bcm; burner.material_override = bronze_mat
			burner.position = Vector3(1.18, cy + 0.14, 0.64)
			g.add_child(burner)
		"bread":
			for i in range(3):
				var tray := MeshInstance3D.new()
				var tbm := BoxMesh.new(); tbm.size = Vector3(0.76, 0.05, 0.52)
				tray.mesh = tbm; tray.material_override = wood_mat
				tray.position = Vector3(-0.98 + float(i) * 0.98, cy + 0.03, 0.72)
				g.add_child(tray)
				for j in range(3):
					var loaf := MeshInstance3D.new()
					var lm := SphereMesh.new(); lm.radius = 0.16; lm.height = 0.16; lm.radial_segments = 8; lm.rings = 4
					loaf.mesh = lm; loaf.material_override = pal.bread_mat
					loaf.position = Vector3(-1.12 + float(i) * 0.98 + float(j) * 0.16, cy + 0.11 + (0.04 if j == 1 else 0.0), 0.70 + (0.08 if j == 2 else -0.05))
					g.add_child(loaf)
			_add_sack_prop(g, pal.sack, Vector3(1.22, 0.0, 1.40), 0.30, 0.58)
		"wine":
			for i in range(4):
				_add_amphora_prop(g, ceramic_mat if i != 2 else pal.fabric_crimson, Vector3(-1.10 + float(i) * 0.70, cy, 0.70), 0.80)
			_add_amphora_prop(g, ceramic_mat, Vector3(-1.18, 0.0, 1.42), 1.18)
		"gems":
			var cloth := MeshInstance3D.new()
			var cbm := BoxMesh.new(); cbm.size = Vector3(1.85, 0.04, 0.54)
			cloth.mesh = cbm; cloth.material_override = pal.fabric_lapis
			cloth.position = Vector3(-0.2, cy + 0.02, 0.72)
			g.add_child(cloth)
			for i in range(6):
				var gem := MeshInstance3D.new()
				var gm := SphereMesh.new(); gm.radius = 0.07; gm.height = 0.12; gm.radial_segments = 6; gm.rings = 4
				gem.mesh = gm; gem.material_override = pal.gold if i % 2 == 0 else pal.turquoise
				gem.position = Vector3(-0.85 + float(i) * 0.28, cy + 0.09, 0.72 + sin(float(i) * 1.4) * 0.10)
				g.add_child(gem)
			_add_basket_prop(g, pal.gold, Vector3(1.12, cy, 0.72), 0.22, 0.14)
		"baskets":
			_add_basket_prop(g, pal.reed, Vector3(-1.05, cy, 0.70), 0.30, 0.36)
			_add_basket_prop(g, pal.reed, Vector3(-0.35, cy, 0.74), 0.26, 0.28)
			_add_basket_prop(g, pal.reed, Vector3(-0.35, cy + 0.28, 0.74), 0.21, 0.22)
			_add_basket_prop(g, pal.reed, Vector3(0.45, cy, 0.72), 0.32, 0.42)
			_add_basket_prop(g, pal.reed, Vector3(1.15, cy, 0.72), 0.25, 0.30)
			_add_basket_prop(g, pal.reed, Vector3(-1.18, 0.0, 1.42), 0.36, 0.46)


func _add_amphora_prop(parent: Node3D, mat: Material, pos: Vector3, s: float = 1.0) -> void:
	var g := Node3D.new()
	g.position = pos
	g.scale = Vector3.ONE * s
	var belly := MeshInstance3D.new()
	var bm := CylinderMesh.new(); bm.top_radius = 0.15; bm.bottom_radius = 0.11; bm.height = 0.38; bm.radial_segments = 10
	belly.mesh = bm; belly.material_override = mat; belly.position.y = 0.19
	g.add_child(belly)
	var neck := MeshInstance3D.new()
	var nm := CylinderMesh.new(); nm.top_radius = 0.09; nm.bottom_radius = 0.14; nm.height = 0.18; nm.radial_segments = 10
	neck.mesh = nm; neck.material_override = mat; neck.position.y = 0.47
	g.add_child(neck)
	parent.add_child(g)


func _add_basket_prop(parent: Node3D, mat: Material, pos: Vector3, rad: float, h: float) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = rad; cm.bottom_radius = rad * 0.78; cm.height = h; cm.radial_segments = 10
	mi.mesh = cm; mi.material_override = mat
	mi.position = pos + Vector3(0.0, h * 0.5, 0.0)
	parent.add_child(mi)


func _add_sack_prop(parent: Node3D, mat: Material, pos: Vector3, rad: float, h: float) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = rad * 0.62; cm.bottom_radius = rad; cm.height = h; cm.radial_segments = 9
	mi.mesh = cm; mi.material_override = mat
	mi.position = pos + Vector3(0.0, h * 0.5, 0.0)
	parent.add_child(mi)


func _build_obelisk(parent: Node3D, body: StaticBody3D, pal: Dictionary, pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = "BabylonianObelisk"
	g.position = pos
	parent.add_child(g)

	# Stepped plinth
	var p1 := MeshInstance3D.new()
	var p1m := BoxMesh.new(); p1m.size = Vector3(1.85, 0.45, 1.85)
	p1.mesh = p1m; p1.material_override = pal.dark_curb; p1.position.y = 0.225
	g.add_child(p1)
	var p2 := MeshInstance3D.new()
	var p2m := BoxMesh.new(); p2m.size = Vector3(1.38, 0.36, 1.38)
	p2.mesh = p2m; p2.material_override = pal.limestone; p2.position.y = 0.63
	g.add_child(p2)

	# Tapered limestone shaft
	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new(); sm.top_radius = 0.44; sm.bottom_radius = 0.68; sm.height = 5.2; sm.radial_segments = 4
	shaft.mesh = sm; shaft.material_override = pal.limestone
	shaft.position.y = 3.41; shaft.rotation.y = PI * 0.25
	g.add_child(shaft)

	# Inlaid Ishtar lapis collar band
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new(); bm.top_radius = 0.49; bm.bottom_radius = 0.52; bm.height = 0.42; bm.radial_segments = 4
	band.mesh = bm; band.material_override = pal.lapis
	band.position.y = 5.42; band.rotation.y = PI * 0.25
	g.add_child(band)

	# Lower gold frieze band
	var gband := MeshInstance3D.new()
	var gbm := CylinderMesh.new(); gbm.top_radius = 0.62; gbm.bottom_radius = 0.65; gbm.height = 0.22; gbm.radial_segments = 4
	gband.mesh = gbm; gband.material_override = pal.gold
	gband.position.y = 1.92; gband.rotation.y = PI * 0.25
	g.add_child(gband)

	# Gleaming gold pyramidion cap
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 0.48; cm.height = 0.96; cm.radial_segments = 4
	cap.mesh = cm; cap.material_override = pal.gold
	cap.position.y = 6.49; cap.rotation.y = PI * 0.25
	g.add_child(cap)

	_add_box_col(body, Vector3(1.85, 0.85, 1.85), pos + Vector3(0.0, 0.425, 0.0))
	_add_box_col(body, Vector3(0.95, 6.2, 0.95), pos + Vector3(0.0, 3.8, 0.0))


func _build_market_brazier(parent: Node3D, body: StaticBody3D, bronze_mat: StandardMaterial3D, gold_mat: StandardMaterial3D, pos: Vector3, phase: float) -> void:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)

	var plinth := MeshInstance3D.new()
	var pm := CylinderMesh.new(); pm.top_radius = 0.52; pm.bottom_radius = 0.68; pm.height = 1.15; pm.radial_segments = 8
	plinth.mesh = pm; plinth.material_override = bronze_mat; plinth.position.y = 0.575
	g.add_child(plinth)

	var bowl := MeshInstance3D.new()
	var bm := CylinderMesh.new(); bm.top_radius = 0.72; bm.bottom_radius = 0.40; bm.height = 0.46; bm.radial_segments = 10
	bowl.mesh = bm; bowl.material_override = gold_mat; bowl.position.y = 1.32
	g.add_child(bowl)

	var ember := MeshInstance3D.new()
	var em := SphereMesh.new(); em.radius = 0.44; em.height = 0.26; em.radial_segments = 8; em.rings = 4
	var e_mat := StandardMaterial3D.new(); e_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; e_mat.albedo_color = Color(1.0, 0.42, 0.08)
	ember.mesh = em; ember.material_override = e_mat; ember.position.y = 1.50
	g.add_child(ember)

	# Soft layered flame wisps (no harsh sharp cone)
	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.albedo_color = Color(1.0, 0.48, 0.12, 0.62)
	outer_mat.no_depth_test = false

	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.albedo_color = Color(1.0, 0.88, 0.46, 0.78)

	var f_outer := MeshInstance3D.new()
	var fom := SphereMesh.new(); fom.radius = 0.30; fom.height = 0.92; fom.radial_segments = 8; fom.rings = 5
	f_outer.mesh = fom; f_outer.material_override = outer_mat; f_outer.position.y = 1.92
	f_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(f_outer)

	var f_core := MeshInstance3D.new()
	var fcm := SphereMesh.new(); fcm.radius = 0.16; fcm.height = 0.56; fcm.radial_segments = 8; fcm.rings = 4
	f_core.mesh = fcm; f_core.material_override = core_mat; f_core.position.y = 1.78
	f_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(f_core)

	_flames.append({"outer": f_outer, "core": f_core, "phase": phase})
	_add_cyl_col(body, 0.72, 1.56, pos + Vector3(0.0, 0.78, 0.0))


func _build_banner_pole(parent: Node3D, body: StaticBody3D, wood_mat: StandardMaterial3D, gold_mat: StandardMaterial3D, cloth_mat: StandardMaterial3D, pos: Vector3, yaw: float, phase: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)

	var pole := MeshInstance3D.new()
	var pcm := CylinderMesh.new(); pcm.top_radius = 0.08; pcm.bottom_radius = 0.12; pcm.height = 7.4; pcm.radial_segments = 8
	pole.mesh = pcm; pole.material_override = wood_mat; pole.position.y = 3.65
	g.add_child(pole)

	var spear := MeshInstance3D.new()
	var scm := SphereMesh.new(); scm.radius = 0.16; scm.height = 0.42; scm.radial_segments = 8; scm.rings = 5
	spear.mesh = scm; spear.material_override = gold_mat; spear.position.y = 7.48
	g.add_child(spear)

	var cross := MeshInstance3D.new()
	var cbm := CylinderMesh.new(); cbm.top_radius = 0.05; cbm.bottom_radius = 0.05; cbm.height = 1.35; cbm.radial_segments = 6
	cross.mesh = cbm; cross.material_override = gold_mat
	cross.position = Vector3(0.0, 6.82, 0.18)
	cross.rotation.z = PI * 0.5
	g.add_child(cross)

	var pivot := Node3D.new()
	pivot.position = Vector3(0.0, 6.78, 0.22)
	g.add_child(pivot)

	var cloth := MeshInstance3D.new()
	var clbm := BoxMesh.new(); clbm.size = Vector3(1.12, 3.2, 0.04)
	cloth.mesh = clbm; cloth.material_override = cloth_mat
	cloth.position = Vector3(0.0, -1.6, 0.0)
	pivot.add_child(cloth)

	var trim := MeshInstance3D.new()
	var tbm := BoxMesh.new(); tbm.size = Vector3(1.12, 0.22, 0.05)
	trim.mesh = tbm; trim.material_override = gold_mat
	trim.position = Vector3(0.0, -3.05, 0.0)
	pivot.add_child(trim)

	_banners.append({"pivot": pivot, "phase": phase})
	_add_cyl_col(body, 0.16, 7.2, pos + Vector3(0.0, 3.6, 0.0))


func _add_crenellated_wall(parent: Node3D, body: StaticBody3D, adobe_mat: StandardMaterial3D, curb_mat: StandardMaterial3D, length: float, height: float, pos: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)

	var wall := MeshInstance3D.new()
	var wm := BoxMesh.new(); wm.size = Vector3(length, height, 0.88)
	wall.mesh = wm; wall.material_override = adobe_mat; wall.position.y = height * 0.5 - 0.15
	g.add_child(wall)

	var coping := MeshInstance3D.new()
	var cm := BoxMesh.new(); cm.size = Vector3(length + 0.12, 0.18, 1.02)
	coping.mesh = cm; coping.material_override = curb_mat; coping.position.y = height - 0.08
	g.add_child(coping)

	# Stepped Babylonian crenellations / merlons along wall crest
	var m_count := maxi(2, int(floor(length / 1.55)))
	var step := length / float(m_count)
	var m_bm := BoxMesh.new(); m_bm.size = Vector3(0.76, 0.56, 0.90)
	var m_top := BoxMesh.new(); m_top.size = Vector3(0.40, 0.30, 0.90)
	for i in range(m_count):
		var mx := -length * 0.5 + step * (float(i) + 0.5)
		var mer := MeshInstance3D.new()
		mer.mesh = m_bm; mer.material_override = adobe_mat
		mer.position = Vector3(mx, height + 0.28, 0.0)
		g.add_child(mer)
		var mt := MeshInstance3D.new()
		mt.mesh = m_top; mt.material_override = curb_mat
		mt.position = Vector3(mx, height + 0.70, 0.0)
		g.add_child(mt)

	_add_box_col(body, Vector3(length, height + 0.6, 0.96), pos + Vector3(0.0, (height + 0.3) * 0.5, 0.0), yaw)


func _build_courtyard_arch(static_body: StaticBody3D, adobe_mat: StandardMaterial3D, wood_mat: StandardMaterial3D, pal: Dictionary, x: float, z: float, yaw: float) -> void:
	var y := BabelMath.get_terrain_height(x, z)
	_build_arch_at(self, static_body, adobe_mat, wood_mat, pal, Vector3(x, y, z), yaw, 4.4, 4.6)


func _build_arch_at(parent: Node3D, body: StaticBody3D, adobe_mat: StandardMaterial3D, wood_mat: StandardMaterial3D, pal: Dictionary, pos: Vector3, yaw: float, opening_w: float, opening_h: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)

	var pier_w := 1.25
	var pier_h := opening_h + 1.2
	var half_span := opening_w * 0.5 + pier_w * 0.5
	for sx in [-1.0, 1.0]:
		var pier := MeshInstance3D.new()
		var pbm := BoxMesh.new(); pbm.size = Vector3(pier_w, pier_h, 1.32)
		pier.mesh = pbm; pier.material_override = adobe_mat
		pier.position = Vector3(sx * half_span, pier_h * 0.5 - 0.18, 0.0)
		g.add_child(pier)
		var l_sconce := MeshInstance3D.new()
		var lm := BoxMesh.new(); lm.size = Vector3(0.18, 0.28, 0.18)
		l_sconce.mesh = lm; l_sconce.material_override = pal.lantern_glow
		l_sconce.position = Vector3(sx * (half_span - pier_w * 0.35), 2.8, 0.72)
		g.add_child(l_sconce)
		if body != null:
			var wp := pos + Vector3(sx * half_span, pier_h * 0.5, 0.0).rotated(Vector3.UP, yaw)
			_add_box_col(body, pbm.size, wp, yaw)

	# Heavy cedar lintel & lapis-trimmed mud-brick arch header above walkable opening
	var lintel := MeshInstance3D.new()
	var lbm := BoxMesh.new(); lbm.size = Vector3(opening_w + pier_w * 2.0 + 0.2, 0.36, 1.44)
	lintel.mesh = lbm; lintel.material_override = wood_mat
	lintel.position = Vector3(0.0, opening_h + 0.18, 0.0)
	g.add_child(lintel)

	var header := MeshInstance3D.new()
	var hbm := BoxMesh.new(); hbm.size = Vector3(opening_w + pier_w * 2.0 + 0.16, 1.25, 1.28)
	header.mesh = hbm; header.material_override = adobe_mat
	header.position = Vector3(0.0, opening_h + 0.96, 0.0)
	g.add_child(header)

	var frieze := MeshInstance3D.new()
	var fbm := BoxMesh.new(); fbm.size = Vector3(opening_w + 0.8, 0.26, 1.38)
	frieze.mesh = fbm; frieze.material_override = pal.lapis
	frieze.position = Vector3(0.0, opening_h + 0.95, 0.0)
	g.add_child(frieze)

	if body != null:
		var hp := pos + Vector3(0.0, opening_h + 0.8, 0.0).rotated(Vector3.UP, yaw)
		_add_box_col(body, Vector3(opening_w + pier_w * 2.0, 1.6, 1.38), hp, yaw)


func _build_plaza_walls(root: Node3D, body: StaticBody3D, adobe_mat: StandardMaterial3D, _brick_mat: StandardMaterial3D, wood_mat: StandardMaterial3D, pal: Dictionary) -> void:
	# West & East courtyard walls with grand central arched alleyways at z = 66.0
	for sx in [-1.0, 1.0]:
		var wx: float = sx * 19.15
		_add_crenellated_wall(root, body, adobe_mat, pal.dark_curb, 10.2, 2.75, Vector3(wx, PLAZA_Y, 58.3), PI * 0.5)
		_add_crenellated_wall(root, body, adobe_mat, pal.dark_curb, 10.2, 2.75, Vector3(wx, PLAZA_Y, 73.7), PI * 0.5)
		_build_arch_at(root, body, adobe_mat, wood_mat, pal, Vector3(wx, PLAZA_Y, 66.0), PI * 0.5, 4.4, 4.6)

	# Wing walls framing North & South plaza corners (leaving wide open central approach & side vistas)
	_add_crenellated_wall(root, body, adobe_mat, pal.dark_curb, 6.2, 2.55, Vector3(-16.1, PLAZA_Y, 53.3), 0.0)
	_add_crenellated_wall(root, body, adobe_mat, pal.dark_curb, 6.2, 2.55, Vector3(16.1, PLAZA_Y, 53.3), 0.0)
	_add_crenellated_wall(root, body, adobe_mat, pal.dark_curb, 7.2, 2.45, Vector3(-15.6, PLAZA_Y, 78.7), 0.0)
	_add_crenellated_wall(root, body, adobe_mat, pal.dark_curb, 7.2, 2.45, Vector3(15.6, PLAZA_Y, 78.7), 0.0)


# ---------------------------------------------------------------------------
# 2. WELLS, IRRIGATION TROUGHS & SCULPTED DATE PALM TREES
# ---------------------------------------------------------------------------

func _build_wells_and_troughs(body: StaticBody3D, mats: Dictionary, pal: Dictionary) -> void:
	var wood_mat: StandardMaterial3D = mats.wood_mat
	var water_mat: StandardMaterial3D = mats.water_mat
	var well_pts := [
		Vector2(-24.5, 66.0),
		Vector2(25.0, 64.5),
		Vector2(-42.0, 74.0),
	]
	for wp in well_pts:
		var wy := BabelMath.get_terrain_height(wp.x, wp.y)
		var g := Node3D.new()
		g.name = "StoneWaterWell"
		g.position = Vector3(wp.x, wy, wp.y)
		add_child(g)

		var drum := MeshInstance3D.new()
		var dcm := CylinderMesh.new(); dcm.top_radius = 1.25; dcm.bottom_radius = 1.38; dcm.height = 1.15; dcm.radial_segments = 12
		drum.mesh = dcm; drum.material_override = pal.limestone; drum.position.y = 0.45
		g.add_child(drum)

		var rim := MeshInstance3D.new()
		var rcm := CylinderMesh.new(); rcm.top_radius = 1.36; rcm.bottom_radius = 1.36; rcm.height = 0.16; rcm.radial_segments = 12
		rim.mesh = rcm; rim.material_override = pal.dark_curb; rim.position.y = 1.06
		g.add_child(rim)

		var surf := MeshInstance3D.new()
		var scm := CylinderMesh.new(); scm.top_radius = 1.02; scm.bottom_radius = 1.02; scm.height = 0.04; scm.radial_segments = 12
		surf.mesh = scm; surf.material_override = water_mat; surf.position.y = 1.15
		surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(surf)

		# Timber A-frame winch & shade canopy
		for sx in [-1.18, 1.18]:
			var post := MeshInstance3D.new()
			var pcm := CylinderMesh.new(); pcm.top_radius = 0.09; pcm.bottom_radius = 0.11; pcm.height = 2.6; pcm.radial_segments = 7
			post.mesh = pcm; post.material_override = wood_mat; post.position = Vector3(sx, 2.05, 0.0)
			g.add_child(post)
			_add_cyl_col(body, 0.14, 2.6, Vector3(wp.x + sx, wy + 2.05, wp.y))

		var axle := MeshInstance3D.new()
		var acm := CylinderMesh.new(); acm.top_radius = 0.08; acm.bottom_radius = 0.08; acm.height = 2.55; acm.radial_segments = 7
		axle.mesh = acm; axle.material_override = wood_mat
		axle.position = Vector3(0.0, 2.35, 0.0); axle.rotation.z = PI * 0.5
		g.add_child(axle)

		var roof := MeshInstance3D.new()
		var rfm := CylinderMesh.new(); rfm.top_radius = 0.0; rfm.bottom_radius = 2.0; rfm.height = 0.95; rfm.radial_segments = 4
		roof.mesh = rfm; roof.material_override = pal.reed
		roof.position = Vector3(0.0, 3.65, 0.0); roof.rotation.y = PI * 0.25
		g.add_child(roof)

		_add_cyl_col(body, 1.38, 1.25, Vector3(wp.x, wy + 0.55, wp.y))

	# Stone irrigation troughs filled with shimmering water
	var trough_specs := [
		{"x": -22.2, "z": 68.8, "yaw": 0.15},
		{"x": 23.0, "z": 67.8, "yaw": -0.2},
		{"x": 23.0, "z": 61.5, "yaw": 0.1},
	]
	for ts in trough_specs:
		var ty := BabelMath.get_terrain_height(ts.x, ts.z)
		var g := Node3D.new()
		g.position = Vector3(ts.x, ty, ts.z)
		g.rotation.y = ts.yaw
		add_child(g)
		var basin := MeshInstance3D.new()
		var bbm := BoxMesh.new(); bbm.size = Vector3(2.8, 0.65, 0.95)
		basin.mesh = bbm; basin.material_override = pal.limestone; basin.position.y = 0.24
		g.add_child(basin)
		var w := MeshInstance3D.new()
		var wbm := BoxMesh.new(); wbm.size = Vector3(2.42, 0.04, 0.64)
		w.mesh = wbm; w.material_override = water_mat; w.position.y = 0.59
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(w)
		_add_box_col(body, Vector3(2.8, 0.68, 0.95), Vector3(ts.x, ty + 0.24, ts.z), ts.yaw)


static func add_date_palm(
	parent: Node3D,
	body: StaticBody3D,
	pos: Vector3,
	height: float,
	lean_angle: float,
	lean_amt: float,
	bark_mat: Material,
	frond_mats: Array,
	date_mat: Material,
	seed_val: int
) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)

	var segs := 7
	var seg_h := height / float(segs)
	var cur := Vector3(0.0, -0.25, 0.0)
	var dir_x := sin(lean_angle)
	var dir_z := cos(lean_angle)

	for s in range(segs):
		var t := float(s) / float(segs)
		var t_next := float(s + 1) / float(segs)
		var next_x := dir_x * lean_amt * (t_next * t_next)
		var next_z := dir_z * lean_amt * (t_next * t_next)
		var next_y := -0.25 + float(s + 1) * seg_h
		var next := Vector3(next_x, next_y, next_z)
		var diff := next - cur
		var seg_len := diff.length()
		var mid := (cur + next) * 0.5

		var seg_mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = lerpf(0.42, 0.19, t)
		cm.top_radius = lerpf(0.42, 0.19, t_next) * 1.05
		cm.height = seg_len + 0.08
		cm.radial_segments = 8
		seg_mi.mesh = cm
		seg_mi.material_override = bark_mat
		seg_mi.position = mid
		var up := diff.normalized()
		if absf(up.dot(Vector3.UP)) < 0.999:
			var axis := Vector3.UP.cross(up).normalized()
			var ang := acos(clampf(Vector3.UP.dot(up), -1.0, 1.0))
			seg_mi.basis = Basis(axis, ang)
		g.add_child(seg_mi)

		# Solid collider along lower trunk so player cannot walk through trees
		if body != null and s < 4:
			_add_static_cyl_col(body, lerpf(0.42, 0.24, t), seg_len + 0.1, pos + mid)

		cur = next

	# Crown root node (returned so caller can sway fronds gently in update())
	var crown := Node3D.new()
	crown.position = cur
	g.add_child(crown)

	# Hanging date clusters beneath crown
	for dc in range(3):
		var a := float(dc) * TAU / 3.0 + float(seed_val) * 0.4
		var cluster := MeshInstance3D.new()
		var dm := SphereMesh.new(); dm.radius = 0.24; dm.height = 0.56; dm.radial_segments = 7; dm.rings = 4
		cluster.mesh = dm; cluster.material_override = date_mat
		cluster.position = Vector3(sin(a) * 0.36, -0.34, cos(a) * 0.36)
		crown.add_child(cluster)

	# 3-layer arching palm frond crown (16 fronds total in natural olive-green shades)
	var layers := [
		{"count": 6, "len": 3.4, "pitch": 0.42, "droop": 0.58, "y": 0.18, "mat_idx": 0},
		{"count": 6, "len": 3.8, "pitch": 0.08, "droop": 0.68, "y": 0.05, "mat_idx": 1},
		{"count": 4, "len": 2.9, "pitch": -0.38, "droop": 0.44, "y": 0.34, "mat_idx": 2},
	]
	for li in range(layers.size()):
		var l: Dictionary = layers[li]
		var f_mat: Material = frond_mats[int(l.mat_idx) % frond_mats.size()]
		var cnt: int = int(l.count)
		for fi in range(cnt):
			var yaw := float(fi) / float(cnt) * TAU + float(li) * 0.52 + float(seed_val) * 0.31
			var blade_holder := Node3D.new()
			blade_holder.rotation.y = yaw
			blade_holder.position.y = float(l.y)
			crown.add_child(blade_holder)

			# Two-segment gracefully drooping blade
			var b1 := MeshInstance3D.new()
			var b1m := BoxMesh.new(); b1m.size = Vector3(0.58, 0.05, float(l.len) * 0.52)
			b1.mesh = b1m; b1.material_override = f_mat
			b1.position = Vector3(0.0, sin(float(l.pitch)) * float(l.len) * 0.24, cos(float(l.pitch)) * float(l.len) * 0.26)
			b1.rotation.x = -float(l.pitch)
			blade_holder.add_child(b1)

			var b2 := MeshInstance3D.new()
			var b2m := BoxMesh.new(); b2m.size = Vector3(0.36, 0.04, float(l.len) * 0.54)
			b2.mesh = b2m; b2.material_override = f_mat
			var tip_y := sin(float(l.pitch)) * float(l.len) * 0.48 - sin(float(l.droop)) * float(l.len) * 0.24
			var tip_z := cos(float(l.pitch)) * float(l.len) * 0.50 + cos(float(l.droop)) * float(l.len) * 0.25
			b2.position = Vector3(0.0, tip_y, tip_z)
			b2.rotation.x = float(l.droop)
			blade_holder.add_child(b2)

	return crown


static func _add_static_cyl_col(parent: StaticBody3D, radius: float, height: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = radius
	cy.height = height
	cs.shape = cy
	cs.position = pos
	parent.add_child(cs)


func _build_settlement_palms(body: StaticBody3D, pal: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "OasisDatePalms"
	add_child(root)

	var frond_mats := [pal.palm_frond_a, pal.palm_frond_b, pal.palm_frond_c]
	# 30 carefully positioned oasis, market plaza, avenue & village courtyard date palms
	var specs := [
		# Market plaza outer corners & west/east oasis rings
		Vector2(-22.5, 55.5), Vector2(-24.0, 61.5), Vector2(-26.5, 69.5), Vector2(-23.0, 76.5),
		Vector2(-21.0, 82.0), Vector2(-17.5, 83.5), Vector2(22.5, 55.5), Vector2(24.5, 61.0),
		Vector2(27.0, 69.0), Vector2(23.2, 76.0), Vector2(21.0, 82.0), Vector2(16.8, 83.8),
		# Flanking northern ceremonial avenue to the Tower South Portal
		Vector2(-9.8, 49.5), Vector2(9.8, 49.5), Vector2(-13.5, 47.0), Vector2(13.5, 47.0),
		# Framing the southern approach from the Overlook Ridge
		Vector2(-8.5, 84.5), Vector2(8.5, 84.5), Vector2(-11.0, 91.5), Vector2(11.5, 92.0),
		# Kiln yard oasis & puddles
		Vector2(-37.5, 68.5), Vector2(-46.5, 72.5), Vector2(-34.0, 56.0),
		# Eastern village courtyard gardens
		Vector2(31.0, 62.5), Vector2(36.0, 67.5), Vector2(40.5, 59.0), Vector2(32.0, 77.5),
		# Northern & flank garden accents around the tower
		Vector2(-48.0, 32.0), Vector2(48.0, 28.0), Vector2(42.0, -34.0),
	]
	for i in range(specs.size()):
		var p: Vector2 = specs[i]
		var y := BabelMath.get_terrain_height(p.x, p.y)
		var h := 7.6 + float(i % 4) * 1.45
		var lean_a := float(i) * 1.9 + 0.4
		var lean_amt := 0.85 + float(i % 3) * 0.48
		var crown := add_date_palm(root, body, Vector3(p.x, y, p.y), h, lean_a, lean_amt, pal.palm_bark, frond_mats, pal.date_mat, i + 1)
		_palm_crowns.append({"node": crown, "phase": float(i) * 0.83})


# ---------------------------------------------------------------------------
# 3. KILNS & SMOKE
# ---------------------------------------------------------------------------

func _build_kilns(static_body: StaticBody3D, adobe_mat: StandardMaterial3D, cloud_tex: Texture2D) -> void:
	var kiln_configs := [
		{"x": -58.0, "z": 72.0, "s": 1.28, "dark": true, "count": 10},
		{"x": -49.0, "z": 80.0, "s": 1.08, "dark": false, "count": 9},
		{"x": -72.0, "z": 62.0, "s": 1.15, "dark": false, "count": 8},
		{"x": -78.0, "z": 32.0, "s": 1.25, "dark": true, "count": 10},
		{"x": -94.0, "z": 18.0, "s": 1.12, "dark": true, "count": 9},
		{"x": -88.0, "z": -8.0, "s": 1.06, "dark": false, "count": 8},
		{"x": -108.0, "z": 46.0, "s": 1.12, "dark": false, "count": 8},
		{"x": 76.0, "z": 24.0, "s": 1.18, "dark": true, "count": 9},
		{"x": 92.0, "z": 40.0, "s": 1.08, "dark": false, "count": 8},
		{"x": 108.0, "z": 16.0, "s": 1.15, "dark": false, "count": 8},
		{"x": 86.0, "z": -18.0, "s": 1.02, "dark": true, "count": 7},
		{"x": -52.0, "z": -92.0, "s": 1.08, "dark": true, "count": 7},
	]
	var kiln_mesh := _make_kiln_mesh()
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.54, 0.19)

	for ki in range(kiln_configs.size()):
		var kc: Dictionary = kiln_configs[ki]
		var y := BabelMath.get_terrain_height(kc.x, kc.z)
		var yaw := atan2(-kc.x, -kc.z) + PI * 0.7
		var s: float = kc.s

		var kg := Node3D.new()
		kg.position = Vector3(kc.x, y - 0.15, kc.z)
		kg.rotation.y = yaw
		kg.scale = Vector3.ONE * s

		var dome := MeshInstance3D.new()
		dome.mesh = kiln_mesh
		dome.material_override = adobe_mat
		kg.add_child(dome)

		var firebox := MeshInstance3D.new()
		var fb := BoxMesh.new(); fb.size = Vector3(1.6, 1.9, 1.4)
		firebox.mesh = fb; firebox.material_override = adobe_mat
		firebox.position = Vector3(0.0, 0.95, 2.95)
		kg.add_child(firebox)

		var glow := MeshInstance3D.new()
		var gb := BoxMesh.new(); gb.size = Vector3(0.95, 1.25, 0.3)
		glow.mesh = gb; glow.material_override = glow_mat
		glow.position = Vector3(0.0, 0.72, 3.6)
		kg.add_child(glow)

		var skirt := MeshInstance3D.new()
		var sb := BoxMesh.new(); sb.size = Vector3(4.6, 1.5, 2.8)
		skirt.mesh = sb; skirt.material_override = adobe_mat
		skirt.position = Vector3(-1.6, 0.75, 1.2)
		kg.add_child(skirt)
		add_child(kg)

		_add_cyl_col(static_body, 3.3 * s, 8.8 * s, Vector3(kc.x, y + 4.2 * s, kc.z))

		var count: int = kc.count
		for p in range(count):
			var sp := Sprite3D.new()
			sp.texture = cloud_tex
			sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sp.shaded = false
			sp.transparent = true
			var base_col := Color(0.18, 0.17, 0.16) if kc.dark else Color(0.92, 0.90, 0.86)
			sp.modulate = base_col
			add_child(sp)
			_smoke.append({
				"node": sp,
				"ox": kc.x,
				"oy": y + 8.7 * s,
				"oz": kc.z,
				"phase": float(p) / float(count) + float(ki) * 0.13,
				"max_h": 28.0 + (12.0 if kc.dark else 4.0),
				"drift_x": -14.0 if kc.dark else 13.0,
				"drift_z": -3.5,
				"base_scale": 4.4 * s,
				"dark": kc.dark,
				"color": base_col,
			})


# ---------------------------------------------------------------------------
# 4. UPGRADED MUD-BRICK VILLAGE HOUSES
# ---------------------------------------------------------------------------

func _build_village_houses(static_body: StaticBody3D, adobe_mat: StandardMaterial3D, wood_mat: StandardMaterial3D, pal: Dictionary) -> void:
	var houses: Array = []
	var add_cluster := func(cx: float, cz: float, cnt: int, sx: float, sz: float):
		for i in range(cnt):
			var hx := cx + (sin(float(i) * 12.9898 + cx) * 0.5) * sx * 2.0
			var hz := cz + (cos(float(i) * 78.233 + cz) * 0.5) * sz * 2.0
			if sqrt(hx * hx + hz * hz) < 56.0:
				continue
			if absf(hx) < 25.0 and hz > 44.0 and hz < 92.0:
				continue
			if absf(hx - 14.0) < 12.0 and hz > 40.0 and hz < 110.0:
				continue
			if hx > 30.0 and hx < 86.0 and hz > 92.0 and hz < 145.0:
				continue
			houses.append({
				"x": hx, "z": hz,
				"w": 4.8 + float(i % 4) * 1.4,
				"h": 3.4 + float(i % 3) * 1.25,
				"d": 4.6 + float((i + 1) % 3) * 1.35,
				"yaw": fmod(float(i) * 0.57, PI),
			})
	add_cluster.call(-112.0, 24.0, 34, 42.0, 48.0)
	add_cluster.call(-132.0, -26.0, 26, 36.0, 40.0)
	add_cluster.call(108.0, 12.0, 34, 38.0, 44.0)
	add_cluster.call(128.0, -38.0, 28, 36.0, 38.0)
	add_cluster.call(52.0, 74.0, 6, 16.0, 12.0)
	add_cluster.call(0.0, -108.0, 28, 60.0, 28.0)

	var house_mat := adobe_mat.duplicate() as StandardMaterial3D
	house_mat.vertex_color_use_as_albedo = true
	var house_tints := [
		Color(1.00, 0.94, 0.85),
		Color(0.92, 0.82, 0.69),
		Color(0.86, 0.72, 0.58),
		Color(0.97, 0.88, 0.76),
	]

	var h_box := BoxMesh.new(); h_box.size = Vector3.ONE; h_box.material = house_mat
	var parapet_mat := StandardMaterial3D.new(); parapet_mat.albedo_color = Color(0.58, 0.45, 0.31); parapet_mat.roughness = 0.95; parapet_mat.cull_mode = BaseMaterial3D.CULL_BACK
	var r_box := BoxMesh.new(); r_box.size = Vector3.ONE; r_box.material = parapet_mat
	var door_mat := StandardMaterial3D.new(); door_mat.albedo_color = Color(0.14, 0.10, 0.06); door_mat.roughness = 0.98; door_mat.cull_mode = BaseMaterial3D.CULL_BACK
	var d_box := BoxMesh.new(); d_box.size = Vector3.ONE; d_box.material = door_mat
	var beam_box := BoxMesh.new(); beam_box.size = Vector3.ONE; beam_box.material = wood_mat
	var win_box := BoxMesh.new(); win_box.size = Vector3.ONE; win_box.material = door_mat
	var lan_box := BoxMesh.new(); lan_box.size = Vector3.ONE; lan_box.material = pal.lantern_glow

	var n := houses.size()
	var h_mm := MultiMesh.new(); h_mm.transform_format = MultiMesh.TRANSFORM_3D; h_mm.use_colors = true; h_mm.mesh = h_box; h_mm.instance_count = n
	var r_mm := MultiMesh.new(); r_mm.transform_format = MultiMesh.TRANSFORM_3D; r_mm.mesh = r_box; r_mm.instance_count = n * 4
	var d_mm := MultiMesh.new(); d_mm.transform_format = MultiMesh.TRANSFORM_3D; d_mm.mesh = d_box; d_mm.instance_count = n
	var b_mm := MultiMesh.new(); b_mm.transform_format = MultiMesh.TRANSFORM_3D; b_mm.mesh = beam_box; b_mm.instance_count = n * 3
	var w_mm := MultiMesh.new(); w_mm.transform_format = MultiMesh.TRANSFORM_3D; w_mm.mesh = win_box; w_mm.instance_count = n * 2
	var lan_count := maxi(1, int(ceil(float(n) / 2.0)))
	var l_mm := MultiMesh.new(); l_mm.transform_format = MultiMesh.TRANSFORM_3D; l_mm.mesh = lan_box; l_mm.instance_count = lan_count
	var ladder_indices: Array = []

	var l_ptr := 0
	for i in range(n):
		var hp: Dictionary = houses[i]
		var hy := BabelMath.get_terrain_height(hp.x, hp.z)
		var yaw: float = hp.yaw
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0))
		var w: float = hp.w
		var h: float = hp.h
		var d: float = hp.d
		var pos := Vector3(hp.x, hy + h * 0.5 - 0.18, hp.z)
		h_mm.set_instance_transform(i, Transform3D(basis.scaled_local(Vector3(w, h, d)), pos))
		h_mm.set_instance_color(i, house_tints[i % house_tints.size()])

		# 4-sided raised roof parapet rim (real recessed rooftop!)
		var py := hy + h + 0.04
		var p_t := 0.34
		var p_h := 0.52
		r_mm.set_instance_transform(i * 4 + 0, Transform3D(basis.scaled_local(Vector3(w + 0.18, p_h, p_t)), Vector3(hp.x, py, hp.z) + basis * Vector3(0.0, 0.0, d * 0.5 - p_t * 0.35)))
		r_mm.set_instance_transform(i * 4 + 1, Transform3D(basis.scaled_local(Vector3(w + 0.18, p_h, p_t)), Vector3(hp.x, py, hp.z) + basis * Vector3(0.0, 0.0, -d * 0.5 + p_t * 0.35)))
		r_mm.set_instance_transform(i * 4 + 2, Transform3D(basis.scaled_local(Vector3(p_t, p_h, d - 0.2)), Vector3(hp.x, py, hp.z) + basis * Vector3(w * 0.5 - p_t * 0.35, 0.0, 0.0)))
		r_mm.set_instance_transform(i * 4 + 3, Transform3D(basis.scaled_local(Vector3(p_t, p_h, d - 0.2)), Vector3(hp.x, py, hp.z) + basis * Vector3(-w * 0.5 + p_t * 0.35, 0.0, 0.0)))

		# Doorway alcove on front (+Z local)
		d_mm.set_instance_transform(i, Transform3D(basis.scaled_local(Vector3(1.12, 2.02, 0.24)), Vector3(hp.x, hy + 0.88, hp.z) + basis * Vector3(0.0, 0.0, d * 0.5 + 0.05)))

		# Projecting cedar roof vigas/beams along front facade
		for bi in range(3):
			var bx := (float(bi) - 1.0) * (w * 0.30)
			b_mm.set_instance_transform(i * 3 + bi, Transform3D(basis.scaled_local(Vector3(0.18, 0.18, 0.72)), Vector3(hp.x, hy + h - 0.38, hp.z) + basis * Vector3(bx, 0.0, d * 0.5 + 0.22)))

		# Twin upper window alcoves
		for wi in range(2):
			var wx := (float(wi) * 2.0 - 1.0) * (w * 0.26)
			w_mm.set_instance_transform(i * 2 + wi, Transform3D(basis.scaled_local(Vector3(0.72, 0.78, 0.18)), Vector3(hp.x, hy + h * 0.66, hp.z) + basis * Vector3(wx, 0.0, d * 0.5 + 0.05)))

		# Warm glowing doorway lanterns on every second house
		if i % 2 == 0 and l_ptr < lan_count:
			l_mm.set_instance_transform(l_ptr, Transform3D(basis.scaled_local(Vector3(0.24, 0.34, 0.20)), Vector3(hp.x, hy + 2.05, hp.z) + basis * Vector3(0.88, 0.0, d * 0.5 + 0.18)))
			l_ptr += 1

		# Wooden rooftop ladder on every 4th house
		if i % 4 == 0:
			ladder_indices.append({"pos": Vector3(hp.x, hy, hp.z), "yaw": yaw, "w": w, "h": h, "d": d})

		_add_box_col(static_body, Vector3(w, h + 0.25, d), Vector3(hp.x, hy + (h + 0.2) * 0.5 - 0.18, hp.z), yaw)

	for pair in [
		["VillageHouses", h_mm], ["VillageParapets", r_mm], ["VillageDoors", d_mm],
		["VillageRoofBeams", b_mm], ["VillageWindows", w_mm], ["VillageLanterns", l_mm],
	]:
		var mmi := MultiMeshInstance3D.new()
		mmi.name = pair[0]
		mmi.multimesh = pair[1]
		add_child(mmi)

	# Leaning wooden roof access ladders
	var rail_m := BoxMesh.new(); rail_m.size = Vector3(0.09, 1.0, 0.09); rail_m.material = wood_mat
	var rung_m := BoxMesh.new(); rung_m.size = Vector3(0.66, 0.07, 0.07); rung_m.material = wood_mat
	for ld in ladder_indices:
		var lg := Node3D.new()
		lg.position = ld.pos
		lg.rotation.y = ld.yaw
		var lh: float = float(ld.h) + 0.65
		var l_node := Node3D.new()
		l_node.position = Vector3(-float(ld.w) * 0.30, lh * 0.46, float(ld.d) * 0.5 + 0.68)
		l_node.rotation.x = -0.24
		for sx in [-0.30, 0.30]:
			var rail := MeshInstance3D.new()
			rail.mesh = rail_m; rail.scale.y = lh; rail.position.x = sx
			l_node.add_child(rail)
		for ri in range(6):
			var rung := MeshInstance3D.new()
			rung.mesh = rung_m; rung.position.y = -lh * 0.38 + float(ri) * (lh * 0.15)
			l_node.add_child(rung)
		lg.add_child(l_node)
		add_child(lg)


# ---------------------------------------------------------------------------
# 5. EXISTING HELPERS
# ---------------------------------------------------------------------------

func _make_kiln_mesh() -> ArrayMesh:
	var profile := [
		Vector2(3.4, 0.0), Vector2(3.3, 1.4), Vector2(2.8, 3.2),
		Vector2(2.0, 5.2), Vector2(1.25, 7.2), Vector2(0.85, 8.8), Vector2(0.65, 9.2),
	]
	var segs := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size() - 1):
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		for s in range(segs):
			var a0 := float(s) / float(segs) * TAU
			var a1 := float(s + 1) / float(segs) * TAU
			var v00 := Vector3(sin(a0) * p0.x, p0.y, cos(a0) * p0.x)
			var v10 := Vector3(sin(a1) * p0.x, p0.y, cos(a1) * p0.x)
			var v01 := Vector3(sin(a0) * p1.x, p1.y, cos(a0) * p1.x)
			var v11 := Vector3(sin(a1) * p1.x, p1.y, cos(a1) * p1.x)
			# CW outward winding
			st.add_vertex(v00); st.add_vertex(v01); st.add_vertex(v10)
			st.add_vertex(v10); st.add_vertex(v01); st.add_vertex(v11)
	st.generate_normals()
	return st.commit()


func _add_tent(body: StaticBody3D, wood_mat: StandardMaterial3D, tent_mat: StandardMaterial3D, x: float, z: float, yaw: float) -> void:
	var ty := BabelMath.get_terrain_height(x, z)
	var g := Node3D.new()
	g.position = Vector3(x, ty, z)
	g.rotation.y = yaw

	var canopy := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 4.4; cm.height = 2.2; cm.radial_segments = 4
	canopy.mesh = cm
	canopy.material_override = tent_mat
	canopy.position.y = 3.2
	canopy.rotation.y = PI * 0.25
	canopy.scale = Vector3(6.2 / 6.0, 1.0, 5.2 / 6.0)
	g.add_child(canopy)

	var pc := CylinderMesh.new(); pc.top_radius = 0.08; pc.bottom_radius = 0.1; pc.height = 3.0; pc.radial_segments = 6
	for p in [Vector2(-2.5, -2.1), Vector2(2.5, -2.1), Vector2(-2.5, 2.1), Vector2(2.5, 2.1)]:
		var pole := MeshInstance3D.new()
		pole.mesh = pc; pole.material_override = wood_mat
		pole.position = Vector3(p.x, 1.4, p.y)
		g.add_child(pole)
		var wp := Vector3(x, ty + 1.4, z) + Vector3(p.x, 0.0, p.y).rotated(Vector3.UP, yaw)
		_add_cyl_col(body, 0.18, 3.0, wp)
	add_child(g)


func _add_log_pile(body: StaticBody3D, wood_mat: StandardMaterial3D, x: float, z: float, yaw: float) -> void:
	var ly := BabelMath.get_terrain_height(x, z)
	var g := Node3D.new()
	g.position = Vector3(x, ly, z)
	g.rotation.y = yaw
	var lc := CylinderMesh.new(); lc.top_radius = 0.28; lc.bottom_radius = 0.3; lc.height = 6.2; lc.radial_segments = 8
	for row in range(3):
		for col in range(5 - row):
			var lm := MeshInstance3D.new()
			lm.mesh = lc; lm.material_override = wood_mat
			lm.position = Vector3(0.0, 0.28 + float(row) * 0.48, (float(col) - float(4 - row) * 0.5) * 0.58)
			lm.rotation.z = PI * 0.5
			g.add_child(lm)
	add_child(g)
	_add_box_col(body, Vector3(6.2, 1.5, 2.9), Vector3(x, ly + 0.75, z), yaw)


func _add_cart(body: StaticBody3D, wood_mat: StandardMaterial3D, x: float, z: float, yaw: float) -> void:
	var cy := BabelMath.get_terrain_height(x, z)
	var g := Node3D.new()
	g.position = Vector3(x, cy, z)
	g.rotation.y = yaw

	var bed := MeshInstance3D.new()
	var bb := BoxMesh.new(); bb.size = Vector3(2.1, 0.3, 3.8)
	bed.mesh = bb; bed.material_override = wood_mat; bed.position.y = 0.95
	g.add_child(bed)

	var rail_m := BoxMesh.new(); rail_m.size = Vector3(0.14, 0.7, 3.7)
	for sx in [-0.95, 0.95]:
		var rail := MeshInstance3D.new()
		rail.mesh = rail_m; rail.material_override = wood_mat
		rail.position = Vector3(sx, 1.38, 0.0)
		g.add_child(rail)

	var wheel_mat := StandardMaterial3D.new(); wheel_mat.albedo_color = Color(0.27, 0.20, 0.12); wheel_mat.roughness = 0.92
	var wc := CylinderMesh.new(); wc.top_radius = 0.68; wc.bottom_radius = 0.68; wc.height = 0.2; wc.radial_segments = 10
	for wp in [Vector2(-1.12, -1.1), Vector2(1.12, -1.1), Vector2(-1.12, 1.15), Vector2(1.12, 1.15)]:
		var w := MeshInstance3D.new()
		w.mesh = wc; w.material_override = wheel_mat
		w.position = Vector3(wp.x, 0.68, wp.y)
		w.rotation.z = PI * 0.5
		g.add_child(w)
	add_child(g)
	_add_box_col(body, Vector3(2.4, 1.75, 4.0), Vector3(x, cy + 0.88, z), yaw)


# ---------------------------------------------------------------------------
# UPDATE LOOP
# ---------------------------------------------------------------------------

func update(elapsed: float) -> void:
	for sp_data in _smoke:
		var sp: Sprite3D = sp_data.node
		var life := fmod(sp_data.phase + elapsed * 0.055, 1.0)
		var curve := pow(life, 1.35)
		sp.position = Vector3(
			sp_data.ox + curve * sp_data.drift_x + sin(elapsed * 0.9 + sp_data.phase * 12.0) * life * 2.2,
			sp_data.oy + life * sp_data.max_h,
			sp_data.oz + curve * sp_data.drift_z
		)
		var sc: float = sp_data.base_scale * (0.55 + life * 2.65)
		sp.pixel_size = sc / 100.0
		var fade_in := minf(1.0, life * 6.0)
		var fade_out := maxf(0.0, 1.0 - pow(life, 1.4))
		var col: Color = sp_data.color
		col.a = fade_in * fade_out * (0.68 if sp_data.dark else 0.58)
		sp.modulate = col

	for fl in _flames:
		var fo: MeshInstance3D = fl.outer
		var fc: MeshInstance3D = fl.core
		var ph: float = float(fl.phase)
		var pulse := 1.0 + sin(elapsed * 7.8 + ph) * 0.14 + sin(elapsed * 15.3 + ph * 1.9) * 0.07
		fo.scale = Vector3(0.95 + sin(elapsed * 5.2 + ph) * 0.08, pulse, 0.95 + cos(elapsed * 6.1 + ph) * 0.08)
		fc.scale = Vector3(1.0, 0.92 + sin(elapsed * 10.4 + ph * 1.3) * 0.16, 1.0)

	for bn in _banners:
		var piv: Node3D = bn.pivot
		var ph: float = float(bn.phase)
		piv.rotation.x = 0.09 + sin(elapsed * 2.1 + ph) * 0.08 + sin(elapsed * 4.3 + ph * 0.7) * 0.03
		piv.rotation.z = sin(elapsed * 1.6 + ph * 1.4) * 0.05

	for pc in _palm_crowns:
		var cr: Node3D = pc.node
		var ph: float = float(pc.phase)
		cr.rotation.z = sin(elapsed * 0.95 + ph) * 0.028
		cr.rotation.x = cos(elapsed * 0.72 + ph * 1.3) * 0.022

	if _fountain_water_mat:
		_fountain_water_mat.uv1_offset = Vector3(elapsed * 0.06, -elapsed * 0.11, 0.0)

	for fd in _fountain_drops:
		var dn: MeshInstance3D = fd.node
		var life := fmod(elapsed * 1.15 + float(fd.phase), 1.0)
		var a: float = float(fd.angle) + elapsed * 0.25
		if int(fd.tier) == 0:
			var r := 0.18 + life * 0.78
			var y := 2.38 + sin(life * PI) * 0.42 - life * 0.72
			dn.position = Vector3(sin(a) * r, y, cos(a) * r)
		else:
			var r := 0.86 + life * 0.92
			var y := 1.64 - life * life * 0.94
			dn.position = Vector3(sin(a) * r, y, cos(a) * r)

	for i in range(_market_lights.size()):
		var ml: Dictionary = _market_lights[i]
		var l: OmniLight3D = ml.light
		l.light_energy = float(ml.base) * (0.95 + sin(elapsed * 6.0 + float(i) * 1.7) * 0.05)