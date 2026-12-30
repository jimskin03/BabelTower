class_name PlayerController
extends CharacterBody3D

signal zone_changed(zone_name: String, fly_mode: bool, altitude: int, is_grounded: bool, last_collider: String)
signal waypoint_changed(index: int)
signal hud_toggled(visible: bool)
signal cursor_lock_changed(locked: bool)
signal throw_requested(origin: Vector3, velocity: Vector3)
signal reset_props_requested()
signal character_changed(archetype_label: String, third_person: bool)
signal footstep_triggered(on_stone: bool, sprinting: bool)
signal jumped()
signal landed(impact_speed: float)
signal ui_clicked()
signal music_toggle_requested()
signal skip_cycle_requested()
signal interact_requested()
signal cancel_requested()

const EYE_HEIGHT := 1.75
const WALK_SPEED := 6.2
const SPRINT_SPEED := 16.5
const FLY_SPEED := 24.0
const FLY_SPRINT_SPEED := 52.0
const JUMP_VELOCITY := 8.4
const GRAVITY := 21.0
const FALL_GRAVITY_MULT := 1.16
const MOUSE_SENS := 0.0022

const GROUND_ACCEL := 14.5
const GROUND_DECEL := 11.5
const AIR_ACCEL := 5.5
const AIR_DECEL := 1.6
const FLY_ACCEL := 9.5

const COYOTE_TIME := 0.14
const JUMP_BUFFER_TIME := 0.14

const FP_BASE_FOV := 60.0
const TP_BASE_FOV := 62.0
const SPRINT_FOV_BOOST := 5.5
const FALL_FOV_BOOST := 3.5
const THROW_FOV_PUNCH := 1.8
const SPRING_BASE_LEN := 4.2
const SPRING_SPRINT_LEN := 4.65
const SPRING_BASE_OFFSET := Vector3(0.45, 0.15, 0.0)

const AVATAR_LIST := [
	{"id": "foreman", "label": "Foreman"},
	{"id": "brick_mason", "label": "Mason"},
	{"id": "bronze_guard", "label": "Sentry"},
	{"id": "royal_scribe", "label": "Scribe"},
	{"id": "temple_priest", "label": "Priest"},
	{"id": "water_carrier", "label": "Carrier"},
]

var head: Node3D
var camera: Camera3D
var spring_arm: SpringArm3D
var tp_camera: Camera3D
var avatar_root: Node3D
var avatar_model: Node3D
var avatar_anim: AnimationPlayer
var col_shape: CollisionShape3D

var waypoints: Array = []
var active_waypoint: int = 0
var active_char_idx: int = 0
var third_person: bool = false
var fly_mode: bool = false
var yaw: float = 0.0
var pitch: float = 0.0
var bob_timer: float = 0.0
var hud_visible: bool = true
var input_enabled: bool = false
var dialogue_open: bool = false
var last_collider_name: String = ""
var _collider_clear_timer: float = 0.0
var _emit_timer: float = 0.0
var _dragging: bool = false
var _avatar_yaw: float = PI
var _current_bob: float = 0.0
var _step_accum: float = 0.0
var _was_on_floor: bool = true
var _last_vy: float = 0.0
var _shake: float = 0.0
var _shake_rng := RandomNumberGenerator.new()

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _jump_held_prev: bool = false
var _land_dip: float = 0.0
var _land_dip_vel: float = 0.0
var _recoil_pitch: float = 0.0
var _throw_fov_kick: float = 0.0
var _strafe_roll: float = 0.0
var _current_fov_fp: float = FP_BASE_FOV
var _current_fov_tp: float = TP_BASE_FOV
var _current_spring_len: float = SPRING_BASE_LEN
var _current_spring_offset: Vector3 = SPRING_BASE_OFFSET
var _fly_velocity: Vector3 = Vector3.ZERO


