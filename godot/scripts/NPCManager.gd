class_name NPCManager
extends Node3D

const ARCHETYPES := [
	{"id": "brick_mason", "label": "Mud-Brick Mason", "roughness": 0.92, "metallic": 0.0, "pool": 10},
	{"id": "water_carrier", "label": "Water Carrier", "roughness": 0.92, "metallic": 0.0, "pool": 6},
	{"id": "foreman", "label": "Foreman / Merchant", "roughness": 0.92, "metallic": 0.0, "pool": 6},
	{"id": "royal_scribe", "label": "Royal Scribe", "roughness": 0.92, "metallic": 0.0, "pool": 5},
	{"id": "temple_priest", "label": "Temple Priest", "roughness": 0.92, "metallic": 0.0, "pool": 5},
	{"id": "bronze_guard", "label": "Bronze Sentry", "roughness": 0.62, "metallic": 0.35, "pool": 4},
]

const RIG_BIND_DIST := 50.0
const RIG_RELEASE_DIST := 60.0
const EVICT_MARGIN := 5.0

var loaded_archetypes: int = 0
var pbr_textured_archetypes: int = 0
var animated_npc_count: int = 0
var active_near_rigs: int = 0
var slot_rebind_count: int = 0
var total_count: int = 0

var _entries: Array = []
var _capsule_shape: CapsuleShape3D


func _pick_weighted(rng: RandomNumberGenerator, table: Array) -> String:
	var r := rng.randf()
	var acc := 0.0
	for pair in table:
		acc += float(pair[1])
		if r <= acc:
			return pair[0]
	return table[table.size() - 1][0]


func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found != null:
			return found
	return null


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _polish_npc_material(src_mat: Material, arch: Dictionary) -> StandardMaterial3D:
	var sm: StandardMaterial3D
	if src_mat is StandardMaterial3D:
		sm = (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		sm = StandardMaterial3D.new()
	if sm.albedo_texture != null:
		sm.vertex_color_use_as_albedo = false
		sm.albedo_color = Color(0.95, 0.93, 0.90)
		# Disable tangent-space normal/ORM maps that produce grazing-angle NaN white/black blotches on gl_compatibility
		sm.normal_enabled = false
		sm.ao_enabled = false
		sm.roughness_texture = null
		sm.metallic_texture = null
	else:
		sm.vertex_color_use_as_albedo = true
		sm.vertex_color_is_srgb = false
	if arch.id == "bronze_guard":
		sm.roughness = 0.58
		sm.metallic = 0.32
		sm.metallic_specular = 0.40
	else:
		sm.roughness = 0.92
		sm.metallic = 0.0
		sm.metallic_specular = 0.12
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	return sm


func _extract_archetype_data(arch: Dictionary) -> Dictionary:
	var path := "res://assets/models/npcs/%s.glb" % arch.id
	var packed := load(path) as PackedScene
	if packed != null:
		var inst := packed.instantiate()
		var mi := _find_mesh_instance(inst)
		if mi != null and mi.mesh != null:
			var mesh: Mesh = mi.mesh.duplicate()
			var aabb := mesh.get_aabb()
			var cx := (aabb.position.x + aabb.end.x) * 0.5
			var cz := (aabb.position.z + aabb.end.z) * 0.5
			var offset := Vector3(-cx, -aabb.position.y, -cz)

			var has_pbr_tex := false
			if mesh.get_surface_count() > 0:
				var src_mat := mesh.surface_get_material(0)
				if src_mat is StandardMaterial3D and (src_mat as StandardMaterial3D).albedo_texture != null:
					has_pbr_tex = true
				mesh.surface_set_material(0, _polish_npc_material(src_mat, arch))
			inst.free()
			return {
				"packed": packed,
				"mesh": mesh,
				"offset": offset,
				"from_glb": true,
				"has_pbr_tex": has_pbr_tex,
			}
		inst.free()

	var fallback := CylinderMesh.new()
	fallback.top_radius = 0.18
	fallback.bottom_radius = 0.28
	fallback.height = 1.38
	fallback.radial_segments = 10
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.76, 0.66, 0.52)
	fmat.roughness = 0.90
	fmat.metallic_specular = 0.15
	fallback.material = fmat
	return {
		"packed": null,
		"mesh": fallback,
		"offset": Vector3(0.0, 0.69, 0.0),
		"from_glb": false,
		"has_pbr_tex": false,
	}


