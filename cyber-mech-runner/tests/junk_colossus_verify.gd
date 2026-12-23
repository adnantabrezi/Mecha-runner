extends Node

var _failures: Array[String] = []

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
	UpgradeState.has_seen_intro = true
	UpgradeState.training_sandbox = true

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var gm := main_ps.instantiate()
	add_child(gm)
	await _step_sec(0.12)

	gm.start_endless_run(1)
	await _step_sec(0.10)
	var lvl := gm.get("_level_gen") as EndlessLevelGenerator
	var p1 := gm.get("_player1") as PlayerController

	# 1. Verify JunkColossusBoss spawns via sector 6 arena
	lvl.spawn_boss_arena_now(6)
	await _step_sec(0.10)
	var boss: Node = lvl.active_boss
	_assert(boss is JunkColossusBoss, "Sector 6 arena spawns JunkColossusBoss")
	if boss is JunkColossusBoss:
		_assert(boss.get("boss_title") == "JUNK COLOSSUS", "JunkColossusBoss title matches")
		_assert(boss.get("_skel") != null and boss.get("_bone_idx").size() == 20, "JunkColossusBoss 20-bone Skeleton3D bound cleanly")

		p1._apply_stage_setup(5, false)
		p1.global_position = Vector3(float(boss.get("_trigger_x")) + 1.5, -0.82, 0.0)
		p1.reset_physics_interpolation()

		var waited := 0.0
		while waited < 4.5 and int(boss.get("_state")) < 2:
			p1._invuln_timer = 10.0
			await _step_sec(0.1)
			waited += 0.1
		_assert(int(boss.get("_state")) >= 2, "JunkColossusBoss entered active combat (t=%.1fs)" % waited)
		_assert(bool(boss.get("is_hud_visible")), "JunkColossusBoss HUD bar visible")
		_assert(boss.get("_barriers").size() == 2, "JunkColossusBoss locked 2 arena barriers")
		var out_dir := OS.get_environment("AUDIT_SNAP_DIR")
		if out_dir != "":
			DirAccess.make_dir_recursive_absolute(out_dir)
			await _step_sec(0.25)
			var img := get_viewport().get_texture().get_image()
			if img:
				img.save_png(out_dir.path_join("08_junk_colossus_battle.png"))

		# Crit hit + Overload Rage transition + defeat
		var start_hp := int(boss.get("hp"))
		boss.call("on_plasma_crit_hit", 80)
		await _step_sec(0.1)
		_assert(int(boss.get("hp")) <= start_hp - 160, "JunkColossusBoss head crit deals bonus damage")
		_assert(int(boss.get("_state")) == JunkColossusBoss.State.OVERLOAD_RAGE or bool(boss.get("_enraged")), "JunkColossusBoss triggers Overload Rage below 50% HP")

		await _step_sec(1.1)
		boss.set("_invuln_timer", 0.0)
		boss.call("on_plasma_hit", 400)
		await _step_sec(0.1)
		_assert(int(boss.get("_state")) == JunkColossusBoss.State.DEFEATED, "JunkColossusBoss defeated cleanly")
		_assert(boss.get("_barriers").size() == 0, "JunkColossusBoss freed arena barriers on defeat")

	# 2. Verify Loop 2 (vs == 7 at 3000m) spawns JunkColossusBoss
	gm.start_endless_run(1)
	await _step_sec(0.08)
	lvl.set("_next_vault_sector", 7)
	lvl.set("_next_x", 1505)
	lvl.call("_spawn_next_chunk")
	await _step_sec(0.08)
	_assert(lvl.active_boss is JunkColossusBoss, "Endless Loop 2 (3000m / vs=7) spawns JunkColossusBoss")

	UpgradeState.training_sandbox = false
	if is_instance_valid(gm):
		gm.queue_free()
		await _step_sec(0.06)
	print("=== JUNK COLOSSUS VERIFY SUMMARY: failures=%d ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
