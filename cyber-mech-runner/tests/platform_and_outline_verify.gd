extends Node

var _failures: Array[String] = []
var _gm: Node = null
var _snap_dir: String = ""

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _step_frames(n: int = 4) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.process_frame

func _snap(name: String) -> void:
	if _snap_dir == "":
		return
	await _step_frames(6)
	var img := get_viewport().get_texture().get_image()
	if img:
		var err := img.save_png("%s/%s" % [_snap_dir, name])
		_assert(err == OK, "Saved screenshot %s" % name)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snap="):
			_snap_dir = a.substr(7)
			DirAccess.make_dir_recursive_absolute(_snap_dir)

	UpgradeState.has_seen_intro = true
	UpgradeState.training_sandbox = true

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	_gm = main_ps.instantiate()
	add_child(_gm)
	await _step_frames(6)

	_gm.start_endless_run(5)
	await _step_frames(6)

	var p1 := _gm.get("_player1") as PlayerController
	var hud := _gm.get("_hud") as GameHudUI
	var lvl := _gm.get("_level_gen") as EndlessLevelGenerator
	var cam := _gm.get("_camera") as PlatformerCamera3D

	# 1. Verify Double-Deck Skyrails (Pattern 9) & Hover-Bridge (Pattern 5) platform sizes
	lvl.set_process(false)
	for child in lvl.get_children():
		child.queue_free()
	await _step_frames(2)
	var chunk9 := Node3D.new()
	chunk9.name = "Verify_Pat9"
	lvl.add_child(chunk9)
	var len9: int = lvl.call("_build_pattern_chunk", chunk9, 120, 9, 5, TerrainVisual3D.TerrainBiome.TITAN_CITADEL, 0.5)
	_assert(len9 >= 24, "Pattern 9 Double-Deck Skyrails length=%d (>= 24)" % len9)
	var plats9: Array[StageElements3D.MovingPlatform3D] = []
	for c in chunk9.get_children():
		if c is StageElements3D.MovingPlatform3D:
			plats9.append(c as StageElements3D.MovingPlatform3D)
	_assert(plats9.size() == 2, "Pattern 9 spawned 2 MovingPlatform3D nodes")
	for mp in plats9:
		_assert(mp.width >= 4.2, "Pattern 9 MovingPlatform3D width=%.1f (>= 4.2)" % mp.width)

	var chunk5 := Node3D.new()
	lvl.add_child(chunk5)
	var len5: int = lvl.call("_build_pattern_chunk", chunk5, 200, 5, 5, TerrainVisual3D.TerrainBiome.TITAN_CITADEL, 0.5)
	_assert(len5 >= 22, "Pattern 5 Hover-Bridge length=%d (>= 22)" % len5)
	for c in chunk5.get_children():
		if c is StageElements3D.MovingPlatform3D:
			_assert((c as StageElements3D.MovingPlatform3D).width >= 4.4, "Pattern 5 MovingPlatform3D width=%.1f (>= 4.4)" % (c as StageElements3D.MovingPlatform3D).width)

	# 2. Verify NO rotating 3D aura circles exist on PlayerController
	_assert(p1.find_child("PowerupAuras", true, false) == null, "PlayerController has zero PowerupAuras rotating circle nodes")

	# 3. Verify Powerup Outlines for single & multiple powerups + shield
	p1.set_external_cutscene_hold(true)
	p1._apply_stage_setup(6, false)
	p1.has_energy_shield = false
	p1.clear_powerups()
	await _step_frames(3)
	_assert(not p1.is_outline_visible(), "Outline inactive when no shield and no powerup")
	_assert(not hud._shield_outline_active, "HUD outline pass disabled when inactive")

	# Overdrive outline (Orange)
	p1.activate_powerup(PowerupTypes.Kind.OVERDRIVE, 10.0)
	await _step_frames(4)
	var spec_od := p1.get_outline_spec()
	_assert(p1.is_outline_visible() and hud._shield_outline_active, "Overdrive activates silhouette outline pass")
	_assert(int(hud._shield_mat.get_shader_parameter("color_count")) == 1, "Single powerup sets shader color_count=1")
	_assert((spec_od["colors"][0] as Color).r > 0.9 and (spec_od["colors"][0] as Color).g < 0.6, "Overdrive outline color is orange")

	# Place Overlord Mech on Pattern 9 upper moving platform for screenshot comparison
	var mh := plats9[1]
	p1.global_position = mh.global_position + Vector3(0.0, 1.0, 0.0)
	p1.reset_physics_interpolation()
	cam.snap_to_pose(131.5, 1.4, 6.6)
	cam.zoom_to_focus(Vector3(131.5, 1.2, 0.0), 6.6, 8.0)
	await _snap("01_bigger_platform_and_overdrive_outline.png")

	# Dual Aegis + Hyper outline
	p1.clear_powerups()
	p1.activate_powerup(PowerupTypes.Kind.AEGIS, 8.0)
	p1.activate_powerup(PowerupTypes.Kind.HYPER, 10.0)
	await _step_frames(4)
	_assert(int(hud._shield_mat.get_shader_parameter("color_count")) == 2, "Two powerups set shader color_count=2")
	await _snap("02_aegis_hyper_dual_outline.png")

	# Triple Overdrive + Hyper + Shield outline
	p1.has_energy_shield = true
	p1._sync_shield_visual()
	p1.activate_powerup(PowerupTypes.Kind.OVERDRIVE, 10.0)
	await _step_frames(4)
	_assert(int(hud._shield_mat.get_shader_parameter("color_count")) == 3, "Three buffs set shader color_count=3")
	await _snap("03_triple_outline.png")

	# Shield only restored cleanly after clearing powerups
	p1.clear_powerups()
	await _step_frames(4)
	_assert(p1.is_outline_visible() and hud._shield_outline_active, "Shield outline stays active after powerups clear")
	_assert(int(hud._shield_mat.get_shader_parameter("color_count")) == 1, "Shield-only sets color_count=1")

	# 4. Verify Co-op P2 uses VIS_P2_OUTLINE pass cleanly
	_gm.start_local_coop_run(true)
	await _step_frames(5)
	var p2 := (_gm.get("_coop_mgr") as CoopManager).player2
	p2.has_energy_shield = false
	p2.clear_powerups()
	await _step_frames(3)
	_assert(not hud._p2_outline_active, "Co-op P2 outline inactive when no shield/powerup")
	p2.activate_powerup(PowerupTypes.Kind.HYPER, 10.0)
	await _step_frames(4)
	_assert(p2.is_outline_visible() and hud._p2_outline_active, "Co-op P2 activates P2 silhouette outline pass")

	UpgradeState.training_sandbox = false
	print("=== PLATFORM & OUTLINE VERIFY SUMMARY: failures=%d ===" % _failures.size())
	for f in _failures:
		printerr(f)
	get_tree().quit(1 if _failures.size() > 0 else 0)
