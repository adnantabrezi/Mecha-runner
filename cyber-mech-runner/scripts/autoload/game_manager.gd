extends Node3D

enum RunState {
	CINEMATIC,
	READY,
	RUNNING,
	PAUSED,
	WON,
	LOST,
}

enum GamePlayMode {
	ENDLESS,
	COOP,
	BOSS_RUSH,
}

var state: RunState = RunState.READY
var play_mode: GamePlayMode = GamePlayMode.ENDLESS
var current_phase: int = 1
var threat_tier: int = 1
var active_mutator: int = RunModesConfig.Mutator.NONE
var _start_sector_offset: int = 0
var _is_daily_run: bool = false
var _daily_date_str: String = ""
var _boss_rush_stage: int = 1
var _boss_rush_elapsed: float = 0.0
var _prev_weapon_cycle: bool = false

var score: int = 0
var coins: int = 0
var distance_meters: int = 0
var _start_x: float = 1.5
var _new_record: bool = false
var _coop_coin_goal_triggered: bool = false
var _hud_refresh_t: float = 0.0
var _prev_esc: bool = false
var _prev_ready_confirm: bool = false
var _ready_confirm_lock: float = 0.0

var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _camera: PlatformerCamera3D
var _parallax: ParallaxCity3D
var _world_root: Node3D
var _level_gen: EndlessLevelGenerator
var _player1: PlayerController
var _coop_mgr: CoopManager
var _net_runner: CoopNetworkRunner
var _hud: GameHudUI
var _touch_ui: TouchControlsUI
var _narrative_hud: NarrativeTransmissionHUD
var _menus: MenusUI
var _training_dir: TrainingProtocolDirector

var _active_cinematic: Node = null

func is_running() -> bool:
	return state == RunState.RUNNING

func is_cutscene_hold_active() -> bool:
	if state == RunState.CINEMATIC:
		return true
	if is_instance_valid(_training_dir) and _training_dir.has_method("is_in_cutscene") and bool(_training_dir.call("is_in_cutscene")):
		return true
	if is_instance_valid(_player1) and _player1.external_cutscene_hold:
		return true
	if CoopSessionConfig.is_coop and _coop_mgr != null:
		if is_instance_valid(_coop_mgr.player2) and _coop_mgr.player2.external_cutscene_hold:
			return true
		if is_instance_valid(_coop_mgr.active_combiner) and _coop_mgr.active_combiner.external_cutscene_hold:
			return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	SciFiVisual3D.preload_common_assets()
	GraphicsSettings.load_settings()
	TouchControlsConfig.load_settings()
	InputBindingsConfig.load_settings()
	_build_environment()
	_build_subsystems()
	GraphicsSettings.register_scene_targets(get_tree(), _sun, _world_env, _parallax, _hud)
	GraphicsSettings.apply_all(get_tree())
	_connect_signals()

	if not UpgradeState.has_seen_intro:
		launch_opening_cinematic()
	else:
		enter_title_ready()

func _build_environment() -> void:
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.96, 0.89)
	_sun.light_energy = 1.18
	_sun.light_specular = 0.40
	_sun.shadow_enabled = not OS.has_feature("mobile")
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 0.4
	_sun.shadow_blur = 1.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_split_1 = 0.35
	_sun.directional_shadow_max_distance = 36.0
	_sun.directional_shadow_fade_start = 0.85
	_sun.rotation_degrees = Vector3(-44.0, -32.0, 0.0)
	add_child(_sun)

	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_shader := Shader.new()
	sky_shader.code = """
shader_type sky;
uniform vec3 sky_col : source_color = vec3(0.36, 0.56, 0.74);
uniform vec3 equator_col : source_color = vec3(0.22, 0.32, 0.38);
uniform vec3 ground_col : source_color = vec3(0.14, 0.11, 0.10);
void sky() {
	float y = EYEDIR.y;
	vec3 c = (y >= 0.0) ? mix(equator_col, sky_col, y) : mix(equator_col, ground_col, -y);
	COLOR = c;
}
"""
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sky_shader
	sky.sky_material = sky_mat
	env.sky = sky

	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.76
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# Match Unity URP vibrant linear color, crisp sunlight contrast, and zero bloom veil.
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.05
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.05
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.08
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.75
	env.glow_hdr_scale = 1.45
	env.glow_hdr_luminance_cap = 3.2
	env.glow_intensity = 0.24
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(0, true)
	env.set_glow_level(1, true)
	env.set_glow_level(2, true)
	env.set_glow_level(3, false)
	env.set_glow_level(4, false)

	env.ssao_enabled = false
	_world_env.environment = env
	add_child(_world_env)

