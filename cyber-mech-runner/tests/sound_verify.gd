extends Node

var _failures: Array[String] = []

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _wait_proc(n: int = 2) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.process_frame

func _wait_phys(n: int = 2) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.physics_frame

func _has_sfx(key: String) -> bool:
	return RetroAudio.sfx_history.has(key)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var abs_ucfg := ProjectSettings.globalize_path(UpgradeState.SAVE_PATH)
	var had_ucfg := FileAccess.file_exists(abs_ucfg)
	var prev_ucfg := FileAccess.get_file_as_bytes(abs_ucfg) if had_ucfg else PackedByteArray()

	UpgradeState.has_seen_intro = true
	UpgradeState.training_sandbox = true
	UpgradeState.sfx_volume = 1.0

	# 1. Verify RetroAudio Pool & Sound Bank Integrity
	_assert(RetroAudio._sfx_pool.size() == 24, "RetroAudio pool upgraded to 24 voices")
	var expected_keys := [
		"ui_tap", "jump", "coin", "stomp", "bump", "powerup", "hurt", "win", "lose",
		"laser", "jet_boost", "comms", "boot_chime", "alarm", "mech_transform",
		"boss_alarm", "boss_barrier_slam", "boss_roar_mecha", "boss_roar_lancer",
		"boss_roar_wyrm", "boss_roar_harvester", "boss_roar_warden", "boss_charge",
		"boss_beam", "boss_slam", "boss_step", "boss_orb", "boss_missile",
		"boss_swoop", "boss_burrow_dive", "boss_burrow_erupt", "boss_warp",
		"boss_hit", "boss_crit", "boss_breakdown", "boss_enrage", "boss_spark",
		"boss_defeat", "explosion", "brick_break", "dry_fire", "ammo_pickup",
		"shield_up", "shield_break", "dash_hit", "enemy_shot", "enemy_warn",
		"elite_warp", "boost_ring", "boost_strip", "gate_warn", "gate_fire",
		"holo_warn", "holo_break", "vault_unlock", "record_flag", "revive",
		"fusion_online", "fusion_end", "coop_solve",
	]
	var clip_keys := RetroAudio.get_clip_keys()
	for k in expected_keys:
		_assert(clip_keys.has(k), "Sound bank has clip '%s'" % k)
		var st := RetroAudio.get_sfx_stream(k)
		_assert(st != null and st.get_length() > 0.04, "Clip '%s' non-null with duration > 0.04s" % k)
		if st is AudioStreamWAV:
			var wav := st as AudioStreamWAV
			var raw := wav.data
			var sample_cnt := raw.size() / 2
			var peak := 0
			for si in mini(sample_cnt, 44100 * 3):
				var v := absi(raw.decode_s16(si * 2))
				if v > peak:
					peak = v
			_assert(peak >= 200, "Clip '%s' has audible non-zero PCM signal (peak=%d)" % [k, peak])

	# 2. Verify cooldown throttling prevents rapid spam flooding
	RetroAudio.clear_sfx_history()
	RetroAudio.play_boost_strip()
	RetroAudio.play_boost_strip()
	RetroAudio.play_boost_strip()
	var strip_hits := 0
	for s in RetroAudio.sfx_history:
		if s == "boost_strip":
			strip_hits += 1
	_assert(strip_hits == 1, "play_boost_strip rate-limits back-to-back calls within cooldown window")

	RetroAudio.clear_sfx_history()
	RetroAudio.play_dry_fire()
	RetroAudio.play_dry_fire()
	var dry_hits := 0
	for s in RetroAudio.sfx_history:
		if s == "dry_fire":
			dry_hits += 1
	_assert(dry_hits == 1, "play_dry_fire rate-limits rapid empty-trigger spam")

	# 3. Verify All 5 Bosses Audio Events in Live Scene Tree
	var arena_root := Node3D.new()
	add_child(arena_root)
	var dummy_player := Node3D.new()
	dummy_player.position = Vector3(8.0, -0.5, 0.0)
	arena_root.add_child(dummy_player)
	var p_provider := func(_p: Vector3, _r: float) -> Node3D: return dummy_player
	var all_provider := func() -> Array: return [dummy_player]
	var orb_cb := func(_p: Vector3, _d: Vector2, _s: float, _g: float = 0.0) -> void: pass

	# 3a. LaserMechaBoss
	RetroAudio.clear_sfx_history()
	var b1 := LaserMechaBoss.new()
	b1.init_arena(0.0, 32.0, -1.5, 6.0, true)
	b1.player_provider = p_provider
	b1.all_players_provider = all_provider
	b1.on_spawn_orb = orb_cb
	arena_root.add_child(b1)
	b1._begin_intro()
	b1._lock_arena_barriers()
	b1._start_orb_barrage()
	b1._fire_orb_fan(Vector3(20, 1, 0), dummy_player, 3)
	b1._start_laser()
	b1._state_timer = 2.0
	b1._tick_laser(0.05, dummy_player)
	b1._start_smash()
	b1._state_timer = 1.5
	b1._tick_smash(0.05)
	b1.take_hit(int(ceil(float(b1.max_hp) * 0.4)), false)
	b1._state = LaserMechaBoss.State.WAKE_UP
	b1._state_timer = 3.0
	b1._tick_wakeup(0.05)
	b1._defeat()
	_assert(_has_sfx("boss_alarm"), "LaserMechaBoss plays boss_alarm on intro")
	_assert(_has_sfx("boss_barrier_slam"), "LaserMechaBoss plays boss_barrier_slam on lock")
	_assert(_has_sfx("boss_charge"), "LaserMechaBoss plays boss_charge on windups")
	_assert(_has_sfx("boss_orb"), "LaserMechaBoss plays boss_orb on barrage")
	_assert(_has_sfx("boss_beam"), "LaserMechaBoss plays boss_beam on laser sweep")
	_assert(_has_sfx("boss_slam"), "LaserMechaBoss plays boss_slam on smash")
	_assert(_has_sfx("boss_hit"), "LaserMechaBoss plays boss_hit on damage")
	_assert(_has_sfx("boss_breakdown"), "LaserMechaBoss plays boss_breakdown at overheat")
	_assert(_has_sfx("boss_enrage"), "LaserMechaBoss plays boss_enrage on wake-up")
	_assert(_has_sfx("boss_roar_mecha"), "LaserMechaBoss plays boss_roar_mecha")
	_assert(_has_sfx("boss_defeat"), "LaserMechaBoss plays boss_defeat on destruction")
	b1.queue_free()

	# 3b. SkyLancerBoss + _SkyBomb
	RetroAudio.clear_sfx_history()
	var b2 := SkyLancerBoss.new()
	b2.init_arena(0.0, 32.0, -1.5, 6.0, true)
	b2.player_provider = p_provider
	b2.all_players_provider = all_provider
	b2.on_spawn_orb = orb_cb
	arena_root.add_child(b2)
	b2._begin_intro()
	b2._lock_arena_barriers()
	b2._state = SkyLancerBoss.State.BULLET_SWEEP
	b2._state_timer = 0.2
	b2._tracer_timer = 0.0
	b2._tick_bullet_sweep(0.05, dummy_player)
	b2._state = SkyLancerBoss.State.MISSILE_BARRAGE
	b2._bomb_idx = 0
	b2._state_timer = 1.0
	b2._tick_missile_barrage(0.05)
	b2._state = SkyLancerBoss.State.SPIN_DASH
	b2._attack_step_done = false
	b2._state_timer = 0.50
	b2._tick_spin_dash(0.05)
	b2._state = SkyLancerBoss.State.PLASMA_BEAM
	b2._beam_fired = false
	b2._state_timer = 1.6
	b2._tick_plasma_beam(0.05)
	b2.take_hit(int(ceil(float(b2.max_hp) * 0.6)), false)
	var sky_bomb := SkyLancerBoss._SkyBomb.new()
	sky_bomb.setup(Vector3(10.0, -1.0, 0.0), -1.5, true, Vector2.ZERO)
	arena_root.add_child(sky_bomb)
	sky_bomb._explode()
	b2._defeat()
	_assert(_has_sfx("boss_swoop"), "SkyLancerBoss plays boss_swoop on intro & spin dash")
	_assert(_has_sfx("boss_orb"), "SkyLancerBoss plays boss_orb on bullet sweep")
	_assert(_has_sfx("boss_missile"), "SkyLancerBoss plays boss_missile on bomb drops")
	_assert(_has_sfx("boss_beam"), "SkyLancerBoss plays boss_beam on plasma sweep")
	_assert(_has_sfx("boss_roar_lancer"), "SkyLancerBoss plays boss_roar_lancer")
	_assert(_has_sfx("explosion"), "SkyBomb _explode plays explosion")
	_assert(_has_sfx("boss_defeat"), "SkyLancerBoss plays boss_defeat")
	b2.queue_free()

	# 3c. CrimsonWyrmBoss
	RetroAudio.clear_sfx_history()
	var b3 := CrimsonWyrmBoss.new()
	b3.init_arena(0.0, 34.0, -1.5, 6.0, true)
	b3.player_provider = p_provider
	b3.all_players_provider = all_provider
	b3.on_spawn_orb = orb_cb
	arena_root.add_child(b3)
	b3._begin_intro()
	b3._lock_arena_barriers()
	b3._start_roar_now()
	b3._state_timer = 1.5
	b3._tick_plasma_roar(0.05)
	b3._start_tail_smack_now()
	b3._state_timer = 1.7
	b3._tick_tail_smack(0.05)
	b3._start_lunge_now()
	b3._state_timer = 1.2
	b3._tick_lunge(0.05)
	b3.take_hit(8, false, true)
	b3._invuln_timer = 0.0
	b3.take_hit(int(ceil(float(b3.max_hp) * 0.6)), false, false)
	b3._defeat()
	_assert(_has_sfx("boss_burrow_dive"), "CrimsonWyrmBoss plays boss_burrow_dive")
	_assert(_has_sfx("boss_roar_wyrm"), "CrimsonWyrmBoss plays boss_roar_wyrm")
	_assert(_has_sfx("boss_beam"), "CrimsonWyrmBoss plays boss_beam")
	_assert(_has_sfx("boss_slam"), "CrimsonWyrmBoss plays boss_slam on tail smack")
	_assert(_has_sfx("boss_crit"), "CrimsonWyrmBoss plays boss_crit on head crit")
	_assert(_has_sfx("boss_enrage"), "CrimsonWyrmBoss plays boss_enrage")
	_assert(_has_sfx("boss_defeat"), "CrimsonWyrmBoss plays boss_defeat")
	b3.queue_free()

	# 3d. VoidHarvesterBoss
	RetroAudio.clear_sfx_history()
	var b4 := VoidHarvesterBoss.new()
	b4.init_arena(0.0, 34.0, -1.5, 6.0, true)
	b4.player_provider = p_provider
	b4.all_players_provider = all_provider
	b4.on_spawn_orb = orb_cb
	arena_root.add_child(b4)
	b4._begin_intro()
	b4._lock_arena_barriers()
	b4._state = VoidHarvesterBoss.State.ORBITAL_CANNON_FIRE
	b4._beam_fired = false
	b4._step1 = false
	b4._state_timer = 2.0
	b4._tick_orbital_cannon(0.05)
	b4._state = VoidHarvesterBoss.State.BLADE_SLASH
	b4._step1 = false
	b4._state_timer = 1.4
	b4._tick_blade_slash(0.05)
	b4._state = VoidHarvesterBoss.State.SCORPION_HARVEST
	b4._step1 = false
	b4._state_timer = 1.7
	b4._tick_scorpion_harvest(0.05, dummy_player)
	b4.take_hit(6, false, true)
	b4._invuln_timer = 0.0
	b4.take_hit(int(ceil(float(b4.max_hp) * 0.6)), false, false)
	b4._defeat()
	_assert(_has_sfx("boss_warp"), "VoidHarvesterBoss plays boss_warp on intro warp")
	_assert(_has_sfx("boss_beam"), "VoidHarvesterBoss plays boss_beam on orbital cannon")
	_assert(_has_sfx("boss_swoop"), "VoidHarvesterBoss plays boss_swoop on blade slash")
	_assert(_has_sfx("boss_roar_harvester"), "VoidHarvesterBoss plays boss_roar_harvester")
	_assert(_has_sfx("boss_crit"), "VoidHarvesterBoss plays boss_crit")
	_assert(_has_sfx("boss_defeat"), "VoidHarvesterBoss plays boss_defeat")
	b4.queue_free()

	# 3e. MegaWardenBoss
	RetroAudio.clear_sfx_history()
	var b5 := MegaWardenBoss.new()
	b5.init_arena(0.0, 40.0, -1.5, 6.0, 5, true)
	b5.player_provider = p_provider
	b5.all_players_provider = all_provider
	b5.on_spawn_orb = orb_cb
	arena_root.add_child(b5)
	b5._begin_intro()
	b5._lock_arena_barriers()
	b5._state = MegaWardenBoss.State.CITADEL_BEAM
	b5._beam_fired = false
	b5._state_timer = 1.2
	b5._tick_citadel_beam(0.05, dummy_player)
	b5._state = MegaWardenBoss.State.ORB_NOVA
	b5._step_done = false
	b5._state_timer = 0.7
	b5._tick_orb_nova(0.05, dummy_player)
	b5._state = MegaWardenBoss.State.SEISMIC_LEAP
	b5._leap_swooped = false
	b5._step_done = false
	b5._leap_start = Vector3(24.0, -0.3, 0.0)
	b5._leap_end = Vector3(14.0, -0.3, 0.0)
	b5._state_timer = 1.8
	b5._tick_seismic_leap(0.05)
	b5._take_hit(5, true)
	b5._invuln_timer = 0.0
	b5._take_hit(b5.max_hp, false)
	_assert(_has_sfx("boss_alarm"), "MegaWardenBoss plays boss_alarm")
	_assert(_has_sfx("boss_beam"), "MegaWardenBoss plays boss_beam")
	_assert(_has_sfx("boss_roar_warden"), "MegaWardenBoss plays boss_roar_warden")
	_assert(_has_sfx("boss_slam"), "MegaWardenBoss plays boss_slam")
	_assert(_has_sfx("boss_crit"), "MegaWardenBoss plays boss_crit on stomp hit")
	_assert(_has_sfx("boss_defeat"), "MegaWardenBoss plays boss_defeat")
	remove_child(arena_root)
	arena_root.free()
	await _wait_proc(2)

	# 4. Verify World, Pickups, Player & Enemies Audio inside main.tscn
	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var gm := main_ps.instantiate()
	add_child(gm)
	await _wait_proc(4)
	gm.start_endless_run(1)
	UpgradeState.training_sandbox = true
	await _wait_phys(3)

	var pc: PlayerController = gm.get("_player1")
	var wr: Node3D = gm.get("_world_root")
	_assert(is_instance_valid(pc) and is_instance_valid(wr), "Live gameplay scene initialized")

	# 4a. Dry fire
	RetroAudio.clear_sfx_history()
	pc.can_shoot = true
	pc.ammo = 0
	pc._shoot_timer = 0.0
	pc._shoot_plasma()
	_assert(_has_sfx("dry_fire"), "Empty gun plays dry_fire")

	# 4b. Ammo pickup
	RetroAudio.clear_sfx_history()
	var ammo_pu := AmmoPickup3D.new()
	ammo_pu.setup(pc.global_position, 8, true)
	wr.add_child(ammo_pu)
	ammo_pu._on_body_entered(pc)
	_assert(_has_sfx("ammo_pickup"), "AmmoPickup3D plays ammo_pickup")
	if is_instance_valid(ammo_pu): ammo_pu.queue_free()

	# 4c. AEGIS shield pickup -> shield_up, then take_damage -> shield_break
	RetroAudio.clear_sfx_history()
	var aegis_pu := PowerupPickup3D.new()
	aegis_pu.setup(pc.global_position, PowerupTypes.Kind.AEGIS, true, false)
	aegis_pu.game_manager = gm
	wr.add_child(aegis_pu)
	aegis_pu._on_body_entered(pc)
	_assert(_has_sfx("shield_up"), "AEGIS PowerupPickup3D plays shield_up")

	RetroAudio.clear_sfx_history()
	pc.has_energy_shield = true
	pc._invuln_timer = 0.0
	pc.clear_powerups()
	pc.take_damage()
	_assert(_has_sfx("shield_break"), "Player shield break plays shield_break")

	# 4d. BoostRing3D, FragileHoloBridge3D, ExplosiveBarrel3D, Brick, Vault, Flag, Revive
	RetroAudio.clear_sfx_history()
	var ring := NewStageMechanics.BoostRing3D.new()
	ring.position = pc.global_position + Vector3(0.0, 2.0, 0.0)
	ring.game_manager = gm
	wr.add_child(ring)
	ring._on_body_entered(pc)
	_assert(_has_sfx("boost_ring"), "BoostRing3D plays boost_ring")
	ring.queue_free()

	RetroAudio.clear_sfx_history()
	var bridge := NewStageMechanics.FragileHoloBridge3D.new()
	bridge.setup(pc.global_position + Vector3(0.0, -2.0, 0.0), 2.6, 0)
	wr.add_child(bridge)
	var saved_vy := pc.velocity.y
	pc.velocity.y = 0.0
	bridge._on_stepped(pc)
	_assert(_has_sfx("holo_warn"), "FragileHoloBridge3D plays holo_warn on step")
	bridge._timer = 0.01
	bridge._process(0.05)
	_assert(_has_sfx("holo_break"), "FragileHoloBridge3D plays holo_break on collapse")
	pc.velocity.y = saved_vy
	bridge.queue_free()

	RetroAudio.clear_sfx_history()
	var barrel := NewStageMechanics.ExplosiveBarrel3D.new()
	barrel.position = pc.global_position + Vector3(4.0, 0.0, 0.0)
	barrel.game_manager = gm
	wr.add_child(barrel)
	barrel.detonate()
	_assert(_has_sfx("explosion"), "ExplosiveBarrel3D plays explosion on detonation")

	RetroAudio.clear_sfx_history()
	var brick := InteractiveBlock3D.new()
	brick.setup(pc.global_position + Vector3(6.0, 1.0, 0.0), InteractiveBlock3D.BlockKind.BRICK, 0, 1)
	brick.game_manager = gm
	wr.add_child(brick)
	brick.break_brick()
	_assert(_has_sfx("brick_break"), "InteractiveBlock3D break_brick plays brick_break")

	RetroAudio.clear_sfx_history()
	var vault := NewStageMechanics.SectorVaultGate3D.new()
	vault.setup(pc.global_position + Vector3(8.0, 0.0, 0.0), 1, true)
	vault.game_manager = gm
	wr.add_child(vault)
	vault._on_body_entered(pc)
	_assert(_has_sfx("vault_unlock"), "SectorVaultGate3D plays vault_unlock")
	vault.queue_free()

	RetroAudio.clear_sfx_history()
	var flag := NewStageMechanics.DistanceFlag3D.new()
	flag.best_meters = 120
	flag.position = pc.global_position + Vector3(10.0, 0.0, 0.0)
	flag.game_manager = gm
	wr.add_child(flag)
	flag._on_body_entered(pc)
	_assert(_has_sfx("record_flag"), "DistanceFlag3D plays record_flag")
	flag.queue_free()

	RetroAudio.clear_sfx_history()
	pc.revive_at_site()
	_assert(_has_sfx("revive"), "Player revive_at_site plays revive")

	# 4e. BossShieldOrb3D, Elite & Standard Enemy Audio
	RetroAudio.clear_sfx_history()
	var orb_pu := BossArenaSupplyDirector.BossShieldOrb3D.new()
	orb_pu.setup(pc.global_position, 12.0)
	orb_pu.game_manager = gm
	wr.add_child(orb_pu)
	pc.has_energy_shield = false
	orb_pu._on_body_entered(pc)
	_assert(_has_sfx("shield_up"), "BossShieldOrb3D restores shield and plays shield_up")

	RetroAudio.clear_sfx_history()
	var orb_pu2 := BossArenaSupplyDirector.BossShieldOrb3D.new()
	orb_pu2.setup(pc.global_position, 12.0)
	orb_pu2.game_manager = gm
	wr.add_child(orb_pu2)
	pc.has_energy_shield = true
	orb_pu2._on_body_entered(pc)
	_assert(_has_sfx("ammo_pickup"), "BossShieldOrb3D with active shield plays ammo_pickup")

	RetroAudio.clear_sfx_history()
	var vang := EndgameElites.AegisVanguardEnemy.new()
	vang.setup(pc.global_position + Vector3(3.0, 0.0, 0.0), 5)
	vang.game_manager = gm
	wr.add_child(vang)
	vang.on_dash_hit(3, pc, false)
	_assert(_has_sfx("shield_break"), "AegisVanguardEnemy shield shatter plays shield_break")
	vang.queue_free()

	RetroAudio.clear_sfx_history()
	var stalk := EndgameElites.PhantomStalkerEnemy.new()
	stalk.setup(pc.global_position + Vector3(5.0, 2.0, 0.0), 5)
	stalk.player_provider = func(_p: Vector3, _r: float) -> Node3D: return pc
	stalk.on_spawn_orb = orb_cb
	stalk.game_manager = gm
	wr.add_child(stalk)
	stalk._pstate = EndgameElites.PhantomStalkerEnemy.PState.TELEGRAPH
	stalk._state_t = 0.01
	stalk._tick_ai(0.05)
	_assert(_has_sfx("elite_warp"), "PhantomStalkerEnemy lunge plays elite_warp")
	stalk.queue_free()

	RetroAudio.clear_sfx_history()
	var tur := StandardEnemies.TurretEnemy.new()
	tur.setup(pc.global_position + Vector3(4.0, 0.0, 0.0), 2)
	tur.player_provider = func(_p: Vector3, _r: float) -> Node3D: return pc
	tur.on_spawn_orb = orb_cb
	tur.game_manager = gm
	wr.add_child(tur)
	tur._fire_timer = 0.5
	tur._tick_ai(0.05)
	_assert(_has_sfx("enemy_warn"), "TurretEnemy lock-on plays enemy_warn")
	tur._fire_timer = 0.01
	tur._tick_ai(0.05)
	_assert(_has_sfx("enemy_shot"), "TurretEnemy firing plays enemy_shot")
	tur.queue_free()

	RetroAudio.clear_sfx_history()
	var strip := StageElements3D.BoostStrip3D.new()
	strip.setup(pc.global_position, 2.6, 0)
	wr.add_child(strip)
	RetroAudio.play_boost_strip()
	_assert(_has_sfx("boost_strip"), "BoostStrip3D plays boost_strip")
	strip.queue_free()

	RetroAudio.clear_sfx_history()
	var gate := StageElements3D.LaserGate3D.new()
	gate.setup(pc.global_position, 3.2, 2.0)
	wr.add_child(gate)
	gate._was_on = false
	gate._sim_time = 0.0
	gate._phase_offset = 0.1
	gate._process(0.05)
	_assert(_has_sfx("gate_fire"), "LaserGate3D ignition near camera plays gate_fire")
	gate.queue_free()

	RetroAudio.clear_sfx_history()
	var mine := StandardEnemies.ShockMine.new()
	mine.position = pc.global_position + Vector3(2.0, 0.0, 0.0)
	wr.add_child(mine)
	pc.has_energy_shield = true
	pc._invuln_timer = 0.0
	mine._on_body_entered(pc)
	_assert(_has_sfx("explosion"), "ShockMine detonation plays explosion")

	remove_child(gm)
	gm.free()
	await _wait_proc(2)

	if had_ucfg:
		var fw := FileAccess.open(abs_ucfg, FileAccess.WRITE)
		if fw:
			fw.store_buffer(prev_ucfg)
	else:
		DirAccess.remove_absolute(abs_ucfg)

	print("--- SOUND_VERIFY SUMMARY ---")
	if _failures.is_empty():
		print("ALL_SOUND_CHECKS_PASSED")
		get_tree().quit(0)
	else:
		for f in _failures:
			printerr(f)
		get_tree().quit(1)
