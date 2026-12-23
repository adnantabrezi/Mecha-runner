extends Node

var _failures: Array[String] = []

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _wait_phys(n: int = 2) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.physics_frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var prev_mag := UpgradeState._magnet_level
	var prev_sandbox := UpgradeState.training_sandbox
	UpgradeState.training_sandbox = true

	var root := Node3D.new()
	add_child(root)
	TerrainVisual3D.build_ground_span(root, -10, 120, -2, -7, 0, false, false)

	# 1. MushroomPowerup3D vs Block, TNT, and Robot NPC
	var blk := InteractiveBlock3D.new()
	blk.setup(Vector3(3.0, -1.0, 0.0), InteractiveBlock3D.BlockKind.BRICK, 0)
	root.add_child(blk)
	var mush_blk := PickupsAndGoal.MushroomPowerup3D.new()
	mush_blk.position = Vector3(1.2, -1.0, 0.0)
	mush_blk._dir = 1.0
	root.add_child(mush_blk)

	var tnt := NewStageMechanics.ExplosiveBarrel3D.new()
	tnt.position = Vector3(12.0, -0.98, 0.0)
	root.add_child(tnt)
	var mush_tnt := PickupsAndGoal.MushroomPowerup3D.new()
	mush_tnt.position = Vector3(10.2, -1.0, 0.0)
	mush_tnt._dir = 1.0
	root.add_child(mush_tnt)

	var enemy_tnt := StandardEnemies.GoombaEnemy.new()
	enemy_tnt.setup(Vector3(14.0, -0.8, 0.0), 1)
	enemy_tnt.dir = -1.0
	root.add_child(enemy_tnt)

	var dummy_bot := StandardEnemies.GoombaEnemy.new()
	dummy_bot.setup(Vector3(24.0, -0.8, 0.0), 1, true)
	root.add_child(dummy_bot)
	var mush_bot := PickupsAndGoal.MushroomPowerup3D.new()
	mush_bot.position = Vector3(22.2, -1.0, 0.0)
	mush_bot._dir = 1.0
	root.add_child(mush_bot)

	var blk_enemy := InteractiveBlock3D.new()
	blk_enemy.setup(Vector3(27.5, -1.0, 0.0), InteractiveBlock3D.BlockKind.BRICK, 0)
	root.add_child(blk_enemy)
	var enemy_blk := StandardEnemies.HeavyMechEnemy.new()
	enemy_blk.setup(Vector3(29.0, -0.8, 0.0), 1)
	enemy_blk.dir = -1.0
	root.add_child(enemy_blk)

	# Bumped QUESTION_MUSHROOM block spawn clearance
	var qm := InteractiveBlock3D.new()
	qm.setup(Vector3(33.0, 2.0, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, 0)
	var spawned_mush: Array = []
	qm.on_spawn_powerup = func(pos: Vector3):
		var m := PickupsAndGoal.MushroomPowerup3D.new()
		m.position = pos
		root.add_child(m)
		spawned_mush.append(m)
	root.add_child(qm)
	var dummy_p := PlayerController.new()
	dummy_p.position = Vector3(33.0, 1.0, 0.0)
	root.add_child(dummy_p)

	var dummy_top_bot := StandardEnemies.HeavyMechEnemy.new()
	dummy_top_bot.setup(Vector3(38.0, -0.8, 0.0), 1)
	dummy_top_bot.training_dummy = true
	root.add_child(dummy_top_bot)
	var mush_top_bot := PickupsAndGoal.MushroomPowerup3D.new()
	mush_top_bot.position = Vector3(38.0, 1.0, 0.0)
	mush_top_bot._dir = 1.0
	root.add_child(mush_top_bot)

	await _wait_phys(2)
	qm.hit_from_below(dummy_p)
	await _wait_phys(8)
	_assert(spawned_mush.size() == 1 and (spawned_mush[0] as Node3D).global_position.y > 2.5, "Spawned Mushroom stayed cleanly above bumped block (y=%.2f)" % ((spawned_mush[0] as Node3D).global_position.y if spawned_mush.size() == 1 else -99.0))
	await _wait_phys(52)

	_assert(dummy_p.run_speed >= 11.8, "Default player movement speed is turbo (run_speed=%.3f)" % dummy_p.run_speed)
	_assert(mush_blk._dir < 0.0 and mush_blk.global_position.x < 2.5, "Mushroom bounced off InteractiveBlock3D (x=%.2f, dir=%.0f)" % [mush_blk.global_position.x, mush_blk._dir])
	_assert(mush_tnt._dir < 0.0 and mush_tnt.global_position.x < 11.6, "Mushroom bounced off TNT ExplosiveBarrel3D (x=%.2f, dir=%.0f)" % [mush_tnt.global_position.x, mush_tnt._dir])
	_assert(enemy_tnt.dir > 0.0 and enemy_tnt.global_position.x > 12.4, "Robot NPC turned around at TNT instead of walking through (x=%.2f, dir=%.0f)" % [enemy_tnt.global_position.x, enemy_tnt.dir])
	_assert(mush_bot._dir < 0.0 and mush_bot.global_position.x < 23.6, "Mushroom bounced off Robot NPC (x=%.2f, dir=%.0f)" % [mush_bot.global_position.x, mush_bot._dir])
	_assert(enemy_blk.dir > 0.0 and enemy_blk.global_position.x > 27.8, "HeavyMechEnemy turned around at InteractiveBlock3D (x=%.2f, dir=%.0f)" % [enemy_blk.global_position.x, enemy_blk.dir])
	_assert((mush_top_bot.global_position - dummy_top_bot.global_position).length() > 0.6 and absf(mush_top_bot.global_position.x - dummy_top_bot.global_position.x) > 0.5, "Mushroom dropped onto Robot NPC hopped clear instead of sticking/clipping (x=%.2f, y=%.2f)" % [mush_top_bot.global_position.x, mush_top_bot.global_position.y])
	_assert(spawned_mush.size() == 1 and (spawned_mush[0] as Node3D).global_position.y < 0.5, "Spawned Mushroom rolled cleanly off block onto ground without getting trapped (y=%.2f)" % ((spawned_mush[0] as Node3D).global_position.y if spawned_mush.size() == 1 else -99.0))

	# 2. PowerupPickup3D & AmmoPickup3D drop settling above TNT, block edge, and broken brick
	var tnt2 := NewStageMechanics.ExplosiveBarrel3D.new()
	tnt2.position = Vector3(45.0, -0.98, 0.0)
	root.add_child(tnt2)

	var edge_blk := InteractiveBlock3D.new()
	edge_blk.setup(Vector3(50.0, 0.0, 0.0), InteractiveBlock3D.BlockKind.BRICK, 0)
	root.add_child(edge_blk)

	var break_blk := InteractiveBlock3D.new()
	break_blk.setup(Vector3(55.0, 2.0, 0.0), InteractiveBlock3D.BlockKind.BRICK, 0)
	var brick_drops: Array = []
	break_blk.on_spawn_timed_powerup = func(pos: Vector3, kind: int, pers: bool):
		var d := PowerupPickup3D.new()
		d.setup(pos, kind, pers, true)
		root.add_child(d)
		brick_drops.append(d)
	root.add_child(break_blk)
	await _wait_phys(2)

	var pu_over_tnt := PowerupPickup3D.new()
	pu_over_tnt.setup(Vector3(45.0, 1.5, 0.0), PowerupTypes.Kind.OVERDRIVE, false, true)
	root.add_child(pu_over_tnt)

	var ammo_over_tnt := AmmoPickup3D.new()
	ammo_over_tnt.setup(Vector3(45.0, 1.5, 0.0), 6, false)
	root.add_child(ammo_over_tnt)

	# Drop right near block edge (blk right face at 50.5, center ray at 50.65 misses blk, sphere radius 0.46 catches!)
	var pu_edge := PowerupPickup3D.new()
	pu_edge.setup(Vector3(50.65, 2.0, 0.0), PowerupTypes.Kind.HYPER, false, true)
	root.add_child(pu_edge)

	# Simulate break_brick dropping a timed powerup (should settle down to ground, NOT hover on vanished brick)
	break_blk.collision_layer = 0
	break_blk.on_spawn_timed_powerup.call(break_blk.global_position + Vector3(0.0, 0.35, 0.0), PowerupTypes.Kind.AEGIS, false)
	break_blk.queue_free()

	await _wait_phys(45)
	# TNT top is -0.455; pickup should settle cleanly above TNT top (-0.455)
	_assert(pu_over_tnt.global_position.y > -0.20, "Powerup drop settles cleanly above TNT (y=%.2f)" % pu_over_tnt.global_position.y)
	_assert(ammo_over_tnt.global_position.y > -0.35, "Ammo drop settles cleanly above TNT (y=%.2f)" % ammo_over_tnt.global_position.y)
	_assert(pu_edge.global_position.y > 0.65, "Powerup drop near block edge catches block top instead of clipping corner (y=%.2f)" % pu_edge.global_position.y)
	var bdrop: Node3D = brick_drops[0]
	_assert(bdrop.global_position.y < -0.3, "Powerup from broken brick settles down to ground instead of hovering on vanished brick (y=%.2f)" % bdrop.global_position.y)

	# 3. Magnet Pull blocked by Block wall, TNT, and living Robot NPC (and released when cleared!)
	var p_mag := PlayerController.new()
	p_mag.position = Vector3(68.0, -1.0, 0.0)
	root.add_child(p_mag)
	p_mag.activate_powerup(PowerupTypes.Kind.MAGNET, 20.0)

	# 3a. Block wall at x=71.0 (height -1..+1)
	for by in [-1.0, 0.0, 1.0]:
		var wb := InteractiveBlock3D.new()
		wb.setup(Vector3(71.0, by, 0.0), InteractiveBlock3D.BlockKind.BRICK, 0)
		root.add_child(wb)
	var prov := func(_pos: Vector3, _rng: float) -> Node3D: return p_mag
	var coin_blk := PickupsAndGoal.CoinPickup3D.new()
	coin_blk.position = Vector3(73.5, -0.8, 0.0)
	coin_blk.player_provider = prov
	root.add_child(coin_blk)
	var ammo_blk := AmmoPickup3D.new()
	ammo_blk.setup(Vector3(73.5, -0.2, 0.0), 5, true)
	ammo_blk.player_provider = prov
	root.add_child(ammo_blk)
	var pu_blk := PowerupPickup3D.new()
	pu_blk.setup(Vector3(73.5, 0.4, 0.0), PowerupTypes.Kind.OVERCLOCK, true, false)
	pu_blk.player_provider = prov
	root.add_child(pu_blk)
	var mush_mag_blk := PickupsAndGoal.MushroomPowerup3D.new()
	mush_mag_blk.position = Vector3(73.5, -1.0, 0.0)
	mush_mag_blk.player_provider = prov
	root.add_child(mush_mag_blk)
	var orb_blk := BossArenaSupplyDirector.BossShieldOrb3D.new()
	orb_blk.setup(Vector3(73.5, 0.0, 0.0), 20.0)
	orb_blk.player_provider = prov
	root.add_child(orb_blk)

	await _wait_phys(30)
	_assert(is_instance_valid(coin_blk) and coin_blk.global_position.x >= 71.70, "Magnet Coin blocked by block wall (x=%.2f)" % (coin_blk.global_position.x if is_instance_valid(coin_blk) else -1.0))
	_assert(is_instance_valid(ammo_blk) and ammo_blk.global_position.x >= 71.70, "Magnet Ammo blocked by block wall (x=%.2f)" % (ammo_blk.global_position.x if is_instance_valid(ammo_blk) else -1.0))
	_assert(is_instance_valid(pu_blk) and pu_blk.global_position.x >= 71.90, "Magnet Powerup blocked by block wall (x=%.2f)" % (pu_blk.global_position.x if is_instance_valid(pu_blk) else -1.0))
	_assert(is_instance_valid(mush_mag_blk) and mush_mag_blk.global_position.x >= 71.75, "Magnet Mushroom blocked by block wall (x=%.2f)" % (mush_mag_blk.global_position.x if is_instance_valid(mush_mag_blk) else -1.0))
	_assert(is_instance_valid(orb_blk) and orb_blk.global_position.x >= 71.85, "Magnet BossShieldOrb blocked by block wall (x=%.2f)" % (orb_blk.global_position.x if is_instance_valid(orb_blk) else -1.0))

	# 3b. TNT barrel + living Robot NPC blocking horizontal Hangar Magnet pull
	UpgradeState.training_sandbox = false
	UpgradeState._magnet_level = 3
	var p_mag2 := PlayerController.new()
	p_mag2.position = Vector3(88.0, -1.0, 0.0)
	root.add_child(p_mag2)
	var prov2 := func(_pos: Vector3, _rng: float) -> Node3D: return p_mag2

	var tnt_wall := NewStageMechanics.ExplosiveBarrel3D.new()
	tnt_wall.position = Vector3(90.0, -0.98, 0.0)
	root.add_child(tnt_wall)
	var coin_tnt := PickupsAndGoal.CoinPickup3D.new()
	coin_tnt.position = Vector3(92.0, -0.95, 0.0)
	coin_tnt.player_provider = prov2
	root.add_child(coin_tnt)

	var p_mag3 := PlayerController.new()
	p_mag3.position = Vector3(102.0, -1.0, 0.0)
	root.add_child(p_mag3)
	var prov3 := func(_pos: Vector3, _rng: float) -> Node3D: return p_mag3
	var bot_wall := StandardEnemies.HeavyMechEnemy.new()
	bot_wall.setup(Vector3(104.2, -0.8, 0.0), 1)
	bot_wall.training_dummy = true
	root.add_child(bot_wall)
	var coin_bot := PickupsAndGoal.CoinPickup3D.new()
	coin_bot.position = Vector3(106.0, -0.95, 0.0)
	coin_bot.player_provider = prov3
	root.add_child(coin_bot)

	await _wait_phys(30)
	_assert(is_instance_valid(coin_tnt) and coin_tnt.global_position.x >= 90.65 and coin_tnt.global_position.x <= 91.50, "Magnet Coin pulled up to TNT barrel and stayed blocked (x=%.2f)" % (coin_tnt.global_position.x if is_instance_valid(coin_tnt) else -1.0))
	_assert(is_instance_valid(coin_bot) and coin_bot.global_position.x >= 104.85 and coin_bot.global_position.x <= 105.65, "Magnet Coin pulled up to Robot NPC and stayed blocked (x=%.2f)" % (coin_bot.global_position.x if is_instance_valid(coin_bot) else -1.0))

	# Detonate TNT & defeat Robot NPC -> pickups immediately flow and get collected!
	tnt_wall.detonate()
	bot_wall.on_plasma_hit(99)
	await _wait_phys(35)
	_assert(not is_instance_valid(coin_tnt), "Magnet Coin collected cleanly once TNT detonates")
	_assert(not is_instance_valid(coin_bot), "Magnet Coin collected cleanly once Robot NPC is destroyed")

	UpgradeState._magnet_level = prev_mag
	UpgradeState.training_sandbox = prev_sandbox
	print("=== PICKUP COLLISION VERIFY SUMMARY: %d failures ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