func _build_subsystems() -> void:
	_camera = PlatformerCamera3D.new()
	_camera.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_camera)

	var px_scene := load("res://scenes/parallax/parallax_environment.tscn") as PackedScene
	_parallax = px_scene.instantiate() as ParallaxCity3D if px_scene else ParallaxCity3D.new()
	_parallax.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_parallax)
	_camera.parallax_city = _parallax

	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	_world_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world_root)

	_level_gen = EndlessLevelGenerator.new()
	_level_gen.game_manager = self
	_level_gen.camera = _camera
	_level_gen.parallax_city = _parallax
	_level_gen.player_provider = Callable(self, "_get_nearest_player")
	_level_gen.all_players_provider = Callable(self, "_get_all_players")
	_level_gen.lead_player_provider = Callable(self, "_get_lead_and_tail_x")
	_level_gen.on_fusion_charge = Callable(self, "_on_fusion_charge")
	_level_gen.on_spawn_orb = Callable(self, "_spawn_enemy_orb")
	_level_gen.on_spawn_powerup = Callable(self, "_spawn_powerup")
	_level_gen.on_spawn_timed_powerup = Callable(self, "_spawn_timed_powerup")
	_level_gen.on_vault_completed = Callable(self, "_complete_coop_mission")
	_level_gen.on_coop_puzzle_spawned = Callable(self, "_spawn_coop_puzzle")
	_level_gen.on_boss_rush_stage_advanced = Callable(self, "_on_boss_rush_stage_advanced")
	_level_gen.on_boss_rush_completed = Callable(self, "_on_boss_rush_completed")
	_world_root.add_child(_level_gen)

	_player1 = PlayerController.new()
	_player1.name = "Player_1"
	_player1.position = Vector3(1.5, -0.82, 0.0)
	_player1.game_manager = self
	_player1.on_spawn_bolt = Callable(self, "_spawn_player_bolt")
	_player1.add_to_group("players")
	_world_root.add_child(_player1)

	_camera.follow_target = _player1
	_camera.active_boss_provider = Callable(self, "_get_active_boss_info")
	_camera.coop_camera_provider = Callable(self, "_get_coop_camera_info")

	_coop_mgr = CoopManager.new()
	_coop_mgr.process_mode = Node.PROCESS_MODE_PAUSABLE
	_coop_mgr.on_spawn_bolt = Callable(self, "_spawn_player_bolt")
	add_child(_coop_mgr)

	_hud = GameHudUI.new()
	_hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_hud)

	_touch_ui = TouchControlsUI.new()
	_touch_ui.target_player = _player1
	_touch_ui.hud_button_hit_check = Callable(_hud, "is_point_on_hud_button")
	add_child(_touch_ui)

	_narrative_hud = NarrativeTransmissionHUD.new()
	add_child(_narrative_hud)
	_level_gen.narrative_hud = _narrative_hud

	_menus = MenusUI.new()
	add_child(_menus)

func _connect_signals() -> void:
	_menus.start_endless_clicked.connect(func(): start_endless_run(1))
	_menus.start_endless_configured.connect(func(sec: int, mut: int): start_endless_run(sec, mut))
	_menus.start_boss_rush_clicked.connect(func(mut: int): start_boss_rush_run(mut))
	_menus.start_daily_clicked.connect(start_daily_run)
	_menus.start_local_coop_clicked.connect(start_local_coop_run)
	_menus.start_coop_configured.connect(func(endless: bool): start_local_coop_run(false, endless))
	_menus.start_training_clicked.connect(launch_training_protocol)
	_menus.replay_intro_clicked.connect(launch_opening_cinematic)
	_menus.resume_clicked.connect(resume_game)
	_menus.restart_clicked.connect(restart_run)
	_menus.main_menu_clicked.connect(enter_title_ready)
	_menus.revive_clicked.connect(try_emergency_revive)
	_menus.host_lan_clicked.connect(_on_host_lan)
	_menus.join_lan_clicked.connect(_on_join_lan)
	_menus.host_ws_clicked.connect(_on_host_ws)
	_menus.join_ws_clicked.connect(_on_join_ws)
	_menus.launch_online_clicked.connect(_on_launch_online)
	_menus.launch_online_configured.connect(func(endless: bool): _on_launch_online(endless))
	_menus.customize_touch_layout_requested.connect(_on_customize_touch_layout)

	_hud.pause_pressed.connect(toggle_pause)
	_hud.combine_pressed.connect(func(): _coop_mgr.try_trigger_fusion())
	_hud.weapon_cycle_pressed.connect(cycle_equipped_weapon)
	_player1.state_changed.connect(_push_hud_snapshot)
	_parallax.sector_biome_changed.connect(_on_parallax_sector_biome_changed)
	UpgradeState.achievement_unlocked.connect(func(ach: Dictionary):
		if is_instance_valid(_hud):
			_hud.show_achievement_toast(str(ach.get("title", "MILESTONE")), int(ach.get("reward", 0)))
			RetroAudio.play_powerup()
	)

func _on_parallax_sector_biome_changed(sec: int, immediate: bool) -> void:
	if is_instance_valid(_level_gen) and _level_gen._active:
		_level_gen.transition_active_chunks_to_sector(sec, immediate)

func _ensure_net_runner() -> CoopNetworkRunner:
	if _net_runner == null:
		_net_runner = CoopNetworkRunner.new()
		_net_runner.process_mode = Node.PROCESS_MODE_ALWAYS
		_net_runner.coop_manager = _coop_mgr
		_net_runner.game_manager = self
		_net_runner.status_changed.connect(func(msg): _menus.update_coop_status(msg, CoopSessionConfig.is_host))
		_net_runner.peer_connected_changed.connect(func(_cnt): _menus.update_coop_status("SQUAD LINKED (%d/2)" % _cnt, CoopSessionConfig.is_host))
		_net_runner.lan_host_discovered.connect(func(ip, hn): _menus.set_discovered_lan_ip(ip, hn))
		_net_runner.match_started.connect(func(seed_val, endless_coop): start_online_coop_run(seed_val, endless_coop))
		add_child(_net_runner)
		_net_runner.start_lan_discovery_listen()
	return _net_runner

func _on_host_lan() -> void:
	var nr := _ensure_net_runner()
	nr.host_lan()

func _on_join_lan(ip: String) -> void:
	var nr := _ensure_net_runner()
	nr.join_lan(ip)

func _on_host_ws() -> void:
	var nr := _ensure_net_runner()
	nr.host_websocket()

func _on_join_ws(url: String) -> void:
	var nr := _ensure_net_runner()
	nr.join_websocket(url)

func _on_launch_online(endless_coop: bool = false) -> void:
	if _net_runner:
		_net_runner.launch_online_match_from_host(endless_coop)

