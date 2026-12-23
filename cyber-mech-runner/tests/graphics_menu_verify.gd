extends Node

const SHOT_DIR := "/home/adnan/.t3/userdata/providers/antigravity/ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32/antigravity-acp/brain/a16d1682-1fa9-49ed-a2af-6a2c2bb5c1c3/scratch/gfx_shots/"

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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)

	var abs_cfg := ProjectSettings.globalize_path(GraphicsSettings.SAVE_PATH)
	var had_cfg := FileAccess.file_exists(abs_cfg)
	var prev_cfg_bytes := FileAccess.get_file_as_bytes(abs_cfg) if had_cfg else PackedByteArray()
	if had_cfg:
		DirAccess.remove_absolute(abs_cfg)
		GraphicsSettings._loaded = false

	UpgradeState.has_seen_intro = true
	var main_ps := load("res://scenes/main.tscn") as PackedScene
	_gm = main_ps.instantiate()
	add_child(_gm)
	await _wait_frames(8)

	var root_vp := get_tree().root
	var menus := _gm.get("_menus") as MenusUI
	var sun := _gm.get("_sun") as DirectionalLight3D
	var wenv := _gm.get("_world_env") as WorldEnvironment
	var px := _gm.get("_parallax") as ParallaxCity3D
	var hud := _gm.get("_hud") as GameHudUI
	var cam := _gm.get("_camera") as PlatformerCamera3D

	_assert(menus != null and sun != null and wenv != null and px != null and hud != null, "GameManager subsystems initialized")
	_assert(menus.get("_story_panel") == null and not menus.has_signal("start_story_clicked"), "Standalone Story Mode completely removed from MenusUI")
	_assert(not _gm.has_method("start_story_level"), "GameManager.start_story_level removed")
	menus.show_title()
	var title_txt := str(menus.get("_title_stats_lbl").text)
	_assert("BEST SECTOR:" in title_txt and not ("STORY:" in title_txt), "Title stats show BEST SECTOR instead of Story progression")
	await _snap("00_title_hub.png")
	_assert(GraphicsSettings.detect_preset() == GraphicsSettings.Preset.HIGH, "Fresh desktop startup defaults to HIGH preset")
	_assert(absf(root_vp.scaling_3d_scale - 1.0) < 0.01, "HIGH scale == 1.0")
	_assert(root_vp.msaa_3d == Viewport.MSAA_2X, "HIGH msaa == 2X")
	_assert(hud._shield_vp.msaa_3d == Viewport.MSAA_2X, "HUD shield viewport synced to MSAA 2X")

	# 1. Settings modal showing GRAPHICS SETTINGS entry point
	menus.hide_all()
	menus.call("_refresh_settings")
	menus.get("_settings_panel").visible = true
	await _snap("01_settings_modal.png")

	# 2. Open Graphics Settings -> Tab 0 Display
	menus.open_graphics_settings()
	var gfx := menus.get_graphics_panel()
	_assert(gfx != null and gfx.visible, "Graphics panel opened cleanly")
	_assert(not menus.get("_settings_panel").visible, "Settings modal hidden while Graphics open")
	_assert(GraphicsSettings.OPTION_SPECS.size() == 28, "All 28 graphics settings options registered")
	gfx.select_tab(0)
	await _snap("02_gfx_tab0_display.png")

	# Verify card is centered and fits cleanly inside viewport
	var card_rect := gfx._card.get_rect()
	var gfx_rect := gfx.get_rect()
	_assert(gfx_rect.size.x >= 900.0 and card_rect.position.x > 20.0 and card_rect.position.y > 10.0, "Graphics panel centered properly (gfx=%s card=%s)" % [str(gfx_rect), str(card_rect)])
	_assert(card_rect.end.x <= gfx_rect.size.x - 10.0 and card_rect.end.y <= gfx_rect.size.y - 10.0, "Graphics card fits inside screen bounds (%s)" % [str(card_rect.size)])

	# 3. Tab 1 Scaling & AA + custom divergence
	gfx.select_tab(1)
	GraphicsSettings.set_setting("render_scale", 0.80)
	GraphicsSettings.set_setting("upscaling_mode", 2) # FSR 2.2
	GraphicsSettings.set_setting("screen_space_aa", 2) # SMAA
	_assert(GraphicsSettings.detect_preset() == GraphicsSettings.Preset.CUSTOM, "Modifying render_scale switches preset badge to CUSTOM")
	_assert(gfx._custom_badge.visible, "CUSTOM badge visible in header")
	_assert(root_vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2, "Viewport using FSR 2.2 when scale < 1.0")
	_assert(absf(root_vp.scaling_3d_scale - 0.80) < 0.01, "Viewport scaling_3d_scale applied (0.80)")
	_assert(root_vp.screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA, "Viewport SMAA enabled")
	await _snap("03_gfx_tab1_scaling_aa.png")

	# 4. Verify display preferences preserve ULTRA preset
	GraphicsSettings.apply_preset(GraphicsSettings.Preset.ULTRA)
	_assert(GraphicsSettings.detect_preset() == GraphicsSettings.Preset.ULTRA, "ULTRA preset applied cleanly")
	GraphicsSettings.set_setting("fps_limit", 4) # 120 FPS
	GraphicsSettings.set_setting("perf_hud_mode", 2) # Detailed telemetry
	_assert(Engine.max_fps == 120, "FPS cap applied (120)")
	_assert(GraphicsSettings.detect_preset() == GraphicsSettings.Preset.ULTRA, "Changing FPS cap preserves ULTRA quality preset")
	_assert(sun.shadow_enabled and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "ULTRA shadows use 4 splits")
	_assert(wenv.environment.ssao_enabled and wenv.environment.ssil_enabled and wenv.environment.ssr_enabled, "ULTRA enables SSAO, SSIL, SSR")
	_assert(root_vp.msaa_3d == Viewport.MSAA_4X and hud._shield_vp.msaa_3d == Viewport.MSAA_4X, "ULTRA MSAA 4X synced across root & shield viewport")

	gfx.select_tab(2)
	await _snap("04_gfx_tab2_lighting.png")

	# 5. Tab 3 Post & Color + Supersampling guard test
	gfx.select_tab(3)
	GraphicsSettings.set_setting("upscaling_mode", 2)
	GraphicsSettings.set_setting("render_scale", 1.25)
	_assert(root_vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "Supersampling > 100% guards against FSR2 and uses BILINEAR")
	GraphicsSettings.set_setting("render_scale", 1.0)
	GraphicsSettings.set_setting("tonemap_mode", 4) # AGX
	GraphicsSettings.set_setting("saturation", 1.20)
	_assert(wenv.environment.tonemap_mode == Environment.TONE_MAPPER_AGX, "Environment AgX tonemap applied")
	_assert(absf(wenv.environment.adjustment_saturation - 1.20) < 0.01, "Environment saturation applied")
	await _snap("05_gfx_tab3_post_color.png")

	# 6. Tab 4 World & VFX
	gfx.select_tab(4)
	await _snap("06_gfx_tab4_world_vfx.png")

	# Reset tonemap/prefs before gameplay checks
	GraphicsSettings.reset_defaults()
	_assert(GraphicsSettings.detect_preset() == GraphicsSettings.Preset.HIGH, "Reset defaults restores HIGH preset")
	_assert(wenv.environment.tonemap_mode == Environment.TONE_MAPPER_LINEAR, "Reset defaults restores Linear tonemap")

	# 7. Camera shake & particle hooks
	GraphicsSettings.set_setting("camera_shake", 0)
	cam.shake(1.0, 0.5)
	_assert(absf(float(cam.get("_shake_amp"))) < 0.001, "Camera shake OFF blocks shake amplitude")
	GraphicsSettings.set_setting("camera_shake", 2)
	cam.shake(0.5, 0.2)
	_assert(float(cam.get("_shake_amp")) > 0.4, "Camera shake FULL restores shake amplitude")
	cam.set("_shake_amp", 0.0)
	cam.set("_shake_time", 0.0)

	# 8. Persistence round-trip
	GraphicsSettings.apply_preset(GraphicsSettings.Preset.MEDIUM)
	GraphicsSettings.set_setting("perf_hud_mode", 2)
	GraphicsSettings.set_setting("contrast", 1.25)
	GraphicsSettings._loaded = false
	GraphicsSettings._values = {}
	GraphicsSettings.load_settings()
	_assert(GraphicsSettings.detect_preset() == GraphicsSettings.Preset.MEDIUM, "Saved MEDIUM preset survived disk reload")
	_assert(int(GraphicsSettings.get_value("perf_hud_mode")) == 2, "Saved perf_hud_mode=2 survived disk reload")
	_assert(absf(float(GraphicsSettings.get_value("contrast")) - 1.25) < 0.01, "Saved contrast=1.25 survived disk reload")

	# 9. Pause -> Settings -> Graphics -> Cancel stack
	menus.hide_all()
	_gm.call("start_endless_run")
	await _wait_frames(15)
	_gm.call("toggle_pause")
	_assert(get_tree().paused == true, "Game paused cleanly")
	menus.call("_refresh_settings")
	menus.get("_pause_panel").visible = false
	menus.get("_settings_panel").visible = true
	menus.open_graphics_settings()
	_assert(gfx.visible and menus.handle_cancel_if_submodal(), "Cancel from Graphics returns to Settings while paused")
	_assert(not gfx.visible and menus.get("_settings_panel").visible and get_tree().paused, "Back on paused Settings without unpausing")
	_assert(menus.handle_cancel_if_submodal(), "Cancel from Settings returns to Pause panel")
	_assert(menus.get("_pause_panel").visible and get_tree().paused, "Back on Pause modal while still paused")
	_gm.call("resume_game")
	await _wait_frames(4)

	# 10. Live gameplay LOW vs ULTRA comparisons + Perf HUD
	GraphicsSettings.apply_preset(GraphicsSettings.Preset.LOW)
	GraphicsSettings.set_setting("perf_hud_mode", 2)
	_assert(not sun.shadow_enabled, "LOW preset disables sun shadows")
	_assert(not px._mist_enabled, "LOW preset disables parallax mist")
	_assert(not px._layer_foreground.visible, "LOW preset hides foreground city layer")
	_assert(not px._layer_fg_props.visible, "LOW preset hides fg props layer")
	await _wait_frames(22)
	await _snap("07_gameplay_low_fps_hud.png")

	GraphicsSettings.apply_preset(GraphicsSettings.Preset.ULTRA)
	GraphicsSettings.set_setting("perf_hud_mode", 2)
	_assert(px._mist_enabled and px._layer_foreground.visible and px._layer_fg_props.visible, "ULTRA restores all parallax layers and mist")
	await _wait_frames(22)
	await _snap("08_gameplay_ultra_fps_hud.png")

	GraphicsSettings.set_setting("parallax_detail", 0)
	_assert(not px._layer_distant.visible and not px._layer_midground.visible, "MINIMAL parallax hides distant and midground layers")

	# 11. Verify Endless Story progression, 500m boss intervals + Co-op Mission + End Screen
	_gm.call("start_endless_run", 1)
	await _wait_frames(4)
	_assert(_gm.get("play_mode") == _gm.GamePlayMode.ENDLESS and _gm.get("_narrative_hud").visible, "Endless mode active with story transmission HUD")
	_assert(_gm.call("_get_phase_for_distance", 499) == 1 and _gm.call("_get_phase_for_distance", 500) == 2 and _gm.call("_get_phase_for_distance", 1000) == 3 and _gm.call("_get_phase_for_distance", 1500) == 4 and _gm.call("_get_phase_for_distance", 2000) == 5, "Endless sectors advance at exact 500m intervals")
	var lgen: Node = _gm.get("_level_gen")
	_assert(lgen.call("_get_vault_threshold", 2) == 500 and lgen.call("_get_vault_threshold", 3) == 1000 and lgen.call("_get_vault_threshold", 4) == 1500 and lgen.call("_get_vault_threshold", 5) == 2000 and lgen.call("_get_vault_threshold", 6) == 2500, "Boss & vault spawns scheduled at 500m intervals (500, 1000, 1500, 2000, 2500)")

	_gm.call("start_local_coop_run", true)
	await _wait_frames(4)
	_assert(_gm.get("play_mode") == _gm.GamePlayMode.COOP and CoopSessionConfig.is_coop, "2P Co-op mission starts cleanly")
	_gm.call("add_coin", 400, Vector3.ZERO)
	await _wait_frames(3)
	_assert(_gm.get("_coop_coin_goal_triggered") and _gm.get("_level_gen").active_boss != null, "Co-op 400 coin goal spawns LaserMechaBoss")
	_gm.call("win")
	await _wait_frames(2)
	_assert(menus.get("_end_panel").visible and menus.get("_end_title_lbl").text == "2P CO-OP VICTORY!", "End screen displays Co-op victory cleanly")

	# Restore user's original config state
	if had_cfg:
		var fw := FileAccess.open(abs_cfg, FileAccess.WRITE)
		fw.store_buffer(prev_cfg_bytes)
		fw.close()
	elif FileAccess.file_exists(abs_cfg):
		DirAccess.remove_absolute(abs_cfg)
	GraphicsSettings._loaded = false
	GraphicsSettings.load_settings()

	print("=== SUMMARY: %d failures ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
