class_name KingdomOfHeaven
extends Node3D

var _citadel: Node3D
var _rays_group: Node3D
var _cloud_ring: Node3D
var _motes: Array = []
var _stair_motes: Array = []
var _portal_veil: MeshInstance3D
var _portal_veil_mat: StandardMaterial3D
var _barrier_body: StaticBody3D
var _stair_group: Node3D
var _stair_body: StaticBody3D
var _portal_center_world := Vector3(0.0, 118.0, 0.0)
var _heaven_light: OmniLight3D

# God's Wrath lightning bolt FX
var _lightning_group: Node3D
var _bolt_meshes: Array = []
var _branch_bolts: Array = []
var _shockwaves: Array = []
var _strike_light: OmniLight3D

var _reveal: float = 0.0
var _target_reveal: float = 0.0
var _wrath: float = 0.0

var _citadel_mat: StandardMaterial3D
var _ray_mat: ShaderMaterial
var _mat_gate: StandardMaterial3D
var _mat_cloud: StandardMaterial3D
var _mat_bolt: StandardMaterial3D


func _find_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_find_meshes(child, out)


func build(cloud_tex: Texture2D = null) -> void:
	name = "KingdomOfHeaven"
	# Placed high above the finished tower peaks (deck=92.1m, peak tip=~112m).
	# With GLB scale=1.28, underside tip sits at ~124.4m -> clear 12.4m gap!
	position = Vector3(0.0, 144.0, 0.0)

	_citadel_mat = StandardMaterial3D.new()
	_citadel_mat.vertex_color_use_as_albedo = true
	_citadel_mat.vertex_color_is_srgb = true
	_citadel_mat.albedo_color = Color(1.0, 0.97, 0.92, 1.0)
	_citadel_mat.roughness = 0.34
	_citadel_mat.metallic = 0.32
	_citadel_mat.emission_enabled = true
	_citadel_mat.emission = Color(1.0, 0.90, 0.64)
	_citadel_mat.emission_energy_multiplier = 0.24
	_citadel_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_citadel_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var ray_shader := load("res://shaders/heaven_ray.gdshader") as Shader
	_ray_mat = ShaderMaterial.new()
	_ray_mat.shader = ray_shader
	_ray_mat.set_shader_parameter("ray_color", Color(1.0, 0.89, 0.58, 1.0))
	_ray_mat.set_shader_parameter("intensity", 0.0)
	_ray_mat.set_shader_parameter("edge_softness", 2.8)
	_ray_mat.set_shader_parameter("shimmer_strength", 0.32)
	_ray_mat.set_shader_parameter("time_speed", 0.52)

	_mat_gate = StandardMaterial3D.new()
	_mat_gate.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_gate.albedo_color = Color(1.0, 0.96, 0.78, 0.92)
	_mat_gate.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_mat_cloud = StandardMaterial3D.new()
	_mat_cloud.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cloud.albedo_color = Color(1.0, 0.96, 0.90, 0.0)
	if cloud_tex != null:
		_mat_cloud.albedo_texture = cloud_tex
	_mat_cloud.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cloud.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_mat_bolt = StandardMaterial3D.new()
	_mat_bolt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_bolt.albedo_color = Color(1.0, 0.97, 0.82, 0.94)
	_mat_bolt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_bolt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_bolt.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	# 1. Load Colab-rendered Kingdom of Heaven GLB asset
	_citadel = Node3D.new()
	_citadel.name = "CelestialCitadel"
	add_child(_citadel)

	var packed := load("res://assets/models/kingdom_of_heaven.glb") as PackedScene
	if packed != null:
		var inst := packed.instantiate() as Node3D
		inst.name = "ColabKingdomGLB"
		# Grand celestial scale: ~101m wide across (wider than the tower base!)
		inst.scale = Vector3.ONE * 1.28
		var meshes: Array[MeshInstance3D] = []
		_find_meshes(inst, meshes)
		for mi in meshes:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.material_override = _citadel_mat
		_citadel.add_child(inst)
	else:
		# Fallback if GLB missing
		var fb := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 18.0; cm.bottom_radius = 22.0; cm.height = 10.0; cm.radial_segments = 24
		fb.mesh = cm
		fb.material_override = _citadel_mat
		_citadel.add_child(fb)

	# 2. Subtle feathered starburst god-rays fanning UPWARD behind/above the citadel ONLY
	# (never dropping across or hiding the finished tower!)
	_rays_group = Node3D.new()
	_rays_group.name = "CelestialGodRays"
	_rays_group.position = Vector3(0.0, 42.0, 0.0)
	add_child(_rays_group)

	for i in range(14):
		var a := float(i) / 14.0 * TAU
		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 15.0
		bm.bottom_radius = 3.2
		bm.height = 128.0
		bm.radial_segments = 16
		bm.cap_top = false
		bm.cap_bottom = false
		beam.mesh = bm
		beam.material_override = _ray_mat
		var dir := Vector3(sin(a) * 0.88, 0.44 + absf(cos(a * 2.0)) * 0.34, cos(a) * 0.88).normalized()
		beam.position = dir * 56.0
		beam.look_at_from_position(beam.position, beam.position + dir * 10.0, Vector3.UP)
		beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rays_group.add_child(beam)

	# 3. Soft billowing celestial cloud halo framing the outer rim (never blocking the tower!)
	_cloud_ring = Node3D.new()
	_cloud_ring.name = "CelestialCloudRing"
	_cloud_ring.position = Vector3(0.0, -1.5, 0.0)
	add_child(_cloud_ring)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4040
	for i in range(28):
		var a := float(i) / 28.0 * TAU + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(44.0, 66.0)
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(8.5, 13.0)
		sm.height = sm.radius * 0.62
		sm.radial_segments = 12
		sm.rings = 8
		sp.mesh = sm
		sp.material_override = _mat_cloud
		sp.position = Vector3(sin(a) * r, rng.randf_range(-3.0, 2.5), cos(a) * r)
		sp.scale = Vector3(1.55, 0.52, 1.35)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cloud_ring.add_child(sp)

	# 4. Golden floating light motes gently drifting around the citadel
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.52
	mote_mesh.height = 1.04
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 4
	for i in range(36):
		var mm := MeshInstance3D.new()
		mm.mesh = mote_mesh
		mm.material_override = _mat_gate
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mm)
		_motes.append({
			"node": mm,
			"angle": rng.randf() * TAU,
			"r": rng.randf_range(26.0, 62.0),
			"y_off": rng.randf_range(-6.0, 82.0),
			"speed": rng.randf_range(0.08, 0.22),
		})

	# 5. Gentle warm celestial glow (kept subtle so it doesn't bleach the tower)
	_heaven_light = OmniLight3D.new()
	_heaven_light.name = "HeavenGlowLight"
	_heaven_light.position = Vector3(0.0, 34.0, 0.0)
	_heaven_light.light_color = Color(1.0, 0.90, 0.62)
	_heaven_light.light_energy = 0.0
	_heaven_light.omni_range = 160.0
	_heaven_light.omni_attenuation = 1.35
	add_child(_heaven_light)

	# 6. Unreachable Celestial Barrier (blocks climbing/flying into the Kingdom itself)
	_barrier_body = StaticBody3D.new()
	_barrier_body.name = "HeavenUnreachableBarrier"
	_barrier_body.position = Vector3(0.0, -20.0, 0.0) # world y = 124m (just above portal gate!)
	_barrier_body.collision_layer = 0
	_barrier_body.collision_mask = 0
	var bcs := CollisionShape3D.new()
	var bcy := CylinderShape3D.new()
	bcy.radius = 64.0
	bcy.height = 3.0
	bcs.shape = bcy
	_barrier_body.add_child(bcs)
	add_child(_barrier_body)

	# 6b. Walkable Golden Stairway to Heaven (connects summit deck to Portal Gate)
	_build_stairway_to_heaven()

	# 7. God's Wrath Lightning Strike Group (from Heaven underside y=128 down to tower summit y=92)
	_lightning_group = Node3D.new()
	_lightning_group.name = "DivineLightning"
	_lightning_group.visible = false
	add_child(_lightning_group)

	var prev_p := Vector3(0.0, -14.0, 0.0)
	var segs := 10
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var next_p := Vector3(
			rng.randf_range(-2.6, 2.6) * (1.0 - t * 0.5),
			lerpf(-14.0, -52.5, t),
			rng.randf_range(-2.6, 2.6) * (1.0 - t * 0.5)
		)
		if i == segs:
			next_p = Vector3(0.0, -52.5, 0.0)
		var mid := (prev_p + next_p) * 0.5
		var seg_len := prev_p.distance_to(next_p)
		var bm := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.9
		cm.bottom_radius = 2.4
		cm.height = seg_len + 0.6
		cm.radial_segments = 8
		bm.mesh = cm
		bm.material_override = _mat_bolt
		bm.position = mid
		bm.look_at_from_position(mid, next_p, Vector3.RIGHT)
		bm.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lightning_group.add_child(bm)
		_bolt_meshes.append(bm)
		# Forked secondary lightning crackle branch off mid-segments
		if i >= 2 and i <= 8 and i % 2 == 0:
			var b_ang := float(i) * 1.9 + rng.randf_range(-0.35, 0.35)
			var fork_end := next_p + Vector3(sin(b_ang) * rng.randf_range(5.5, 9.5), rng.randf_range(-5.5, -2.5), cos(b_ang) * rng.randf_range(5.5, 9.5))
			var f_mid := (next_p + fork_end) * 0.5
			var f_len := next_p.distance_to(fork_end)
			var fm := MeshInstance3D.new()
			var fcm := CylinderMesh.new()
			fcm.top_radius = 0.65
			fcm.bottom_radius = 0.14
			fcm.height = f_len
			fcm.radial_segments = 6
			fm.mesh = fcm
			fm.material_override = _mat_bolt
			fm.position = f_mid
			fm.look_at_from_position(f_mid, fork_end, Vector3.UP)
			fm.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_lightning_group.add_child(fm)
			_branch_bolts.append(fm)
		prev_p = next_p

	for i in range(3):
		var rw := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 4.0
		tm.outer_radius = 5.4
		tm.rings = 24
		tm.ring_segments = 8
		rw.mesh = tm
		rw.material_override = _mat_bolt
		rw.position = Vector3(0.0, -51.0 + float(i) * 4.5, 0.0)
		rw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lightning_group.add_child(rw)
		_shockwaves.append(rw)

	_strike_light = OmniLight3D.new()
	_strike_light.position = Vector3(0.0, -45.0, 0.0)
	_strike_light.light_color = Color(1.0, 0.85, 0.45)
	_strike_light.light_energy = 0.0
	_strike_light.omni_range = 180.0
	_lightning_group.add_child(_strike_light)

	visible = false