func request_online_fusion() -> void:
	if _net_runner:
		_net_runner.request_fusion_from_client()

func _on_customize_touch_layout() -> void:
	if _menus:
		_menus.hide_all()
	if _touch_ui:
		_touch_ui.enter_layout_editor(func():
			if _menus:
				_menus.open_touch_settings()
		)

# --- Game State Transitions ---

func _clear_transient_entities() -> void:
	PlasmaTargetRegistry.clear_all()
	_camera.clear_arena_bounds()
	_camera.release_focus()
	_camera.external_disabled = false
	_camera.make_current()
	_narrative_hud.hide_immediately()
	if is_instance_valid(_training_dir):
		_training_dir.process_mode = Node.PROCESS_MODE_DISABLED
		_training_dir.visible = false
		_training_dir.queue_free()
		_training_dir = null
	for c in _world_root.get_children():
		if c != _level_gen and c != _player1:
			c.process_mode = Node.PROCESS_MODE_DISABLED
			if c is Node3D:
				(c as Node3D).visible = false
			c.queue_free()

func enter_title_ready() -> void:
	get_tree().paused = false
	state = RunState.READY
	CoopSessionConfig.reset_to_solo()
	if _net_runner:
		_net_runner.stop_network()
	_coop_mgr.cleanup_coop()
	_level_gen.stop_generation()
	_clear_transient_entities()
	UpgradeState.end_training_run()
	UpgradeState.active_cell_multiplier = 1.0
	active_mutator = RunModesConfig.Mutator.NONE
	_start_sector_offset = 0
	_is_daily_run = false
	_player1.reset_mutators()
	UpgradeState.begin_run_state()

	_player1.global_position = Vector3(1.5, -0.82, 0.0)
	_player1.reset_physics_interpolation()
	_player1.reset_for_run()
	_player1.external_cutscene_hold = true
	_camera.clear_arena_bounds()
	_camera.release_focus()
	_camera.set_default_ortho_size(6.5)
	_camera.snap_to_pose(4.0, 1.05, 6.5)
	_parallax.visible = true
	_parallax.set_sector_biome(1, true)
	_parallax.sync_parallax(_camera)
	_level_gen.configure_endless(1001, UpgradeState.best_distance)

	_hud.set_hud_visible(false)
	_hud.set_cinematic_mode(false)
	_hud.sync_powerups([])
	_hud.sync_mobility_hud([], false)
	_world_root.visible = true
	TerrainVisual3D.warmup_transition_shader(_world_root)
	_touch_ui.set_active(false)
	_menus.show_title()
	_prev_ready_confirm = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	_ready_confirm_lock = 0.35
	RetroAudio.set_bgm_paused(false)
	RetroAudio.set_bgm_mode(RetroAudio.BgmMode.MENU)

func launch_opening_cinematic() -> void:
	get_tree().paused = false
	state = RunState.CINEMATIC
	if is_instance_valid(_active_cinematic):
		_active_cinematic.queue_free()
		_active_cinematic = null
	_menus.hide_all()
	_hud.set_hud_visible(false)
	_hud.set_cinematic_mode(true)
	_hud.sync_powerups([])
	_hud.sync_mobility_hud([], false)
	_touch_ui.set_active(false)
	_parallax.visible = false
	_world_root.visible = false
	_level_gen.stop_generation()
	_clear_transient_entities()

	var cin := TheLastSignalCinematic.new()
	cin.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(cin)
	_active_cinematic = cin
	RetroAudio.set_bgm_paused(false)
	cin.play(_camera, func():
		_active_cinematic = null
		enter_title_ready()
	)

func start_endless_run(start_sector: int = 1, mutator: int = RunModesConfig.Mutator.NONE, seed_override: int = -1, daily: bool = false) -> void:
	CoopSessionConfig.reset_to_solo()
	var sec := clampi(start_sector, 1, 5)
	_is_daily_run = daily
	_daily_date_str = str(RunModesConfig.get_daily_seed_info()["date_str"]) if daily else ""
	_start_sector_offset = sec - 1
	_begin_common_run(GamePlayMode.ENDLESS, sec, mutator)
	_level_gen.configure_endless(seed_override, UpgradeState.best_distance, sec, mutator)
	if daily:
		_hud.show_banner("DAILY OVERDRIVE // SECTOR %d: %s!" % [sec, _get_sector_name(sec)])
	else:
		_hud.show_banner("SECTOR %d: %s!" % [sec, _get_sector_name(sec)])
	_narrative_hud.show_sector_transmission(sec)

func start_boss_rush_run(mutator: int = RunModesConfig.Mutator.NONE) -> void:
	CoopSessionConfig.reset_to_solo()
	_is_daily_run = false
	_daily_date_str = ""
	_start_sector_offset = 0
	_boss_rush_stage = 1
	_boss_rush_elapsed = 0.0
	_begin_common_run(GamePlayMode.BOSS_RUSH, 1, mutator)
	if _player1.evolution_stage < 4:
		_player1._apply_stage_setup(4, false)
		_player1.ammo = _player1.max_ammo
	_level_gen.configure_boss_rush(mutator)
	_hud.show_banner("BOSS RUSH 01/06 // APEX LASER-MECH!")
	_narrative_hud.show_transmission("OPERATION // BOSS RUSH", "Defeat all 6 Sector Guardians ending with Junk Colossus!", 3.5)

func start_daily_run() -> void:
	var dinfo := RunModesConfig.get_daily_seed_info()
	start_endless_run(int(dinfo["sector"]), int(dinfo["mutator"]), int(dinfo["seed"]), true)

