extends Node

var _failures: Array[String] = []

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _wait_proc(n: int = 4) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.process_frame

func _wait_phys(n: int = 4) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.physics_frame

func _send_key(keycode: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _send_click(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.global_position = pos
	ev.pressed = pressed
	get_tree().root.push_input(ev, true)

func _click_control(ctrl: Control) -> void:
	var center := ctrl.get_global_rect().get_center()
	_send_click(center, true)
	await _wait_proc(1)
	_send_click(center, false)
	await _wait_proc(2)

func _find_button(root_node: Node, label_text: String) -> Button:
	for b in root_node.find_children("*", "Button", true, false):
		var btn := b as Button
		if btn and btn.text == label_text:
			return btn
	return null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	var abs_tcfg := ProjectSettings.globalize_path(TouchControlsConfig.SAVE_PATH)
	var had_tcfg := FileAccess.file_exists(abs_tcfg)
	var prev_tcfg := FileAccess.get_file_as_bytes(abs_tcfg) if had_tcfg else PackedByteArray()

	var abs_ucfg := ProjectSettings.globalize_path(UpgradeState.SAVE_PATH)
	var had_ucfg := FileAccess.file_exists(abs_ucfg)
	var prev_ucfg := FileAccess.get_file_as_bytes(abs_ucfg) if had_ucfg else PackedByteArray()

	UpgradeState.has_seen_intro = true
	UpgradeState.training_sandbox = true

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var gm := main_ps.instantiate()
	add_child(gm)
	await _wait_proc(6)

	gm.start_endless_run(1)
	UpgradeState.training_sandbox = true
	await _wait_proc(4)

	var wr: Node3D = gm.get("_world_root")
	var px: ParallaxCity3D = gm.get("_parallax")
	var cam: PlatformerCamera3D = gm.get("_camera")
	var hud: GameHudUI = gm.get("_hud")
	var menus: MenusUI = gm.get("_menus")
	var touch_ui: TouchControlsUI = gm.get("_touch_ui")
	var narr: NarrativeTransmissionHUD = gm.get("_narrative_hud")
	var p1: PlayerController = gm.get("_player1")

	var mp := StageElements3D.MovingPlatform3D.new()
	mp.setup(p1.global_position + Vector3(6, 0, 0), 3.0, Vector3(4, 0, 0), 2.5, 0.4)
	wr.add_child(mp)

	var lg := StageElements3D.LaserGate3D.new()
	lg.setup(p1.global_position + Vector3(4, 0, 0), 3.2, 0.0)
	wr.add_child(lg)

	var goomba := StandardEnemies.GoombaEnemy.new()
	goomba.setup(p1.global_position + Vector3(4.5, 0.2, 0), 1)
	goomba.game_manager = gm
	wr.add_child(goomba)

	var pbolt := PlasmaBolt3D.PlayerBolt.new()
	pbolt.setup(p1.global_position + Vector3(-2.0, 9.0, 0), Vector2.RIGHT, 0, 6.0)
	wr.add_child(pbolt)

	var eorb := PlasmaBolt3D.EnemyOrb.new()
	eorb.setup(p1.global_position + Vector3(14.0, 8.5, 0), Vector2.LEFT, 6.0)
	wr.add_child(eorb)

	var coin := PickupsAndGoal.CoinPickup3D.new()
	coin.position = p1.global_position + Vector3(3, 1, 0)
	coin.game_manager = gm
	wr.add_child(coin)

	var pu := PowerupPickup3D.new()
	pu.setup(p1.global_position + Vector3(5, 1, 0), 0, false, false)
	pu.game_manager = gm
	wr.add_child(pu)

	var vboss := VoidHarvesterBoss.new()
	vboss.init_arena(p1.global_position.x - 5.0, p1.global_position.x + 15.0, -1.5, p1.global_position.x - 1.0, false)
	vboss.player_provider = Callable(gm, "_get_nearest_player")
	wr.add_child(vboss)

	var wboss := CrimsonWyrmBoss.new()
	wboss.init_arena(p1.global_position.x - 5.0, p1.global_position.x + 15.0, -1.5, p1.global_position.x - 1.0, false)
	wboss.player_provider = Callable(gm, "_get_nearest_player")
	wr.add_child(wboss)

	await _wait_phys(8)
	var mp_pre: float = mp.global_position.x
	var orb_pre: float = eorb.global_position.x
	await _wait_phys(5)
	_assert(absf(mp.global_position.x - mp_pre) > 0.01, "MovingPlatform moves before pause")
	_assert(absf(eorb.global_position.x - orb_pre) > 0.01, "EnemyOrb moves before pause")

	p1.set("_invuln_timer", 1.5)
	p1.set("_dash_cooldown_timer", 0.6)
	p1.set("_shoot_timer", 0.25)
	p1.activate_powerup(PowerupTypes.Kind.OVERDRIVE, 8.0)
	cam.shake(0.5, 0.8)
	hud.show_banner("BANNER TEST", 2.0)
	narr.show_transmission("HEADER", "BODY", 2.0)

	# Click HUD Pause button with TouchControlsUI enabled and held touch input active
	TouchControlsConfig.set_option("enabled_mode", 1, false)
	touch_ui.set_active(true)
	p1.touch_move_x = 0.85
	p1.touch_jump_held = true
	p1.touch_fire_held = true
	await _wait_proc(2)

	var pause_btn: TextureButton = hud.get("_pause_btn")
	_assert(pause_btn.focus_mode == Control.FOCUS_NONE, "HUD pause button has FOCUS_NONE")
	await _click_control(pause_btn)

	_assert(get_tree().paused, "Clicking HUD pause button pauses SceneTree with TouchControlsUI active")
	_assert(gm.state == gm.RunState.PAUSED, "GameManager state is PAUSED")
	_assert(menus.get("_pause_panel").visible, "Pause modal is visible")
	_assert(RetroAudio.get("_bgm_paused") == true, "BGM paused ducking active")
	_assert(is_zero_approx(p1.touch_move_x) and not p1.touch_jump_held and not p1.touch_fire_held, "Touch inputs cleared on pause")

	_assert(gm.can_process(), "Main can_process while paused")
	_assert(menus.can_process(), "MenusUI can_process while paused")
	_assert(hud.get("_perf_layer").can_process(), "Perf overlay can_process while paused")
	_assert(RetroAudio.can_process(), "RetroAudio can_process while paused")
	_assert(not wr.can_process(), "WorldRoot cannot process while paused")
	_assert(not p1.can_process(), "Player1 cannot process while paused")
	_assert(not cam.can_process(), "Camera cannot process while paused")
	_assert(not px.can_process(), "Parallax cannot process while paused")
	_assert(not hud.can_process(), "HUD root cannot process while paused")

	_assert(is_instance_valid(goomba) and is_instance_valid(pbolt) and is_instance_valid(eorb), "Test entities active at pause entry")
	var snap_mp_x: float = mp.global_position.x
	var snap_lg_t: float = lg.get("_sim_time")
	var snap_goomba_x: float = goomba.global_position.x
	var snap_pbolt_x: float = pbolt.global_position.x
	var snap_pbolt_life: float = pbolt.get("_life")
	var snap_eorb_x: float = eorb.global_position.x
	var snap_eorb_life: float = eorb.get("_life")
	var snap_coin_rot: float = coin.get("_mesh").rotation.y
	var snap_coin_t: float = coin.get("_sim_t")
	var snap_pu_life: float = pu.get("_life")
	var snap_vboss_sim: float = vboss.get("_sim_time")
	var snap_vboss_st: float = vboss.get("_state_timer")
	var snap_wboss_sim: float = wboss.get("_sim_time")
	var wboss_anim := wboss.get("_anim") as AnimationPlayer
	var snap_wboss_anim: float = wboss_anim.current_animation_position if (wboss_anim and wboss_anim.is_playing()) else 0.0
	var snap_p1_inv: float = p1.get("_invuln_timer")
	var snap_p1_dash: float = p1.get("_dash_cooldown_timer")
	var snap_p1_shoot: float = p1.get("_shoot_timer")
	var snap_p1_pu: float = p1.get_powerup_remaining(PowerupTypes.Kind.OVERDRIVE)
	var snap_px_t: float = px.get("_anim_time")
	var snap_cam_shake: float = cam.get("_shake_time")
	var snap_ban_t: float = hud.get("_banner_timer")
	var snap_narr_t: float = narr.get("_timer")

	await _wait_phys(15)
	await _wait_proc(15)

	_assert(is_equal_approx(mp.global_position.x, snap_mp_x), "MovingPlatform frozen during pause")
	_assert(is_equal_approx(lg.get("_sim_time"), snap_lg_t), "LaserGate timer frozen during pause")
	_assert(is_equal_approx(goomba.global_position.x, snap_goomba_x), "Enemy frozen during pause")
	_assert(is_equal_approx(pbolt.global_position.x, snap_pbolt_x) and is_equal_approx(pbolt.get("_life"), snap_pbolt_life), "PlayerBolt position & life frozen during pause")
	_assert(is_equal_approx(eorb.global_position.x, snap_eorb_x) and is_equal_approx(eorb.get("_life"), snap_eorb_life), "EnemyOrb position & life frozen during pause")
	_assert(is_equal_approx(coin.get("_mesh").rotation.y, snap_coin_rot) and is_equal_approx(coin.get("_sim_t"), snap_coin_t), "Coin rotation & time frozen during pause")
	_assert(is_equal_approx(pu.get("_life"), snap_pu_life), "Powerup pickup lifetime frozen during pause")
	_assert(is_equal_approx(vboss.get("_sim_time"), snap_vboss_sim) and is_equal_approx(vboss.get("_state_timer"), snap_vboss_st), "VoidHarvesterBoss frozen during pause")
	var wboss_anim_now: float = wboss_anim.current_animation_position if (wboss_anim and wboss_anim.is_playing()) else 0.0
	_assert(is_equal_approx(wboss.get("_sim_time"), snap_wboss_sim) and is_equal_approx(wboss_anim_now, snap_wboss_anim), "CrimsonWyrmBoss & AnimationPlayer frozen during pause")
	_assert(is_equal_approx(p1.get("_invuln_timer"), snap_p1_inv) and is_equal_approx(p1.get("_dash_cooldown_timer"), snap_p1_dash) and is_equal_approx(p1.get("_shoot_timer"), snap_p1_shoot), "Player internal timers frozen during pause")
	_assert(is_equal_approx(p1.get_powerup_remaining(PowerupTypes.Kind.OVERDRIVE), snap_p1_pu), "Player powerup duration frozen during pause")
	_assert(is_equal_approx(px.get("_anim_time"), snap_px_t), "Parallax anim time frozen during pause")
	_assert(is_equal_approx(cam.get("_shake_time"), snap_cam_shake), "Camera shake timer frozen during pause")
	_assert(is_equal_approx(hud.get("_banner_timer"), snap_ban_t), "HUD banner timer frozen during pause")
	_assert(is_equal_approx(narr.get("_timer"), snap_narr_t), "Narrative timer frozen during pause")

	# Pressing P inside Settings submodal must NOT unpause
	var pause_panel: Control = menus.get("_pause_panel")
	var settings_btn := _find_button(pause_panel, "SETTINGS")
	_assert(settings_btn != null, "Pause modal has SETTINGS button")
	await _click_control(settings_btn)
	_assert(menus.get("_settings_panel").visible and menus.has_open_submodal() and get_tree().paused, "Settings modal opened while paused")

	_send_key(KEY_P, true)
	await _wait_proc(2)
	_send_key(KEY_P, false)
	await _wait_proc(2)
	_assert(get_tree().paused and menus.get("_settings_panel").visible, "Pressing P in Settings submodal does NOT unpause")

	# ESC returns Settings -> Pause, then RESUME button unpauses
	_send_key(KEY_ESCAPE, true)
	await _wait_proc(2)
	_send_key(KEY_ESCAPE, false)
	await _wait_proc(2)
	_assert(get_tree().paused and pause_panel.visible and not menus.has_open_submodal(), "ESC returns from Settings to Pause modal")

	var resume_btn := _find_button(pause_panel, "RESUME")
	_assert(resume_btn != null, "Pause modal has RESUME button")
	await _click_control(resume_btn)
	_assert(not get_tree().paused and gm.state == gm.RunState.RUNNING and not pause_panel.visible, "Clicking RESUME unpauses game")
	_assert(RetroAudio.get("_bgm_paused") == false, "BGM unpaused after RESUME")

	await _wait_phys(6)
	await _wait_proc(4)
	_assert(absf(mp.global_position.x - snap_mp_x) > 0.01, "MovingPlatform resumes moving after unpause")
	_assert(lg.get("_sim_time") > snap_lg_t, "LaserGate resumes ticking after unpause")
	_assert(px.get("_anim_time") > snap_px_t, "Parallax resumes animating after unpause")
	_assert(hud.get("_banner_timer") < snap_ban_t, "HUD banner timer resumes after unpause")
	_assert(narr.get("_timer") < snap_narr_t, "Narrative timer resumes after unpause")

	# P key pauses & unpauses
	_send_key(KEY_P, true)
	await _wait_proc(2)
	_send_key(KEY_P, false)
	await _wait_proc(2)
	_assert(get_tree().paused and pause_panel.visible, "P key pauses game")
	_send_key(KEY_P, true)
	await _wait_proc(2)
	_send_key(KEY_P, false)
	await _wait_proc(2)
	_assert(not get_tree().paused and not pause_panel.visible, "P key resumes game")

	# Pause -> RESTART & Pause -> MAIN MENU buttons
	gm.toggle_pause()
	await _wait_proc(2)
	var restart_btn := _find_button(pause_panel, "RESTART")
	await _click_control(restart_btn)
	await _wait_proc(3)
	_assert(not get_tree().paused and gm.state == gm.RunState.RUNNING and RetroAudio.get("_bgm_paused") == false, "RESTART from pause unpauses cleanly")

	gm.toggle_pause()
	await _wait_proc(2)
	var menu_btn := _find_button(pause_panel, "MAIN MENU")
	await _click_control(menu_btn)
	await _wait_proc(3)
	_assert(not get_tree().paused and gm.state == gm.RunState.READY and menus.get("_title_panel").visible and RetroAudio.get("_bgm_paused") == false, "MAIN MENU from pause unpauses cleanly")

	# Local Co-op briefing pauses tree and blocks toggle_pause until deploy
	gm.start_local_coop_run(false)
	await _wait_proc(3)
	_assert(get_tree().paused and gm.state == gm.RunState.PAUSED, "Local Co-op briefing pauses SceneTree")
	gm.toggle_pause()
	await _wait_proc(2)
	_assert(get_tree().paused and gm._coop_mgr.briefing.is_modal_visible() and not pause_panel.visible, "toggle_pause ignored while CoopBriefingOverlay is open")
	gm._coop_mgr.briefing.call("_dismiss_modal")
	await _wait_proc(2)
	_assert(not get_tree().paused and gm.state == gm.RunState.RUNNING, "Dismissing CoopBriefingOverlay unpauses game")

	# Training revive modal blocks toggle_pause
	gm.launch_training_protocol()
	await _wait_proc(4)
	var td = gm.get("_training_dir")
	td.call("_open_revive_sim_modal")
	await _wait_proc(2)
	_assert(get_tree().paused and td.is_revive_modal_open(), "Training revive modal pauses tree")
	gm.toggle_pause()
	await _wait_proc(2)
	_assert(get_tree().paused and not pause_panel.visible, "toggle_pause ignored while Training revive modal is open")

	# Replay intro from pause resets tree pause and BGM pause
	gm.enter_title_ready()
	UpgradeState.training_sandbox = true
	gm.start_endless_run(1)
	UpgradeState.training_sandbox = true
	await _wait_proc(2)
	gm.toggle_pause()
	await _wait_proc(2)
	_assert(RetroAudio.get("_bgm_paused") == true, "BGM paused while paused")
	UpgradeState.training_sandbox = true
	gm.launch_opening_cinematic()
	await _wait_proc(2)
	_assert(not get_tree().paused and RetroAudio.get("_bgm_paused") == false, "Replay intro from pause resets tree pause and BGM pause")
	if is_instance_valid(gm.get("_active_cinematic")):
		gm.get("_active_cinematic").skip()
		await _wait_proc(2)

	# Restore original configs
	if had_tcfg:
		var fw := FileAccess.open(abs_tcfg, FileAccess.WRITE)
		fw.store_buffer(prev_tcfg)
		fw.close()
	elif FileAccess.file_exists(abs_tcfg):
		DirAccess.remove_absolute(abs_tcfg)

	if had_ucfg:
		var uw := FileAccess.open(abs_ucfg, FileAccess.WRITE)
		uw.store_buffer(prev_ucfg)
		uw.close()
	elif FileAccess.file_exists(abs_ucfg):
		DirAccess.remove_absolute(abs_ucfg)

	TouchControlsConfig._loaded = false
	TouchControlsConfig.load_settings()
	UpgradeState.training_sandbox = false
	UpgradeState.load_all()

	print("=== PAUSE VERIFY SUMMARY: %d failures ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
