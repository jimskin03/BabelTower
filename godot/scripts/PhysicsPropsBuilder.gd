class_name PhysicsPropsBuilder
extends Node3D

signal prop_impacted(intensity: float)

const MAX_THROWN := 24
const IMPACT_COOLDOWN := 0.09

var _mats: Dictionary
var _stone_phys_mat: PhysicsMaterial
var _wood_phys_mat: PhysicsMaterial
var _clay_phys_mat: PhysicsMaterial

var _stone_variants: Array[StandardMaterial3D] = []
var _brick_variants: Array[StandardMaterial3D] = []
var _ceramic_variants: Array[StandardMaterial3D] = []
var _wood_dark_mat: StandardMaterial3D
var _bronze_trim_mat: StandardMaterial3D

var _initial_group: Node3D
var _thrown_group: Node3D
var _thrown_ring: Array[RigidBody3D] = []
var _impact_times: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func build(mats: Dictionary) -> void:
	_mats = mats
	_rng.seed = 42079

	_stone_phys_mat = PhysicsMaterial.new()
	_stone_phys_mat.friction = 0.82
	_stone_phys_mat.bounce = 0.08

	_wood_phys_mat = PhysicsMaterial.new()
	_wood_phys_mat.friction = 0.62
	_wood_phys_mat.bounce = 0.14

	_clay_phys_mat = PhysicsMaterial.new()
	_clay_phys_mat.friction = 0.70
	_clay_phys_mat.bounce = 0.09

	_build_material_variants()

	_initial_group = Node3D.new()
	_initial_group.name = "InitialPhysicsProps"
	add_child(_initial_group)

	_thrown_group = Node3D.new()
	_thrown_group.name = "ThrownPhysicsProps"
	add_child(_thrown_group)

	_spawn_all_initial_props()


func _tint_variant(base_mat: Material, tint: Color, roughness_delta: float = 0.0) -> StandardMaterial3D:
	if base_mat is StandardMaterial3D:
		var m := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.albedo_color = m.albedo_color * tint
		m.roughness = clampf(m.roughness + roughness_delta, 0.05, 1.0)
		return m
	var fallback := StandardMaterial3D.new()
	fallback.albedo_color = tint
	fallback.roughness = 0.86
	return fallback


func _build_material_variants() -> void:
	_stone_variants.clear()
	_brick_variants.clear()
	_ceramic_variants.clear()

	# Warm Babylonian sandstone masonry variation (subtle, cohesive)
	for spec in [
		[Color(1.00, 0.98, 0.94), 0.00],
		[Color(0.95, 0.89, 0.80), 0.03],
		[Color(1.02, 0.94, 0.84), -0.02],
		[Color(0.90, 0.84, 0.76), 0.05],
	]:
		_stone_variants.append(_tint_variant(_mats.get("ext_mat"), spec[0], spec[1]))

	for spec in [
		[Color(1.00, 0.95, 0.88), 0.00],
		[Color(0.94, 0.84, 0.73), 0.04],
		[Color(0.89, 0.79, 0.68), 0.02],
	]:
		_brick_variants.append(_tint_variant(_mats.get("brick_mat"), spec[0], spec[1]))

	for spec in [
		[Color(1.00, 0.96, 0.90), 0.00],
		[Color(0.92, 0.76, 0.64), 0.05],
		[Color(0.86, 0.82, 0.74), -0.06],
	]:
		_ceramic_variants.append(_tint_variant(_mats.get("ceramic_mat"), spec[0], spec[1]))

	_wood_dark_mat = _tint_variant(_mats.get("wood_mat"), Color(0.72, 0.64, 0.56), 0.06)

	if _mats.has("bronze_mat") and _mats.bronze_mat is StandardMaterial3D:
		_bronze_trim_mat = _tint_variant(_mats.bronze_mat, Color(0.88, 0.82, 0.74), 0.08)
	else:
		_bronze_trim_mat = StandardMaterial3D.new()
		_bronze_trim_mat.albedo_color = Color(0.46, 0.36, 0.22)
		_bronze_trim_mat.metallic = 0.68
		_bronze_trim_mat.roughness = 0.44


func reset_props() -> void:
	for c in _initial_group.get_children():
		c.queue_free()
	for b in _thrown_ring:
		if is_instance_valid(b):
			b.queue_free()
	_thrown_ring.clear()
	_impact_times.clear()
	_rng.seed = 42079
	_spawn_all_initial_props()


