extends Node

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
	for _i in n:
		await tree.process_frame

func _wait_phys(n: int = 4) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.physics_frame

func _build_test_course(wr: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "RespawnTestCourse"
	wr.add_child(root)

	# Span A: 0..11 (edges -0.5 .. 11.5), Pit: 11.5..19.5, Span B: 20..26 (edges 19.5 .. 26.5)
	TerrainVisual3D.build_ground_span(root, 0, 11, -2, -7, 0, false, true)
	TerrainVisual3D.build_ground_span(root, 20, 26, -2, -7, 0, true, true)

	# Fragile holo-bridges over pit 26.5..36.5 -> Span C: 37..43
	for bx in [28.5, 31.5, 34.5]:
		var fb := NewStageMechanics.FragileHoloBridge3D.new()
		fb.setup(Vector3(bx, -1.5, 0.0), 2.5, 0)
		root.add_child(fb)
	TerrainVisual3D.build_ground_span(root, 37, 43, -2, -7, 0, true, false)

	# Dual-tier Span D: 45..55 (top -1.5) with MechPlat 47..53 (y=4.0, top=4.5)
	TerrainVisual3D.build_ground_span(root, 45, 55, -2, -7, 0, false, false)
	TerrainVisual3D.build_mech_platform(root, 47, 53, 4.0, 0)

	# Obstacles / hazards on Span E: 57..82 (top -1.5)
	TerrainVisual3D.build_ground_span(root, 57, 82, -2, -7, 0, false, false)
	TerrainVisual3D.build_pipe(root, 60.0, -1.5, 2, 0)
	var lg := StageElements3D.LaserGate3D.new()
	lg.setup(Vector3(64.0, 0.1, 0.0), 3.2, 0.0)
	root.add_child(lg)
	var jp := StageElements3D.JumpPad3D.new()
	jp.position = Vector3(68.0, -1.35, 0.0)
	root.add_child(jp)
	var brick := InteractiveBlock3D.new()
	brick.setup(Vector3(72.0, -1.0, 0.0), InteractiveBlock3D.BlockKind.BRICK, 0)
	root.add_child(brick)
	BossArenaPhysics.create_trap_barrier(root, 76.0, -1.5, 16.0)

	return root

func _die_and_revive(p1: PlayerController, pos: Vector3, wait_fall_frames: int = 20) -> void:
	UpgradeState.training_sandbox = true
	UpgradeState.training_vault_cells = 500
	UpgradeState.revives_used_this_run = 0
	p1.is_dead = false
	p1.is_downed = false
	p1.has_energy_shield = false
	p1._apply_stage_setup(1, false)
	p1.global_position = pos
	p1.reset_physics_interpolation()
	p1.velocity = Vector3.ZERO
	p1.die()
	await _wait_phys(wait_fall_frames)
	_gm.try_emergency_revive()
	await _wait_phys(1)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UpgradeState.has_seen_intro = true
	UpgradeState.training_sandbox = false

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	_gm = main_ps.instantiate()
	add_child(_gm)
	await _wait_frames(8)

	_gm.start_endless_run(1)
	await _wait_frames(4)
	var lvl := _gm.get("_level_gen") as EndlessLevelGenerator
	lvl.stop_generation()
	await _wait_frames(2)

	var wr := _gm.get("_world_root") as Node3D
	var p1 := _gm.get("_player1") as PlayerController
	_build_test_course(wr)
	await _wait_phys(4)

	# 1. Pit fall closer to left side (x=13.0 between Span A <=11.5 and Span B >=19.5)
	await _die_and_revive(p1, Vector3(13.0, -4.6, 0.0), 25)
	_assert(_gm.state == _gm.RunState.RUNNING and not p1.is_dead, "1. Revived cleanly from left-side pit fall")
	_assert(p1.global_position.x <= 11.2 and p1.global_position.x >= 0.0, "1. Spawned on nearest left Span A (x=%.2f)" % p1.global_position.x)
	_assert(absf(p1.global_position.y - (-1.09)) < 0.2, "1. Spawned directly on ground surface y=%.2f" % p1.global_position.y)
	await _wait_phys(18)
	_assert(p1.is_on_floor() and not p1.is_dead and p1.global_position.y > -1.3, "1. Remained solidly grounded on Span A after settle (y=%.2f)" % p1.global_position.y)

	# 2. Pit fall closer to right side (x=18.2 between Span A <=11.5 and Span B >=19.5)
	await _die_and_revive(p1, Vector3(18.2, -4.6, 0.0), 25)
	_assert(p1.global_position.x >= 19.9 and p1.global_position.x <= 26.0, "2. Spawned on nearest right Span B (x=%.2f)" % p1.global_position.x)
	await _wait_phys(18)
	_assert(p1.is_on_floor() and not p1.is_dead, "2. Remained solidly grounded on Span B after settle")

	# 3. Pit with FragileHoloBridge3D (x=29.0 between Span B <=26.5 and Span C >=36.5)
	await _die_and_revive(p1, Vector3(29.0, -4.6, 0.0), 20)
	_assert(p1.global_position.x <= 26.2 and p1.global_position.x >= 19.9, "3. Skipped FragileHoloBridge and spawned on solid Span B (x=%.2f)" % p1.global_position.x)

	# 4a. Dual-tier: died on lower ground under MechPlat
	await _die_and_revive(p1, Vector3(50.0, -1.14, 0.0), 25)
	_assert(absf(p1.global_position.x - 50.0) < 0.5 and absf(p1.global_position.y - (-1.09)) < 0.25, "4a. Lower-ground death respawned on lower ground even after falling off-screen (pos=%s)" % str(p1.global_position))

	# 4b. Dual-tier: died on elevated MechPlat (y=4.86)
	await _die_and_revive(p1, Vector3(50.0, 4.86, 0.0), 25)
	_assert(absf(p1.global_position.x - 50.0) < 0.5 and p1.global_position.y > 4.4 and p1.global_position.y < 5.3, "4b. Skyway death respawned on elevated MechPlat (pos=%s)" % str(p1.global_position))

	# 5a. Pipe barrier avoidance at x=60.0
	await _die_and_revive(p1, Vector3(60.0, -1.14, 0.0), 10)
	_assert(absf(p1.global_position.x - 60.0) >= 1.1 and absf(p1.global_position.y - (-1.09)) < 0.25, "5a. Avoided pipe barrier at x=60 -> spawned at x=%.2f, y=%.2f" % [p1.global_position.x, p1.global_position.y])

	# 5b. LaserGate avoidance at x=64.0
	await _die_and_revive(p1, Vector3(64.0, -1.14, 0.0), 10)
	_assert(absf(p1.global_position.x - 64.0) >= 1.0 and absf(p1.global_position.y - (-1.09)) < 0.25, "5b. Avoided LaserGate at x=64 -> spawned at x=%.2f" % p1.global_position.x)

	# 5c. JumpPad avoidance at x=68.0
	await _die_and_revive(p1, Vector3(68.0, -1.14, 0.0), 10)
	_assert(absf(p1.global_position.x - 68.0) >= 1.0 and absf(p1.global_position.y - (-1.09)) < 0.25, "5c. Avoided JumpPad at x=68 -> spawned at x=%.2f" % p1.global_position.x)

	# 5d. Brick avoidance at x=72.0
	await _die_and_revive(p1, Vector3(72.0, -1.14, 0.0), 10)
	_assert(absf(p1.global_position.x - 72.0) >= 0.9 and absf(p1.global_position.y - (-1.09)) < 0.25, "5d. Avoided ground brick at x=72 -> spawned at x=%.2f" % p1.global_position.x)

	# 5e. ArenaTrapBarrier containment at x=76.0 (died at 75.5 -> must stay < 75.0)
	await _die_and_revive(p1, Vector3(75.5, -1.14, 0.0), 10)
	_assert(p1.global_position.x < 75.5 and absf(p1.global_position.y - (-1.09)) < 0.25, "5e. Stayed on ref side of ArenaTrapBarrier (x=%.2f < 76.0)" % p1.global_position.x)

	# 6. Co-op pit revive & partner rescue on nearest ground
	_gm.start_local_coop_run(true)
	await _wait_frames(4)
	var coop_lvl := _gm.get("_level_gen") as EndlessLevelGenerator
	coop_lvl.stop_generation()
	await _wait_frames(2)
	wr = _gm.get("_world_root") as Node3D
	_build_test_course(wr)
	await _wait_phys(4)

	p1 = _gm.get("_player1") as PlayerController
	var coop_mgr := _gm.get("_coop_mgr") as CoopManager
	var p2 := coop_mgr.player2
	# Alive P1 is jumping over the pit at x=16.0, P2 falls into pit at y=-4.6
	p1.global_position = Vector3(16.0, 2.0, 0.0)
	p1.reset_physics_interpolation()
	p2.global_position = Vector3(16.0, -4.6, 0.0)
	p2.reset_physics_interpolation()
	p2.die()
	await _wait_phys(2)
	_assert(p2.is_downed, "6a. P2 became downed after pit fall while P1 alive")
	_assert(p2.global_position.x <= 11.2 or p2.global_position.x >= 19.9, "6a. P2 rescued onto solid ground instead of mid-air over pit (x=%.2f)" % p2.global_position.x)

	# Both downed/dead near left cliff edge of Span B (x=20.0, pit to left 11.5..19.5) -> emergency revive
	UpgradeState.training_sandbox = true
	UpgradeState.training_vault_cells = 500
	UpgradeState.revives_used_this_run = 0
	p1.global_position = Vector3(20.0, -1.14, 0.0)
	p1.reset_physics_interpolation()
	p1.set_downed_state(true)
	p2.global_position = Vector3(18.5, -4.6, 0.0)
	p2.reset_physics_interpolation()
	p2.die()
	await _wait_phys(2)
	_assert(_gm.state == _gm.RunState.LOST, "6b. Game entered LOST when last co-op player died")
	_gm.try_emergency_revive()
	await _wait_phys(18)
	_assert(not p1.is_dead and not p1.is_downed and p1.is_on_floor() and p1.global_position.x >= 19.8, "6b. Co-op P1 revived on solid Span B (x=%.2f)" % p1.global_position.x)
	_assert(not p2.is_dead and not p2.is_downed and p2.is_on_floor() and p2.global_position.x >= 19.8, "6b. Co-op P2 revived on solid Span B instead of falling off left ledge (x=%.2f)" % p2.global_position.x)

	# 7. GiantCombiner pit fall recovery onto nearest ground
	coop_mgr.fusion_charge = CoopManager.MAX_FUSION_CHARGE
	coop_mgr.try_trigger_fusion()
	await _wait_phys(3)
	var comb := coop_mgr.active_combiner
	_assert(is_instance_valid(comb), "7. Giga-Fusion active")
	comb.global_position = Vector3(13.5, -4.3, 0.0)
	comb.reset_physics_interpolation()
	await _wait_phys(16)
	_assert(is_instance_valid(comb) and comb.global_position.x <= 11.2 and comb.is_on_floor(), "7. GiantCombiner recovered from pit onto nearest ground (x=%.2f, y=%.2f)" % [comb.global_position.x, comb.global_position.y])

	# 8. Real EndlessLevelGenerator: left runway fall-off + Stage 6 Overlord on Pattern 17 hillside
	_gm.start_endless_run(1)
	await _wait_frames(5)
	p1 = _gm.get("_player1") as PlayerController
	lvl = _gm.get("_level_gen") as EndlessLevelGenerator
	await _die_and_revive(p1, Vector3(-5.2, -4.6, 0.0), 15)
	await _wait_phys(15)
	_assert(p1.global_position.x >= -4.2 and p1.global_position.x <= 11.5 and p1.is_on_floor(), "8a. Left-of-start pit fall revived onto starting runway (x=%.2f)" % p1.global_position.x)

	# Spawn hillside slope terrace on clean course & test Stage 6 Overlord death on SlopeUp
	lvl.stop_generation()
	wr = _gm.get("_world_root") as Node3D
	TerrainVisual3D.build_ground_span(wr, 90, 93, -2, -7, 0, false, false)
	TerrainVisual3D.build_slope(wr, 94, -1, true, 0)
	TerrainVisual3D.build_ground_span(wr, 95, 95, -1, -7, 0, false, false)
	TerrainVisual3D.build_slope(wr, 96, 0, true, 0)
	TerrainVisual3D.build_ground_span(wr, 97, 103, 0, -7, 0, false, false)
	await _wait_phys(4)
	UpgradeState.training_sandbox = true
	UpgradeState.training_vault_cells = 500
	UpgradeState.revives_used_this_run = 0
	p1._apply_stage_setup(6, false)
	p1.has_energy_shield = false
	p1.global_position = Vector3(94.0, -0.1, 0.0)
	p1.reset_physics_interpolation()
	p1.die()
	await _wait_phys(15)
	_gm.try_emergency_revive()
	await _wait_phys(18)
	_assert(p1.evolution_stage == 6 and p1.is_on_floor() and not p1.is_dead, "8b. Stage 6 Overlord revived cleanly on hillside terrain (pos=%s)" % str(p1.global_position))

	# 9. Training Protocol Stage 7 Revive Sim modal callback path
	_gm.launch_training_protocol()
	await _wait_frames(5)
	var td = _gm.get("_training_dir")
	if is_instance_valid(td) and td.has_method("skip_cutscene"):
		td.call("skip_cutscene")
	await _wait_frames(2)
	p1 = _gm.get("_player1") as PlayerController
	p1.global_position = Vector3(196.0, -1.14, 0.0)
	p1.reset_physics_interpolation()
	await _wait_phys(4)
	p1.revive_at_site()
	await _wait_phys(12)
	_assert(absf(p1.global_position.x - 196.0) < 0.25 and p1.is_on_floor() and not p1.is_dead, "9. Training Revive Sim places player cleanly on ground at x=%.2f" % p1.global_position.x)

	UpgradeState.training_sandbox = false
	print("SUMMARY: failures=%d" % _failures.size())
	for f in _failures:
		printerr(f)
	get_tree().quit(1 if _failures.size() > 0 else 0)