func start_local_coop_run(skip_cutscene: bool = false, endless_coop: bool = false) -> void:
	CoopSessionConfig.mode = CoopSessionConfig.CoopPlayMode.LOCAL_COOP
	CoopSessionConfig.is_host = true
	CoopSessionConfig.coop_endless = endless_coop
	_is_daily_run = false
	_start_sector_offset = 0
	_begin_common_run(GamePlayMode.COOP, 1, RunModesConfig.Mutator.NONE)
	_coop_mgr.start_coop_session(_player1, _world_root, self)
	_level_gen.configure_coop_mission(11337, endless_coop)
	var title_tag := "2P ENDLESS CO-OP // SECTOR 1!" if endless_coop else "2P CO-OP // SECTOR 1: NEON OUTSKIRTS!"
	var sub_msg := "Survive all 5 sectors together with Giga-Fusion!" if endless_coop else "Collect 400 Coins, solve Dual Switches, and defeat Laser-Mech!"
	if not skip_cutscene:
		state = RunState.PAUSED
		get_tree().paused = true
		RetroAudio.set_bgm_paused(true)
		if _touch_ui:
			_touch_ui.clear_active_inputs()
		_coop_mgr.briefing.show_briefing(func():
			get_tree().paused = false
			RetroAudio.set_bgm_paused(false)
			state = RunState.RUNNING
			_hud.show_banner(title_tag)
			_narrative_hud.show_transmission("SQUAD DEPLOYED // SECTOR 1", sub_msg, 3.5)
		)
	else:
		_hud.show_banner(title_tag)

func start_online_coop_run(seed_val: int, endless_coop: bool = false) -> void:
	CoopSessionConfig.mode = CoopSessionConfig.CoopPlayMode.ONLINE_COOP
	CoopSessionConfig.coop_endless = endless_coop
	_is_daily_run = false
	_start_sector_offset = 0
	_begin_common_run(GamePlayMode.COOP, 1, RunModesConfig.Mutator.NONE)
	_coop_mgr.start_coop_session(_player1, _world_root, self)
	_level_gen.configure_coop_mission(seed_val, endless_coop)
	_hud.show_banner("ONLINE CO-OP // SECTOR 1!")
	var sub := "Endless 2P chase active!" if endless_coop else "Collect 400 Coins, solve Dual Switches, and defeat Laser-Mech!"
	_narrative_hud.show_transmission("ONLINE SQUAD // SECTOR 1", sub, 3.6)

func launch_training_protocol() -> void:
	CoopSessionConfig.reset_to_solo()
	_is_daily_run = false
	_start_sector_offset = 0
	_begin_common_run(GamePlayMode.ENDLESS, 1, RunModesConfig.Mutator.NONE)
	_level_gen.stop_generation()
	_training_dir = TrainingProtocolDirector.new()
	_world_root.add_child(_training_dir)
	_training_dir.training_completed.connect(func():
		_training_dir = null
		start_endless_run()
	)
	_training_dir.start_training(_player1, _camera, _narrative_hud, self)
	RetroAudio.set_bgm_mode(RetroAudio.BgmMode.TRAINING)

func _begin_common_run(mode: GamePlayMode, sec: int, mutator: int = RunModesConfig.Mutator.NONE) -> void:
	get_tree().paused = false
	play_mode = mode
	active_mutator = mutator
	current_phase = sec
	threat_tier = sec
	score = 0
	coins = 0
	distance_meters = 0
	_start_x = 1.5
	_new_record = false
	_coop_coin_goal_triggered = false
	state = RunState.RUNNING

	_coop_mgr.cleanup_coop()
	_level_gen.stop_generation()
	_clear_transient_entities()
	UpgradeState.end_training_run()
	var mspec := RunModesConfig.get_mutator_spec(mutator)
	UpgradeState.active_cell_multiplier = float(mspec.get("cell_mult", 1.0))
	UpgradeState.begin_run_state()

	_player1.global_position = Vector3(1.5, -0.82, 0.0)
	_player1.reset_physics_interpolation()
	_player1.reset_for_run()
	_player1.mutator_speed_mult = float(mspec.get("speed_mult", 1.0))
	_player1.mutator_fire_cd_mult = float(mspec.get("fire_cd_mult", 1.0))
	_player1.mutator_dmg_mult = int(round(float(mspec.get("dmg_mult", 1.0))))
	_player1.mutator_no_shield = bool(mspec.get("no_shield", false))
	var start_stg := int(mspec.get("start_stage", 1))
	if start_stg > _player1.evolution_stage:
		_player1._apply_stage_setup(start_stg, false)
		_player1.ammo = _player1.max_ammo
	if _player1.mutator_no_shield:
		_player1.has_energy_shield = false
		_player1._sync_shield_visual()
	_player1.external_cutscene_hold = false
	_camera.clear_arena_bounds()
	_camera.release_focus()
	_camera.set_default_ortho_size(6.5)
	_camera.snap_to_pose(4.0, 1.05, 6.5)
	_parallax.visible = true
	_parallax.set_sector_biome(sec, true)
	_parallax.sync_parallax(_camera)
	_world_root.visible = true
	TerrainVisual3D.warmup_transition_shader(_world_root)

	_menus.hide_all()
	_hud.set_cinematic_mode(false)
	_hud.set_hud_visible(true)
	_hud.sync_powerups([], CoopSessionConfig.is_coop)
	_touch_ui.set_active(true)
	RetroAudio.set_bgm_paused(false)
	RetroAudio.set_sector_lift(sec)
	RetroAudio.set_bgm_mode(RetroAudio.BgmMode.GAMEPLAY)

func _has_blocking_modal_for_pause() -> bool:
	if _coop_mgr != null and _coop_mgr.briefing != null and _coop_mgr.briefing.is_modal_visible():
		return true
	if is_instance_valid(_training_dir) and _training_dir.is_revive_modal_open():
		return true
	return false