func set_reveal(target: float, immediate: bool = false) -> void:
	_target_reveal = clampf(target, 0.0, 1.0)
	if immediate:
		_reveal = _target_reveal
		_apply_visuals(0.0)


func is_revealed() -> bool:
	return _reveal > 0.25


func set_strike_state(wrath: float, bolt_active: bool, shock_t: float) -> void:
	_wrath = clampf(wrath, 0.0, 1.0)
	if _lightning_group != null:
		_lightning_group.visible = bolt_active
		if bolt_active:
			var flicker := 0.72 + 0.28 * sin(shock_t * 44.0)
			_strike_light.light_energy = 12.5 * flicker
			for i in range(_bolt_meshes.size()):
				var bm: MeshInstance3D = _bolt_meshes[i]
				var j := 0.85 + 0.42 * absf(sin(shock_t * 38.0 + float(i) * 1.9))
				bm.scale = Vector3(j, 1.0, j)
			for i in range(_branch_bolts.size()):
				var fm: MeshInstance3D = _branch_bolts[i]
				fm.visible = sin(shock_t * 28.0 + float(i) * 2.7) > -0.25
				var fj := 0.65 + 0.55 * absf(cos(shock_t * 34.0 + float(i) * 1.4))
				fm.scale = Vector3(fj, 1.0, fj)
			for i in range(_shockwaves.size()):
				var rw: MeshInstance3D = _shockwaves[i]
				var st := fposmod(shock_t * 1.35 + float(i) * 0.33, 1.0)
				var s := lerpf(0.8, 12.5, st * (2.0 - st))
				rw.scale = Vector3(s, 1.0, s)
		else:
			_strike_light.light_energy = 0.0