func _create_pool_rig(packed: PackedScene, arch: Dictionary, slot_idx: int) -> Dictionary:
	var inst := packed.instantiate() as Node3D
	inst.name = "RigPool_%s_%d" % [arch.id, slot_idx]
	inst.visible = false

	var mi := _find_mesh_instance(inst)
	if mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		mi.set_surface_override_material(0, _polish_npc_material(mi.get_active_material(0), arch))
		mi.extra_cull_margin = 2.0

	add_child(inst)

	var ap := _find_animation_player(inst)
	if ap != null:
		for key in ap.get_animation_list():
			var anim := ap.get_animation(key)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
		if ap.has_animation("Idle"):
			ap.play("Idle")
	return {"node": inst, "ap": ap, "npc_idx": -1, "anim": ""}


func _build_placements() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2100
	var list: Array = []

	var ramp_weights := [
		["brick_mason", 0.42], ["water_carrier", 0.24], ["foreman", 0.16],
		["royal_scribe", 0.10], ["temple_priest", 0.05], ["bronze_guard", 0.03],
	]
	for i in range(170):
		var dir := 1.0 if i % 2 == 0 else -1.0
		list.append({
			"arch": _pick_weighted(rng, ramp_weights),
			"mode": "ramp",
			"t": float(i) / 170.0 + rng.randf() * 0.004,
			"speed": (0.0014 + rng.randf() * 0.0012) * dir,
			"lat": float((i % 5) - 2) * 0.72 + rng.randf_range(-0.09, 0.09),
			"scale": 0.94 + rng.randf() * 0.13,
			"phase": rng.randf() * TAU,
			"freq": 4.8 + rng.randf() * 1.4,
		})

	var atrium_weights := [
		["temple_priest", 0.25], ["royal_scribe", 0.25], ["water_carrier", 0.18],
		["foreman", 0.14], ["brick_mason", 0.10], ["bronze_guard", 0.08],
	]
	for i in range(40):
		var dir := 1.0 if i % 2 == 0 else -1.0
		list.append({
			"arch": _pick_weighted(rng, atrium_weights),
			"mode": "atrium",
			"angle": float(i) / 40.0 * TAU + rng.randf() * 0.15,
			"r": 9.2 + rng.randf() * 19.5,
			"speed": (0.045 + rng.randf() * 0.04) * dir,
			"scale": 0.95 + rng.randf() * 0.11,
			"phase": rng.randf() * TAU,
			"freq": 4.2 + rng.randf() * 1.2,
		})

	var yard_weights := [
		["brick_mason", 0.38], ["water_carrier", 0.26], ["foreman", 0.18],
		["royal_scribe", 0.08], ["bronze_guard", 0.06], ["temple_priest", 0.04],
	]
	for i in range(68):
		var a := float(i) / 68.0 * TAU
		var r := 49.0 + float(i % 7) * 5.2
		list.append({
			"arch": _pick_weighted(rng, yard_weights),
			"mode": "yard",
			"cx": sin(a) * r,
			"cz": cos(a) * r,
			"radius": 2.5 + float(i % 4) * 1.4,
			"speed": (0.24 + float(i % 5) * 0.08) * (1.0 if i % 2 == 0 else -1.0),
			"phase": float(i) * 1.13,
			"scale": 0.93 + rng.randf() * 0.14,
			"freq": 4.6 + rng.randf() * 1.4,
		})

	var heroes := [
		{"arch": "bronze_guard", "x": -3.2, "y": 0.08, "z": 43.2, "yaw": 0.12, "scale": 1.04},
		{"arch": "bronze_guard", "x": 3.2, "y": 0.08, "z": 43.2, "yaw": -0.12, "scale": 1.04},
		{"arch": "bronze_guard", "x": -3.2, "y": 0.08, "z": 33.4, "yaw": PI - 0.12, "scale": 1.03},
		{"arch": "bronze_guard", "x": 3.2, "y": 0.08, "z": 33.4, "yaw": PI + 0.12, "scale": 1.03},
		{"arch": "bronze_guard", "x": -3.1, "y": 0.08, "z": -43.0, "yaw": PI, "scale": 1.02},
		{"arch": "bronze_guard", "x": 3.1, "y": 0.08, "z": -43.0, "yaw": PI, "scale": 1.02},
		{"arch": "temple_priest", "x": -5.4, "y": 0.08, "z": 6.8, "yaw": 2.48, "scale": 1.03},
		{"arch": "temple_priest", "x": 5.5, "y": 0.08, "z": 6.6, "yaw": -2.45, "scale": 1.02},
		{"arch": "temple_priest", "x": 0.0, "y": 0.08, "z": -8.6, "yaw": 0.0, "scale": 1.04},
		{"arch": "royal_scribe", "x": -2.4, "y": 0.08, "z": 8.6, "yaw": 2.86, "scale": 1.01},
		{"arch": "royal_scribe", "x": 2.8, "y": 0.08, "z": 8.4, "yaw": -2.82, "scale": 1.02},
		{"arch": "foreman", "x": 8.2, "y": 0.08, "z": 18.0, "yaw": -0.65, "scale": 1.03},
		{"arch": "foreman", "x": -26.5, "y": -999.0, "z": 96.0, "yaw": 0.35, "scale": 1.04},
		{"arch": "brick_mason", "x": -28.4, "y": -999.0, "z": 94.8, "yaw": 0.65, "scale": 1.01},
		{"arch": "water_carrier", "x": -17.8, "y": -999.0, "z": 97.5, "yaw": -0.55, "scale": 1.0},
	]
	for i in range(heroes.size()):
		var h: Dictionary = heroes[i]
		var hy: float = BabelMath.get_terrain_height(h.x, h.z) if h.y < -900.0 else h.y
		list.append({
			"arch": h.arch, "mode": "static",
			"x": h.x, "y": hy, "z": h.z, "yaw": h.yaw, "scale": h.scale, "phase": float(i) * 1.4,
		})

	for rp_cfg in [
		{"arch": "royal_scribe", "t": 0.365, "lat": -1.1, "yaw_off": PI, "scale": 1.02},
		{"arch": "foreman", "t": 0.372, "lat": 0.8, "yaw_off": 0.0, "scale": 1.03},
	]:
		var rp := BabelMath.get_ramp_point(rp_cfg.t)
		var rp_n := BabelMath.get_ramp_point(minf(1.0, rp_cfg.t + 0.004))
		var rx: float = sin(float(rp.theta)) * (float(rp.r) + float(rp_cfg.lat))
		var rz: float = cos(float(rp.theta)) * (float(rp.r) + float(rp_cfg.lat))
		var tx: float = sin(float(rp_n.theta)) * (float(rp_n.r) + float(rp_cfg.lat)) - rx
		var tz: float = cos(float(rp_n.theta)) * (float(rp_n.r) + float(rp_cfg.lat)) - rz
		list.append({
			"arch": rp_cfg.arch, "mode": "static",
			"x": rx, "y": float(rp.y) + 0.14, "z": rz,
			"yaw": atan2(tx, tz) + float(rp_cfg.yaw_off), "scale": float(rp_cfg.scale), "phase": 2.1,
		})

	return list


