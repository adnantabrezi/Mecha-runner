extends Node

const SCRATCH_DIR := "/home/adnan/.t3/userdata/providers/antigravity/dcf638f6acb03abd4359c18641bc024a0ed91d02f1574c2880def3b2a75689aa/antigravity-acp/brain/f6d19de9-cd05-4909-b226-271ccfe99e0f/scratch"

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

func _snap(file_name: String) -> void:
	await _wait_frames(3)
	var vp := get_viewport()
	if vp and vp.get_texture() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(SCRATCH_DIR)
		var img := vp.get_texture().get_image()
		if img != null and img.get_width() > 0:
			var err := img.save_png(SCRATCH_DIR + "/" + file_name)
			print("Saved screenshot %s (err=%d)" % [file_name, err])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var prev_intro := UpgradeState.has_seen_intro
	var prev_sandbox := UpgradeState.training_sandbox
	UpgradeState.has_seen_intro = true
	UpgradeState.training_sandbox = true

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var gm := main_ps.instantiate()
	add_child(gm)
	await _wait_frames(6)

	gm.start_endless_run(1)
	await _wait_frames(4)
	var lvl := gm.get("_level_gen") as EndlessLevelGenerator
	var p1 := gm.get("_player1") as PlayerController

	# 1. Verify ALL 20 patterns (0..19) across multiple entry heights (-3 .. +1)
	var entry_heights := [-3, -2, -1, 0, 1]
	var ground_heights_seen := {}
	var slope_count := 0
	var high_plat_count := 0
	for base_y in entry_heights:
		for pat in 20:
			var test_chunk := Node3D.new()
			lvl.add_child(test_chunk)
			lvl._current_top_y = base_y
			var built_len := lvl._build_pattern_chunk(test_chunk, 0, pat, 2, pat % 5, 0.5, 2)
			_assert(built_len >= 12 and built_len <= 30, "Pat %d at entry %d returned valid length (%d)" % [pat, base_y, built_len])
			_assert(lvl._current_top_y >= -3 and lvl._current_top_y <= 1, "Pat %d at entry %d ended within [-3, +1] (%d)" % [pat, base_y, lvl._current_top_y])
			_assert(lvl._chunk_pu_pos.y > -2.5, "Pat %d at entry %d produced valid powerup height (y=%.2f)" % [pat, base_y, lvl._chunk_pu_pos.y])
			for ch in test_chunk.get_children():
				if ch is StaticBody3D:
					if ch.name.begins_with("GroundSpan_"):
						var sb := ch as StaticBody3D
						var box := (sb.get_child(0) as CollisionShape3D).shape as BoxShape3D
						var top_surf := sb.position.y + box.size.y * 0.5
						ground_heights_seen[int(round(top_surf * 2.0))] = true
					elif ch.name.begins_with("SlopeUp_") or ch.name.begins_with("SlopeDown_"):
						slope_count += 1
					elif ch.name.begins_with("MechPlat_"):
						high_plat_count += 1
			test_chunk.queue_free()

	_assert(ground_heights_seen.size() >= 5, "Generated patterns cover all 5 distinct terrain surface elevations (%d seen)" % ground_heights_seen.size())
	_assert(slope_count >= 40, "Generated patterns include abundant sloped hills/valleys (%d slopes)" % slope_count)
	_assert(high_plat_count >= 50, "Generated patterns include multi-tier overhead MechPlatforms (%d)" % high_plat_count)

	# 2. Live Endless run vertical variety + height bridge right before Boss Arena
	lvl.configure_endless(2026, 0, 1)
	await _wait_frames(4)
	# Drive camera/player briefly over the opening hills & capture screenshot
	p1.global_position = Vector3(11.0, -1.0, 0.0)
	p1.reset_physics_interpolation()
	p1.touch_move_x = 1.0
	for _i in 35:
		await get_tree().physics_frame
	await _snap("05_dynamic_opening_hills.png")

	# Advance _next_x through ~25 procedural chunks and verify smooth variety + boss height bridge
	var run_top_ys := {}
	for _i in 22:
		lvl._spawn_next_chunk()
		run_top_ys[lvl._current_top_y] = true
	_assert(run_top_ys.size() >= 3, "Natural endless sequence shifts across >=3 macro ground heights (got %s)" % str(run_top_ys.keys()))

	# Force a non-baseline height (+1) and verify _ensure_entry_height(-2) bridges cleanly before Boss Arena
	lvl._current_top_y = 1
	lvl.spawn_boss_arena_now(1)
	_assert(lvl._current_top_y == -2, "Boss arena seamlessly bridges terrain back to -2 (%d)" % lvl._current_top_y)

	# Move player onto an elevated dynamic hill/catwalk chunk for visual check
	p1.global_position = Vector3(28.0, 1.5, 0.0)
	p1.reset_physics_interpolation()
	await _snap("06_dynamic_multitier_vista.png")

	UpgradeState.has_seen_intro = prev_intro
	UpgradeState.training_sandbox = prev_sandbox
	print("=== DYNAMIC LEVEL VERIFY SUMMARY: %d failures ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
