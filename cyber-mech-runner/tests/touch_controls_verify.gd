extends Node

const SHOT_DIR := "/home/adnan/.t3/userdata/providers/antigravity/ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32/antigravity-acp/brain/a16d1682-1fa9-49ed-a2af-6a2c2bb5c1c3/scratch/touch_shots/"

var _failures: Array[String] = []
var _gm: Node = null

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _wait_frames(n: int = 4) -> void:
	var tree := get_tree()
	for i in n:
		await tree.process_frame

func _snap(filename: String) -> void:
	await _wait_frames(5)
	if DisplayServer.get_name() == "headless":
		return
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(SHOT_DIR + filename)
		_assert(err == OK, "Saved screenshot %s (err=%d)" % [filename, err])

func _send_touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	get_tree().root.push_input(ev, true)

func _send_drag(idx: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	get_tree().root.push_input(ev, true)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)

	var abs_tcfg := ProjectSettings.globalize_path(TouchControlsConfig.SAVE_PATH)
	var had_tcfg := FileAccess.file_exists(abs_tcfg)
	var prev_tcfg := FileAccess.get_file_as_bytes(abs_tcfg) if had_tcfg else PackedByteArray()
	if had_tcfg:
		DirAccess.remove_absolute(abs_tcfg)

	var abs_ucfg := ProjectSettings.globalize_path(UpgradeState.SAVE_PATH)
	var had_ucfg := FileAccess.file_exists(abs_ucfg)
	var prev_ucfg := FileAccess.get_file_as_bytes(abs_ucfg) if had_ucfg else PackedByteArray()

	TouchControlsConfig._loaded = false
	UpgradeState.touch_ui_enabled_override = -1
	UpgradeState.touch_stick_mode = 0
	UpgradeState.has_seen_intro = true

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	_gm = main_ps.instantiate()
	add_child(_gm)
	await _wait_frames(8)

	var menus := _gm.get("_menus") as MenusUI
	var touch_ui := _gm.get("_touch_ui") as TouchControlsUI
	var p1 := _gm.get("_player1") as PlayerController

	_assert(menus != null and touch_ui != null and p1 != null, "GameManager, MenusUI, and TouchControlsUI initialized")

	# 1. Settings menu shows Touch & Mobile Controls entry point
	menus.hide_all()
	menus.call("_refresh_settings")
	menus.get("_settings_panel").visible = true
	_assert("TOUCH & MOBILE" in str(menus.get("_touch_btn").text), "Settings modal button opens Touch & Mobile suite")
	await _snap("01_settings_with_touch.png")

	# 2. Open Touch Settings Panel from Settings
	menus.open_touch_settings()
	await _wait_frames(3)
	var tpanel := menus.get_touch_panel()
	_assert(tpanel != null and tpanel.visible, "TouchSettingsPanel opened cleanly")
	_assert(not menus.get("_settings_panel").visible, "Settings modal hidden while Touch panel open")
	var card_r := tpanel._card.get_rect()
	var tp_r := tpanel.get_rect()
	_assert(card_r.position.x > 20.0 and card_r.end.x <= tp_r.size.x - 10.0 and card_r.size.y <= 645.0, "TouchSettingsPanel centered & fits all 8 rows (%s)" % [str(card_r)])
	_assert(touch_ui.get_element_widget("turbo") == null and not TouchControlsConfig.ELEMENT_IDS.has("turbo"), "Turbo touch button and config removed")
	_assert(TouchControlsConfig.detect_preset() == TouchControlsConfig.LayoutPreset.STANDARD, "Default layout preset is STANDARD")
	await _snap("02_touch_settings_standard.png")

	# 3. Verify Lefty preset mirrors coordinates cleanly
	TouchControlsConfig.apply_preset(TouchControlsConfig.LayoutPreset.LEFTY)
	_assert(TouchControlsConfig.get_element_pos("stick").x > 0.5 and TouchControlsConfig.get_element_pos("jump").x < 0.5, "LEFTY preset mirrors stick right and jump left")
	TouchControlsConfig.apply_preset(TouchControlsConfig.LayoutPreset.STANDARD)

	# 4. Launch Interactive Layout Editor from TouchSettingsPanel
	tpanel.customize_layout_requested.emit()
	await _wait_frames(4)
	_assert(touch_ui.is_editing(), "Layout Editor opened cleanly")
	_assert(not tpanel.visible, "Menus hidden behind Layout Editor")

	var orig_jump_c := touch_ui.get_element_center("jump")
	_send_touch(0, orig_jump_c, true)
	await _wait_frames(2)
	_send_drag(0, orig_jump_c + Vector2(-95.0, -65.0))
	await _wait_frames(2)
	_send_touch(0, orig_jump_c + Vector2(-95.0, -65.0), false)
	await _wait_frames(2)

	var moved_jump_c := touch_ui.get_element_center("jump")
	_assert(moved_jump_c.distance_to(orig_jump_c) > 60.0, "Dragging JUMP button moved position (%s -> %s)" % [str(orig_jump_c), str(moved_jump_c)])
	_assert(TouchControlsConfig.detect_preset() == TouchControlsConfig.LayoutPreset.CUSTOM, "Moving button flips layout preset to CUSTOM")

	# Resize selected element via toolbar slider
	touch_ui._edit_scale_slider.value = 1.25
	await _wait_frames(2)
	_assert(absf(TouchControlsConfig.get_element_scale("jump") - 1.25) < 0.02, "Editor size slider resized JUMP to 125%")
	await _snap("03_layout_editor_custom.png")

	# Cancel test: revert edits
	touch_ui.exit_layout_editor(false)
	await _wait_frames(3)
	_assert(tpanel.visible and TouchControlsConfig.detect_preset() == TouchControlsConfig.LayoutPreset.STANDARD, "Cancel in Layout Editor restored STANDARD and returned to TouchSettingsPanel")

	# Save test: open editor again, move DASH, save, reload config from disk
	tpanel.customize_layout_requested.emit()
	await _wait_frames(3)
	var orig_dash_c := touch_ui.get_element_center("dash")
	_send_touch(0, orig_dash_c, true)
	await _wait_frames(2)
	_send_drag(0, orig_dash_c + Vector2(-70.0, -35.0))
	await _wait_frames(2)
	_send_touch(0, orig_dash_c + Vector2(-70.0, -35.0), false)
	touch_ui._edit_scale_slider.value = 1.20
	touch_ui.exit_layout_editor(true)
	await _wait_frames(3)
	_assert(tpanel.visible and TouchControlsConfig.detect_preset() == TouchControlsConfig.LayoutPreset.CUSTOM, "Saved custom layout kept CUSTOM state and returned to TouchSettingsPanel")

	var saved_dash_pos := TouchControlsConfig.get_element_pos("dash")
	TouchControlsConfig._loaded = false
	TouchControlsConfig.load_settings()
	_assert(TouchControlsConfig.get_element_pos("dash").distance_to(saved_dash_pos) < 0.01, "Saved custom dash position survived disk reload")
	_assert(absf(TouchControlsConfig.get_element_scale("dash") - 1.20) < 0.02, "Saved custom dash scale (1.20) survived disk reload")

	# Cancel back from TouchSettings -> Settings
	_assert(menus.handle_cancel_if_submodal() and not tpanel.visible and menus.get("_settings_panel").visible, "Cancel returned from TouchSettings to Settings")

	# 5. Live Gameplay Multi-touch + Aesthetics test
	TouchControlsConfig.reset_defaults(true)
	TouchControlsConfig.set_option("enabled_mode", 1) # Force visible for screenshot & multi-touch verification
	_gm.call("start_endless_run", 1)
	await _wait_frames(12)
	_assert(touch_ui._root.visible and p1.touch_controls_active, "Touch UI visible in Endless Run with touch_controls_active mouse guard")
	await _snap("04_touch_gameplay_floating.png")

	# Simultaneous 3-finger input: Stick drag right + Fire drag up-right (Aim!) + Jump tap
	var stick_c := touch_ui.get_element_center("stick")
	var fire_c := touch_ui.get_element_center("fire")
	var jump_c := touch_ui.get_element_center("jump")
	var dash_c := touch_ui.get_element_center("dash")

	_send_touch(0, stick_c, true)
	_send_touch(1, fire_c, true)
	_send_touch(2, jump_c, true)
	await _wait_frames(2)
	_send_drag(0, stick_c + Vector2(60.0, 0.0))
	_send_drag(1, fire_c + Vector2(45.0, -45.0))
	await _wait_frames(3)
	_assert(p1.touch_move_x > 0.75, "Finger 0 stick drag moved right")
	_assert(p1.touch_fire_held and p1.touch_aim_vec.x > 0.4 and p1.touch_aim_vec.y > 0.4, "Finger 1 fire drag fired + aimed diagonally up-right (%s)" % [str(p1.touch_aim_vec)])
	_assert(p1.touch_jump_held, "Finger 2 held JUMP simultaneously with Stick + Fire")
	await _snap("05_touch_gameplay_multitouch.png")

	# Release all fingers cleanly + test Dash cooldown
	_send_touch(0, stick_c + Vector2(60.0, 0.0), false)
	_send_touch(1, fire_c + Vector2(45.0, -45.0), false)
	_send_touch(2, jump_c, false)
	await _wait_frames(2)
	_assert(absf(p1.touch_move_x) < 0.01 and not p1.touch_jump_held and not p1.touch_fire_held and p1.touch_aim_vec == Vector2.ZERO, "Releasing multi-touch clears all inputs cleanly")

	# Dash tap
	_send_touch(4, dash_c, true)
	for _p in 3:
		await get_tree().physics_frame
	_send_touch(4, dash_c, false)
	_assert(p1.is_dashing or p1._dash_cooldown_timer > 0.0, "Dash button triggered dash & live cooldown")

	# 6. Test Fixed Joystick, Follow Joystick & Follow Aim Joystick
	TouchControlsConfig.apply_preset(TouchControlsConfig.LayoutPreset.STANDARD)
	TouchControlsConfig.set_option("stick_mode", TouchControlsConfig.MoveStyle.FIXED)
	TouchControlsConfig.set_option("fire_mode", TouchControlsConfig.FireStyle.FIXED_STICK)
	await _wait_frames(4)
	var fixed_stick_c := touch_ui.get_element_center("stick")
	# Touch outside Fixed Stick ring in upper movement zone should NOT snap stick there
	_send_touch(0, fixed_stick_c + Vector2(120.0, -180.0), true)
	await _wait_frames(2)
	_assert(touch_ui.get_element_center("stick").distance_to(fixed_stick_c) < 2.0, "FIXED stick ignores touches outside its anchored ring")
	_send_touch(0, fixed_stick_c + Vector2(120.0, -180.0), false)
	# Touch inside Fixed Stick and drag far right: center remains anchored
	_send_touch(0, fixed_stick_c, true)
	_send_drag(0, fixed_stick_c + Vector2(150.0, 0.0))
	await _wait_frames(2)
	_assert(touch_ui.get_element_center("stick").distance_to(fixed_stick_c) < 2.0 and p1.touch_move_x > 0.8, "FIXED stick stays anchored while dragging far right")
	_send_touch(0, fixed_stick_c + Vector2(150.0, 0.0), false)

	# Switch both sticks to FOLLOW mode and verify ring-glide chase + quick reversal
	TouchControlsConfig.set_option("stick_mode", TouchControlsConfig.MoveStyle.FOLLOW)
	TouchControlsConfig.set_option("fire_mode", TouchControlsConfig.FireStyle.FOLLOW_STICK)
	await _wait_frames(4)
	var start_l := touch_ui.get_element_center("stick")
	var start_r := touch_ui.get_element_center("fire")
	_send_touch(0, start_l, true)
	_send_drag(0, start_l + Vector2(160.0, 0.0))
	_send_touch(1, start_r, true)
	_send_drag(1, start_r + Vector2(-95.0, -75.0))
	await _wait_frames(3)
	var chased_l := touch_ui.get_element_center("stick")
	var chased_r := touch_ui.get_element_center("fire")
	_assert(chased_l.x > start_l.x + 60.0 and p1.touch_move_x > 0.85, "FOLLOW left stick glides with thumb past ring (%s -> %s)" % [str(start_l), str(chased_l)])
	_assert(chased_r.distance_to(start_r) > 35.0 and p1.touch_fire_held and p1.touch_aim_vec.x < -0.4 and p1.touch_aim_vec.y > 0.4, "FOLLOW aim stick glides with thumb and aims up-left (%s)" % [str(p1.touch_aim_vec)])
	await _snap("07_follow_joysticks.png")
	# Quick reversal test from dragged position (staying right of original start_l, left of chased_l)
	var rev_pt := chased_l + Vector2(-42.0, 0.0)
	_send_drag(0, rev_pt)
	await _wait_frames(2)
	_assert(rev_pt.x > start_l.x and p1.touch_move_x < -0.5, "FOLLOW stick reverses left immediately on short pull-back after long swipe (move_x=%.2f)" % p1.touch_move_x)
	_send_touch(0, rev_pt, false)
	_send_touch(1, start_r + Vector2(-95.0, -75.0), false)
	await _wait_frames(2)

	# 7. Test D-Pad + Claw preset look & slide switch
	TouchControlsConfig.set_option("fire_mode", TouchControlsConfig.FireStyle.BUTTON)
	TouchControlsConfig.set_option("stick_mode", TouchControlsConfig.MoveStyle.DPAD)
	TouchControlsConfig.apply_preset(TouchControlsConfig.LayoutPreset.CLAW)
	await _wait_frames(6)
	var dpad_c := touch_ui.get_element_center("stick")
	_send_touch(0, dpad_c + Vector2(-40.0, 0.0), true)
	await _wait_frames(2)
	_assert(p1.touch_move_x < -0.5, "D-Pad Left sets move_x = -1.0")
	_send_drag(0, dpad_c + Vector2(40.0, 0.0))
	await _wait_frames(2)
	_assert(p1.touch_move_x > 0.5, "D-Pad slide smoothly switches move_x = +1.0")
	await _snap("06_touch_dpad_claw.png")
	_send_touch(0, dpad_c + Vector2(40.0, 0.0), false)

	# 7. Test pause guard (taps while paused must not queue jump!)
	_gm.call("toggle_pause")
	p1.touch_jump_queued = false
	_send_touch(0, jump_c, true)
	await _wait_frames(2)
	_assert(not p1.touch_jump_queued, "Paused guard blocks gameplay touch triggers while paused")
	_send_touch(0, jump_c, false)
	_gm.call("resume_game")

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

	print("=== TOUCH VERIFY SUMMARY: %d failures ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
