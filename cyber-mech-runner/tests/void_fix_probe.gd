extends Node

# Verifies the Void Harvester fix: composite hitboxes, head crits, arena
# supplies, and the defeat flow.

var gm: Node
var boss: Node
var lvl: Node
var t := 0.0
var phase := 0
var hp0 := 0
var hp1 := 0
var supply: Node = null

func _ready() -> void:
	UpgradeState.has_seen_intro = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	gm = main
	await get_tree().process_frame
	await get_tree().process_frame
	gm.start_endless_run(4)
	await get_tree().process_frame
	lvl = gm._level_gen
	lvl.spawn_boss_arena_now(4)
	await get_tree().process_frame
	boss = lvl.active_boss

func _pass(label: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + label + (" | " + detail if detail != "" else ""))

func _fire_bolt(target_world: Vector3) -> void:
	# Arena mech platforms (x 84.5..86.5 here) block low shots, so fire from a
	# lane just beside the boss rather than all the way from the barrier.
	var muzzle := Vector3(target_world.x + 2.4, target_world.y, 0.0)
	gm._spawn_player_bolt(muzzle, Vector2.LEFT, 0, 18.0, 1, false, 1.0)

func _process(delta: float) -> void:
	if boss == null:
		return
	t += delta
	match phase:
		0:
			gm._player1.global_position = Vector3(boss._trigger_x + 1.0, -0.82, 0.0)
			gm._player1.reset_physics_interpolation()
			phase = 1
		1:
			if boss._state == 2 and t > 0.5:
				boss.set_physics_process(false)
				boss._sync_hitboxes()
				hp0 = boss.hp
				var head_box: Area3D = boss._hit_head
				var torso_box: Area3D = boss._hit_torso
				var legs_box: Area3D = boss._body_area
				_print_box("head", head_box)
				_print_box("torso", torso_box)
				_print_box("legs", legs_box)
				_pass("head crit meta", head_box.has_meta("crit_boss"))
				_pass("boxes monitoring", head_box.monitoring and torso_box.monitoring and legs_box.monitoring)
				_fire_bolt(boss.global_position + torso_box.position)
				phase = 2
				t = 0.0
		2:
			if t > 0.5:
				hp1 = boss.hp
				_pass("torso bolt -1", hp1 == hp0 - 1, "hp %d -> %d" % [hp0, hp1])
				boss._invuln_timer = 0.0
				_fire_bolt(boss.global_position + boss._hit_head.position)
				phase = 3
				t = 0.0
		3:
			if t > 0.5:
				var hp2: int = boss.hp
				_pass("head crit -2", hp2 == hp1 - 2, "hp %d -> %d" % [hp1, hp2])
				boss.on_dash_hit(4, gm._player1, true)
				_pass("dash crit -6", boss.hp == hp2 - 6, "hp %d -> %d" % [hp2, boss.hp])
				boss.set_physics_process(true)
				boss._patrol_timer = 9999.0
				var pc: PlayerController = gm._player1
				pc.evolution_stage = 4
				pc.ammo = 1
				boss._supply_timer = 0.0
				pc.global_position = Vector3(boss._arena_min_x + 3.0, -0.82, 0.0)
				pc.reset_physics_interpolation()
				phase = 4
				t = 0.0
		4:
			if is_instance_valid(boss._active_supply):
				supply = boss._active_supply
				var pc: PlayerController = gm._player1
				var ok_type: bool = supply is AmmoPickup3D
				var inside: bool = supply.global_position.x >= boss._arena_min_x and supply.global_position.x <= boss._arena_max_x
				_pass("ammo supply spawned", ok_type and inside, "%s at %s can_shoot=%s ammo=%d" % [supply.get_class(), supply.global_position, pc.can_shoot, pc.ammo])
				hp0 = pc.ammo
				pc.global_position = supply.global_position
				pc.reset_physics_interpolation()
				phase = 5
				t = 0.0
			if t > 6.0:
				_pass("ammo supply spawned", false, "timeout active=%s" % str(boss._active_supply))
				phase = 6
				t = 0.0
		5:
			if t > 0.5:
				var pc: PlayerController = gm._player1
				_pass("ammo supply +12", pc.ammo >= mini(pc.max_ammo, hp0 + 12), "ammo %d -> %d" % [hp0, pc.ammo])
				pc.evolution_stage = 1
				pc.ammo = 12
				boss._active_supply = null
				boss._supply_timer = 0.0
				phase = 6
				t = 0.0
		6:
			if is_instance_valid(boss._active_supply):
				supply = boss._active_supply
				var pc: PlayerController = gm._player1
				_pass("upgrade fallback", supply is PickupsAndGoal.MushroomPowerup3D, "%s can_shoot=%s" % [supply.get_class(), pc.can_shoot])
				pc.global_position = supply.global_position
				pc.reset_physics_interpolation()
				phase = 7
				t = 0.0
			if t > 6.0:
				_pass("upgrade fallback", false, "timeout active=%s" % str(boss._active_supply))
				phase = 8
				t = 0.0
		7:
			if t > 0.5:
				var pc: PlayerController = gm._player1
				_pass("upgrade collected", pc.evolution_stage >= 2, "stage=%d" % pc.evolution_stage)
				for i in 40:
					boss.on_plasma_crit_hit(10)
					boss._invuln_timer = 0.0
				phase = 8
				t = 0.0
		8:
			if t > 0.5:
				_pass("boss defeated", boss._state == 9, "state=%d" % boss._state)
				_pass("barriers freed", boss._barriers.is_empty(), "count=%d" % boss._barriers.size())
				get_tree().quit()
	if t > 30.0:
		print("GLOBAL TIMEOUT state=%s" % str(boss._state))
		get_tree().quit()

func _print_box(label: String, box: Area3D) -> void:
	var col := box.get_child(0) as CollisionShape3D
	var shape := col.shape as BoxShape3D
	print("BOX %s pos=%s size=%s mon=%s able=%s" % [label, box.position, shape.size, box.monitoring, box.monitorable])