func is_in_heaven_portal(world_pos: Vector3) -> bool:
	# Trigger divine wrath ONLY when the player/operator climbs the Golden Stairway
	# and enters through the luminous Threshold Gate at the top of the stairs.
	if not is_revealed():
		return false
	var dx := world_pos.x - _portal_center_world.x
	var dz := world_pos.z - _portal_center_world.z
	var r_xz := sqrt(dx * dx + dz * dz)
	return world_pos.y >= 115.0 and world_pos.y <= 125.0 and r_xz <= 8.5


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, segs: int = 14, rings: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = segs
	sm.rings = rings
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_stairway_to_heaven() -> void:
	_stair_group = Node3D.new()
	_stair_group.name = "StairwayToHeaven"
	add_child(_stair_group)

	_stair_body = StaticBody3D.new()
	_stair_body.name = "StairwayToHeavenBody"
	_stair_body.collision_layer = 0
	_stair_body.collision_mask = 0
	add_child(_stair_body)

	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = Color(1.0, 0.96, 0.84)
	step_mat.emission_enabled = true
	step_mat.emission = Color(1.0, 0.88, 0.54)
	step_mat.emission_energy_multiplier = 0.75
	step_mat.roughness = 0.28
	step_mat.metallic = 0.25

	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.98, 0.82, 0.42)
	rail_mat.emission_enabled = true
	rail_mat.emission = Color(1.0, 0.78, 0.34)
	rail_mat.emission_energy_multiplier = 0.85
	rail_mat.roughness = 0.22
	rail_mat.metallic = 0.72

	var add_slab := func(size: Vector3, pos: Vector3, rot: Vector3, mat: Material, collide: bool = true) -> void:
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = size
		mi.mesh = bx
		mi.material_override = mat
		mi.position = pos
		mi.rotation = rot
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stair_group.add_child(mi)
		if collide:
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = size
			cs.shape = sh
			cs.position = pos
			cs.rotation = rot
			_stair_body.add_child(cs)

	var y_start := -51.9 # world 92.1m (summit deck)
	var y_top := -26.0   # world 118.0m (Threshold Gate)
	var stair_r := 16.5
	var stair_w := 3.8

	# 1. Bottom landing bridge connecting WP5 summit deck (z=11.4) to stair start (z=16.5)
	add_slab.call(Vector3(stair_w + 0.6, 0.4, 6.2), Vector3(0.0, y_start - 0.15, 13.8), Vector3.ZERO, step_mat, true)
	# Ornate golden entry pillars flanking the bottom step so players immediately spot it! (SOLID)
	for sx in [-2.35, 2.35]:
		# Stepped plinth
		add_slab.call(Vector3(1.15, 0.55, 1.15), Vector3(sx, y_start + 0.25, 12.6), Vector3.ZERO, step_mat, true)
		add_slab.call(Vector3(0.88, 0.45, 0.88), Vector3(sx, y_start + 0.72, 12.6), Vector3.ZERO, rail_mat, true)
		# Fluted-proportion golden shaft
		add_slab.call(Vector3(0.58, 4.4, 0.58), Vector3(sx, y_start + 3.1, 12.6), Vector3.ZERO, rail_mat, true)
		# Stepped capital crown + glowing lantern orb
		add_slab.call(Vector3(0.95, 0.32, 0.95), Vector3(sx, y_start + 5.42, 12.6), Vector3.ZERO, rail_mat, true)
		var orb := _add_sphere(_stair_group, 0.44, Vector3(sx, y_start + 6.0, 12.6), _mat_gate, 10, 8)
		orb.scale = Vector3.ONE
		var ocs := CollisionShape3D.new()
		var osh := SphereShape3D.new()
		osh.radius = 0.44
		ocs.shape = osh
		ocs.position = Vector3(sx, y_start + 6.0, 12.6)
		_stair_body.add_child(ocs)
		# Halo ring framing each entry lantern
		var halo := MeshInstance3D.new()
		var hm := TorusMesh.new()
		hm.inner_radius = 0.62
		hm.outer_radius = 0.72
		hm.rings = 18
		hm.ring_segments = 6
		halo.mesh = hm
		halo.material_override = _mat_gate
		halo.position = Vector3(sx, y_start + 6.0, 12.6)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stair_group.add_child(halo)
	# Entry arch beam welcoming climbers (solid, high overhead so zero head clipping)
	add_slab.call(Vector3(5.6, 0.42, 0.62), Vector3(0.0, y_start + 5.45, 12.6), Vector3.ZERO, rail_mat, true)

	# 2. Sweeping 270-degree Golden Spiral Stairway (outside twin peaks -> zero clipping!)
	# Visual horizontal pearl-gold treads + smooth continuous sloped collision chord for effortless walking!
	var step_count := 68
	var total_angle := PI * 1.5
	var step_d := (total_angle * stair_r) / float(step_count) + 0.55
	for i in range(step_count):
		var t0 := float(i) / float(step_count)
		var t1 := float(i + 1) / float(step_count)
		var tm := (t0 + t1) * 0.5
		var ang0 := t0 * total_angle
		var ang1 := t1 * total_angle
		var ang := tm * total_angle
		var y := lerpf(y_start, y_top, tm)
		var px := sin(ang) * stair_r
		var pz := cos(ang) * stair_r
		# Visual pearl-gold step (collide=false; smooth ramp chord handles collision below)
		add_slab.call(Vector3(stair_w, 0.36, step_d), Vector3(px, y, pz), Vector3(0.0, ang + PI * 0.5, 0.0), step_mat, false)
		# Smooth sloped physics collision slab connecting step i -> step i+1
		var p0 := Vector3(sin(ang0) * stair_r, lerpf(y_start, y_top, t0), cos(ang0) * stair_r)
		var p1 := Vector3(sin(ang1) * stair_r, lerpf(y_start, y_top, t1), cos(ang1) * stair_r)
		var diff := p1 - p0
		var chord_len := diff.length()
		var seg_yaw := atan2(diff.x, diff.z)
		var seg_pitch := -atan2(diff.y, sqrt(diff.x * diff.x + diff.z * diff.z))
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(stair_w + 0.2, 0.36, chord_len + 0.45)
		cs.shape = sh
		cs.position = (p0 + p1) * 0.5 - Vector3(0.0, 0.08, 0.0)
		cs.rotation = Vector3(seg_pitch, seg_yaw, 0.0)
		_stair_body.add_child(cs)
		# Ornate golden balustrade posts & handrails every 4th step (SOLID, safely outside walking lane)
		if i % 4 == 0:
			for side: float in [-1.0, 1.0]:
				var rr: float = stair_r + side * (stair_w * 0.46)
				var rx: float = sin(ang) * rr
				var rz: float = cos(ang) * rr
				add_slab.call(Vector3(0.18, 1.35, 0.18), Vector3(rx, y + 0.8, rz), Vector3.ZERO, rail_mat, true)
				if i % 8 == 0:
					_add_sphere(_stair_group, 0.24, Vector3(rx, y + 1.6, rz), _mat_gate, 8, 6)

	# Subtle rising golden star-motes drifting up along the walkable Golden Stairway
	var sm_rng := RandomNumberGenerator.new()
	sm_rng.seed = 7777
	var stair_mote_mesh := SphereMesh.new()
	stair_mote_mesh.radius = 0.22
	stair_mote_mesh.height = 0.44
	stair_mote_mesh.radial_segments = 6
	stair_mote_mesh.rings = 4
	for i in range(28):
		var sm := MeshInstance3D.new()
		sm.mesh = stair_mote_mesh
		sm.material_override = _mat_gate
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stair_group.add_child(sm)
		_stair_motes.append({
			"node": sm,
			"t_off": float(i) / 28.0,
			"radial_off": sm_rng.randf_range(-2.3, 2.3),
			"y_off": sm_rng.randf_range(0.8, 3.8),
			"speed": sm_rng.randf_range(0.055, 0.095),
		})

	# 3. Top Sky-Bridge running straight inward from stair exit (-14.8, 118, 0) to Portal Gate at (0, 118, 0)
	# Top surface (y_top + 0.025) sits flush beneath the final stair chord top (y_top + 0.10) for zero snag!
	add_slab.call(Vector3(14.8, 0.45, 3.8), Vector3(-7.4, y_top - 0.20, 0.0), Vector3.ZERO, step_mat, true)
	# Small flush corner landing pad at the very top of step 68 (z >= -0.2) connecting straight into the sky-bridge
	add_slab.call(Vector3(4.2, 0.45, 2.2), Vector3(-16.5, y_top - 0.20, 0.8), Vector3.ZERO, step_mat, true)
	# Wide glowing sanctuary platform right at the Threshold Gate
	var plat := _add_cyl(_stair_group, 5.2, 5.6, 0.55, Vector3(0.0, y_top - 0.25, 0.0), step_mat, 24)
	plat.name = "HeavenPortalPlatform"
	var pcs := CollisionShape3D.new()
	var pcy := CylinderShape3D.new()
	pcy.radius = 5.4
	pcy.height = 0.55
	pcs.shape = pcy
	pcs.position = Vector3(0.0, y_top - 0.25, 0.0)
	_stair_body.add_child(pcs)

	# 4. Luminous Threshold Gate of Heaven Archway (SOLID pillars/lintel/crown; veil stays pass-through!)
	var gate_pillar_h := 7.2
	for gz in [-3.2, 3.2]:
		add_slab.call(Vector3(1.65, 0.65, 1.65), Vector3(0.0, y_top + 0.3, gz), Vector3.ZERO, step_mat, true)
		add_slab.call(Vector3(1.1, gate_pillar_h, 1.1), Vector3(0.0, y_top + gate_pillar_h * 0.5, gz), Vector3.ZERO, rail_mat, true)
		add_slab.call(Vector3(1.55, 0.45, 1.55), Vector3(0.0, y_top + gate_pillar_h - 0.1, gz), Vector3.ZERO, rail_mat, true)
		_add_sphere(_stair_group, 0.72, Vector3(0.0, y_top + gate_pillar_h + 0.72, gz), _mat_gate, 12, 8)
		var gocs := CollisionShape3D.new()
		var gosh := SphereShape3D.new()
		gosh.radius = 0.72
		gocs.shape = gosh
		gocs.position = Vector3(0.0, y_top + gate_pillar_h + 0.72, gz)
		_stair_body.add_child(gocs)
	# Glowing golden lintel + stepped crown (SOLID)
	add_slab.call(Vector3(1.4, 1.05, 7.8), Vector3(0.0, y_top + gate_pillar_h + 0.3, 0.0), Vector3.ZERO, rail_mat, true)
	add_slab.call(Vector3(1.1, 0.55, 6.0), Vector3(0.0, y_top + gate_pillar_h + 1.05, 0.0), Vector3.ZERO, step_mat, true)
	# Translucent luminous golden portal veil inside the archway
	_portal_veil = MeshInstance3D.new()
	var vbx := BoxMesh.new()
	vbx.size = Vector3(0.35, gate_pillar_h - 0.4, 5.6)
	_portal_veil.mesh = vbx
	_portal_veil_mat = StandardMaterial3D.new()
	_portal_veil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_portal_veil_mat.albedo_color = Color(1.0, 0.94, 0.68, 0.44)
	_portal_veil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_portal_veil_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_portal_veil_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_portal_veil.material_override = _portal_veil_mat
	_portal_veil.position = Vector3(0.0, y_top + gate_pillar_h * 0.48, 0.0)
	_portal_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stair_group.add_child(_portal_veil)