func _ready() -> void:
	name = "Player"
	collision_layer = 8 # Layer 4: Player
	collision_mask = 7  # Collide with World (1) | Props (2) | NPCs (4)

	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.45
	floor_stop_on_slope = true
	wall_min_slide_angle = deg_to_rad(15.0)
	safe_margin = 0.02

	col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.8
	col_shape.shape = cap
	col_shape.position = Vector3(0.0, 0.9, 0.0)
	add_child(col_shape)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	add_child(head)

	camera = Camera3D.new()
	camera.name = "FirstPersonCamera"
	camera.fov = FP_BASE_FOV
	camera.near = 0.35
	camera.far = 1100.0
	camera.current = true
	head.add_child(camera)

	# Third-person collision-safe SpringArm3D camera
	spring_arm = SpringArm3D.new()
	spring_arm.name = "ThirdPersonSpringArm"
	spring_arm.collision_mask = 1 # World geometry prevents wall clipping
	var sa_shape := SphereShape3D.new()
	sa_shape.radius = 0.28
	spring_arm.shape = sa_shape
	spring_arm.spring_length = SPRING_BASE_LEN
	spring_arm.margin = 0.25
	spring_arm.position = SPRING_BASE_OFFSET
	head.add_child(spring_arm)

	tp_camera = Camera3D.new()
	tp_camera.name = "ThirdPersonCamera"
	tp_camera.fov = TP_BASE_FOV
	tp_camera.near = 0.35
	tp_camera.far = 1100.0
	tp_camera.current = false
	spring_arm.add_child(tp_camera)

	avatar_root = Node3D.new()
	avatar_root.name = "AvatarRoot"
	avatar_root.visible = false
	add_child(avatar_root)

	_load_avatar(active_char_idx)

	waypoints = BabelMath.get_waypoints()
	teleport_to_waypoint(0)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found != null:
			return found
	return null


