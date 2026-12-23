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

func _step_sec(sec: float) -> void:
	var frames := int(ceil(sec * 50.0))
	var tree := get_tree()
	for _i in frames:
		await tree.physics_frame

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
	await _step_sec(0.12)

	for sec in [1, 2, 3, 4, 5]:
		await _verify_boss_sector(sec)

	await _verify_coop_arena_corral()

	UpgradeState.training_sandbox = false
	print("=== BOSS ARENA VERIFY SUMMARY: failures=%d ===" % _failures.size())
	for f in _failures:
		printerr(f)
	get_tree().quit(1 if _failures.size() > 0 else 0)

func _verify_boss_sector(sec: int) -> void:
	_gm.start_endless_run(mini(sec, 5))
	await _step_sec(0.10)
	var lvl := _gm.get("_level_gen") as EndlessLevelGenerator
	var p1 := _gm.get("_player1") as PlayerController
	var cam := _gm.get("_camera") as PlatformerCamera3D
	var wr := _gm.get("_world_root") as Node3D

	if sec <= 4:
		lvl.spawn_boss_arena_now(sec)
	else:
		lvl.call("_spawn_mega_warden_arena", 5)
	await _step_sec(0.10)

	var boss: Node = lvl.active_boss
	_assert(is_instance_valid(boss), "Sector %d spawned active_boss" % sec)
	if not is_instance_valid(boss):
		return

	var a_min := float(boss.get("_arena_min_x"))
	var a_max := float(boss.get("_arena_max_x"))
	var width := a_max - a_min
	_assert(width >= 44.0, "Sector %d open arena width=%.1f (>= 44.0)" % [sec, width])

	var chunk: Node = boss.get_parent()
	var low_plat_count := 0
	var jump_pads := 0
	var boost_rings := 0
	for n in chunk.get_children():
		if n is StaticBody3D and n.name.begins_with("MechPlat_") and n.position.y < 3.0:
			low_plat_count += 1
		elif n is StageElements3D.JumpPad3D:
			if n.global_position.x >= a_min and n.global_position.x <= a_max:
				jump_pads += 1
		elif n is NewStageMechanics.BoostRing3D:
			if n.global_position.x >= a_min and n.global_position.x <= a_max:
				boost_rings += 1

	_assert(low_plat_count == 0, "Sector %d has zero shot-blocking low MechPlats inside arena (%d)" % [sec, low_plat_count])
	_assert(jump_pads >= 2, "Sector %d has wing JumpPads (%d)" % [sec, jump_pads])
	if sec >= 2:
		_assert(boost_rings >= 2, "Sector %d has aerial BoostRings (%d)" % [sec, boost_rings])

	# Give P1 stage 4 with low ammo & broken shield to verify recovery orb/ammo/powerup spawns
	p1._apply_stage_setup(4, false)
	p1.ammo = 2
	p1.has_energy_shield = false
	p1._sync_shield_visual()
	p1.global_position = Vector3(float(boss.get("_trigger_x")) + 1.5, -0.82, 0.0)
	p1.reset_physics_interpolation()

	# Wait for intro cutscene + active combat
	var intro_wait := 0.0
	while intro_wait < 5.0 and not _is_boss_in_combat(boss, sec):
		await _step_sec(0.1)
		intro_wait += 0.1
	_assert(_is_boss_in_combat(boss, sec), "Sector %d boss entered active combat (t=%.1fs)" % [sec, intro_wait])
	_assert(boss.get("_barriers").size() == 2, "Sector %d locked 2 arena barriers" % sec)
	_assert(bool(boss.get("is_hud_visible")), "Sector %d boss HUD bar visible" % sec)

	# Keep P1 invincible during autonomous AI observation and let arena spawns + enemy orbs trigger
	p1._invuln_timer = 15.0
	var saw_powerup := false
	var saw_shield_orb := false
	var saw_cell_orb := false
	var saw_ammo := false
	var saw_enemy_orb := false

	for _step in 65:
		p1._invuln_timer = 15.0
		p1.global_position = Vector3(clampf(p1.global_position.x, a_min + 2.5, a_max - 2.5), p1.global_position.y, 0.0)
		for n in chunk.get_children():
			if n is PowerupPickup3D and n.global_position.x >= a_min and n.global_position.x <= a_max:
				saw_powerup = true
			elif n is BossArenaSupplyDirector.BossShieldOrb3D and n.global_position.x >= a_min and n.global_position.x <= a_max:
				saw_shield_orb = true
			elif n is PickupsAndGoal.CoinPickup3D and n.global_position.x >= a_min and n.global_position.x <= a_max:
				saw_cell_orb = true
			elif n is AmmoPickup3D and n.global_position.x >= a_min and n.global_position.x <= a_max:
				saw_ammo = true
		for n in wr.get_children():
			if n is PlasmaBolt3D.EnemyOrb:
				saw_enemy_orb = true
		await _step_sec(0.1)
		if saw_powerup and saw_shield_orb and saw_cell_orb and saw_ammo and saw_enemy_orb:
			break

	_assert(cam.is_boss_camera_active and cam.get_current_view_half_height() >= 7.5, "Sector %d boss camera expanded (hh=%.2f)" % [sec, cam.get_current_view_half_height()])
	_assert(saw_powerup, "Sector %d spawned in-arena timed PowerupPickup3D" % sec)
	_assert(saw_shield_orb, "Sector %d spawned in-arena BossShieldOrb3D" % sec)
	_assert(saw_cell_orb, "Sector %d spawned in-arena Energy Cell orbs" % sec)
	_assert(saw_ammo, "Sector %d spawned in-arena AmmoPickup3D when low" % sec)
	_assert(saw_enemy_orb, "Sector %d boss fired EnemyOrb projectiles" % sec)
	if _snap_dir != "":
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png("%s/boss_s%d.png" % [_snap_dir, sec])

	# Verify shield orb restores shield on collection
	var orb_test := BossArenaSupplyDirector.BossShieldOrb3D.new()
	orb_test.setup(p1.global_position, 10.0)
	orb_test.game_manager = _gm
	chunk.add_child(orb_test)
	await _step_sec(0.1)
	_assert(p1.has_energy_shield, "BossShieldOrb3D restored player energy shield")

	# Verify Upgrade Core spawns when downgraded to Stage 1
	if sec != 4:
		p1._apply_stage_setup(1, false)
		p1.ammo = 0
		var saw_core := false
		for _step in 30:
			p1._invuln_timer = 15.0
			for n in chunk.get_children():
				if n is PickupsAndGoal.MushroomPowerup3D and n.global_position.x >= a_min and n.global_position.x <= a_max:
					saw_core = true
					break
			if saw_core:
				break
			await _step_sec(0.1)
		_assert(saw_core, "Sector %d spawned Reactor Core recovery orb at Stage 1" % sec)

	# Verify defeat & barrier cleanup
	for _i in 30:
		if not is_instance_valid(boss) or _is_boss_defeated(boss, sec):
			break
		boss.set("_invuln_timer", 0.0)
		if boss.has_method("on_plasma_hit"):
			boss.call("on_plasma_hit", 50)
		else:
			boss.call("_take_hit", 50, false)
	await _step_sec(0.1)
	_assert((not is_instance_valid(boss)) or _is_boss_defeated(boss, sec), "Sector %d boss defeated cleanly" % sec)
	var barriers_left := 0
	for n in chunk.get_children():
		if n is StaticBody3D and n.name.contains("Barrier"):
			barriers_left += 1
	_assert(barriers_left == 0, "Sector %d freed arena barriers on defeat (left=%d)" % [sec, barriers_left])
	_assert(not cam.get("_has_arena_bounds"), "Sector %d cleared camera arena bounds on defeat" % sec)