func _apply_visuals(elapsed: float) -> void:
	visible = _reveal > 0.01 or _wrath > 0.01
	_barrier_body.collision_layer = 1 if _reveal > 0.2 else 0
	if _stair_body != null:
		_stair_body.collision_layer = 1 if _reveal > 0.25 else 0
	if _stair_group != null:
		_stair_group.visible = _reveal > 0.05

	var pulse := 0.94 + sin(elapsed * 1.3) * 0.06
	_citadel_mat.albedo_color = Color(1.0, lerpf(0.97, 0.62, _wrath), lerpf(0.92, 0.34, _wrath), _reveal)
	_citadel_mat.emission = Color(1.0, lerpf(0.90, 0.32, _wrath), lerpf(0.64, 0.10, _wrath))
	_citadel_mat.emission_energy_multiplier = lerpf(0.24, 1.85, _wrath) * _reveal * pulse

	_ray_mat.set_shader_parameter("ray_color", Color(1.0, lerpf(0.89, 0.42, _wrath), lerpf(0.58, 0.16, _wrath), 1.0))
	_ray_mat.set_shader_parameter("intensity", _reveal * lerpf(0.11, 0.22, _wrath) * pulse)
	_ray_mat.set_shader_parameter("shimmer_strength", lerpf(0.30, 0.55, _wrath))
	_ray_mat.set_shader_parameter("time_speed", lerpf(0.52, 1.65, _wrath))

	if _portal_veil_mat != null:
		var veil_pulse := 0.85 + 0.15 * sin(elapsed * 2.4)
		_portal_veil_mat.albedo_color = Color(1.0, lerpf(0.94, 0.52, _wrath), lerpf(0.68, 0.18, _wrath), _reveal * 0.44 * veil_pulse)

	_mat_gate.albedo_color = Color(1.0, lerpf(0.96, 0.60, _wrath), lerpf(0.78, 0.20, _wrath), _reveal * 0.85)
	_mat_cloud.albedo_color = Color(lerpf(1.0, 0.55, _wrath), lerpf(0.96, 0.42, _wrath), lerpf(0.90, 0.34, _wrath), _reveal * 0.44)

	_heaven_light.light_energy = _reveal * lerpf(2.2, 8.5, _wrath) * pulse


