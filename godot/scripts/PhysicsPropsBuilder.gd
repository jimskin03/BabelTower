class_name PhysicsPropsBuilder
extends Node3D

signal prop_impacted(intensity: float)

const MAX_THROWN := 24

var _mats: Dictionary
var _stone_phys_mat: PhysicsMaterial
var _wood_phys_mat: PhysicsMaterial
var _clay_phys_mat: PhysicsMaterial

var _initial_group: Node3D
var _thrown_group: Node3D
var _thrown_ring: Array[RigidBody3D] = []


func build(mats: Dictionary) -> void:
	_mats = mats

	_stone_phys_mat = PhysicsMaterial.new()
	_stone_phys_mat.friction = 0.82
	_stone_phys_mat.bounce = 0.08

	_wood_phys_mat = PhysicsMaterial.new()
	_wood_phys_mat.friction = 0.65
	_wood_phys_mat.bounce = 0.16

	_clay_phys_mat = PhysicsMaterial.new()
	_clay_phys_mat.friction = 0.72
	_clay_phys_mat.bounce = 0.10

	_initial_group = Node3D.new()
	_initial_group.name = "InitialPhysicsProps"
	add_child(_initial_group)

	_thrown_group = Node3D.new()
	_thrown_group.name = "ThrownPhysicsProps"
	add_child(_thrown_group)

	_spawn_all_initial_props()


func reset_props() -> void:
	for c in _initial_group.get_children():
		c.queue_free()
	for b in _thrown_ring:
		if is_instance_valid(b):
			b.queue_free()
	_thrown_ring.clear()
	_spawn_all_initial_props()


func _spawn_all_initial_props() -> void:
	# 1. Sandstone block pyramid near Overlook Ridge (offset to side so vista stays clean)
	var ov_y := BabelMath.get_terrain_height(31.5, 146.5)
	_spawn_block_pyramid(Vector3(31.5, ov_y + 0.05, 146.5), 3, 1.05, 0.72, 0.85, _mats.ext_mat)

	# 2. Mud-brick stack & crates near Kilns & Construction Yard (WP2)
	var ky := BabelMath.get_terrain_height(-24.0, 100.0)
	_spawn_block_pyramid(Vector3(-24.0, ky + 0.05, 100.0), 3, 0.95, 0.65, 0.75, _mats.brick_mat)
	_spawn_crate(Vector3(-19.5, BabelMath.get_terrain_height(-19.5, 101.0) + 0.5, 101.0))
	_spawn_crate(Vector3(-18.2, BabelMath.get_terrain_height(-18.2, 102.2) + 0.5, 102.2))

	# 3. Rolling cedar logs near the yard
	var ly := BabelMath.get_terrain_height(-26.0, 104.0)
	for i in range(3):
		_spawn_rolling_log(Vector3(-26.0 + float(i) * 0.68, ly + 0.4, 104.0), 0.28, 3.2)

	# 4. Grand Atrium interactive stone blocks & clay amphorae (WP3)
	_spawn_block_pyramid(Vector3(10.5, 0.1, 24.5), 2, 0.9, 0.72, 0.9, _mats.ext_mat)
	for ap in [
		Vector3(2.2, 0.65, 25.0),
		Vector3(3.1, 0.65, 24.2),
		Vector3(9.4, 0.65, 27.6),
		Vector3(-6.2, 0.65, 26.8),
	]:
		_spawn_amphora(ap)

	# 5. Portal entrance crates & blocks
	for px in [-6.8, 6.8]:
		_spawn_crate(Vector3(px, 0.52, 46.5))
		_spawn_sandstone_block(Vector3(px, 1.48, 46.5), Vector3(0.85, 0.65, 0.85), _mats.ext_mat, 18.0)