func _spawn_all_initial_props() -> void:
	# 1. Sandstone block pyramid near Overlook Ridge (offset to side so vista stays clean)
	var ov_y := BabelMath.get_terrain_height(31.5, 146.5)
	_spawn_block_pyramid(Vector3(31.5, ov_y + 0.05, 146.5), 3, 1.05, 0.72, 0.85, _stone_variants, 24.0)
	_spawn_barrel(Vector3(34.6, BabelMath.get_terrain_height(34.6, 147.8) + 0.52, 147.8))

	# 2. Mud-brick stack, crates & barrels near Kilns & Construction Yard (WP2)
	var ky := BabelMath.get_terrain_height(-24.0, 100.0)
	_spawn_block_pyramid(Vector3(-24.0, ky + 0.05, 100.0), 3, 0.95, 0.65, 0.75, _brick_variants, 21.0)
	_spawn_crate(Vector3(-19.5, BabelMath.get_terrain_height(-19.5, 101.0) + 0.5, 101.0), 0.95)
	_spawn_crate(Vector3(-18.2, BabelMath.get_terrain_height(-18.2, 102.2) + 0.46, 102.2), 0.86)
	_spawn_barrel(Vector3(-20.4, BabelMath.get_terrain_height(-20.4, 103.0) + 0.52, 103.0))
	_spawn_barrel(Vector3(-19.4, BabelMath.get_terrain_height(-19.4, 103.5) + 0.52, 103.5))

	# 3. Rolling cedar logs near the yard
	var ly := BabelMath.get_terrain_height(-26.0, 104.0)
	for i in range(3):
		var rad := 0.27 + float(i % 2) * 0.03
		var lng := 3.1 + float(i) * 0.16
		_spawn_rolling_log(Vector3(-26.0 + float(i) * 0.68, ly + 0.4, 104.0), rad, lng)

	# 4. Grand Atrium interactive stone blocks, barrels & clay amphorae (WP3)
	_spawn_block_pyramid(Vector3(10.5, 0.1, 24.5), 2, 0.9, 0.72, 0.9, _stone_variants, 22.0)
	_spawn_barrel(Vector3(-7.4, 0.52, 25.4))
	_spawn_barrel(Vector3(-8.3, 0.52, 26.2))
	for i in range(4):
		var ap_list := [
			Vector3(2.2, 0.58, 25.0),
			Vector3(3.1, 0.58, 24.2),
			Vector3(9.4, 0.58, 27.6),
			Vector3(-6.2, 0.58, 26.8),
		]
		_spawn_amphora(ap_list[i], i % _ceramic_variants.size())

	# 5. Portal entrance crates & dressed sandstone blocks
	for px in [-6.8, 6.8]:
		_spawn_crate(Vector3(px, 0.52, 46.5), 0.96)
		_spawn_sandstone_block(
			Vector3(px, 1.48, 46.5),
			Vector3(0.85, 0.65, 0.85),
			_stone_variants[_rng.randi() % _stone_variants.size()],
			18.0
		)


func _spawn_block_pyramid(base_pos: Vector3, layers: int, w: float, h: float, d: float, mat_pool: Array[StandardMaterial3D], base_mass: float) -> void:
	for row in range(layers):
		var count := layers - row
		for col in range(count):
			var ox := (float(col) - float(count - 1) * 0.5) * (w + 0.08)
			var oy := (float(row) + 0.5) * (h + 0.02)
			var scale_w := w * _rng.randf_range(0.97, 1.03)
			var scale_d := d * _rng.randf_range(0.96, 1.04)
			var mat: StandardMaterial3D = mat_pool[_rng.randi() % mat_pool.size()]
			var block_mass := base_mass * (scale_w * scale_d) / (w * d)
			_spawn_sandstone_block(base_pos + Vector3(ox, oy, 0.0), Vector3(scale_w, h, scale_d), mat, block_mass)


func _add_beveled_block_visuals(parent: Node3D, size: Vector3, mat: StandardMaterial3D) -> void:
	# Core ashlar slab
	var core := MeshInstance3D.new()
	var core_bm := BoxMesh.new()
	core_bm.size = Vector3(size.x, size.y * 0.82, size.z)
	core.mesh = core_bm
	core.material_override = mat
	parent.add_child(core)

	# Dressed top & bottom bevel caps for rich masonry silhouette
	var cap_h := size.y * 0.095
	var cap_size := Vector3(size.x * 0.93, cap_h, size.z * 0.93)
	var cap_bm := BoxMesh.new()
	cap_bm.size = cap_size
	for sign_y in [-1.0, 1.0]:
		var cap := MeshInstance3D.new()
		cap.mesh = cap_bm
		cap.material_override = mat
		cap.position.y = sign_y * (size.y * 0.5 - cap_h * 0.5)
		parent.add_child(cap)