func build() -> void:
	_capsule_shape = CapsuleShape3D.new()
	_capsule_shape.radius = 0.34
	_capsule_shape.height = 1.7

	var placements := _build_placements()
	total_count = placements.size()
	var by_arch := {}
	for arch in ARCHETYPES:
		by_arch[arch.id] = []
	for p in placements:
		by_arch[p.arch].append(p)

	loaded_archetypes = 0
	pbr_textured_archetypes = 0
	animated_npc_count = 0

	for arch in ARCHETYPES:
		var list: Array = by_arch[arch.id]
		if list.is_empty():
			continue
		var data := _extract_archetype_data(arch)
		if data.from_glb:
			loaded_archetypes += 1
		if data.has_pbr_tex:
			pbr_textured_archetypes += 1

		var colliders: Array = []
		for i in range(list.size()):
			var d: Dictionary = list[i]
			var body: CollisionObject3D = null
			if d.mode == "static":
				body = StaticBody3D.new()
				body.name = "NPC_%s_Hero" % arch.id
				body.position = Vector3(d.x, d.y + 0.85, d.z)
			elif d.mode == "atrium" or (d.mode == "yard" and i % 2 == 0):
				var ab := AnimatableBody3D.new()
				ab.name = "NPC_%s" % arch.id
				ab.sync_to_physics = false
				body = ab
			if body != null:
				body.collision_layer = 4
				body.collision_mask = 0
				var cs := CollisionShape3D.new()
				cs.shape = _capsule_shape
				body.add_child(cs)
				add_child(body)
			colliders.append(body)

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = data.mesh
		mm.instance_count = list.size()

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "NPC_%s" % arch.id
		mmi.multimesh = mm
		mmi.custom_aabb = AABB(Vector3(-220.0, -20.0, -220.0), Vector3(440.0, 140.0, 440.0))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

		# Dynamic proximity rig pool (36 live articulated Skeleton3D + AnimationPlayer across ALL zones!)
		var pool: Array = []
		var packed: PackedScene = data.packed
		if packed != null:
			for s in range(int(arch.pool)):
				pool.append(_create_pool_rig(packed, arch, s))
				animated_npc_count += 1

		_entries.append({
			"id": arch.id,
			"mm": mm,
			"list": list,
			"offset": data.offset,
			"colliders": colliders,
			"pool": pool,
		})

	update(0.0, Vector3(26.0, 14.0, 152.0))


