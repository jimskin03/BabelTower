extends SceneTree

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] ", msg)
	else:
		print("[FAIL] ", msg)
		_failed.append(msg)


func _wait_ticks(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _find_skeleton(node: Node) -> Skeleton3D:
	if node == null:
		return null
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("=== Tower of Babel Godot 4.8 Collision Physics Tests ===")
	var main_packed := load("res://scenes/Main.tscn") as PackedScene
	_check(main_packed != null, "Main.tscn loads")
	if main_packed == null:
		quit(1)
		return

	var main := main_packed.instantiate()
	root.add_child(main)
	await _wait_ticks(6)

	var player: CharacterBody3D = main.get_node("Player")
	var npcs = main.get_node("NPCs")
	var props = main.get_node("PhysicsProps")
	var audio = main.get_node("AudioManager")
	var tower = main.get_node("Tower")
	var heaven = main.get_node("KingdomOfHeaven")
	var cycle = main.get_node("TowerCycleManager")

	_check(audio != null and audio.all_loaded(), "AudioManager loaded music, ambient wind, and all 10 SFX (incl. thunder & heaven chime)")
	audio.toggle_music()
	var after_off: bool = audio.music_enabled
	audio.toggle_music()
	_check((not after_off) and audio.music_enabled, "Music ON/OFF toggle works cleanly")

	# Test 5-minute perpetual construction cycle & Kingdom of Heaven
	_check(cycle != null and absf(cycle.CYCLE_DURATION - 300.0) < 0.01, "Construction cycle duration is 5 minutes (300s)")
	_check(cycle.phase == "BUILDING" and not heaven.visible, "Cycle starts in BUILDING phase with Kingdom of Heaven hidden")
	_check(npcs.active_builder_count == 18, "Active animated construction crew spawned (got %d)" % npcs.active_builder_count)
	var h_start: float = tower.current_build_height
	cycle.set_progress(0.5, true)
	var h_mid: float = tower.current_build_height
	_check(h_mid > h_start + 20.0, "Tower grows taller as construction advances (start=%.1fm -> mid=%.1fm)" % [h_start, h_mid])
	cycle.set_progress(1.0, true)
	await _wait_ticks(4)
	_check(cycle.phase == "COMPLETE" and heaven.is_revealed(), "At 05:00 (100%%), tower completes and Kingdom of Heaven appears")
	_check(heaven.get_node("HeavenUnreachableBarrier").collision_layer == 1, "Unreachable celestial barrier blocks entry to Kingdom of Heaven")
	# Clicking skip while already COMPLETE must NOT trigger divine wrath!
	cycle.skip_ahead(0.25)
	_check(cycle.phase == "COMPLETE", "Skip button while COMPLETE does NOT invoke divine wrath")
	# NPCs reaching top of ramp/summit must NOT trigger divine wrath!
	player.global_position = Vector3(26.0, 14.0, 152.0)
	npcs.update(50.0, player.global_position)
	cycle.call("_update_cycle", 0.016)
	_check(cycle.phase == "COMPLETE", "NPCs at summit do NOT invoke divine wrath")
	# Standing on Cloud Summit (top of tower) must NOT trigger divine wrath!
	player.global_position = Vector3(0.0, 92.25, 11.4)
	cycle.call("_update_cycle", 0.016)
	_check(cycle.phase == "COMPLETE", "Standing on Cloud Summit does NOT invoke divine wrath")
	# Stairway to Heaven must be visible and have active physics collision in COMPLETE
	var stair_body := heaven.get_node_or_null("StairwayToHeavenBody") as StaticBody3D
	_check(stair_body != null and stair_body.collision_layer == 1, "Walkable Golden Stairway to Heaven is active in COMPLETE phase")
	# Entering through the Threshold Gate at the top of the stairway triggers God's wrath!
	player.global_position = Vector3(0.0, 118.0, 0.0)
	cycle.call("_update_cycle", 0.016)
	_check(cycle.phase == "SMITING", "Entering Threshold Gate via Stairway to Heaven triggers God's wrath (SMITING)")
	cycle.call("_update_cycle", 2.0)
	_check(heaven.get_node("DivineLightning").visible, "Divine lightning bolt strikes tower during SMITING")
	cycle.call("_update_cycle", 5.0)
	_check(cycle.phase == "BUILDING" and cycle.get_progress() < 0.05 and not heaven.is_revealed(), "After strike, tower resets to BUILDING phase for perpetual loop")
	# Build tower fully for remaining physics geometry tests (pause cycle auto-smite on WP5 via BUILDING at 0.999)
	cycle.set_progress(0.999, true)
	tower.set_build_progress(1.0, 0.0)
	cycle.set_process(false)
	await _wait_ticks(3)

	_check(npcs.loaded_archetypes == 6, "All 6 NPC GLB archetypes loaded (got %d)" % npcs.loaded_archetypes)
	_check(npcs.pbr_textured_archetypes == 6, "All 6 NPC archetypes have embedded PBR albedo textures (got %d)" % npcs.pbr_textured_archetypes)
	_check(npcs.animated_npc_count >= 36, "Proximity rig pool initialized (got %d rigs)" % npcs.animated_npc_count)
	_check(npcs.total_count >= 290, "NPC crowd populated (got %d)" % npcs.total_count)

	# Check 20-bone skeleton & Idle/Walk/Run animations on player avatar
	player.set_third_person(true)
	player.cycle_character()
	await _wait_ticks(5)
	var sk := _find_skeleton(player.avatar_model)
	_check(sk != null and sk.get_bone_count() == 20, "Character rig has 20 articulated bones (got %d)" % (sk.get_bone_count() if sk else 0))
	var has_clips: bool = player.avatar_anim != null and player.avatar_anim.has_animation("Idle") and player.avatar_anim.has_animation("Walk") and player.avatar_anim.has_animation("Run")
	_check(has_clips, "Character rig has Idle, Walk, and Run animations")
	_check(player.third_person and player.avatar_root.visible, "3rd-person rigged avatar toggles and switches archetypes cleanly")
	player.call("_update_avatar_anim", Vector2(0.0, 1.0), false, 1.0)
	_check(cos(player.avatar_model.rotation.y) < -0.9, "3rd-person avatar faces forward (-Z) away from camera when moving forward (yaw=%.2f)" % player.avatar_model.rotation.y)
	player.call("_update_avatar_anim", Vector2(1.0, 0.0), false, 1.0)
	_check(sin(player.avatar_model.rotation.y) > 0.9, "3rd-person avatar faces right (+X) when strafing right (yaw=%.2f)" % player.avatar_model.rotation.y)
	player.call("_update_avatar_anim", Vector2(0.0, -1.0), false, 1.0)
	_check(cos(player.avatar_model.rotation.y) > 0.9, "3rd-person avatar faces camera (+Z) when moving backward (yaw=%.2f)" % player.avatar_model.rotation.y)
	player.call("_update_avatar_anim", Vector2(0.0, 1.0), false, 1.0)
	player.set_third_person(false)

	# Test 1: All 5 waypoints land solidly on geometry
	var expected_floors := [
		BabelMath.get_terrain_height(26.0, 152.0),
		BabelMath.get_terrain_height(-22.0, 108.0),
		0.08,
		BabelMath.get_ramp_point(0.35).y + 0.14,
		92.1,
	]
	for i in range(5):
		player.teleport_to_waypoint(i)
		await _wait_ticks(45)
		var y_diff := absf(player.global_position.y - expected_floors[i])
		_check(
			player.is_on_floor() and y_diff < 1.2,
			"Waypoint %d grounded near %.2fm (actual=%.2fm, on_floor=%s)" % [i + 1, expected_floors[i], player.global_position.y, str(player.is_on_floor())]
		)
		if i == 3:
			npcs.update(0.2, player.global_position)
			_check(npcs.active_near_rigs > 0, "Spiral Ramp WP4 has live proximity rigs active (got %d)" % npcs.active_near_rigs)

	# Test 2: Wall / colonnade pillar collision blocks penetration
	# Move just inside Grand Atrium facing a colonnade pillar at angle 0 -> (0, 0.2, 21.5)
	player.global_position = Vector3(0.0, 0.25, 16.5)
	player.velocity = Vector3.ZERO
	await _wait_ticks(10)
	var hit_wall := false
	for _i in range(60):
		player.velocity = Vector3(0.0, -0.2, 6.2)
		player.move_and_slide()
		if player.is_on_wall():
			hit_wall = true
		await physics_frame
	_check(
		hit_wall and player.global_position.z < 20.6,
		"Atrium colonnade pillar blocks player (z=%.2fm < 20.6m, hit_wall=%s)" % [player.global_position.z, str(hit_wall)]
	)

	# Test 3: Spiral ramp outer parapet wall stops player from falling off
	var rp := BabelMath.get_ramp_point(0.35)
	var radial_out := Vector3(sin(rp.theta), 0.0, cos(rp.theta)).normalized()
	player.global_position = Vector3(rp.x, rp.y + 0.35, rp.z)
	player.velocity = Vector3.ZERO
	await _wait_ticks(15)
	var start_r := Vector2(player.global_position.x, player.global_position.z).length()
	var hit_parapet := false
	for _i in range(70):
		player.velocity = radial_out * 6.0 + Vector3(0.0, -0.5, 0.0)
		player.move_and_slide()
		if player.is_on_wall():
			hit_parapet = true
		await physics_frame
	var end_r := Vector2(player.global_position.x, player.global_position.z).length()
	var ramp_y_drop: float = float(rp.y) - player.global_position.y
	_check(
		hit_parapet and ramp_y_drop < 1.2 and end_r < rp.r + 3.2,
		"Spiral ramp parapet contains player (start_r=%.2f, end_r=%.2f, drop=%.2f, hit_wall=%s)" % [start_r, end_r, ramp_y_drop, str(hit_parapet)]
	)

	# Test 3b: Moving-character stability along Spiral Ramp (zero slot thrashing & continuous floor contact)
	var rp_s := BabelMath.get_ramp_point(0.35)
	var rp_next := BabelMath.get_ramp_point(0.36)
	var walk_dir := Vector3(float(rp_next.x) - float(rp_s.x), 0.0, float(rp_next.z) - float(rp_s.z)).normalized()
	player.global_position = Vector3(float(rp_s.x), float(rp_s.y) + 0.25, float(rp_s.z))
	player.velocity = Vector3.ZERO
	await _wait_ticks(15)
	var rebinds_before: int = npcs.slot_rebind_count
	var air_frames := 0
	for _k in range(60):
		player.velocity = walk_dir * 4.5 + Vector3(0.0, -1.5, 0.0)
		player.move_and_slide()
		if not player.is_on_floor():
			air_frames += 1
		await physics_frame
	var rebinds_during: int = npcs.slot_rebind_count - rebinds_before
	_check(
		rebinds_during <= 6 and air_frames <= 3,
		"Moving along Spiral Ramp stays stable (rebinds=%d, air_frames=%d)" % [rebinds_during, air_frames]
	)

	# Test 4: Dynamic RigidBody3D falls under gravity & rests on atrium floor
	var block: RigidBody3D = props.spawn_thrown_stone(Vector3(0.0, 3.2, 12.0), Vector3.ZERO)
	await _wait_ticks(120)
	_check(
		block.global_position.y > 0.15 and block.global_position.y < 1.2,
		"RigidBody3D sandstone block lands on atrium floor (y=%.2fm)" % block.global_position.y
	)

	# Test 5: Dynamic RigidBody3D responds to collision impulse (14kg block, mu=0.82, g=21.0)
	var target_block: RigidBody3D = props.spawn_thrown_stone(Vector3(4.0, 0.45, 14.0), Vector3.ZERO)
	await _wait_ticks(30)
	var before_pos := target_block.global_position
	target_block.apply_central_impulse(Vector3(98.0, 12.0, 0.0))
	await _wait_ticks(35)
	var moved := target_block.global_position.distance_to(before_pos)
	_check(
		moved > 0.8,
		"Dynamic RigidBody3D responds to collision impulse (moved=%.2fm)" % moved
	)

	print("=== Summary: %d failure(s) ===" % _failed.size())
	if _failed.size() == 0:
		print("ALL PHYSICS TESTS PASSED")
		quit(0)
	else:
		quit(1)