func toggle_pause() -> void:
	if CoopSessionConfig.is_online_coop:
		return
	if _has_blocking_modal_for_pause():
		return
	if state == RunState.RUNNING:
		state = RunState.PAUSED
		get_tree().paused = true
		RetroAudio.set_bgm_paused(true)
		if _touch_ui:
			_touch_ui.clear_active_inputs()
		_menus.show_pause()
	elif state == RunState.PAUSED:
		resume_game()

func resume_game() -> void:
	if state != RunState.PAUSED or _has_blocking_modal_for_pause():
		return
	get_tree().paused = false
	state = RunState.RUNNING
	RetroAudio.set_bgm_paused(false)
	_menus.hide_all()

func restart_run() -> void:
	if CoopSessionConfig.is_local_coop:
		start_local_coop_run(true, CoopSessionConfig.coop_endless)
	elif play_mode == GamePlayMode.BOSS_RUSH:
		start_boss_rush_run(active_mutator)
	elif _is_daily_run:
		start_daily_run()
	elif is_instance_valid(_training_dir):
		launch_training_protocol()
	else:
		start_endless_run(_start_sector_offset + 1, active_mutator)

func _on_boss_rush_stage_advanced(idx: int, next_biome_sec: int, boss_name: String) -> void:
	_boss_rush_stage = idx + 1
	current_phase = next_biome_sec
	threat_tier = _boss_rush_stage
	_parallax.set_sector_biome(next_biome_sec, false)
	RetroAudio.set_sector_lift(_boss_rush_stage)
	if is_instance_valid(_player1):
		_player1.ammo = _player1.max_ammo
	_hud.show_banner("BOSS RUSH %02d/06 // %s!" % [_boss_rush_stage, boss_name])

func _on_boss_rush_completed() -> void:
	UpgradeState.record_boss_rush_win(_boss_rush_elapsed)
	win()

func _get_end_mode_subtitle(won: bool) -> String:
	if play_mode == GamePlayMode.BOSS_RUSH:
		return "6-BOSS GAUNTLET CONQUERED IN %.1fs!" % _boss_rush_elapsed if won else "BOSS RUSH HALTED AT GUARDIAN %02d / 06" % _boss_rush_stage
	if _is_daily_run:
		return "DAILY OVERDRIVE (%s) • %s" % [_daily_date_str, str(RunModesConfig.get_mutator_spec(active_mutator)["name"])]
	if active_mutator != RunModesConfig.Mutator.NONE:
		return "MUTATOR: %s (%.2fx CELLS)" % [str(RunModesConfig.get_mutator_spec(active_mutator)["name"]), UpgradeState.active_cell_multiplier]
	if CoopSessionConfig.is_coop:
		return "2P ENDLESS CO-OP CHASE" if CoopSessionConfig.coop_endless else "SECTOR 1 CO-OP VAULT RAID"
	return "SECTOR %02d • THREAT TIER %02d" % [current_phase, threat_tier]

func win() -> void:
	if state != RunState.RUNNING:
		return
	state = RunState.WON
	get_tree().paused = false
	if CoopSessionConfig.is_coop:
		UpgradeState.record_coop_win()
	if _net_runner and CoopSessionConfig.is_online_coop and CoopSessionConfig.is_host:
		_net_runner.broadcast_end_state(true)
	_save_records()
	RetroAudio.play_win()
	_hud.sync_mobility_hud([], false)
	_touch_ui.set_active(false)
	_menus.set_end_mode_subtitle(_get_end_mode_subtitle(true))
	_menus.show_end_screen(true, distance_meters, UpgradeState.best_distance, score, UpgradeState.high_score, _new_record, false, 0)

func lose() -> void:
	if state != RunState.RUNNING:
		return
	state = RunState.LOST
	get_tree().paused = false
	if _net_runner and CoopSessionConfig.is_online_coop and CoopSessionConfig.is_host:
		_net_runner.broadcast_end_state(false)
	_save_records()
	RetroAudio.play_lose()
	_hud.sync_mobility_hud([], false)
	_touch_ui.set_active(false)
	_menus.set_end_mode_subtitle(_get_end_mode_subtitle(false))
	var allow_revive := bool(RunModesConfig.get_mutator_spec(active_mutator).get("allow_revive", true))
	_menus.show_end_screen(false, distance_meters, UpgradeState.best_distance, score, UpgradeState.high_score, _new_record, allow_revive and UpgradeState.can_afford_revive(), UpgradeState.next_revive_cost)

func try_emergency_revive() -> void:
	var cost := UpgradeState.spend_revive()
	if cost < 0:
		RetroAudio.play_bump()
		return
	get_tree().paused = false
	state = RunState.RUNNING
	_menus.hide_all()
	_touch_ui.set_active(true)
	_player1.revive_at_site()
	if CoopSessionConfig.is_coop and is_instance_valid(_coop_mgr.player2):
		_coop_mgr.player2.global_position = _player1.global_position + Vector3(-1.4, 0.0, 0.0)
		_coop_mgr.player2.clear_death_position()
		_coop_mgr.player2.revive_at_site(_player1.global_position.x)
	# Clear enemies within 5.5m
	for tgt in PlasmaTargetRegistry.get_targets().duplicate():
		if is_instance_valid(tgt) and tgt is EnemyBase and not tgt.has_method("is_boss_entity"):
			var near_p1: bool = tgt.global_position.distance_to(_player1.global_position) <= 5.5
			var near_p2: bool = CoopSessionConfig.is_coop and is_instance_valid(_coop_mgr.player2) and tgt.global_position.distance_to(_coop_mgr.player2.global_position) <= 5.5
			if near_p1 or near_p2:
				tgt.queue_free()

