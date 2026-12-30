class_name TowerCycleManager
extends Node

signal state_changed(phase: String, progress: float, time_sec: float, duration_sec: float)
signal heaven_revealed()
signal divine_strike_started()
signal divine_strike_impact()
signal cycle_reset()
signal screen_flash_requested(alpha: float)

const CYCLE_DURATION := 300.0 # 5 minutes per full construction cycle
const SMITE_DURATION := 6.5
const PHASE_BUILDING := "BUILDING"
const PHASE_COMPLETE := "COMPLETE"
const PHASE_SMITING := "SMITING"

var phase: String = PHASE_BUILDING
var elapsed_cycle: float = 0.0
var smite_timer: float = 0.0
var _impact_fired: bool = false
var _secondary_burst_fired: bool = false
var _emit_timer: float = 0.0

var tower_builder: TowerBuilder
var heaven: KingdomOfHeaven
var player: PlayerController
var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var props_builder: PhysicsPropsBuilder

var _base_sun_color := Color(1.0, 0.85, 0.66)
var _base_sun_energy := 1.32
var _base_fog_color := Color(0.58, 0.52, 0.44)
var _base_ambient_energy := 0.38
var _strike_debris: Array[RigidBody3D] = []


func configure(
	p_tower: TowerBuilder,
	p_heaven: KingdomOfHeaven,
	p_player: PlayerController,
	p_sun: DirectionalLight3D,
	p_env: WorldEnvironment,
	p_props: PhysicsPropsBuilder
) -> void:
	tower_builder = p_tower
	heaven = p_heaven
	player = p_player
	sun_light = p_sun
	world_env = p_env
	props_builder = p_props
	if sun_light != null:
		_base_sun_color = sun_light.light_color
		_base_sun_energy = sun_light.light_energy
	if world_env != null and world_env.environment != null:
		_base_fog_color = world_env.environment.fog_light_color
		_base_ambient_energy = world_env.environment.ambient_light_energy
	# Start perpetually at beginning of construction cycle
	set_progress(0.0, true)


func get_progress() -> float:
	return clampf(elapsed_cycle / CYCLE_DURATION, 0.0, 1.0)


func set_progress(p: float, immediate_visual: bool = false) -> void:
	var clamped := clampf(p, 0.0, 1.0)
	elapsed_cycle = clamped * CYCLE_DURATION
	if clamped >= 1.0:
		if phase != PHASE_COMPLETE:
			phase = PHASE_COMPLETE
			heaven_revealed.emit()
		if tower_builder != null:
			tower_builder.set_build_progress(1.0, 0.0)
		if heaven != null:
			heaven.set_reveal(1.0, immediate_visual)
			heaven.set_strike_state(0.0, false, 0.0)
	else:
		phase = PHASE_BUILDING
		smite_timer = 0.0
		_impact_fired = false
		_secondary_burst_fired = false
		if tower_builder != null:
			tower_builder.set_build_progress(clamped, 0.0)
		if heaven != null:
			heaven.set_reveal(0.0, immediate_visual)
			heaven.set_strike_state(0.0, false, 0.0)
		_restore_atmosphere()
	state_changed.emit(phase, get_progress(), elapsed_cycle, CYCLE_DURATION)


func skip_ahead(delta_frac: float = 0.25) -> void:
	# Skip button only advances construction progress up to completion.
	# It MUST NEVER invoke divine wrath; only the player/operator entering the summit does.
	if phase == PHASE_BUILDING:
		set_progress(minf(1.0, get_progress() + delta_frac), false)


func trigger_smite() -> void:
	if phase == PHASE_SMITING:
		return
	phase = PHASE_SMITING
	smite_timer = 0.0
	_impact_fired = false
	_secondary_burst_fired = false
	divine_strike_started.emit()
	state_changed.emit(phase, 1.0, CYCLE_DURATION, CYCLE_DURATION)