func _is_boss_in_combat(boss: Node, sec: int) -> bool:
	var st := int(boss.get("_state"))
	if sec == 5:
		return st >= 2 and st != 6
	if sec == 1:
		return st >= 2 and st != 8
	if sec == 2:
		return st >= 2 and st != 8
	if sec == 3:
		return st >= 2 and st != 10
	return st >= 2 and st != 9

func _is_boss_defeated(boss: Node, sec: int) -> bool:
	var st := int(boss.get("_state"))
	match sec:
		1: return st == 8
		2: return st == 8
		3: return st == 10
		4: return st == 9
		_: return st == 6

func _verify_coop_arena_corral() -> void:
	_gm.start_local_coop_run(true)
	await _step_sec(0.12)
	var lvl := _gm.get("_level_gen") as EndlessLevelGenerator
	var p1 := _gm.get("_player1") as PlayerController
	var p2 := (_gm.get("_coop_mgr") as CoopManager).player2
	lvl.spawn_boss_arena_now(1)
	await _step_sec(0.1)
	var boss := lvl.active_boss
	var a_min := float(boss.get("_arena_min_x"))
	p2.global_position = Vector3(a_min - 4.0, -0.82, 0.0)
	p2.reset_physics_interpolation()
	p1.global_position = Vector3(float(boss.get("_trigger_x")) + 1.5, -0.82, 0.0)
	p1.reset_physics_interpolation()
	await _step_sec(0.15)
	_assert(p2.global_position.x >= a_min + 1.8, "Co-op P2 corralled inside arena barriers (x=%.1f >= %.1f)" % [p2.global_position.x, a_min + 1.8])