func _complete_coop_mission() -> void:
	win()

func _save_records() -> void:
	if UpgradeState.training_sandbox:
		return
	UpgradeState.record_run_distance(distance_meters)
	if _is_daily_run and _daily_date_str != "":
		UpgradeState.record_daily_run(_daily_date_str, score, distance_meters)
	if distance_meters >= UpgradeState.best_distance and distance_meters > 0:
		_new_record = true
	if score > UpgradeState.high_score:
		UpgradeState.high_score = score
		_new_record = true
	UpgradeState.save_all()
	UpgradeState.check_achievements()

# --- Score, Coins, & World Callbacks ---

func get_reward_multiplier() -> int:
	if is_instance_valid(_player1) and not _player1.is_dead and _player1.has_powerup(PowerupTypes.Kind.OVERCLOCK):
		return 2
	if CoopSessionConfig.is_coop and _coop_mgr and is_instance_valid(_coop_mgr.player2) and not _coop_mgr.player2.is_dead and _coop_mgr.player2.has_powerup(PowerupTypes.Kind.OVERCLOCK):
		return 2
	return 1

func activate_team_powerup(kind: int, dur: float = -1.0) -> void:
	if is_instance_valid(_player1) and not _player1.is_dead:
		_player1.activate_powerup(kind, dur)
	if CoopSessionConfig.is_coop and _coop_mgr and is_instance_valid(_coop_mgr.player2) and not _coop_mgr.player2.is_dead:
		_coop_mgr.player2.activate_powerup(kind, dur)

func _get_hud_powerups() -> Array[Dictionary]:
	if not is_instance_valid(_player1):
		return []
	var items := _player1.get_active_powerups_snapshot()
	if CoopSessionConfig.is_coop and _coop_mgr and is_instance_valid(_coop_mgr.player2):
		var has_oc := _player1.has_powerup(PowerupTypes.Kind.OVERCLOCK)
		if not has_oc and _coop_mgr.player2.has_powerup(PowerupTypes.Kind.OVERCLOCK):
			var p2_items := _coop_mgr.player2.get_active_powerups_snapshot()
			for entry in p2_items:
				if int(entry["kind"]) == PowerupTypes.Kind.OVERCLOCK:
					items.append(entry)
					break
	return items

func _get_loop_score_mult() -> float:
	if threat_tier <= 5:
		return 1.0
	return 1.0 + 0.15 * float(threat_tier - 5)

func add_score(pts: int, wpos: Vector3, label_txt: String = "", col: Color = Color(0.25, 0.95, 1.0)) -> void:
	var mult := get_reward_multiplier()
	score += int(round(float(pts * mult) * _get_loop_score_mult()))
	if label_txt != "":
		spawn_float_text(label_txt, wpos, col)

func register_combo_action(base_pts: int, wpos: Vector3, label_txt: String = "") -> void:
	UpgradeState.register_combo_hit()
	var mult := get_reward_multiplier()
	var total := int(round(float(base_pts * UpgradeState.combo_multiplier * mult) * _get_loop_score_mult()))
	score += total
	if label_txt != "":
		var disp := (label_txt + " [2X]") if mult > 1 else label_txt
		spawn_float_text(disp, wpos, Color(1.0, 0.85, 0.25))

func add_coin(amount: int, wpos: Vector3, label_txt: String = "") -> void:
	coins += amount
	score += 100 * amount
	if label_txt != "":
		spawn_float_text(label_txt, wpos, Color(0.2, 1.0, 0.9))
	if play_mode == GamePlayMode.COOP and not _coop_coin_goal_triggered:
		if coins >= EndlessLevelGenerator.COOP_COIN_GOAL:
			_coop_coin_goal_triggered = true
			RetroAudio.play_boss_alarm()
			_level_gen.notify_coop_coin_goal_reached()
			_hud.show_banner("CONTAINMENT UNSEALED — DEFEAT LASER-MECH!")

func spawn_float_text(txt: String, wpos: Vector3, col: Color = Color.WHITE) -> void:
	var ft := _FloatText3D.new()
	ft.setup(txt, wpos, col)
	_world_root.add_child(ft)

func shake_camera(amp: float, dur: float = 0.16) -> void:
	_camera.shake(amp, dur)

func _on_fusion_charge(amt: float) -> void:
	_coop_mgr.add_fusion_charge(amt)

func _spawn_player_bolt_local(mpos: Vector3, aim_dir: Vector2, slot: int, spd: float, dmg: int, piercing: bool, sc: float, homing: bool = false, tint: Color = Color(-1.0, -1.0, -1.0)) -> void:
	var b := PlasmaBolt3D.PlayerBolt.new()
	b.setup(mpos, aim_dir, slot, spd, dmg, piercing, sc, homing, tint)
	_world_root.add_child(b)

func _spawn_player_bolt(mpos: Vector3, aim_dir: Vector2, slot: int, spd: float, dmg: int, piercing: bool, sc: float, homing: bool = false, tint: Color = Color(-1.0, -1.0, -1.0)) -> void:
	_spawn_player_bolt_local(mpos, aim_dir, slot, spd, dmg, piercing, sc, homing, tint)
	if _net_runner and CoopSessionConfig.is_online_coop and CoopSessionConfig.is_host:
		_net_runner.broadcast_bolt_spawn(slot, mpos, aim_dir, spd, dmg, piercing, sc, homing, tint)

func _spawn_enemy_orb(wpos: Vector3, dir: Vector2, spd: float, grav_scale: float = 0.0) -> void:
	var o := PlasmaBolt3D.EnemyOrb.new()
	o.setup(wpos, dir, spd, Color(1.0, 0.22, 0.28), 0.36, grav_scale)
	_world_root.add_child(o)

