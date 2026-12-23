extends Node

const SHOT_DIR := "/home/adnan/.t3/userdata/providers/antigravity/ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32/antigravity-acp/brain/8d290bcc-bc6b-4053-9329-9c212f3a0a2a/scratch/powerup_shots/"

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

func _wait_phys(n: int = 4) -> void:
	var tree := get_tree()
	for i in n:
		await tree.physics_frame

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
	UpgradeState.has_seen_intro = true
	UpgradeState.training_sandbox = true

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	_gm = main_ps.instantiate()
	add_child(_gm)
	await _wait_frames(8)

	_gm.start_endless_run(1)
	UpgradeState.training_sandbox = true # keep magnet_level == 0 for magnet test
	await _wait_frames(6)

	var p1 := _gm.get("_player1") as PlayerController
	var hud := _gm.get("_hud") as GameHudUI
	var lvl := _gm.get("_level_gen") as EndlessLevelGenerator
	var wr := _gm.get("_world_root") as Node3D

	# 1. Verify level generator spawned at least one PowerupPickup3D early
	var found_world_pu := 0
	for n in lvl.find_children("*", "Area3D", true, false):
		if n is PowerupPickup3D:
			found_world_pu += 1
	_assert(found_world_pu >= 1, "EndlessLevelGenerator spawned %d PowerupPickup3D nodes in initial world" % found_world_pu)

	# Freeze player movement cleanly & spawn all 5 3D powerups in frame for screenshot
	p1.set_external_cutscene_hold(false)
	var base_pos := p1.global_position
	var showcase: Array[PowerupPickup3D] = []
	for i in PowerupTypes.ALL_KINDS.size():
		var k: int = PowerupTypes.ALL_KINDS[i]
		var pu := PowerupPickup3D.new()
		pu.setup(Vector3(base_pos.x + 2.4 + float(i) * 1.65, base_pos.y + 0.55, 0.0), k, true, false)
		pu.game_manager = _gm
		wr.add_child(pu)
		showcase.append(pu)
	await _snap("01_world_pickups.png")
	for pu in showcase:
		if is_instance_valid(pu):
			pu.queue_free()
	await _wait_frames(2)

	# 2. Test OVERDRIVE at Stage 1 with 0 ammo
	_assert(p1.evolution_stage == 1 and p1.ammo == 0, "Starts Stage 1 with 0 ammo")
	_assert(not p1.can_shoot, "Cannot shoot before Overdrive at Stage 1")
	var pu_od := PowerupPickup3D.new()
	pu_od.setup(p1.global_position, PowerupTypes.Kind.OVERDRIVE, true, false)
	pu_od.game_manager = _gm
	wr.add_child(pu_od)
	await _wait_phys(5)
	_assert(p1.has_powerup(PowerupTypes.Kind.OVERDRIVE), "Collected OVERDRIVE powerup")
	_assert(p1.can_shoot, "Overdrive unlocks shooting even at Stage 1")
	_assert(p1._car_vis._sports_roof_gun.visible, "Stage 1 SportsCar deploys roof gun during Overdrive")
	_assert(hud._ammo_lbl.text == "OVERDRIVE INF", "HUD ammo pill shows OVERDRIVE INF (%s)" % hud._ammo_lbl.text)
	_assert(hud._powerup_slots.has(PowerupTypes.Kind.OVERDRIVE), "HUD created OVERDRIVE PowerupHudSlot")

	var bolts_before := 0
	for c in wr.get_children():
		if c is PlasmaBolt3D.PlayerBolt:
			bolts_before += 1
	p1._shoot_plasma()
	await _wait_frames(2)
	var bolts_after := 0
	for c in wr.get_children():
		if c is PlasmaBolt3D.PlayerBolt:
			bolts_after += 1
	_assert(bolts_after - bolts_before == 3, "Overdrive fires 3 plasma bolts per shot (%d spawned)" % (bolts_after - bolts_before))
	_assert(p1.ammo == 0, "Overdrive consumes 0 ammo")

	# 3. Test HYPER SURGE
	var base_run := p1.run_speed
	var base_dash_cd := p1.dash_cooldown_duration
	var base_air := p1.max_air_jumps
	p1.activate_powerup(PowerupTypes.Kind.HYPER, 10.0)
	await _wait_frames(2)
	_assert(is_equal_approx(p1.run_speed, base_run * 1.35), "HYPER boosts run_speed by 1.35x")
	_assert(is_equal_approx(p1.dash_cooldown_duration, base_dash_cd * 0.50), "HYPER halves dash cooldown")
	_assert(p1.max_air_jumps == base_air + 1, "HYPER grants +1 bonus air jump")

	# 4. Test AEGIS MATRIX invulnerability + contact ramming
	p1.has_energy_shield = true
	p1._apply_stage_setup(3, false)
	p1._sync_shield_visual()
	p1.activate_powerup(PowerupTypes.Kind.AEGIS, 8.0)
	p1.take_damage()
	_assert(p1.has_energy_shield and p1.evolution_stage == 3, "AEGIS blocks take_damage() completely")
	var enemy := StandardEnemies.GoombaEnemy.new()
	enemy.setup(p1.global_position + Vector3(0.45, 0.0, 0.0), 1)
	enemy.game_manager = _gm
	enemy.player_provider = Callable(_gm, "_get_nearest_player")
	wr.add_child(enemy)
	await _wait_phys(6)
	_assert((not is_instance_valid(enemy)) or enemy._dead, "AEGIS contact sweep destroys nearby enemy")

	# 5. Test FLUX MAGNET wide pull (with magnet_level == 0)
	var far_coin := PickupsAndGoal.CoinPickup3D.new()
	far_coin.position = p1.global_position + Vector3(7.0, 0.5, 0.0)
	far_coin.game_manager = _gm
	far_coin.player_provider = Callable(_gm, "_get_nearest_player")
	wr.add_child(far_coin)
	var far_ammo := AmmoPickup3D.new()
	far_ammo.setup(p1.global_position + Vector3(-6.5, 0.5, 0.0), 5, true)
	far_ammo.player_provider = Callable(_gm, "_get_nearest_player")
	wr.add_child(far_ammo)
	p1.activate_powerup(PowerupTypes.Kind.MAGNET, 14.0)
	for _i in 35:
		await _wait_phys(1)
		if (not is_instance_valid(far_coin)) and (not is_instance_valid(far_ammo)):
			break
	_assert((not is_instance_valid(far_coin)) and (not is_instance_valid(far_ammo)), "FLUX MAGNET pulls distant Energy Cell and Ammo into player")

	# 6. Test 2X OVERCLOCK rewards
	p1.activate_powerup(PowerupTypes.Kind.OVERCLOCK, 15.0)
	var c_before := UpgradeState.unbanked_cells
	var s_before: int = _gm.score
	var oc_coin := PickupsAndGoal.CoinPickup3D.new()
	oc_coin.position = p1.global_position
	oc_coin.game_manager = _gm
	oc_coin.player_provider = Callable(_gm, "_get_nearest_player")
	wr.add_child(oc_coin)
	await _wait_phys(5)
	_assert(UpgradeState.unbanked_cells == c_before + 2, "OVERCLOCK doubles Energy Cells (+2 from 1-cell coin)")
	_assert(_gm.score >= s_before + 200, "OVERCLOCK doubles Coin score (+200)")
	var s2: int = _gm.score
	_gm.add_score(100, p1.global_position)
	_assert(_gm.score == s2 + 200, "OVERCLOCK doubles add_score(100) -> +200")

	# 7. Capture HUD screenshot with ALL 5 powerups active at staggered loader progress!
	p1.active_powerups[PowerupTypes.Kind.OVERDRIVE]["left"] = 10.0
	p1.active_powerups[PowerupTypes.Kind.HYPER]["left"] = 7.5
	p1.active_powerups[PowerupTypes.Kind.AEGIS]["left"] = 4.4
	p1.active_powerups[PowerupTypes.Kind.MAGNET]["left"] = 4.2
	p1.active_powerups[PowerupTypes.Kind.OVERCLOCK]["left"] = 2.1 # warning state!
	await _snap("02_all_5_hud_icons.png")

	# 8. Test Refresh & Pause Freeze
	p1.active_powerups[PowerupTypes.Kind.OVERDRIVE]["left"] = 3.2
	p1.activate_powerup(PowerupTypes.Kind.OVERDRIVE, 10.0)
	_assert(p1.get_powerup_remaining(PowerupTypes.Kind.OVERDRIVE) > 9.5, "Re-collecting powerup refreshes remaining duration")

	var od_before_pause := p1.get_powerup_remaining(PowerupTypes.Kind.OVERDRIVE)
	_gm.toggle_pause()
	_assert(_gm.state == _gm.RunState.PAUSED, "Game paused cleanly")
	await get_tree().create_timer(0.35, true).timeout
	var od_during_pause := p1.get_powerup_remaining(PowerupTypes.Kind.OVERDRIVE)
	_assert(is_equal_approx(od_before_pause, od_during_pause), "Powerup timer frozen during PAUSE (%.3f == %.3f)" % [od_before_pause, od_during_pause])
	_gm.toggle_pause()

	# 9. Test Expiration cleanup from HUD
	p1.active_powerups[PowerupTypes.Kind.OVERCLOCK]["left"] = 0.08
	await _wait_phys(12)
	await _wait_frames(3)
	_assert(not p1.has_powerup(PowerupTypes.Kind.OVERCLOCK), "Expired powerup cleared from PlayerController")
	_assert(not hud._powerup_slots.has(PowerupTypes.Kind.OVERCLOCK), "Expired powerup slot removed from HUD")

	# 8b. Test Enemy Powerup Drop helper (after expiry check so MAGNET cannot re-collect a random OVERCLOCK drop)
	var dropped_ok := PowerupPickup3D.try_drop(wr, p1.global_position + Vector3(3.0, 2.0, 0.0), 1.0, Callable(_gm, "_get_nearest_player"), _gm)
	_assert(dropped_ok, "PowerupPickup3D.try_drop spawns enemy drop pickup")

	# 10. Test Co-op HUD layout
	_gm.start_local_coop_run(true)
	await _wait_frames(5)
	p1 = _gm.get("_player1") as PlayerController
	p1.activate_powerup(PowerupTypes.Kind.AEGIS, 8.0)
	p1.activate_powerup(PowerupTypes.Kind.OVERDRIVE, 6.0)
	await _snap("03_coop_hud_layout.png")
	_assert(is_equal_approx(hud._powerup_tray.position.y, 202.0), "Co-op HUD shifts powerup tray below coop panel (y=%.1f)" % hud._powerup_tray.position.y)

	UpgradeState.training_sandbox = false
	print("SUMMARY: failures=%d" % _failures.size())
	for f in _failures:
		printerr(f)
	get_tree().quit(1 if _failures.size() > 0 else 0)
