extends Node

# Diagnose the Void Harvester (stage 4 boss): does it spawn, activate, take
# plasma damage, and die?  Drives the real GameManager/main scene.

var gm: Node
var boss: Node
var t := 0.0
var phase := 0
var shots := 0
var last_hp := -1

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
	print("BOSS pos=", boss.global_position, " state=", boss._state)
	print("player pos=", gm._player1.global_position, " trigger=", boss._trigger_x, " arena=", boss._arena_min_x, "-", boss._arena_max_x)

func _process(delta: float) -> void:
	t += delta
	match phase:
		0:
			if t > 0.3:
				gm._player1.global_position = Vector3(boss._trigger_x + 1.0, -0.82, 0.0)
				gm._player1.reset_physics_interpolation()
				print("teleported player to ", gm._player1.global_position)
				phase = 1
		1:
			if int(t) % 2 == 0 and int(t) != last_hp:
				last_hp = int(t)
				print("t=%.1f boss pos=%s state=%s mon=%s able=%s" % [t, boss.global_position, boss._state, boss._body_area.monitoring, boss._body_area.monitorable])
			if boss._state == 2: # IDLE_PATROL
				print("boss active at t=%.2f pos=%s hp=%d" % [t, boss.global_position, boss.hp])
				phase = 2
				t = 0.0
			elif t > 15.0:
				print("TIMEOUT waiting for intro, state=", boss._state)
				get_tree().quit()
		2:
			if t > 0.2 and shots == 0:
				var muzzle: Vector3 = boss.global_position + Vector3(6.0, 2.3, 0.0)
				for i in 5:
					gm._spawn_player_bolt(muzzle + Vector3(0, 0.15 * float(i - 2), 0), Vector2(-1.0, 0.0), 0, 18.0, 1, false, 1.0)
				shots = 5
				print("fired bolts from ", muzzle)
			if t > 1.0:
				print("t=%.1f hp=%d state=%s pos=%s" % [t, boss.hp, boss._state, boss.global_position])
				t = 0.0
				if boss.hp < 260:
					print("BOSS TAKES DAMAGE")
					# now dump the rest of the hp to see the kill flow
					for i in 40:
						boss.on_plasma_hit(10)
						boss._invuln_timer = 0.0
					print("after burst hp=", boss.hp, " state=", boss._state)
					phase = 3
		3:
			if t > 0.2:
				print("state=", boss._state, " valid=", is_instance_valid(boss))
				t = 0.0
				if not is_instance_valid(boss) or boss._state == 9:
					print("DEFEATED OK")
					get_tree().quit()
			if t > 10.0:
				print("TIMEOUT defeat")
				get_tree().quit()
	if t > 30.0:
		print("GLOBAL TIMEOUT state=", boss._state if is_instance_valid(boss) else -1)
		get_tree().quit()