func _spawn_powerup(wpos: Vector3) -> void:
	var pu := PickupsAndGoal.MushroomPowerup3D.new()
	pu.position = wpos
	pu.on_fusion_charge = Callable(self, "_on_fusion_charge")
	pu.player_provider = Callable(self, "_get_nearest_player")
	_world_root.add_child(pu)

func _spawn_timed_powerup(wpos: Vector3, kind: int = -1, is_persistent: bool = true) -> void:
	var pu := PowerupPickup3D.new()
	pu.setup(wpos, kind, is_persistent, not is_persistent)
	pu.game_manager = self
	pu.on_fusion_charge = Callable(self, "_on_fusion_charge")
	pu.player_provider = Callable(self, "_get_nearest_player")
	_world_root.add_child(pu)

func _spawn_coop_puzzle(chunk: Node3D, sx: int, variant: int) -> void:
	CoopStageMechanics.spawn_puzzle(chunk, sx, variant, self, Callable(self, "_on_fusion_charge"), Callable(_coop_mgr, "can_single_player_fallback"), _coop_mgr.briefing)

func _get_nearest_player(from_pos: Vector3, max_rng: float) -> Node3D:
	if CoopSessionConfig.is_coop:
		return _coop_mgr.get_nearest_living_player(from_pos, max_rng)
	if is_instance_valid(_player1) and not _player1.is_dead:
		var d := Vector2(_player1.global_position.x - from_pos.x, _player1.global_position.y - from_pos.y).length()
		if d <= max_rng:
			return _player1
	return null

func _get_all_players() -> Array:
	if CoopSessionConfig.is_coop:
		return _coop_mgr.get_all_players()
	return [_player1] if is_instance_valid(_player1) else []

func _get_lead_and_tail_x() -> Array[float]:
	if CoopSessionConfig.is_coop:
		return _coop_mgr.get_lead_and_tail_x()
	var x := _player1.global_position.x if is_instance_valid(_player1) else 1.5
	return [x, x]

func _get_coop_camera_info() -> Dictionary:
	return _coop_mgr.get_camera_focus_and_zoom()

func _get_active_boss_info(ref_x: float) -> Dictionary:
	var b := _level_gen.active_boss
	if is_instance_valid(b) and b.get("is_hud_visible") == true:
		var bpos := (b as Node3D).get_global_transform_interpolated().origin if b.is_inside_tree() else (b as Node3D).global_position
		if absf(bpos.x - ref_x) <= 72.0:
			return { "active": true, "pos": bpos }
	return { "active": false }

func _get_sector_name(sec: int) -> String:
	match sec:
		1: return "NEON OUTSKIRTS"
		2: return "SHIELD FOUNDRY"
		3: return "PLASMA REACTOR"
		4: return "ORBITAL GAUNTLET"
		_: return "TITAN CITADEL"

func _get_threat_tier_for_distance(m: int) -> int:
	return 1 + _start_sector_offset + maxi(0, m) / EndlessLevelGenerator.BOSS_INTERVAL_METERS

func _get_phase_for_distance(m: int) -> int:
	return 1 + (_start_sector_offset + maxi(0, m) / EndlessLevelGenerator.BOSS_INTERVAL_METERS) % 5

func cycle_equipped_weapon() -> void:
	if state != RunState.RUNNING or is_cutscene_hold_active():
		return
	if UpgradeState.unlocked_weapons.size() <= 1:
		return
	var next_w := UpgradeState.cycle_equipped_weapon()
	var wspec := WeaponModules.get_spec(next_w)
	RetroAudio.play_ui_click()
	if is_instance_valid(_player1):
		spawn_float_text(str(wspec["name"]), _player1.global_position + Vector3(0.0, 1.5, 0.0), wspec["tint"] as Color)
	_push_hud_snapshot()