func _smoothstep(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _spawn_collapse_debris(count: int = 16, y_min: float = 82.0, y_max: float = 96.0, append: bool = false) -> void:
	if props_builder == null:
		return
	if not append:
		_clear_debris()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(count):
		var a := float(i) / float(count) * TAU + rng.randf_range(-0.22, 0.22)
		var r := rng.randf_range(6.0, 15.0)
		var origin := Vector3(sin(a) * r, rng.randf_range(y_min, y_max), cos(a) * r)
		var vel := Vector3(sin(a) * rng.randf_range(12.0, 26.0), rng.randf_range(6.0, 18.0), cos(a) * rng.randf_range(12.0, 26.0))
		var rb := props_builder.spawn_thrown_stone(origin, vel)
		if rb != null:
			_strike_debris.append(rb)


func _clear_debris() -> void:
	for rb in _strike_debris:
		if rb != null and is_instance_valid(rb):
			rb.queue_free()
	_strike_debris.clear()


func _restore_atmosphere() -> void:
	if sun_light != null:
		sun_light.light_color = _base_sun_color
		sun_light.light_energy = _base_sun_energy
	if world_env != null and world_env.environment != null:
		world_env.environment.fog_light_color = _base_fog_color
		world_env.environment.ambient_light_energy = _base_ambient_energy


func _apply_wrath_atmosphere(wrath: float) -> void:
	if sun_light != null:
		sun_light.light_color = _base_sun_color.lerp(Color(1.0, 0.34, 0.14), wrath)
		sun_light.light_energy = lerpf(_base_sun_energy, 0.55, wrath)
	if world_env != null and world_env.environment != null:
		world_env.environment.fog_light_color = _base_fog_color.lerp(Color(0.32, 0.16, 0.12), wrath)
		world_env.environment.ambient_light_energy = lerpf(_base_ambient_energy, 0.18, wrath)


func _process(delta: float) -> void:
	_update_cycle(delta)


func _update_cycle(delta: float) -> void:
	if phase == PHASE_BUILDING:
		elapsed_cycle = minf(CYCLE_DURATION, elapsed_cycle + delta)
		var p := get_progress()
		if tower_builder != null:
			tower_builder.set_build_progress(p, 0.0)
		if p >= 1.0:
			phase = PHASE_COMPLETE
			if heaven != null:
				heaven.set_reveal(1.0, false)
			heaven_revealed.emit()
			state_changed.emit(phase, 1.0, CYCLE_DURATION, CYCLE_DURATION)

	elif phase == PHASE_COMPLETE:
		# Strictly check ONLY the player/operator entering the Threshold Gate
		# at the TOP of the Golden Stairway to Heaven.
		# Standing on the Cloud Summit or NPCs reaching the top NEVER triggers wrath.
		if player != null and player is PlayerController and heaven != null:
			if heaven.is_in_heaven_portal(player.global_position):
				trigger_smite()

	elif phase == PHASE_SMITING:
		smite_timer += delta
		var wrath := 0.0
		var bolt_on := false
		var collapse := 0.0

		if smite_timer < 1.35:
			# Wrath gathers smoothly: sky darkens crimson, Heaven burns, camera trembles
			wrath = _smoothstep(smite_timer / 1.35)
			if player != null:
				player.add_shake(wrath * 0.26)
		elif smite_timer < 3.85:
			# Massive lightning strike slams down & tower collapses in cascading waves!
			if not _impact_fired:
				_impact_fired = true
				divine_strike_impact.emit()
				_spawn_collapse_debris(12, 84.0, 96.0, false)
				screen_flash_requested.emit(0.76)
			if not _secondary_burst_fired and smite_timer >= 2.0:
				_secondary_burst_fired = true
				_spawn_collapse_debris(8, 52.0, 74.0, true)
			var t := (smite_timer - 1.35) / 2.5
			wrath = 1.0
			bolt_on = smite_timer < 3.15
			collapse = _smoothstep(pow(t, 1.18))
			if player != null:
				player.add_shake(lerpf(0.82, 0.22, _smoothstep(t)))
			# Restrained dual-pulse flash decay (never blinds the scene)
			var flash_alpha := 0.0
			if t < 0.28:
				flash_alpha = lerpf(0.76, 0.14, t / 0.28)
			elif t < 0.42:
				var p2 := sin(((t - 0.28) / 0.14) * PI)
				flash_alpha = 0.14 + p2 * 0.34
			else:
				var decay := clampf(1.0 - (t - 0.42) / 0.58, 0.0, 1.0)
				flash_alpha = decay * decay * 0.22
			screen_flash_requested.emit(flash_alpha)
		else:
			# Storm clears smoothly, reset back to beginning of construction cycle
			var clear_t := _smoothstep((smite_timer - 3.85) / (SMITE_DURATION - 3.85))
			wrath = 1.0 - clear_t
			collapse = 1.0
			if heaven != null:
				heaven.set_reveal(1.0 - clear_t, false)
			screen_flash_requested.emit(0.0)

		_apply_wrath_atmosphere(wrath)
		if heaven != null:
			heaven.set_strike_state(wrath, bolt_on, smite_timer)
		if tower_builder != null:
			tower_builder.set_build_progress(1.0, collapse)

		if smite_timer >= SMITE_DURATION:
			_clear_debris()
			_restore_atmosphere()
			if player != null and player.global_position.y > 22.0:
				player.teleport_to_waypoint(0)
			set_progress(0.0, true)
			cycle_reset.emit()

	_emit_timer += delta
	if _emit_timer >= 0.25:
		_emit_timer = 0.0
		state_changed.emit(phase, get_progress(), elapsed_cycle, CYCLE_DURATION)
