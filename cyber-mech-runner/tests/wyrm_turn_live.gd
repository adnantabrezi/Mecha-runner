extends Node

# Drive the real game to the Crimson Wyrm and capture the new in-plane turn.

const OUT_DIR := "/tmp/opencode/wyrm_live"

var gm: Node
var boss: Node
var t := 0.0
var phase := 0
var shot := 0
var shot_t := 0.0
var started := false

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	UpgradeState.has_seen_intro = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	gm = main
	await get_tree().process_frame
	await get_tree().process_frame
	gm.start_endless_run(3)
	await get_tree().process_frame
	var lvl = gm._level_gen
	lvl.spawn_boss_arena_now(3)
	await get_tree().process_frame
	boss = lvl.active_boss

func _process(delta: float) -> void:
	t += delta
	if boss == null or not is_instance_valid(boss):
		return
	match phase:
		0:
			if t > 0.3:
				gm._player1.global_position = Vector3(boss._trigger_x + 1.0, -0.82, 0.0)
				gm._player1.reset_physics_interpolation()
				phase = 1
		1:
			if boss._state == 2:
				# Frame the boss in the middle of its arena, start a turn.
				boss.global_position = Vector3((boss._arena_min_x + boss._arena_max_x) * 0.5, boss._ground_top_y + 5.8, 0.0)
				boss.reset_physics_interpolation()
				gm._player1.global_position = Vector3(boss.global_position.x - 3.0, -0.82, 0.0)
				gm._player1.reset_physics_interpolation()
				boss._facing = -1.0
				boss._apply_yaw_and_roll(0.0, 0.0)
				boss._begin_turn_around(1.0, boss.State.SLITHER_PATROL, false)
				print("TURN START pos=", boss.global_position, " state=", boss._state)
				phase = 2
				t = 0.0
				shot_t = 0.0
			elif t > 15.0:
				print("TIMEOUT waiting for patrol, state=", boss._state)
				get_tree().quit()
		2:
			shot_t += delta
			if shot_t >= 0.035:
				shot_t = 0.0
				shot += 1
				var img := get_viewport().get_texture().get_image()
				img.save_png("%s/%02d.png" % [OUT_DIR, shot])
				print("shot %02d t=%.2f state=%d yaw=%.1f coil=%.2f flip=%s" % [shot, t, boss._state, boss._current_yaw, boss._coil.body_radians if boss._coil else -1.0, str(boss._turn_flipped)])
			if boss._state != 3 or t > 1.6:
				print("TURN END state=", boss._state, " yaw=", boss._current_yaw, " facing=", boss._facing)
				get_tree().quit()
	if t > 30.0:
		print("GLOBAL TIMEOUT")
		get_tree().quit()