func _process(delta: float) -> void:
	if state == RunState.CINEMATIC:
		_hud.sync_shield_camera.call_deferred(_camera, false, {})
		_hud.sync_p2_outline_camera.call_deferred(_camera, false, {})
	else:
		var p1_outline := is_instance_valid(_player1) and _player1.is_outline_visible() and _player1.visible
		var p1_spec: Dictionary = _player1.get_outline_spec() if p1_outline else {}
		_hud.sync_shield_camera.call_deferred(_camera, p1_outline, p1_spec)
		var p2: PlayerController = _coop_mgr.player2 if (CoopSessionConfig.is_coop and _coop_mgr != null) else null
		var p2_outline := is_instance_valid(p2) and p2.is_outline_visible() and p2.visible
		var p2_spec: Dictionary = p2.get_outline_spec() if p2_outline else {}
		_hud.sync_p2_outline_camera.call_deferred(_camera, p2_outline, p2_spec)

	var esc_held := InputBindingsConfig.is_key_action_held("pause") or InputBindingsConfig.is_joy_action_held("pause", 0)
	if esc_held and not _prev_esc:
		if _touch_ui != null and _touch_ui.is_editing():
			if Input.is_key_pressed(KEY_ESCAPE):
				RetroAudio.play_ui_click()
				_touch_ui.exit_layout_editor(false)
		elif _menus != null and _menus.has_open_submodal():
			if Input.is_key_pressed(KEY_ESCAPE):
				_menus.handle_cancel_if_submodal()
		elif state == RunState.RUNNING or state == RunState.PAUSED:
			toggle_pause()
	_prev_esc = esc_held

	if state == RunState.READY:
		if _ready_confirm_lock > 0.0:
			_ready_confirm_lock = maxf(0.0, _ready_confirm_lock - delta)
		var confirm_held := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
		if confirm_held and not _prev_ready_confirm and _ready_confirm_lock <= 0.0:
			if _menus._title_panel.visible:
				if not UpgradeState.has_completed_tutorial:
					_menus._title_panel.visible = false
					_menus._tutorial_offer_panel.visible = true
				else:
					start_endless_run()
		_prev_ready_confirm = confirm_held
	else:
		_prev_ready_confirm = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)

	if state != RunState.RUNNING:
		if state != RunState.PAUSED:
			_hud.sync_mobility_hud([], false)
		return

	var cutscene_hold := is_cutscene_hold_active()
	if play_mode == GamePlayMode.BOSS_RUSH and not cutscene_hold:
		_boss_rush_elapsed += delta
	var wep_cycle_held := InputBindingsConfig.is_key_action_held("p1_weapon_next") or InputBindingsConfig.is_joy_action_held("p1_weapon_next", 0)
	if wep_cycle_held and not _prev_weapon_cycle and not cutscene_hold:
		cycle_equipped_weapon()
	_prev_weapon_cycle = wep_cycle_held
	_hud.sync_mobility_hud(_get_all_players(), not cutscene_hold)
	if not cutscene_hold:
		UpgradeState.tick_combo(delta)
	var lt := _get_lead_and_tail_x()
	var meters := int(maxf(0.0, (lt[0] - _start_x) * EndlessLevelGenerator.UNITS_TO_METERS))
	if meters > distance_meters:
		distance_meters = meters
		if play_mode == GamePlayMode.ENDLESS and not is_instance_valid(_training_dir):
			var next_tier := _get_threat_tier_for_distance(distance_meters)
			if next_tier > threat_tier:
				threat_tier = next_tier
				var loop_idx := 1 + (threat_tier - 1) / 5
				var next_p := _get_phase_for_distance(distance_meters)
				current_phase = next_p
				UpgradeState.record_sector_reached(mini(5, threat_tier))
				_parallax.set_sector_biome(current_phase, false)
				RetroAudio.set_sector_lift(threat_tier)
				if loop_idx <= 1:
					_hud.show_banner("SECTOR %d: %s!" % [current_phase, _get_sector_name(current_phase)])
					_narrative_hud.show_sector_transmission(current_phase)
				else:
					_hud.show_banner("LOOP %d // SECTOR %d: %s! [THREAT %02d]" % [loop_idx, current_phase, _get_sector_name(current_phase), threat_tier])
					_narrative_hud.show_transmission("OVERDRIVE LOOP %d // THREAT %02d" % [loop_idx, threat_tier], "AEGIS defense grid intensified in Sector %d. Endgame elites active!" % current_phase, 3.6)

	_hud.sync_powerups(_get_hud_powerups(), CoopSessionConfig.is_coop, cutscene_hold)
	_hud_refresh_t += delta
	if _hud_refresh_t >= 0.1:
		_hud_refresh_t = 0.0
		_push_hud_snapshot()

func _push_hud_snapshot() -> void:
	var prev_g := 0
	var next_g := EndlessLevelGenerator.BOSS_INTERVAL_METERS
	var goal_lbl := ""
	if play_mode == GamePlayMode.COOP:
		var cg := EndlessLevelGenerator.COOP_COIN_GOAL
		goal_lbl = "COINS %d/%d" % [coins, cg]
		next_g = cg
		prev_g = 0
	else:
		var interval := EndlessLevelGenerator.BOSS_INTERVAL_METERS
		prev_g = (distance_meters / interval) * interval
		next_g = prev_g + interval
		goal_lbl = "NEXT %dm" % next_g

	var b: Node = _level_gen.active_boss
	var b_vis: bool = is_instance_valid(b) and bool(b.get("is_hud_visible")) == true

	_hud.refresh_hud({
		"sector": current_phase,
		"threat_tier": threat_tier,
		"training": is_instance_valid(_training_dir),
		"boss_rush": play_mode == GamePlayMode.BOSS_RUSH,
		"boss_rush_stage": _boss_rush_stage,
		"daily": _is_daily_run,
		"stage": _player1.evolution_stage,
		"stage_name": _player1.stage_name,
		"shield": _player1.has_energy_shield,
		"can_shoot": _player1.can_shoot,
		"overdrive": _player1.has_powerup(PowerupTypes.Kind.OVERDRIVE),
		"ammo": _player1.ammo,
		"max_ammo": _player1.max_ammo,
		"powerups": _get_hud_powerups(),
		"powerups_paused": is_cutscene_hold_active(),
		"distance": coins if play_mode == GamePlayMode.COOP else distance_meters,
		"prev_goal": prev_g,
		"next_goal": next_g,
		"goal_label": goal_lbl,
		"score": score,
		"boss_visible": b_vis,
		"boss_title": b.get("boss_title") if b_vis else "",
		"boss_hp": b.get("hp") if b_vis else 0,
		"boss_max_hp": b.get("max_hp") if b_vis else 1,
		"fusion_charge": _coop_mgr.fusion_charge,
		"is_fused": _coop_mgr.is_fused,
		"fusion_left": _coop_mgr.fusion_time_left,
	})

class _FloatText3D extends Label3D:
	var _t: float = 0.0
	const LIFE := 0.85

	func setup(txt: String, pos: Vector3, col: Color) -> void:
		text = txt
		position = pos + Vector3(0.0, 0.5, 0.4)
		modulate = col
		font_size = 44
		pixel_size = 0.011
		billboard = BaseMaterial3D.BILLBOARD_ENABLED
		no_depth_test = true
		outline_size = 8
		outline_modulate = Color(0.0, 0.04, 0.10, 0.9)

	func _process(delta: float) -> void:
		_t += delta
		position.y += delta * 1.45
		modulate.a = clampf(1.0 - (_t / LIFE), 0.0, 1.0)
		if _t >= LIFE:
			queue_free()
