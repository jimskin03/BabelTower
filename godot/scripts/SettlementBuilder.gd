class_name SettlementBuilder
extends Node3D

var _smoke: Array = []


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


func build(mats: Dictionary) -> void:
	var adobe_mat: StandardMaterial3D = mats.adobe_mat
	var brick_mat: StandardMaterial3D = mats.brick_mat
	var wood_mat: StandardMaterial3D = mats.wood_mat
	var tent_mat: StandardMaterial3D = mats.tent_mat
	var puddle_mat: StandardMaterial3D = mats.puddle_mat
	var cloud_tex: Texture2D = mats.cloud_tex

	var static_body := StaticBody3D.new()
	static_body.name = "SettlementStaticBody"
	static_body.collision_layer = 1
	static_body.collision_mask = 0
	add_child(static_body)

	# 1. Beehive brick kilns & smoke plumes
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

	# 2. Mud-brick village houses (MultiMesh + colliders)
	var houses: Array = []
	var add_cluster := func(cx: float, cz: float, cnt: int, sx: float, sz: float):
		for i in range(cnt):
			var hx := cx + (sin(float(i) * 12.9898 + cx) * 0.5) * sx * 2.0
			var hz := cz + (cos(float(i) * 78.233 + cz) * 0.5) * sz * 2.0
			if sqrt(hx * hx + hz * hz) < 56.0:
				continue
			if absf(hx - 14.0) < 12.0 and hz > 40.0 and hz < 110.0:
				continue
			if hx > 30.0 and hx < 86.0 and hz > 92.0 and hz < 145.0:
				continue
			houses.append({
				"x": hx, "z": hz,
				"w": 4.8 + float(i % 4) * 1.4,
				"h": 3.2 + float(i % 3) * 1.15,
				"d": 4.6 + float((i + 1) % 3) * 1.35,
				"yaw": fmod(float(i) * 0.57, PI),
			})
	add_cluster.call(-112.0, 24.0, 34, 42.0, 48.0)
	add_cluster.call(-132.0, -26.0, 26, 36.0, 40.0)
	add_cluster.call(108.0, 12.0, 34, 38.0, 44.0)
	add_cluster.call(128.0, -38.0, 28, 36.0, 38.0)
	add_cluster.call(52.0, 74.0, 6, 16.0, 12.0)
	add_cluster.call(0.0, -108.0, 28, 60.0, 28.0)

	var h_box := BoxMesh.new(); h_box.size = Vector3.ONE; h_box.material = adobe_mat
	var parapet_mat := StandardMaterial3D.new(); parapet_mat.albedo_color = Color(0.61, 0.49, 0.35); parapet_mat.roughness = 0.96
	var r_box := BoxMesh.new(); r_box.size = Vector3.ONE; r_box.material = parapet_mat
	var door_mat := StandardMaterial3D.new(); door_mat.albedo_color = Color(0.14, 0.10, 0.06); door_mat.roughness = 0.98
	var d_box := BoxMesh.new(); d_box.size = Vector3.ONE; d_box.material = door_mat

	var h_mm := MultiMesh.new(); h_mm.transform_format = MultiMesh.TRANSFORM_3D; h_mm.mesh = h_box; h_mm.instance_count = houses.size()
	var r_mm := MultiMesh.new(); r_mm.transform_format = MultiMesh.TRANSFORM_3D; r_mm.mesh = r_box; r_mm.instance_count = houses.size()
	var d_mm := MultiMesh.new(); d_mm.transform_format = MultiMesh.TRANSFORM_3D; d_mm.mesh = d_box; d_mm.instance_count = houses.size()

	for i in range(houses.size()):
		var hp: Dictionary = houses[i]
		var hy := BabelMath.get_terrain_height(hp.x, hp.z)
		var yaw: float = hp.yaw
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0))
		h_mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3(hp.w, hp.h, hp.d)), Vector3(hp.x, hy + hp.h * 0.5 - 0.15, hp.z)))
		r_mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3(hp.w + 0.25, 0.36, hp.d + 0.25)), Vector3(hp.x, hy + hp.h + 0.08, hp.z)))
		d_mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3(1.05, 1.9, 0.2)), Vector3(hp.x + sin(yaw) * (hp.d * 0.5 + 0.04), hy + 0.95, hp.z + cos(yaw) * (hp.d * 0.5 + 0.04))))
		_add_box_col(static_body, Vector3(hp.w, hp.h, hp.d), Vector3(hp.x, hy + hp.h * 0.5 - 0.15, hp.z), yaw)

	for pair in [["VillageHouses", h_mm], ["VillageRoofs", r_mm], ["VillageDoors", d_mm]]:
		var mmi := MultiMeshInstance3D.new()
		mmi.name = pair[0]
		mmi.multimesh = pair[1]
		add_child(mmi)

	# 3. Tents, timber log piles, brick stacks, carts
	for ts in [
		{"x": -34.0, "z": 78.0, "yaw": 0.4},
		{"x": -25.0, "z": 86.0, "yaw": -0.2},
		{"x": -46.0, "z": 62.0, "yaw": 0.9},
		{"x": 24.0, "z": 70.0, "yaw": -0.5},
		{"x": -12.0, "z": 98.0, "yaw": 0.25},
	]:
		_add_tent(static_body, wood_mat, tent_mat, ts.x, ts.z, ts.yaw)

	for lp in [
		{"x": -44.0, "z": 82.0, "yaw": 0.35},
		{"x": -38.0, "z": 88.0, "yaw": 0.42},
		{"x": -18.0, "z": 64.0, "yaw": -0.15},
		{"x": 28.0, "z": 58.0, "yaw": 0.85},
	]:
		_add_log_pile(static_body, wood_mat, lp.x, lp.z, lp.yaw)

	var stacks := [
		Vector2(-50.0, 72.0), Vector2(-53.0, 66.0), Vector2(-24.0, 56.0),
		Vector2(14.0, 54.0), Vector2(32.0, 48.0), Vector2(-64.0, 58.0),
	]
	for i in range(stacks.size()):
		var sp: Vector2 = stacks[i]
		var sy := BabelMath.get_terrain_height(sp.x, sp.y)
		var h := 1.6 + float(i % 3) * 0.55
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(3.8, h, 2.4)
		mi.mesh = bm
		mi.material_override = brick_mat if i % 2 == 0 else adobe_mat
		mi.position = Vector3(sp.x, sy + h * 0.5, sp.y)
		mi.rotation.y = float(i) * 0.45
		add_child(mi)
		_add_box_col(static_body, bm.size, mi.position, mi.rotation.y)

	for cs in [
		{"x": -4.0, "z": 92.0, "yaw": 0.2},
		{"x": -12.0, "z": 76.0, "yaw": 1.1},
		{"x": 16.0, "z": 64.0, "yaw": -0.6},
		{"x": 34.0, "z": 56.0, "yaw": 1.45},
		{"x": -32.0, "z": 64.0, "yaw": 0.7},
		{"x": -56.0, "z": 48.0, "yaw": 0.1},
	]:
		_add_cart(static_body, wood_mat, cs.x, cs.z, cs.yaw)

	# 4. Reflective clay-pit puddles
	for pd in [
		{"x": -41.0, "z": 66.0, "rx": 5.5, "rz": 3.4},
		{"x": -29.0, "z": 72.0, "rx": 3.8, "rz": 2.5},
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