func _load_avatar(idx: int) -> void:
	if avatar_model != null and is_instance_valid(avatar_model):
		avatar_model.queue_free()
		avatar_model = null
		avatar_anim = null

	var cfg: Dictionary = AVATAR_LIST[idx]
	var path := "res://assets/models/npcs/%s.glb" % cfg.id
	var packed := load(path) as PackedScene
	if packed != null:
		avatar_model = packed.instantiate() as Node3D
		avatar_model.name = "Avatar_%s" % cfg.id
		avatar_model.rotation.y = _avatar_yaw
		var mi := _find_mesh_instance(avatar_model)
		if mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var src_mat := mi.get_active_material(0)
			if src_mat is StandardMaterial3D:
				var sm := (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				if sm.albedo_texture != null:
					sm.vertex_color_use_as_albedo = false
					sm.albedo_color = Color(0.95, 0.93, 0.90)
					sm.normal_enabled = false
					sm.ao_enabled = false
					sm.roughness_texture = null
					sm.metallic_texture = null
				if cfg.id == "bronze_guard":
					sm.roughness = 0.58
					sm.metallic = 0.32
					sm.metallic_specular = 0.40
				else:
					sm.roughness = 0.92
					sm.metallic = 0.0
					sm.metallic_specular = 0.12
				sm.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(0, sm)
				mi.extra_cull_margin = 2.0
		avatar_root.add_child(avatar_model)
		avatar_anim = _find_animation_player(avatar_model)
		if avatar_anim != null:
			for key in avatar_anim.get_animation_list():
				var anim := avatar_anim.get_animation(key)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR
			if avatar_anim.has_animation("Idle"):
				avatar_anim.play("Idle")

	character_changed.emit(cfg.label, third_person)


func set_third_person(enabled: bool) -> void:
	third_person = enabled
	camera.current = not third_person
	tp_camera.current = third_person
	avatar_root.visible = third_person
	var cfg: Dictionary = AVATAR_LIST[active_char_idx]
	character_changed.emit(cfg.label, third_person)


func cycle_character() -> void:
	active_char_idx = (active_char_idx + 1) % AVATAR_LIST.size()
	_load_avatar(active_char_idx)


func lock_cursor() -> void:
	input_enabled = true
	if not OS.has_feature("headless"):
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	cursor_lock_changed.emit(true)


func unlock_cursor() -> void:
	if not OS.has_feature("headless"):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	cursor_lock_changed.emit(false)


func set_fly_mode(enabled: bool) -> void:
	fly_mode = enabled
	velocity = Vector3.ZERO
	_fly_velocity = Vector3.ZERO
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	if fly_mode:
		collision_mask = 0
		col_shape.disabled = true
	else:
		collision_mask = 7
		col_shape.disabled = false
	_emit_state(true)


func teleport_to_waypoint(index: int) -> void:
	if index < 0 or index >= waypoints.size():
		return
	active_waypoint = index
	var wp: Dictionary = waypoints[index]
	global_position = wp.pos
	velocity = Vector3.ZERO
	_fly_velocity = Vector3.ZERO
	bob_timer = 0.0
	_current_bob = 0.0
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_land_dip = 0.0
	_land_dip_vel = 0.0
	_recoil_pitch = 0.0
	_throw_fov_kick = 0.0
	_strafe_roll = 0.0
	_current_fov_fp = FP_BASE_FOV
	_current_fov_tp = TP_BASE_FOV
	_current_spring_len = SPRING_BASE_LEN
	_current_spring_offset = SPRING_BASE_OFFSET

	var eye_pos: Vector3 = wp.pos + Vector3(0.0, EYE_HEIGHT, 0.0)
	var dir: Vector3 = (wp.look_at - eye_pos).normalized()
	yaw = atan2(-dir.x, -dir.z)
	pitch = asin(clampf(dir.y, -0.95, 0.95))
	_apply_look(0.0)
	waypoint_changed.emit(index)
	_emit_state(true)


func add_shake(amount: float) -> void:
	_shake = maxf(_shake, clampf(amount, 0.0, 1.5))


func _apply_look(bob_y: float) -> void:
	rotation.y = yaw
	head.rotation.x = clampf(pitch + _recoil_pitch, -PI * 0.49, PI * 0.49)
	head.position.y = EYE_HEIGHT + _land_dip + (0.0 if third_person else bob_y)
	camera.rotation.z = _strafe_roll
	tp_camera.rotation.z = _strafe_roll * 0.35
	camera.fov = _current_fov_fp
	tp_camera.fov = _current_fov_tp
	if _shake > 0.001:
		var ox := _shake_rng.randf_range(-_shake, _shake) * 0.28
		var oy := _shake_rng.randf_range(-_shake, _shake) * 0.28
		camera.h_offset = ox
		camera.v_offset = oy
		tp_camera.h_offset = ox
		tp_camera.v_offset = oy
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		tp_camera.h_offset = 0.0
		tp_camera.v_offset = 0.0


func get_look_forward_xz() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		match ke.keycode:
			KEY_ESCAPE:
				if dialogue_open:
					cancel_requested.emit()
				else:
					unlock_cursor()
			KEY_E:
				interact_requested.emit()
			KEY_F:
				set_fly_mode(not fly_mode)
				ui_clicked.emit()
			KEY_V:
				set_third_person(not third_person)
				ui_clicked.emit()
			KEY_N:
				cycle_character()
				ui_clicked.emit()
			KEY_M:
				music_toggle_requested.emit()
			KEY_H:
				hud_visible = not hud_visible
				hud_toggled.emit(hud_visible)
				ui_clicked.emit()
			KEY_1:
				teleport_to_waypoint(0)
			KEY_2:
				teleport_to_waypoint(1)
			KEY_3:
				teleport_to_waypoint(2)
			KEY_4:
				teleport_to_waypoint(3)
			KEY_5:
				teleport_to_waypoint(4)
			KEY_G:
				_fire_stone()
			KEY_R:
				reset_props_requested.emit()
			KEY_BRACKETRIGHT:
				skip_cycle_requested.emit()

	if not input_enabled:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if mb.pressed and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED and not OS.has_feature("headless"):
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
				cursor_lock_changed.emit(true)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_fire_stone()

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED or _dragging:
			yaw -= mm.relative.x * MOUSE_SENS
			pitch = clampf(pitch - mm.relative.y * MOUSE_SENS, -PI * 0.48, PI * 0.48)
			_apply_look(0.0)


func _fire_stone() -> void:
	var active_cam := tp_camera if third_person else camera
	var forward := -active_cam.global_transform.basis.z.normalized()
	var origin := active_cam.global_position + forward * (2.6 if third_person else 1.35)
	throw_requested.emit(origin, forward * 22.0 + Vector3.UP * 3.5)
	# Crisp subtle camera recoil & micro FOV punch on throw
	_recoil_pitch = minf(_recoil_pitch + 0.024, 0.06)
	_throw_fov_kick = maxf(_throw_fov_kick, THROW_FOV_PUNCH)
	add_shake(0.14)


func _get_move_axes() -> Vector2:
	var f := 0.0
	var r := 0.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		f += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		f -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		r += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		r -= 1.0
	return Vector2(r, f)


func _update_avatar_anim(axes: Vector2, sprint: bool, delta: float) -> void:
	if avatar_model == null:
		return
	var moving := axes.length_squared() > 0.01
	if moving:
		var target_local_yaw := atan2(axes.x, -axes.y)
		_avatar_yaw = lerp_angle(_avatar_yaw, target_local_yaw, clampf(delta * 10.0, 0.0, 1.0))
	avatar_model.rotation.y = _avatar_yaw

	if avatar_anim != null:
		var want := "Idle"
		if moving and not fly_mode:
			want = "Run" if (sprint and avatar_anim.has_animation("Run")) else "Walk"
		if avatar_anim.has_animation(want):
			if avatar_anim.current_animation != want:
				avatar_anim.play(want, 0.18)
			avatar_anim.speed_scale = 1.0 if want == "Run" else (1.55 if (want == "Walk" and sprint) else 1.0)


func _physics_process(delta: float) -> void:
	var axes := _get_move_axes()
	var sprint := Input.is_physical_key_pressed(KEY_SHIFT)
	var jump_held := Input.is_physical_key_pressed(KEY_SPACE)
	var jump_just_pressed := jump_held and not _jump_held_prev
	_jump_held_prev = jump_held

	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))

	var wish := forward * axes.y + right * axes.x
	if wish.length_squared() > 0.001:
		wish = wish.normalized()

	var recoil_decay := exp(-13.0 * delta)
	_recoil_pitch *= recoil_decay
	if absf(_recoil_pitch) < 0.0002:
		_recoil_pitch = 0.0
	_throw_fov_kick = lerpf(_throw_fov_kick, 0.0, 1.0 - exp(-11.0 * delta))

	# Critically-damped landing dip spring recovery
	var dip_accel := -115.0 * _land_dip - 16.5 * _land_dip_vel
	_land_dip_vel += dip_accel * delta
	_land_dip += _land_dip_vel * delta
	if absf(_land_dip) < 0.0005 and absf(_land_dip_vel) < 0.005:
		_land_dip = 0.0
		_land_dip_vel = 0.0

	var target_fov_boost := 0.0
	var target_roll := 0.0

	if fly_mode:
		var spd := FLY_SPRINT_SPEED if sprint else FLY_SPEED
		var mv := 0.0
		if jump_held:
			mv += 1.0
		if Input.is_physical_key_pressed(KEY_C) or Input.is_physical_key_pressed(KEY_CTRL):
			mv -= 1.0
		var target_fly_vel := Vector3(wish.x * spd, mv * spd * 0.75, wish.z * spd)
		var fly_blend := 1.0 - exp(-FLY_ACCEL * delta)
		_fly_velocity = _fly_velocity.lerp(target_fly_vel, fly_blend)
		global_position += _fly_velocity * delta
		var min_y := BabelMath.get_terrain_height(global_position.x, global_position.z) + 0.5
		if global_position.y < min_y:
			global_position.y = min_y
			_fly_velocity.y = maxf(_fly_velocity.y, 0.0)
		global_position.x = clampf(global_position.x, -360.0, 360.0)
		global_position.z = clampf(global_position.z, -360.0, 360.0)
		global_position.y = minf(220.0, global_position.y)

		var fly_ratio := clampf(_fly_velocity.length() / FLY_SPRINT_SPEED, 0.0, 1.0)
		target_fov_boost = fly_ratio * 6.5 if sprint else fly_ratio * 2.0
		target_roll = -axes.x * 0.014
		_shake = maxf(0.0, _shake - delta * 1.6)
		_current_fov_fp = lerpf(_current_fov_fp, FP_BASE_FOV + target_fov_boost + _throw_fov_kick, 1.0 - exp(-8.0 * delta))
		_current_fov_tp = lerpf(_current_fov_tp, TP_BASE_FOV + target_fov_boost * 0.8 + _throw_fov_kick * 0.75, 1.0 - exp(-8.0 * delta))
		_strafe_roll = lerpf(_strafe_roll, target_roll, 1.0 - exp(-10.0 * delta))
		_apply_look(0.0)
	else:
		var spd := SPRINT_SPEED if sprint else WALK_SPEED
		var grounded := is_on_floor()

		# Smooth ground/air acceleration & weighted deceleration inertia
		var target_vx := wish.x * spd
		var target_vz := wish.z * spd
		var has_input := wish.length_squared() > 0.001
		var accel_rate := (GROUND_ACCEL if has_input else GROUND_DECEL) if grounded else (AIR_ACCEL if has_input else AIR_DECEL)
		var blend := 1.0 - exp(-accel_rate * delta)
		velocity.x = lerpf(velocity.x, target_vx, blend)
		velocity.z = lerpf(velocity.z, target_vz, blend)
		if not has_input and Vector2(velocity.x, velocity.z).length() < 0.04:
			velocity.x = 0.0
			velocity.z = 0.0

		# Coyote time & jump buffering (0.14s each)
		if grounded:
			_coyote_timer = COYOTE_TIME
		else:
			_coyote_timer = maxf(0.0, _coyote_timer - delta)

		if jump_just_pressed:
			_jump_buffer_timer = JUMP_BUFFER_TIME
		else:
			_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

		var did_jump := false
		if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
			velocity.y = JUMP_VELOCITY
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0
			did_jump = true
			jumped.emit()
		elif grounded:
			velocity.y = -1.5
		else:
			var g := GRAVITY * (FALL_GRAVITY_MULT if velocity.y < 0.0 else 1.0)
			velocity.y -= g * delta

		_last_vy = velocity.y
		move_and_slide()

		var now_grounded := is_on_floor()
		if now_grounded and not _was_on_floor and not did_jump:
			if _last_vy < -3.0:
				var dip_strength := clampf((absf(_last_vy) - 2.6) * 0.16, 0.28, 2.2)
				_land_dip_vel -= dip_strength
			if _last_vy < -4.5:
				landed.emit(_last_vy)
			if _last_vy < -10.5:
				add_shake(clampf((absf(_last_vy) - 10.0) * 0.032, 0.08, 0.35))
		_was_on_floor = now_grounded

		for i in range(get_slide_collision_count()):
			var col := get_slide_collision(i)
			var collider := col.get_collider()
			if collider is RigidBody3D:
				var rb := collider as RigidBody3D
				var normal := col.get_normal()
				var push_dir := Vector3(-normal.x, 0.15, -normal.z).normalized()
				var push_strength := clampf(spd * 3.5, 18.0, 55.0)
				rb.apply_central_impulse(push_dir * push_strength)
				last_collider_name = rb.name
				_collider_clear_timer = 1.2
			elif collider is Node and absf(col.get_normal().y) < 0.65:
				var cname := (collider as Node).name
				if not cname.is_empty():
					last_collider_name = cname
					_collider_clear_timer = 0.8

		global_position.x = clampf(global_position.x, -320.0, 320.0)
		global_position.z = clampf(global_position.z, -320.0, 320.0)

		var target_bob := 0.0
		var hspeed := Vector2(velocity.x, velocity.z).length()
		if now_grounded and hspeed > 0.4:
			bob_timer += delta * (12.5 if sprint else 8.2)
			target_bob = sin(bob_timer) * (0.07 if sprint else 0.04)
			_step_accum += delta * (3.1 if sprint else 1.85)
			if _step_accum >= 1.0:
				_step_accum -= 1.0
				var r_xz := sqrt(global_position.x * global_position.x + global_position.z * global_position.z)
				footstep_triggered.emit(r_xz < 48.0, sprint)
		else:
			_step_accum = 0.7
		_current_bob = lerpf(_current_bob, target_bob, 1.0 - exp(-14.0 * delta))

		# Dynamic FOV kick from sprinting and falling fast
		var sprint_ratio := clampf((hspeed - WALK_SPEED) / maxf(0.1, SPRINT_SPEED - WALK_SPEED), 0.0, 1.0)
		var fall_ratio := clampf((-velocity.y - 7.5) / 18.0, 0.0, 1.0) if not now_grounded else 0.0
		target_fov_boost = sprint_ratio * SPRINT_FOV_BOOST + fall_ratio * FALL_FOV_BOOST
		target_roll = -axes.x * clampf(hspeed / SPRINT_SPEED, 0.25, 1.0) * 0.015

		_current_fov_fp = lerpf(_current_fov_fp, FP_BASE_FOV + target_fov_boost + _throw_fov_kick, 1.0 - exp(-8.5 * delta))
		_current_fov_tp = lerpf(_current_fov_tp, TP_BASE_FOV + target_fov_boost * 0.8 + _throw_fov_kick * 0.75, 1.0 - exp(-8.5 * delta))
		_strafe_roll = lerpf(_strafe_roll, target_roll, 1.0 - exp(-10.0 * delta))
		_shake = maxf(0.0, _shake - delta * 1.45)
		_apply_look(_current_bob)

	if third_person:
		var hspeed_tp := _fly_velocity.length() if fly_mode else Vector2(velocity.x, velocity.z).length()
		var target_len := SPRING_SPRINT_LEN if (sprint and hspeed_tp > WALK_SPEED * 0.8) else SPRING_BASE_LEN
		var target_off := SPRING_BASE_OFFSET + Vector3(axes.x * 0.14, 0.06 if (not fly_mode and not is_on_floor()) else 0.0, 0.0)
		var sa_blend := 1.0 - exp(-7.5 * delta)
		_current_spring_len = lerpf(_current_spring_len, target_len, sa_blend)
		_current_spring_offset = _current_spring_offset.lerp(target_off, sa_blend)
		spring_arm.spring_length = _current_spring_len
		spring_arm.position = _current_spring_offset
		avatar_root.visible = spring_arm.get_hit_length() >= 0.85

	_update_avatar_anim(axes, sprint, delta)

	if _collider_clear_timer > 0.0:
		_collider_clear_timer -= delta
		if _collider_clear_timer <= 0.0:
			last_collider_name = ""

	_emit_timer += delta
	if _emit_timer >= 0.12:
		_emit_timer = 0.0
		_emit_state(false)


func _emit_state(force: bool) -> void:
	var zone := BabelMath.compute_zone_name(global_position)
	var alt := int(roundf(maxf(0.0, global_position.y)))
	if force or true:
		zone_changed.emit(zone, fly_mode, alt, is_on_floor(), last_collider_name)
