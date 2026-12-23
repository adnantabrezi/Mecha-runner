extends Node

# Minimal hit test: activate the real Void Harvester, freeze it, shoot it.

var gm: Node
var boss: Node
var t := 0.0
var phase := 0
var fired := false

func _ready() -> void:
	UpgradeState.has_seen_intro = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	gm = main
	await get_tree().process_frame
	await get_tree().process_frame
	gm.start_endless_run(4)
	await get_tree().process_frame
	var lvl = gm._level_gen
	lvl.spawn_boss_arena_now(4)
	await get_tree().process_frame
	boss = lvl.active_boss

func _process(delta: float) -> void:
	t += delta
	if phase == 0 and t > 0.3:
		gm._player1.global_position = Vector3(boss._trigger_x + 1.0, -0.82, 0.0)
		gm._player1.reset_physics_interpolation()
		phase = 1
	elif phase == 1:
		if boss._state == 2 and t > 3.0:
			boss.set_physics_process(false)
			print("boss frozen at ", boss.global_position, " state=", boss._state)
			var bpos: Vector3 = boss.global_position + Vector3(0.0, 2.3, 0.0)
			var muzzle: Vector3 = bpos + Vector3(5.0, 0.0, 0.0)
			gm._spawn_player_bolt(muzzle, Vector2.LEFT, 0, 18.0, 1, false, 1.0)
			print("bolt fired from ", muzzle, " boss body center ", bpos)
			fired = true
			t = 0.0
			phase = 2
	elif phase == 2 and fired:
		if t > 0.5:
			print("hp after bolt: ", boss.hp, " valid=", is_instance_valid(boss))
			get_tree().quit()
	elif t > 20.0:
		print("TIMEOUT state=", boss._state)
		get_tree().quit()
