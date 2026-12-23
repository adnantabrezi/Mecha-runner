extends Node

var _failures: Array[String] = []

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _wait_frames(n: int = 3) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.process_frame

func _wait_phys(n: int = 3) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.physics_frame

func _key(kc: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	var abs_tcfg := ProjectSettings.globalize_path(TouchControlsConfig.SAVE_PATH)
	var had_tcfg := FileAccess.file_exists(abs_tcfg)
	var prev_tcfg := FileAccess.get_file_as_bytes(abs_tcfg) if had_tcfg else PackedByteArray()

	var abs_ucfg := ProjectSettings.globalize_path(UpgradeState.SAVE_PATH)
	var had_ucfg := FileAccess.file_exists(abs_ucfg)
	var prev_ucfg := FileAccess.get_file_as_bytes(abs_ucfg) if had_ucfg else PackedByteArray()

	# Write legacy turbo keys to touch_controls.cfg to verify clean migration & purge
	var legacy_cfg := ConfigFile.new()
	legacy_cfg.set_value(TouchControlsConfig.CFG_SECTION, "turbo_mode", 1)
	legacy_cfg.set_value(TouchControlsConfig.CFG_SECTION, "turbo_x", 0.77)
	legacy_cfg.set_value(TouchControlsConfig.CFG_SECTION, "turbo_y", 0.61)
	legacy_cfg.set_value(TouchControlsConfig.CFG_SECTION, "turbo_scale", 0.88)
	legacy_cfg.save(TouchControlsConfig.SAVE_PATH)
	TouchControlsConfig._loaded = false
	TouchControlsConfig.load_settings()

	UpgradeState.has_seen_intro = true
	UpgradeState.training_sandbox = true

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var gm := main_ps.instantiate()
	add_child(gm)
	await _wait_frames(8)

	# 1. Config & UI checks
	_assert(TouchControlsConfig.ELEMENT_IDS == ["stick", "jump", "fire", "dash"], "TouchControlsConfig.ELEMENT_IDS excludes turbo")
	var preset_clean := true
	for pid in TouchControlsConfig.PRESET_LAYOUTS:
		if (TouchControlsConfig.PRESET_LAYOUTS[pid] as Dictionary).has("turbo"):
			preset_clean = false
	_assert(preset_clean, "All TouchControlsConfig presets exclude turbo")

	TouchControlsConfig.save_settings()
	var saved_cfg := ConfigFile.new()
	saved_cfg.load(TouchControlsConfig.SAVE_PATH)
	_assert(
		not saved_cfg.has_section_key(TouchControlsConfig.CFG_SECTION, "turbo_mode")
		and not saved_cfg.has_section_key(TouchControlsConfig.CFG_SECTION, "turbo_x"),
		"Legacy turbo keys purged when saving touch_controls.cfg"
	)

	var menus := gm.get("_menus") as MenusUI
	var tpanel := menus.get_touch_panel()
	var touch_ui := gm.get("_touch_ui") as TouchControlsUI
	var expected_rows := 8 if GraphicsSettings.is_mobile_profile() else 7
	_assert(tpanel.get("_row_controls").size() == expected_rows and not tpanel.get("_row_controls").has("turbo_mode"), "TouchSettingsPanel has %d rows with no turbo_mode" % expected_rows)
	_assert(touch_ui.get_element_widget("turbo") == null and touch_ui.get("_pads").size() == 3, "TouchControlsUI has 3 action pads (jump/fire/dash) and no turbo")

	var pause_text := ""
	for ch in menus.get("_pause_panel").find_children("*", "Label", true, false):
		pause_text += (ch as Label).text + "\n"
	var tut_text := ""
	for ch in menus.get("_tutorial_offer_panel").find_children("*", "Label", true, false):
		tut_text += (ch as Label).text + "\n"
	_assert(not ("Shift Boost" in pause_text) and not ("Turbo" in tut_text), "MenusUI pause hint & tutorial offer remove Turbo/Shift Boost")

	# 2. PlayerController properties & speeds across stages 1..6
	gm.call("start_endless_run", 1)
	UpgradeState.training_sandbox = true
	await _wait_frames(6)
	var p1 := gm.get("_player1") as PlayerController
	_assert(not ("walk_speed" in p1) and not ("touch_boost_held" in p1) and not ("net_boost_held" in p1), "PlayerController removed walk_speed, touch_boost_held, net_boost_held")
	var inp_dict: Dictionary = p1.call("_read_input")
	_assert(not inp_dict.has("boost"), "PlayerController._read_input() returns no boost field")

	var expected_bases := { 1: 9.5, 2: 9.5, 3: 10.4, 4: 11.5, 5: 12.2, 6: 13.0 }
	var stage_speeds_ok := true
	for stg in expected_bases:
		p1.call("_apply_stage_setup", stg, false)
		var want := float(expected_bases[stg]) * PlayerController.MOVE_SPEED_MULT
		if not is_equal_approx(p1.run_speed, want):
			stage_speeds_ok = false
	_assert(stage_speeds_ok, "PlayerController default run_speed matches turbo speed for all 6 stages")
	p1.call("_apply_stage_setup", 1, false)

	# 3. Real physics movement without Shift vs with Shift
	p1.global_position = Vector3(2.0, 0.2, 0.0)
	p1.velocity = Vector3.ZERO
	await _wait_phys(4)
	_key(KEY_D, true)
	await _wait_phys(35)
	var vx_default := p1.velocity.x
	var exhaust_l: Node3D = p1.get("_car_vis").get("_exhaust_l")
	_assert(is_equal_approx(vx_default, p1.run_speed), "Holding D without Shift reaches full turbo speed (vx=%.3f == %.3f)" % [vx_default, p1.run_speed])
	_assert(exhaust_l != null and exhaust_l.visible, "Car exhaust thruster engages automatically at default turbo drive speed")

	_key(KEY_SHIFT, true)
	await _wait_phys(10)
	var vx_shift := p1.velocity.x
	_key(KEY_SHIFT, false)
	_key(KEY_D, false)
	_assert(is_equal_approx(vx_shift, vx_default), "Holding Shift adds no separate speed tier (%.3f == %.3f)" % [vx_shift, vx_default])

	# 4. Local Co-Op GiantCombinerController & CoopBriefingOverlay
	gm.call("start_local_coop_run", true)
	UpgradeState.training_sandbox = true
	await _wait_frames(5)
	var coop_mgr := gm.get("_coop_mgr") as CoopManager
	var brief_txt := ""
	for ch in coop_mgr.briefing.find_children("*", "Label", true, false):
		brief_txt += (ch as Label).text + "\n"
	_assert(not ("Boost" in brief_txt) and not ("Shift" in brief_txt), "CoopBriefingOverlay removes Boost/Shift instructions")

	coop_mgr.fusion_charge = 100.0
	coop_mgr.try_trigger_fusion()
	await _wait_frames(3)
	var giga := coop_mgr.active_combiner
	_assert(giga != null and is_instance_valid(giga), "GiantCombinerController spawned cleanly")
	giga.velocity = Vector3.ZERO
	await _wait_phys(4)
	_key(KEY_D, true)
	await _wait_phys(35)
	var giga_vx := giga.velocity.x
	_key(KEY_D, false)
	_assert(is_equal_approx(giga_vx, GiantCombinerController.RUN_SPEED), "GiantCombinerController moves at full RUN_SPEED (%.3f) without Shift" % giga_vx)

	# 5. TrainingProtocolDirector Stage 0 (DRIVE & DASH)
	gm.call("launch_training_protocol")
	await _wait_frames(4)
	var td := gm.get("_training_dir") as TrainingProtocolDirector
	if is_instance_valid(td):
		td.skip_cutscene()
	await _wait_frames(3)
	var tp := gm.get("_player1") as PlayerController
	var overlay: TrainingSchematicOverlay = td.get("_overlay")
	var stage0_title := str((overlay.get("_title_lbl") as Label).text)
	_assert(stage0_title == "DRIVE & DASH", "Training Stage 0 title is DRIVE & DASH (got '%s')" % stage0_title)

	_key(KEY_D, true)
	await _wait_phys(16) # >0.20s at 50Hz
	_key(KEY_D, false)
	_key(KEY_A, true)
	await _wait_phys(10) # >0.12s at 50Hz
	_key(KEY_A, false)
	_key(KEY_E, true)
	await _wait_phys(4)
	_key(KEY_E, false)
	await _wait_frames(3)
	var gate_arr: Array = td.get("_gate_unlocked")
	_assert(gate_arr.size() > 0 and bool(gate_arr[0]), "Training Stage 0 unlocks Gate 01 on Drive Right + Reverse Left + Dash")

	# Restore original user configs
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

	print("=== DEFAULT TURBO VERIFY SUMMARY: %d failures ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
