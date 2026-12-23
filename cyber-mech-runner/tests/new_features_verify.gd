extends Node

var _failures: Array[String] = []
var _gm: Node = null

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _wait_phys(n: int = 4) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.physics_frame

func _wait_frames(n: int = 4) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.process_frame

func _audit_snap(name: String) -> void:
	var out_dir := OS.get_environment("AUDIT_SNAP_DIR")
	if out_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _wait_frames(4)
	var tex := get_viewport().get_texture()
	if tex:
		var img := tex.get_image()
		if img:
			img.save_png(out_dir.path_join(name + ".png"))

func _key(kc: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	var abs_ucfg := ProjectSettings.globalize_path(UpgradeState.SAVE_PATH)
	var had_ucfg := FileAccess.file_exists(abs_ucfg)
	var prev_ucfg := FileAccess.get_file_as_bytes(abs_ucfg) if had_ucfg else PackedByteArray()

	var abs_icfg := ProjectSettings.globalize_path(InputBindingsConfig.SAVE_PATH)
	var had_icfg := FileAccess.file_exists(abs_icfg)
	var prev_icfg := FileAccess.get_file_as_bytes(abs_icfg) if had_icfg else PackedByteArray()

	if had_ucfg: DirAccess.remove_absolute(abs_ucfg)
	if had_icfg: DirAccess.remove_absolute(abs_icfg)

	UpgradeState.vault_cells = 0
	UpgradeState.highest_sector = 1
	UpgradeState.unlocked_weapons = ["plasma_pulse"]
	UpgradeState.equipped_weapon = WeaponModules.Kind.PLASMA_PULSE
	UpgradeState.unlocked_achievements.clear()
	UpgradeState.defeated_boss_ids.clear()
	UpgradeState.total_kills = 0
	UpgradeState.total_bosses_defeated = 0
	UpgradeState.total_shield_shatters = 0
	UpgradeState.boss_rush_wins = 0
	UpgradeState.boss_rush_best_time = 0.0
	UpgradeState.daily_best_date = ""
	UpgradeState.has_seen_intro = true
	UpgradeState.training_sandbox = false
	UpgradeState.save_all()
	InputBindingsConfig.reset_defaults()

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	_gm = main_ps.instantiate()
	add_child(_gm)
	await _wait_frames(8)

	var menus := _gm.get("_menus") as MenusUI
	var p1 := _gm.get("_player1") as PlayerController
	var lvl := _gm.get("_level_gen") as EndlessLevelGenerator
	var wr := _gm.get("_world_root") as Node3D

	# 1. Sector Select & Vault Offset Test
	_gm.call("start_endless_run", 3, RunModesConfig.Mutator.NONE)
	await _wait_phys(6)
	_assert(int(_gm.get("current_phase")) == 3, "Sector Select starts directly in Sector 3")
	_assert(int(lvl.get("_vault_offset_meters")) == 1000, "Sector 3 sets _vault_offset_meters = 1000")
	lvl.set("_next_x", 260) # ~517m run distance -> 1517m effective -> spawns Sector 3 boss!
	lvl.call("_spawn_next_chunk")
	await _wait_phys(4)
	_assert(lvl.active_boss is CrimsonWyrmBoss, "Sector 3 run spawns CrimsonWyrmBoss after 500m run distance")

	# 2. Run Mutators Test (GLASS_CANNON & IRONMAN)
	_gm.call("start_endless_run", 1, RunModesConfig.Mutator.GLASS_CANNON)
	await _wait_phys(6)
	_assert(p1.evolution_stage == 2 and p1.mutator_no_shield and not p1.has_energy_shield, "Glass Cannon starts Stage 2 with shield disabled")
	_assert(p1.mutator_dmg_mult == 2, "Glass Cannon sets 2x damage multiplier")
	_assert(is_equal_approx(UpgradeState.active_cell_multiplier, 1.5), "Glass Cannon applies 1.5x cell multiplier")

	_gm.call("start_endless_run", 1, RunModesConfig.Mutator.IRONMAN)
	UpgradeState.vault_cells = 500
	await _wait_phys(4)
	_gm.call("lose")
	await _wait_frames(3)
	_assert(not (menus.get("_end_revive_btn") as Button).visible, "Ironman mutator blocks emergency revive on end screen")

	# 3. Boss Rush 6-Boss Sequence Test (including JunkColossusBoss #6 -> Win)
	_gm.call("start_boss_rush_run", RunModesConfig.Mutator.NONE)
	await _wait_phys(6)
	_assert(int(_gm.get("play_mode")) == _gm.get("GamePlayMode").BOSS_RUSH, "Boss Rush mode active")
	_assert(p1.evolution_stage >= 4, "Boss Rush deploys player at Transformer Mech+ (stage=%d)" % p1.evolution_stage)
	_assert(lvl.active_boss is LaserMechaBoss, "Boss Rush Stage 1 spawns LaserMechaBoss")

	var expected_rush := [SkyLancerBoss, CrimsonWyrmBoss, VoidHarvesterBoss, MegaWardenBoss, JunkColossusBoss]
	for idx in expected_rush.size():
		lvl.call("_on_boss_rush_vault_entered")
		await _wait_phys(4)
		_assert(is_instance_of(lvl.active_boss, expected_rush[idx]), "Boss Rush Stage %d spawns expected guardian" % (idx + 2))
	lvl.call("_on_boss_rush_vault_entered")
	await _wait_phys(4)
	_assert(int(_gm.get("state")) == _gm.get("RunState").WON, "Clearing Boss #6 Junk Colossus completes Boss Rush with WON state")
	_assert(UpgradeState.boss_rush_wins >= 1 and UpgradeState.boss_rush_best_time >= 0.0, "Boss Rush win recorded in UpgradeState")

	# 4. Daily Overdrive Seed Determinism
	var d1 := RunModesConfig.get_daily_seed_info({ "year": 2026, "month": 12, "day": 16 })
	var d2 := RunModesConfig.get_daily_seed_info({ "year": 2026, "month": 12, "day": 16 })
	_assert(d1["seed"] == d2["seed"] and d1["sector"] == d2["sector"] and d1["mutator"] == d2["mutator"], "Daily seed calculation is deterministic")
	_gm.call("start_daily_run")
	await _wait_phys(4)
	_assert(bool(_gm.get("_is_daily_run")), "Daily Run flag active on GameManager")

	# 5. Endless Co-Op Mode
	_gm.call("start_local_coop_run", true, true)
	await _wait_phys(6)
	_assert(CoopSessionConfig.is_coop and CoopSessionConfig.coop_endless, "Endless Co-Op mode enabled cleanly")
	_assert(not bool(lvl.get("_coop_mission")), "Endless Co-Op disables 400-coin Sector 1 cap")

	# 6. Weapon Modules (Tri-Scatter, Rail Lance, Seeker Pod Homing + Cycle)
	_gm.call("start_endless_run", 1, RunModesConfig.Mutator.NONE)
	await _wait_phys(4)
	UpgradeState.vault_cells = 500
	_assert(UpgradeState.try_buy_weapon(WeaponModules.Kind.TWIN_SCATTER), "Unlocked & equipped Tri-Scatter weapon module")
	_assert(UpgradeState.try_buy_weapon(WeaponModules.Kind.RAIL_LANCE), "Unlocked & equipped Rail Lance weapon module")
	_assert(UpgradeState.try_buy_weapon(WeaponModules.Kind.SEEKER_POD), "Unlocked & equipped Seeker Pod weapon module")
	p1._apply_stage_setup(4, false)
	p1.ammo = 20

	# Clear existing bolts, test Tri-Scatter (3 bolts)
	UpgradeState.equip_weapon(WeaponModules.Kind.TWIN_SCATTER)
	p1._shoot_timer = 0.0
	p1.call("_shoot_plasma")
	await _wait_phys(2)
	var bolt_cnt := 0
	for ch in wr.get_children():
		if ch is PlasmaBolt3D.PlayerBolt:
			bolt_cnt += 1
			ch.queue_free()
	_assert(bolt_cnt == 3, "Tri-Scatter fires 3 spread plasma bolts (got %d)" % bolt_cnt)

	# Test Rail Lance (piercing + dmg 2)
	UpgradeState.equip_weapon(WeaponModules.Kind.RAIL_LANCE)
	p1._shoot_timer = 0.0
	p1.call("_shoot_plasma")
	await _wait_phys(2)
	var rail_ok := false
	for ch in wr.get_children():
		if ch is PlasmaBolt3D.PlayerBolt:
			var pb := ch as PlasmaBolt3D.PlayerBolt
			rail_ok = pb.piercing and pb.damage >= 2 and pb.speed >= 26.0
			ch.queue_free()
	_assert(rail_ok, "Rail Lance spawns fast piercing +1 DMG bolt")

	# Test Seeker Pod homing steering
	UpgradeState.equip_weapon(WeaponModules.Kind.SEEKER_POD)
	var dummy := StandardEnemies.GoombaEnemy.new()
	dummy.setup(p1.global_position + Vector3(5.0, 3.0, 0.0), 1)
	dummy.training_dummy = true
	wr.add_child(dummy)
	await _wait_phys(2)
	p1._shoot_timer = 0.0
	p1._aim_dir = Vector2.RIGHT
	p1.call("_shoot_plasma")
	await _wait_phys(10)
	var homed := false
	for ch in wr.get_children():
		if ch is PlasmaBolt3D.PlayerBolt:
			var pb := ch as PlasmaBolt3D.PlayerBolt
			if pb.homing and pb.dir.y > 0.05:
				homed = true
			ch.queue_free()
	_assert(homed, "Seeker Pod homing bolt curves upward toward elevated target")
	if is_instance_valid(dummy):
		dummy.queue_free()

	# 7. Achievements & Milestones Persistence
	var before_cells := UpgradeState.vault_cells
	for _k in 25:
		UpgradeState.record_enemy_kill()
	UpgradeState.record_boss_defeated("junk_colossus")
	_assert(UpgradeState.is_achievement_unlocked("first_blood"), "25 kills unlocks HOSTILE PURGE milestone")
	_assert(UpgradeState.is_achievement_unlocked("scrap_breaker"), "Defeating Junk Colossus unlocks SCRAPYARD TITAN milestone")
	_assert(UpgradeState.vault_cells > before_cells, "Unlocked achievements award bonus Vault Energy Cells")

	# 8. Input Remapping + Save/Load + PlayerController Integration
	InputBindingsConfig.set_key_binding("p1_jump", KEY_U)
	InputBindingsConfig._loaded = false
	InputBindingsConfig.load_settings()
	_assert(InputBindingsConfig.get_keys("p1_jump") == [KEY_U], "Custom jump key KEY_U persists across save/load")
	_key(KEY_U, true)
	await _wait_phys(2)
	var inp: Dictionary = p1.call("_read_input")
	_assert(bool(inp["jump_held"]), "PlayerController recognizes rebound KEY_U for jump")
	_key(KEY_U, false)
	InputBindingsConfig.reset_defaults()

	# 9. UI Panels Open / Esc Close (Mission, Codex, Achievements, InputRemap)
	_gm.call("enter_title_ready")
	await _wait_frames(4)
	await _audit_snap("01_title")
	menus.call("_refresh_hangar")
	(menus.get("_title_panel") as Control).visible = false
	(menus.get("_hangar_panel") as Control).visible = true
	await _audit_snap("02_hangar")
	menus.handle_cancel_if_submodal()
	(menus.get("_title_panel") as Control).visible = false
	(menus.get("_coop_panel") as Control).visible = true
	await _audit_snap("03_coop_lobby")
	menus.handle_cancel_if_submodal()

	menus.open_missions()
	await _wait_frames(3)
	await _audit_snap("04_mission_select")
	_assert(menus.get_mission_panel().visible and menus.handle_cancel_if_submodal() and not menus.get_mission_panel().visible, "MissionSelectPanel opens and closes cleanly on Esc")

	menus.open_codex()
	await _wait_frames(3)
	var codex := menus.get_codex_panel()
	codex.call("_select_entry", 5) # Junk Colossus
	await _wait_frames(6)
	await _audit_snap("05_codex_junk_colossus")
	_assert(codex.visible and codex.get("_name_lbl").text == "JUNK COLOSSUS", "CodexPanel displays Junk Colossus entry & 3D model")
	_assert(menus.handle_cancel_if_submodal() and not codex.visible, "CodexPanel closes cleanly on Esc")

	menus.open_achievements()
	await _wait_frames(3)
	await _audit_snap("06_achievements")
	_assert(menus.get_achievements_panel().visible and menus.handle_cancel_if_submodal(), "AchievementsPanel opens and closes cleanly on Esc")

	menus.open_input_settings()
	await _wait_frames(3)
	await _audit_snap("07_input_remap")
	_assert(menus.get_input_panel().visible and menus.handle_cancel_if_submodal(), "InputRemapPanel opens and closes cleanly on Esc")

	# 10. Online Co-Op Snapshot, WebSocket Relay & HUD Weapon Button Check
	var nr := _gm.call("_ensure_net_runner") as CoopNetworkRunner
	_assert(nr.has_method("host_websocket") and nr.has_method("join_websocket") and nr.has_method("join_ws_relay"), "CoopNetworkRunner exposes WebSocket host/join/relay API")
	_assert(bool(nr.call("_has_ws_room_path", "ws://127.0.0.1:7778/room-99")) and not bool(nr.call("_has_ws_room_path", "ws://127.0.0.1:7778")), "CoopNetworkRunner distinguishes room relay URLs from direct WebSocket URLs")
	var hud := _gm.get("_hud") as GameHudUI
	_gm.call("start_endless_run", 1, RunModesConfig.Mutator.NONE)
	await _wait_phys(4)
	UpgradeState.vault_cells = 500
	UpgradeState.try_buy_weapon(WeaponModules.Kind.TWIN_SCATTER)
	UpgradeState.equip_weapon(WeaponModules.Kind.PLASMA_PULSE)
	p1._apply_stage_setup(2, false)
	await _wait_frames(2)
	var before_w := UpgradeState.equipped_weapon
	hud.weapon_cycle_pressed.emit()
	_assert(UpgradeState.equipped_weapon != before_w, "HUD weapon button cycles equipped weapon cleanly")
	var wp_pill := hud.get("_weapon_pill") as Control
	_assert(wp_pill != null and wp_pill.visible and hud.is_point_on_hud_button(wp_pill.get_global_rect().get_center()), "HUD is_point_on_hud_button guards weapon pill for touchscreens")

	var relay_url := OS.get_environment("CYBER_WS_RELAY_URL")
	if relay_url != "":
		var r_host := CoopNetworkRunner.new()
		var r_client := CoopNetworkRunner.new()
		var client_started := [false, false]
		r_client.match_started.connect(func(_sd: int, end_c: bool):
			client_started[0] = true
			client_started[1] = end_c
		)
		add_child(r_host)
		add_child(r_client)
		r_host.join_ws_relay(relay_url)
		await _wait_frames(10)
		r_client.join_ws_relay(relay_url)
		var poll_t := 0.0
		while poll_t < 2.5 and not (r_host.is_online_host() and r_client.is_online_client()):
			await _wait_frames(2)
			poll_t += 0.04
		_assert(r_host.is_online_host() and r_client.is_online_client(), "Two WebSocket peers pair as Host & Client via coop_relay_server.mjs")
		if r_host.is_online_host() and r_client.is_online_client():
			r_host.launch_online_match_from_host(true)
			var l_t := 0.0
			while l_t < 2.0 and not client_started[0]:
				await _wait_frames(2)
				l_t += 0.04
			_assert(client_started[0] and client_started[1], "Binary launch packet relays from Host WebSocketPeer to Client WebSocketPeer")
		r_host.stop_network()
		r_client.stop_network()
		r_host.queue_free()
		r_client.queue_free()

	p1.is_remote_mirror = true
	p1.apply_network_snapshot(Vector3(12.0, 1.5, 0.0), Vector3(6.0, 0.0, 0.0), -1.0, 5, true, 33, false, false)
	await _wait_phys(2)
	_assert(p1.evolution_stage == 5 and p1.has_energy_shield and p1.ammo == 33, "PlayerController.apply_network_snapshot applies authoritative host state")
	p1.is_remote_mirror = false

	# Restore original user saves
	if had_ucfg:
		var fw := FileAccess.open(abs_ucfg, FileAccess.WRITE)
		fw.store_buffer(prev_ucfg)
		fw.close()
	elif FileAccess.file_exists(abs_ucfg):
		DirAccess.remove_absolute(abs_ucfg)
	if had_icfg:
		var fi := FileAccess.open(abs_icfg, FileAccess.WRITE)
		fi.store_buffer(prev_icfg)
		fi.close()
	elif FileAccess.file_exists(abs_icfg):
		DirAccess.remove_absolute(abs_icfg)
	UpgradeState.load_all()
	InputBindingsConfig.load_settings()

	if is_instance_valid(_gm):
		_gm.queue_free()
		await _wait_frames(3)
	print("=== NEW FEATURES VERIFY SUMMARY: failures=%d ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