func _spawn_block_pyramid(base_pos: Vector3, layers: int, w: float, h: float, d: float, mat: StandardMaterial3D) -> void:
	for row in range(layers):
		var count := layers - row
		for col in range(count):
			var ox := (float(col) - float(count - 1) * 0.5) * (w + 0.08)
			var oy := (float(row) + 0.5) * (h + 0.02)
			_spawn_sandstone_block(base_pos + Vector3(ox, oy, 0.0), Vector3(w, h, d), mat, 24.0)


func _spawn_sandstone_block(pos: Vector3, size: Vector3, mat: StandardMaterial3D, mass_val: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "SandstoneBlock"
	rb.collision_layer = 2 # Props
	rb.collision_mask = 1 | 2 | 4 | 8
	rb.mass = mass_val
	rb.physics_material_override = _stone_phys_mat
	rb.position = pos

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	rb.add_child(mi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	rb.add_child(cs)

	_initial_group.add_child(rb)
	_hook_impact(rb)
	return rb


func _spawn_crate(pos: Vector3) -> RigidBody3D:
	var size := Vector3(0.95, 0.95, 0.95)
	var rb := RigidBody3D.new()
	rb.name = "WoodenCrate"
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4 | 8
	rb.mass = 9.0
	rb.physics_material_override = _wood_phys_mat
	rb.position = pos

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.material_override = _mats.wood_mat
	rb.add_child(mi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs
	rb.add_child(cs)

	_initial_group.add_child(rb)
	_hook_impact(rb)
	return rb


func _spawn_rolling_log(pos: Vector3, radius: float, length: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "CedarLog"
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4 | 8
	rb.mass = 16.0
	rb.physics_material_override = _wood_phys_mat
	rb.position = pos
	rb.rotation = Vector3(0.0, 0.25, PI * 0.5)

	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = radius; cm.bottom_radius = radius; cm.height = length; cm.radial_segments = 10
	mi.mesh = cm; mi.material_override = _mats.wood_mat
	rb.add_child(mi)

	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new(); sh.radius = radius; sh.height = length
	cs.shape = sh
	rb.add_child(cs)

	_initial_group.add_child(rb)
	_hook_impact(rb)
	return rb


func _spawn_amphora(pos: Vector3) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "ClayAmphora"
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4 | 8
	rb.mass = 6.0
	rb.physics_material_override = _clay_phys_mat
	rb.position = pos

	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.20; cm.bottom_radius = 0.26; cm.height = 1.05; cm.radial_segments = 10
	mi.mesh = cm; mi.material_override = _mats.ceramic_mat
	rb.add_child(mi)

	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new(); sh.radius = 0.28; sh.height = 1.05
	cs.shape = sh
	rb.add_child(cs)

	_initial_group.add_child(rb)
	_hook_impact(rb)
	return rb


func _hook_impact(rb: RigidBody3D) -> void:
	rb.contact_monitor = true
	rb.max_contacts_reported = 2
	rb.body_entered.connect(func(_body):
		var spd := rb.linear_velocity.length()
		if spd > 1.5:
			prop_impacted.emit(clampf((spd - 1.5) / 12.0, 0.12, 1.0))
	)


func spawn_thrown_stone(origin: Vector3, velocity: Vector3) -> RigidBody3D:
	if _thrown_ring.size() >= MAX_THROWN:
		var old: RigidBody3D = _thrown_ring.pop_front()
		if is_instance_valid(old):
			old.queue_free()

	var rb := RigidBody3D.new()
	rb.name = "ThrownStone"
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4 | 8
	rb.mass = 14.0
	rb.continuous_cd = true
	rb.physics_material_override = _stone_phys_mat
	rb.position = origin
	rb.linear_velocity = velocity
	rb.angular_velocity = Vector3(2.4, -1.6, 1.8)

	var size := Vector3(0.65, 0.55, 0.65)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.material_override = _mats.ext_mat
	rb.add_child(mi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs
	rb.add_child(cs)

	_thrown_group.add_child(rb)
	_hook_impact(rb)
	_thrown_ring.append(rb)
	return rb