func _spawn_sandstone_block(pos: Vector3, size: Vector3, mat: StandardMaterial3D, mass_val: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "SandstoneBlock"
	rb.collision_layer = 2 # Props
	rb.collision_mask = 1 | 2 | 4 | 8
	rb.mass = mass_val
	rb.linear_damp = 0.03
	rb.angular_damp = 0.06
	rb.physics_material_override = _stone_phys_mat
	rb.position = pos

	_add_beveled_block_visuals(rb, size, mat)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	rb.add_child(cs)

	_initial_group.add_child(rb)
	_hook_impact(rb)
	return rb


func _spawn_crate(pos: Vector3, side: float = 0.95) -> RigidBody3D:
	var size := Vector3(side, side, side)
	var rb := RigidBody3D.new()
	rb.name = "WoodenCrate"
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4 | 8
	rb.mass = 10.5 * (side * side * side) / (0.95 * 0.95 * 0.95)
	rb.linear_damp = 0.06
	rb.angular_damp = 0.10
	rb.physics_material_override = _wood_phys_mat
	rb.position = pos

	# Recessed inner plank body
	var inner := MeshInstance3D.new()
	var inner_bm := BoxMesh.new()
	inner_bm.size = size * 0.88
	inner.mesh = inner_bm
	inner.material_override = _mats.wood_mat
	rb.add_child(inner)

	# Raised cedar framing rails on 12 edges via top/bottom bands & 4 corner posts
	var rail := side * 0.11
	var band_bm := BoxMesh.new()
	band_bm.size = Vector3(size.x, rail, size.z)
	for sy in [-1.0, 1.0]:
		var b := MeshInstance3D.new()
		b.mesh = band_bm
		b.material_override = _wood_dark_mat
		b.position.y = sy * (side * 0.5 - rail * 0.5)
		rb.add_child(b)

	var post_bm := BoxMesh.new()
	post_bm.size = Vector3(rail, side, rail)
	var off := side * 0.5 - rail * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := MeshInstance3D.new()
			p.mesh = post_bm
			p.material_override = _wood_dark_mat
			p.position = Vector3(sx * off, 0.0, sz * off)
			rb.add_child(p)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	rb.add_child(cs)

	_initial_group.add_child(rb)
	_hook_impact(rb)
	return rb


func _spawn_barrel(pos: Vector3) -> RigidBody3D:
	var radius := 0.34
	var height := 0.98
	var rb := RigidBody3D.new()
	rb.name = "StorageBarrel"
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4 | 8
	rb.mass = 14.0
	rb.linear_damp = 0.05
	rb.angular_damp = 0.09
	rb.physics_material_override = _wood_phys_mat
	rb.position = pos

	# Slightly bulged stave body (3 stacked bands)
	var mid := MeshInstance3D.new()
	var mid_cm := CylinderMesh.new()
	mid_cm.top_radius = radius
	mid_cm.bottom_radius = radius
	mid_cm.height = height * 0.52
	mid_cm.radial_segments = 12
	mid.mesh = mid_cm
	mid.material_override = _mats.wood_mat
	rb.add_child(mid)

	var end_cm := CylinderMesh.new()
	end_cm.top_radius = radius * 0.88
	end_cm.bottom_radius = radius
	end_cm.height = height * 0.24
	end_cm.radial_segments = 12
	for sy in [-1.0, 1.0]:
		var end_mi := MeshInstance3D.new()
		end_mi.mesh = end_cm
		end_mi.material_override = _mats.wood_mat
		end_mi.position.y = sy * (height * 0.38)
		if sy < 0.0:
			end_mi.rotation.x = PI
		rb.add_child(end_mi)

	# Two bronze binding hoops
	var hoop_cm := CylinderMesh.new()
	hoop_cm.top_radius = radius * 0.99
	hoop_cm.bottom_radius = radius * 0.99
	hoop_cm.height = 0.055
	hoop_cm.radial_segments = 12
	for hy in [-0.24, 0.24]:
		var hoop := MeshInstance3D.new()
		hoop.mesh = hoop_cm
		hoop.material_override = _bronze_trim_mat
		hoop.position.y = hy
		rb.add_child(hoop)

	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	rb.add_child(cs)

	_initial_group.add_child(rb)
	_hook_impact(rb)
	return rb


func _spawn_rolling_log(pos: Vector3, radius: float, length: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "CedarLog"
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4 | 8
	rb.mass = 16.5 * (radius * radius * length) / (0.28 * 0.28 * 3.2)
	rb.linear_damp = 0.04
	rb.angular_damp = 0.07
	rb.physics_material_override = _wood_phys_mat
	rb.position = pos
	rb.rotation = Vector3(0.0, 0.25 + _rng.randf_range(-0.08, 0.08), PI * 0.5)

	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = _wood_dark_mat
	rb.add_child(mi)

	# Exposed heartwood end caps
	var cap_cm := CylinderMesh.new()
	cap_cm.top_radius = radius * 0.86
	cap_cm.bottom_radius = radius * 0.86
	cap_cm.height = 0.03
	cap_cm.radial_segments = 12
	for sy in [-1.0, 1.0]:
		var cap := MeshInstance3D.new()
		cap.mesh = cap_cm
		cap.material_override = _mats.wood_mat
		cap.position.y = sy * (length * 0.5)
		rb.add_child(cap)

	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = length
	cs.shape = sh
	rb.add_child(cs)

	_initial_group.add_child(rb)
	_hook_impact(rb)
	return rb


func _spawn_amphora(pos: Vector3, variant_idx: int = 0) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "ClayAmphora"
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4 | 8
	rb.mass = 6.5
	rb.linear_damp = 0.07
	rb.angular_damp = 0.14
	rb.physics_material_override = _clay_phys_mat
	rb.position = pos

	var mat: StandardMaterial3D = _ceramic_variants[variant_idx % _ceramic_variants.size()]

	# Tapered foot
	var foot := MeshInstance3D.new()
	var foot_cm := CylinderMesh.new()
	foot_cm.top_radius = 0.25
	foot_cm.bottom_radius = 0.16
	foot_cm.height = 0.28
	foot_cm.radial_segments = 12
	foot.mesh = foot_cm
	foot.material_override = mat
	foot.position.y = -0.38
	rb.add_child(foot)

	# Rounded belly
	var belly := MeshInstance3D.new()
	var belly_cm := CylinderMesh.new()
	belly_cm.top_radius = 0.21
	belly_cm.bottom_radius = 0.28
	belly_cm.height = 0.44
	belly_cm.radial_segments = 12
	belly.mesh = belly_cm
	belly.material_override = mat
	belly.position.y = -0.02
	rb.add_child(belly)

	# Narrow neck + flared lip
	var neck := MeshInstance3D.new()
	var neck_cm := CylinderMesh.new()
	neck_cm.top_radius = 0.12
	neck_cm.bottom_radius = 0.18
	neck_cm.height = 0.26
	neck_cm.radial_segments = 12
	neck.mesh = neck_cm
	neck.material_override = mat
	neck.position.y = 0.33
	rb.add_child(neck)

	var rim := MeshInstance3D.new()
	var rim_cm := CylinderMesh.new()
	rim_cm.top_radius = 0.17
	rim_cm.bottom_radius = 0.12
	rim_cm.height = 0.07
	rim_cm.radial_segments = 12
	rim.mesh = rim_cm
	rim.material_override = mat
	rim.position.y = 0.49
	rb.add_child(rim)

	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.28
	sh.height = 1.05
	cs.shape = sh
	rb.add_child(cs)

	_initial_group.add_child(rb)
	_hook_impact(rb)
	return rb


func _hook_impact(rb: RigidBody3D) -> void:
	rb.contact_monitor = true
	rb.max_contacts_reported = 3
	var id := rb.get_instance_id()
	rb.body_entered.connect(func(_body):
		var spd := rb.linear_velocity.length()
		if spd <= 1.25:
			return
		var now := float(Time.get_ticks_msec()) * 0.001
		var last := float(_impact_times.get(id, -10.0))
		if now - last < IMPACT_COOLDOWN:
			return
		_impact_times[id] = now
		var raw := clampf((spd - 1.25) / 11.5, 0.0, 1.0)
		var intensity := clampf(pow(raw, 0.82), 0.08, 1.0)
		prop_impacted.emit(intensity)
	)


func spawn_thrown_stone(origin: Vector3, velocity: Vector3) -> RigidBody3D:
	if _thrown_ring.size() >= MAX_THROWN:
		var old: RigidBody3D = _thrown_ring.pop_front()
		if is_instance_valid(old):
			_impact_times.erase(old.get_instance_id())
			old.queue_free()

	var rb := RigidBody3D.new()
	rb.name = "ThrownStone"
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4 | 8
	rb.mass = 14.0
	rb.linear_damp = 0.02
	rb.angular_damp = 0.04
	rb.continuous_cd = true
	rb.physics_material_override = _stone_phys_mat
	rb.position = origin
	rb.linear_velocity = velocity
	rb.angular_velocity = Vector3(2.4, -1.6, 1.8)

	var size := Vector3(0.65, 0.55, 0.65)
	var mat: StandardMaterial3D = _stone_variants[_thrown_ring.size() % _stone_variants.size()] if _stone_variants.size() > 0 else _mats.ext_mat
	_add_beveled_block_visuals(rb, size, mat)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	rb.add_child(cs)

	_thrown_group.add_child(rb)
	_hook_impact(rb)
	_thrown_ring.append(rb)
	return rb