func _sample_npc(d: Dictionary, elapsed: float) -> Dictionary:
	var pos := Vector3.ZERO
	var heading := 0.0
	var is_walking := false
	var speed_scale := 1.0

	if d.mode == "ramp":
		is_walking = true
		var t := fposmod(float(d.t) + elapsed * float(d.speed), 1.0)
		var dt_step := 0.0025 if float(d.speed) >= 0.0 else -0.0025
		var t_ahead := clampf(t + dt_step, 0.0, 1.0)
		var rp := BabelMath.get_ramp_point(t)
		var rp_n := BabelMath.get_ramp_point(t_ahead)
		var rx: float = sin(float(rp.theta)) * (float(rp.r) + float(d.lat))
		var rz: float = cos(float(rp.theta)) * (float(rp.r) + float(d.lat))
		var nx: float = sin(float(rp_n.theta)) * (float(rp_n.r) + float(d.lat))
		var nz: float = cos(float(rp_n.theta)) * (float(rp_n.r) + float(d.lat))
		heading = atan2(nx - rx, nz - rz)
		pos = Vector3(rx, float(rp.y) + 0.14, rz)
		speed_scale = clampf(absf(float(d.speed)) / 0.002, 0.85, 1.35)
	elif d.mode == "atrium":
		is_walking = true
		var ang: float = float(d.angle) + elapsed * float(d.speed)
		var x := sin(ang) * float(d.r)
		var z := cos(ang) * float(d.r)
		var sgn := 1.0 if float(d.speed) >= 0.0 else -1.0
		heading = atan2(cos(ang) * sgn, -sin(ang) * sgn)
		pos = Vector3(x, 0.08, z)
		speed_scale = clampf(absf(float(d.speed)) * float(d.r) / 1.4, 0.75, 1.25)
	elif d.mode == "yard":
		is_walking = true
		var ang: float = elapsed * float(d.speed) + float(d.phase)
		var x: float = float(d.cx) + cos(ang) * float(d.radius)
		var z: float = float(d.cz) + sin(ang) * float(d.radius)
		var y := BabelMath.get_terrain_height(x, z)
		var sgn := 1.0 if float(d.speed) >= 0.0 else -1.0
		heading = atan2(-sin(ang) * sgn, cos(ang) * sgn)
		pos = Vector3(x, y, z)
		speed_scale = clampf(absf(float(d.speed)) * float(d.radius) / 1.4, 0.75, 1.25)
	else:
		pos = Vector3(float(d.x), float(d.y), float(d.z))
		heading = float(d.yaw)
		is_walking = false
		speed_scale = 1.0

	return {"pos": pos, "heading": heading, "walk": is_walking, "speed_scale": speed_scale}