func update(delta: float, elapsed: float) -> void:
	_reveal = lerpf(_reveal, _target_reveal, clampf(delta * 0.9, 0.0, 1.0))
	if absf(_reveal - _target_reveal) < 0.002:
		_reveal = _target_reveal
	_apply_visuals(elapsed)
	if not visible:
		return

	_citadel.position.y = sin(elapsed * 0.45) * 0.55
	_rays_group.rotation.y = elapsed * 0.02
	_cloud_ring.rotation.y = -elapsed * 0.015

	for m in _motes:
		var node: Node3D = m.node
		var a: float = float(m.angle) + elapsed * float(m.speed)
		var r: float = float(m.r)
		var y: float = float(m.y_off) + sin(elapsed * 0.7 + a * 2.0) * 3.0
		node.position = Vector3(sin(a) * r, y, cos(a) * r)
		var s := 0.7 + 0.4 * sin(elapsed * 2.2 + a * 3.0)
		node.scale = Vector3.ONE * s

	# Animate subtle rising golden star-motes along the walkable Golden Stairway
	var y_start := -51.9
	var y_top := -26.0
	var stair_r := 16.5
	var total_angle := PI * 1.5
	for sm in _stair_motes:
		var node: Node3D = sm.node
		var t := fposmod(float(sm.t_off) + elapsed * float(sm.speed), 1.0)
		var ang := t * total_angle
		var r := stair_r + float(sm.radial_off) + sin(elapsed * 1.5 + t * 12.0) * 0.35
		var y := lerpf(y_start, y_top, t) + float(sm.y_off) + sin(elapsed * 2.4 + t * 18.0) * 0.45
		node.position = Vector3(sin(ang) * r, y, cos(ang) * r)
		var env := sin(t * PI)
		node.scale = Vector3.ONE * (0.35 + 0.85 * env)
