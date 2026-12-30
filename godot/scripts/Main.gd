extends Node3D

var env_builder: EnvironmentBuilder
var tower_builder: TowerBuilder
var settlement_builder: SettlementBuilder
var npc_manager: NPCManager
var props_builder: PhysicsPropsBuilder
var player: PlayerController
var hud: BabelHUD
var audio_manager: AudioManager
var heaven: KingdomOfHeaven
var cycle_manager: TowerCycleManager

var _world_env: WorldEnvironment
var _sun_light: DirectionalLight3D
var _atrium_lights: Array = []
var _elapsed: float = 0.0


func _ready() -> void:
	_setup_environment()
	_setup_lighting()

	var mats := TextureFactory.create_all()

	env_builder = EnvironmentBuilder.new()
	env_builder.name = "Environment"
	add_child(env_builder)
	env_builder.build(mats)

	tower_builder = TowerBuilder.new()
	tower_builder.name = "Tower"
	add_child(tower_builder)
	tower_builder.build(mats)

	settlement_builder = SettlementBuilder.new()
	settlement_builder.name = "Settlement"
	add_child(settlement_builder)
	settlement_builder.build(mats)

	npc_manager = NPCManager.new()
	npc_manager.name = "NPCs"
	add_child(npc_manager)
	npc_manager.build()

	props_builder = PhysicsPropsBuilder.new()
	props_builder.name = "PhysicsProps"
	add_child(props_builder)
	props_builder.build(mats)

	player = PlayerController.new()
	add_child(player)

	hud = BabelHUD.new()
	hud.name = "HUD"
	add_child(hud)

	audio_manager = AudioManager.new()
	add_child(audio_manager)

	heaven = KingdomOfHeaven.new()
	add_child(heaven)
	heaven.build(mats.get("cloud_tex"))

	cycle_manager = TowerCycleManager.new()
	cycle_manager.name = "TowerCycleManager"
	add_child(cycle_manager)
	cycle_manager.configure(tower_builder, heaven, player, _sun_light, _world_env, props_builder)
	cycle_manager.state_changed.connect(hud.update_cycle)
	cycle_manager.heaven_revealed.connect(audio_manager.play_heaven_chime)
	cycle_manager.divine_strike_impact.connect(audio_manager.play_thunder)
	cycle_manager.screen_flash_requested.connect(hud.set_screen_flash)
	hud.skip_cycle_clicked.connect(func(): cycle_manager.skip_ahead(0.25))
	player.skip_cycle_requested.connect(func(): cycle_manager.skip_ahead(0.25))

	player.zone_changed.connect(hud.update_status)
	player.character_changed.connect(hud.update_character)
	player.waypoint_changed.connect(hud.set_active_waypoint)
	player.waypoint_changed.connect(func(_i): audio_manager.play_waypoint())
	player.hud_toggled.connect(hud.set_hud_visible)
	player.footstep_triggered.connect(audio_manager.play_footstep)
	player.jumped.connect(audio_manager.play_jump)
	player.landed.connect(audio_manager.play_land)
	player.ui_clicked.connect(audio_manager.play_ui_click)
	player.music_toggle_requested.connect(audio_manager.toggle_music)
	player.throw_requested.connect(func(origin, vel):
		props_builder.spawn_thrown_stone(origin, vel)
		audio_manager.play_stone_throw()
	)
	player.reset_props_requested.connect(func():
		props_builder.reset_props()
		audio_manager.play_ui_click()
	)
	props_builder.prop_impacted.connect(audio_manager.play_stone_impact)
	audio_manager.music_toggled.connect(hud.update_music_state)
	hud.music_toggle_clicked.connect(audio_manager.toggle_music)
	hud.enter_pressed.connect(func():
		audio_manager.start_audio()
		audio_manager.play_ui_click()
		player.lock_cursor()
	)
	hud.waypoint_clicked.connect(player.teleport_to_waypoint)

	player.teleport_to_waypoint(0)
	if not OS.has_feature("web") and not OS.has_feature("headless"):
		audio_manager.start_audio()


func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/babel_sky.gdshader")
	sky.sky_material = sky_mat
	env.sky = sky

	# Balanced sky-driven ambient with cool cobalt bounce for warm-key / cool-shadow separation
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.58
	env.ambient_light_color = Color(0.32, 0.37, 0.46)
	env.ambient_light_energy = 0.36

	# Clean ACES filmic tonemapping without SDR bloom washout
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 6.2

	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.16

	# Subtle golden-hour horizon aerial perspective that preserves storm sky drama
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.68, 0.56, 0.44)
	env.fog_light_energy = 0.78
	env.fog_density = 0.00072
	env.fog_sky_affect = 0.22

	# Disable full-screen SDR bloom haze in gl_compatibility WebGL2
	env.glow_enabled = false

	we.environment = env
	_world_env = we
	add_child(we)


func _setup_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.80, 0.54)
	sun.light_energy = 1.48
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 170.0
	sun.directional_shadow_fade_start = 0.85
	sun.directional_shadow_pancake_size = 18.0
	sun.shadow_bias = 0.22
	sun.shadow_normal_bias = 3.2
	sun.shadow_blur = 1.35
	sun.look_at_from_position(Vector3(165.0, 108.0, 88.0), Vector3.ZERO, Vector3.UP)
	_sun_light = sun
	add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.name = "StormRimLight"
	rim.light_color = Color(0.50, 0.64, 0.84)
	rim.light_energy = 0.38
	rim.shadow_enabled = false
	rim.look_at_from_position(Vector3(-150.0, 76.0, -72.0), Vector3.ZERO, Vector3.UP)
	add_child(rim)

	var specs := [
		[Vector3(0.0, 12.0, 0.0), 2.7, 42.0],
		[Vector3(18.0, 4.5, 14.0), 1.8, 24.0],
		[Vector3(-18.0, 4.5, 14.0), 1.8, 24.0],
		[Vector3(18.0, 4.5, -14.0), 1.8, 24.0],
		[Vector3(-18.0, 4.5, -14.0), 1.8, 24.0],
		[Vector3(0.0, 4.5, 34.0), 1.6, 20.0],
	]
	for sp in specs:
		var pl := OmniLight3D.new()
		pl.position = sp[0]
		pl.light_color = Color(1.0, 0.62, 0.24)
		pl.light_energy = sp[1]
		pl.omni_range = sp[2]
		pl.omni_attenuation = 1.55
		add_child(pl)
		_atrium_lights.append({"light": pl, "base": float(sp[1])})


func _process(delta: float) -> void:
	_elapsed += delta
	env_builder.update(_elapsed)
	tower_builder.update(_elapsed)
	settlement_builder.update(_elapsed)
	if heaven != null:
		heaven.update(delta, _elapsed)
	if cycle_manager != null and npc_manager != null:
		npc_manager.set_construction_state(
			tower_builder.current_build_height,
			tower_builder.current_built_ramp_t,
			cycle_manager.phase == TowerCycleManager.PHASE_BUILDING
		)
	npc_manager.update(_elapsed, player.global_position)
	if audio_manager != null:
		var r_xz := sqrt(player.global_position.x * player.global_position.x + player.global_position.z * player.global_position.z)
		audio_manager.update_ambience(player.global_position.y, r_xz < 34.8 and player.global_position.y < 56.5)
	for i in range(_atrium_lights.size()):
		var al: Dictionary = _atrium_lights[i]
		var l: OmniLight3D = al.light
		var flicker := sin(_elapsed * 6.5 + float(i) * 1.9) * 0.045 + sin(_elapsed * 14.2 + float(i) * 3.1) * 0.02
		l.light_energy = al.base * (0.96 + flicker)