func update(elapsed: float, viewer_pos: Vector3 = Vector3.ZERO) -> void:
	var bind_d2 := RIG_BIND_DIST * RIG_BIND_DIST
	var release_d2 := RIG_RELEASE_DIST * RIG_RELEASE_DIST
	var zero_xf := Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0.0, -500.0, 0.0))
	var bound_total := 0

	for entry in _entries:
		var mm: MultiMesh = entry.mm
		var list: Array = entry.list
		var offset: Vector3 = entry.offset
		var colliders: Array = entry.colliders
		var pool: Array = entry.pool

		# Sample all NPCs & track distances to viewer
		var samples: Array = []
		samples.resize(list.size())
		var dist2_list: Array = []
		dist2_list.resize(list.size())
		var candidates: Array = []

		for i in range(list.size()):
			var d: Dictionary = list[i]
			var s := _sample_npc(d, elapsed)
			samples[i] = s
			var col: CollisionObject3D = colliders[i]
			if col != null and d.mode != "static":
				col.position = s.pos + Vector3(0.0, 0.85, 0.0)
			if not pool.is_empty():
				var d2 := (s.pos as Vector3).distance_squared_to(viewer_pos)
				dist2_list[i] = d2
				if d2 <= bind_d2:
					candidates.append([d2, i])

		# Sticky slot ownership with distance hysteresis (eliminates per-frame rank-swap thrashing!)
		var rig_bound_set := {}
		var free_slots: Array = []
		for slot in range(pool.size()):
			var r: Dictionary = pool[slot]
			var idx: int = int(r.npc_idx)
			if idx >= 0 and idx < list.size() and float(dist2_list[idx]) <= release_d2:
				rig_bound_set[idx] = slot
			else:
				r.npc_idx = -1
				free_slots.append(slot)

		# Collect unbound candidates sorted nearest-first
		var unbound: Array = []
		for pair in candidates:
			if not rig_bound_set.has(pair[1]):
				unbound.append(pair)
		unbound.sort_custom(func(a, b): return a[0] < b[0])

		var u_ptr := 0
		# Fill any free slots first
		while not free_slots.is_empty() and u_ptr < unbound.size():
			var slot: int = free_slots.pop_back()
			var npc_i: int = unbound[u_ptr][1]
			u_ptr += 1
			var r: Dictionary = pool[slot]
			r.npc_idx = npc_i
			rig_bound_set[npc_i] = slot
			slot_rebind_count += 1

		# Evict farthest bound slot ONLY if an unbound candidate is at least EVICT_MARGIN closer
		while u_ptr < unbound.size():
			var cand_d := sqrt(float(unbound[u_ptr][0]))
			var cand_i: int = unbound[u_ptr][1]
			var far_slot := -1
			var far_d := -1.0
			for slot in range(pool.size()):
				var b_idx: int = int(pool[slot].npc_idx)
				if b_idx >= 0:
					var bd := sqrt(float(dist2_list[b_idx]))
					if bd > far_d:
						far_d = bd
						far_slot = slot
			if far_slot >= 0 and far_d > cand_d + EVICT_MARGIN:
				var old_idx: int = int(pool[far_slot].npc_idx)
				rig_bound_set.erase(old_idx)
				pool[far_slot].npc_idx = cand_i
				rig_bound_set[cand_i] = far_slot
				slot_rebind_count += 1
				u_ptr += 1
			else:
				break

		# Update every rig in place (never re-seek already-bound NPCs!)
		for slot in range(pool.size()):
			var r: Dictionary = pool[slot]
			var rnode: Node3D = r.node
			var npc_i: int = int(r.npc_idx)
			if npc_i >= 0:
				var d: Dictionary = list[npc_i]
				var s: Dictionary = samples[npc_i]
				rnode.visible = true
				rnode.position = s.pos
				rnode.rotation = Vector3(0.0, float(s.heading), 0.0)
				rnode.scale = Vector3.ONE * float(d.scale)

				var ap: AnimationPlayer = r.ap
				if ap != null:
					var want := "Walk" if s.walk else "Idle"
					var was_bound_id: int = int(r.get("last_npc_idx", -2))
					if r.anim != want or was_bound_id != npc_i:
						r.anim = want
						r["last_npc_idx"] = npc_i
						if ap.has_animation(want):
							ap.play(want)
							var alen := ap.get_animation(want).length
							if alen > 0.01:
								ap.seek(fposmod(float(d.phase) + elapsed * float(s.speed_scale), alen), true)
					ap.speed_scale = float(s.speed_scale)
				bound_total += 1
			else:
				rnode.visible = false
				r["last_npc_idx"] = -2

		for i in range(list.size()):
			if rig_bound_set.has(i):
				mm.set_instance_transform(i, zero_xf)
			else:
				var d: Dictionary = list[i]
				var s: Dictionary = samples[i]
				var sc := Vector3.ONE * float(d.scale)
				var basis := Basis.from_euler(Vector3(0.0, float(s.heading), 0.0)).scaled(sc)
				mm.set_instance_transform(i, Transform3D(basis, (s.pos as Vector3) + basis * offset))

	active_near_rigs = bound_total
