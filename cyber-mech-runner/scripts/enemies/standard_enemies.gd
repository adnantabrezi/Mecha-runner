class_name StandardEnemies
extends RefCounted

class GoombaEnemy extends EnemyBase:
	var _wheels: Array[Node3D] = []

	func setup(pos: Vector3, phase: int, is_dummy: bool = false) -> void:
		position = pos
		training_dummy = is_dummy
		hp = 1
		stompable = true
		score_value = 200
		fusion_reward = 10.0
		ammo_drop_chance = 0.45
		walk_speed = (3.5 + clampf(float(maxi(0, phase - 5)) * 0.16, 0.0, 1.0)) if phase >= 5 else (3.1 if phase >= 4 else 2.3)

	func _ready() -> void:
		super._ready()
		_setup_box_collider(Vector3(0.84, 0.78, 0.9))
		_visual = SciFiVisual3D.instantiate_model("CrawlerDrone")
		if _visual:
			_visual.position = Vector3(0.0, -0.42, 0.0)
			_visual.scale = Vector3.ONE * 0.95
			add_child(_visual)
			for n in ["Wheel_FL", "Wheel_RL", "Wheel_FR", "Wheel_RR"]:
				var w := _visual.find_child(n, true, false) as Node3D
				if w: _wheels.append(w)

	func _tick_ai(delta: float) -> void:
		super._tick_ai(delta)
		for w in _wheels:
			w.rotation.x += delta * walk_speed * 4.0


class KoopaEnemy extends EnemyBase:
	enum State { WALKING, SHELL_IDLE, SHELL_MOVING }
	var _state: State = State.WALKING
	var _shell_speed: float = 9.5
	var _phase: int = 1
	var _leg_l: Node3D
	var _leg_r: Node3D
	var _anim_t: float = 0.0

	func setup(pos: Vector3, phase: int) -> void:
		position = pos
		_phase = phase
		hp = 1
		stompable = true
		score_value = 300
		fusion_reward = 12.0
		ammo_drop_chance = 0.50
		_shell_speed = 9.5 + clampf(float(maxi(0, phase - 4)) * 0.45, 0.0, 3.0)
		walk_speed = (4.3 + clampf(float(maxi(0, phase - 5)) * 0.16, 0.0, 1.1)) if phase >= 5 else (3.8 if phase >= 4 else 3.0)

	func _ready() -> void:
		super._ready()
		_setup_box_collider(Vector3(0.86, 1.05, 0.9))
		_visual = SciFiVisual3D.instantiate_model("ShieldBot")
		if _visual:
			_visual.position = Vector3(0.0, -0.54, 0.0)
			_visual.scale = Vector3.ONE * 0.95
			add_child(_visual)
			_leg_l = _visual.find_child("Leg_L", true, false) as Node3D
			_leg_r = _visual.find_child("Leg_R", true, false) as Node3D

	func _tick_ai(delta: float) -> void:
		if _state == State.SHELL_IDLE:
			velocity.x = 0.0
			velocity.y = maxf(MAX_FALL_SPEED, velocity.y + gravity * delta)
			move_and_slide()
			global_position.z = 0.0
			return
		elif _state == State.SHELL_MOVING:
			patrol_ledge_check = false
			walk_speed = _shell_speed
			super._tick_ai(delta)
			if _visual:
				_visual.rotation.y += delta * 14.0
			# Damage enemies hit by shell
			for tgt in PlasmaTargetRegistry.get_targets().duplicate():
				if tgt is EnemyBase and tgt != self and is_instance_valid(tgt):
					if global_position.distance_to(tgt.global_position) < 0.95:
						(tgt as EnemyBase).on_plasma_hit(1)
			return

		super._tick_ai(delta)
		_anim_t += delta * walk_speed * 2.5
		if _leg_l: _leg_l.rotation_degrees.x = sin(_anim_t) * 26.0
		if _leg_r: _leg_r.rotation_degrees.x = -sin(_anim_t) * 26.0

	func _on_player_touch(body: Node3D) -> void:
		if _dead or not _is_game_running():
			return
		if body.has_method("bounce_combiner"):
			on_combiner_crush(body)
			return
		if body is PlayerController:
			var pc := body as PlayerController
			if pc.is_dead or pc.is_downed or pc.is_suspended_in_fusion:
				return
			if pc.is_dashing:
				if pc.try_claim_dash_hit(self):
					on_dash_hit(pc.get_dash_damage(), pc, false)
				return
			if pc.is_invincible_active():
				on_dash_hit(5, pc, false)
				return
			var from_above := (pc.global_position.y > global_position.y + 0.15) and (pc.velocity.y <= 1.2)
			if _state == State.WALKING:
				if from_above:
					pc.bounce(11.5)
					_enter_shell()
				else:
					pc.take_damage()
			elif _state == State.SHELL_IDLE:
				if from_above:
					pc.bounce(10.0)
				_launch_shell(1.0 if pc.global_position.x < global_position.x else -1.0)
			else:
				if from_above:
					pc.bounce(10.0)
					_state = State.SHELL_IDLE
				else:
					pc.take_damage()

	func _enter_shell() -> void:
		_state = State.SHELL_IDLE
		RetroAudio.play_stomp()
		if game_manager and game_manager.has_method("register_combo_action"):
			game_manager.register_combo_action(300, global_position, "+300")
		if _visual:
			_visual.scale = Vector3(0.95, 0.59, 0.95)
			_visual.position = Vector3(0.0, -0.32, 0.0)

	func _launch_shell(sdir: float) -> void:
		_state = State.SHELL_MOVING
		dir = sdir
		_invuln_timer = 0.25
		RetroAudio.play_stomp()


class SpinyEnemy extends EnemyBase:
	var _spike_collar: Node3D

	func setup(pos: Vector3, threat_tier: int = 1) -> void:
		position = pos
		hp = 2 if threat_tier >= 6 else 1
		max_hp = hp
		stompable = false
		walk_speed = 2.8 + clampf(float(maxi(0, threat_tier - 3)) * 0.25, 0.0, 1.4)
		score_value = 400
		fusion_reward = 14.0
		ammo_drop_chance = 0.55

	func _ready() -> void:
		super._ready()
		_setup_box_collider(Vector3(0.86, 0.80, 0.9))
		_visual = SciFiVisual3D.instantiate_model("MineBot")
		if _visual:
			_visual.position = Vector3(0.0, -0.42, 0.0)
			_visual.scale = Vector3.ONE * 0.95
			add_child(_visual)
			_spike_collar = _visual.find_child("SpikeCollar", true, false) as Node3D

	func _tick_ai(delta: float) -> void:
		super._tick_ai(delta)
		if _spike_collar:
			_spike_collar.rotation_degrees.y += 180.0 * delta


class FlyerEnemy extends EnemyBase:
	var _anchor_pos: Vector3
	var _t: float = 0.0
	var _wing_l: Node3D
	var _wing_r: Node3D

	func setup(pos: Vector3, threat_tier: int = 1) -> void:
		position = pos
		_anchor_pos = pos
		hp = 2 if threat_tier >= 7 else 1
		max_hp = hp
		stompable = true
		uses_gravity = false
		patrol_ledge_check = false
		walk_speed = 2.6 + clampf(float(maxi(0, threat_tier - 2)) * 0.24, 0.0, 1.6)
		score_value = 350
		fusion_reward = 12.0
		ammo_drop_chance = 0.50

	func _ready() -> void:
		super._ready()
		_anchor_pos = position
		_setup_box_collider(Vector3(0.95, 0.72, 0.9))
		_visual = SciFiVisual3D.instantiate_model("HunterDrone")
		if _visual:
			_visual.position = Vector3(0.0, -0.42, 0.0)
			_visual.scale = Vector3.ONE * 0.95
			add_child(_visual)
			_wing_l = _visual.find_child("Wing_L", true, false) as Node3D
			_wing_r = _visual.find_child("Wing_R", true, false) as Node3D

	func _tick_ai(delta: float) -> void:
		_t += delta
		var next_x := _anchor_pos.x + sin(_t * walk_speed * 0.5) * 3.5
		var next_y := _anchor_pos.y + sin(_t * 3.2) * 1.1
		var dx := next_x - global_position.x
		global_position = Vector3(next_x, next_y, 0.0)
		if _visual:
			_visual.rotation_degrees.y = 76.0 if dx >= 0.0 else -76.0
		var flap := sin(_t * 18.0) * 22.0
		if _wing_l: _wing_l.rotation_degrees.z = flap
		if _wing_r: _wing_r.rotation_degrees.z = -flap


class TurretEnemy extends EnemyBase:
	var _fire_timer: float = 1.2
	var _fire_interval: float = 2.4
	var _orb_speed: float = 6.2
	var _cannon_head: Node3D
	var _beacon: MeshInstance3D
	var _facing: float = -1.0
	var _mat_idle: StandardMaterial3D
	var _mat_warn: StandardMaterial3D
	var _warn_sfx_done: bool = false
	var on_spawn_orb: Callable = Callable()

	func setup(pos: Vector3, threat_tier: int = 1) -> void:
		position = pos
		hp = 2 if threat_tier >= 6 else 1
		max_hp = hp
		_fire_interval = maxf(1.25, 2.4 - float(maxi(0, threat_tier - 2)) * 0.16)
		_fire_timer = minf(_fire_timer, _fire_interval * 0.65)
		_orb_speed = 6.2 + clampf(float(maxi(0, threat_tier - 2)) * 0.42, 0.0, 3.2)
		stompable = true
		uses_gravity = false
		patrol_ledge_check = false
		walk_speed = 0.0
		score_value = 350
		fusion_reward = 12.0
		ammo_drop_chance = 0.65
		powerup_drop_chance = 0.22

	func _ready() -> void:
		super._ready()
		_setup_box_collider(Vector3(0.95, 0.95, 0.95))
		_visual = SciFiVisual3D.instantiate_model("LaserTurret")
		if _visual:
			_visual.position = Vector3(0.0, -0.45, 0.0)
			_visual.scale = Vector3.ONE * 0.95
			add_child(_visual)
			_cannon_head = _visual.find_child("CannonHead", true, false) as Node3D

		_mat_idle = SciFiVisual3D.create_unlit_mat(Color(0.2, 0.9, 1.0), false, false, 1.2)
		_mat_warn = SciFiVisual3D.create_unlit_mat(Color(1.0, 0.22, 0.15), false, false, 2.0)
		_beacon = SciFiVisual3D.make_sphere(0.14, _mat_idle, false)
		_beacon.position = Vector3(0.0, 0.56, 0.0)
		add_child(_beacon)

	func _tick_ai(delta: float) -> void:
		if not player_provider.is_valid():
			return
		var tgt: Node3D = player_provider.call(global_position, 14.0)
		if not is_instance_valid(tgt):
			_beacon.material_override = _mat_idle
			return
		var to_p := Vector2(tgt.global_position.x - global_position.x, tgt.global_position.y - global_position.y)
		_facing = 1.0 if to_p.x >= 0.0 else -1.0
		if _cannon_head:
			_cannon_head.rotation_degrees.y = 76.0 if _facing > 0.0 else -76.0
		_fire_timer -= delta
		if _fire_timer <= 0.65:
			if not _warn_sfx_done:
				_warn_sfx_done = true
				RetroAudio.play_enemy_warn(1.0)
			var blink := int(_fire_timer * 20.0) % 2 == 0
			_beacon.material_override = _mat_warn if blink else _mat_idle
		else:
			_warn_sfx_done = false
			_beacon.material_override = _mat_idle
		if _fire_timer <= 0.0:
			_fire_timer = _fire_interval
			_warn_sfx_done = false
			# Unity fires a straight horizontal plasma orb from the muzzle.
			if on_spawn_orb.is_valid():
				RetroAudio.play_enemy_shot(1.0)
				on_spawn_orb.call(global_position + Vector3(_facing * 0.7, 0.15, 0.0), Vector2(_facing, 0.0), _orb_speed)


class ShockMine extends Area3D:
	var _stuck: bool = false
	var _vy: float = 0.0
	var _life: float = 4.5
	var _mesh: Node3D

	func _ready() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		reset_physics_interpolation()
		collision_layer = SciFiVisual3D.LAYER_ENEMY_PROJ
		collision_mask = SciFiVisual3D.LAYER_PLAYER
		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.34
		col.shape = sph
		add_child(col)

		_mesh = SciFiVisual3D.instantiate_model("ShockMine")
		if _mesh:
			_mesh.scale = Vector3.ONE * 0.95
			add_child(_mesh)
		else:
			add_child(SciFiVisual3D.make_sphere(0.32, SciFiVisual3D.create_unlit_mat(Color(1.0, 0.25, 0.15), false, false, 1.8), false))
		body_entered.connect(_on_body_entered)

	func _physics_process(delta: float) -> void:
		_life -= delta
		if _life <= 0.0:
			queue_free()
			return
		if not _stuck:
			_vy -= 15.7 * delta
			var next_pos := global_position + Vector3(0.0, _vy * delta, 0.0)
			var space := get_world_3d().direct_space_state
			var q := PhysicsRayQueryParameters3D.create(global_position, next_pos + Vector3(0, -0.3, 0), SciFiVisual3D.LAYER_WORLD)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				_stuck = true
				global_position.y = hit["position"].y + 0.32
			else:
				global_position = next_pos
		if _mesh:
			_mesh.rotation.y += delta * 4.0

	func on_dash_hit(_dmg: int = 3, pc: Node3D = null, _crit: bool = false) -> void:
		if pc is PlayerController and (pc as PlayerController).game_manager and (pc as PlayerController).game_manager.has_method("add_score"):
			(pc as PlayerController).game_manager.add_score(150, global_position, "MINE CLEARED!")
		SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(1.0, 0.55, 0.18), 10)
		RetroAudio.play_dash_hit()
		queue_free()

	func _on_body_entered(body: Node3D) -> void:
		if body is PlayerController:
			var pc := body as PlayerController
			if pc.is_dashing:
				if pc.try_claim_dash_hit(self):
					on_dash_hit(pc.get_dash_damage(), pc, false)
			elif pc.is_invincible_active():
				on_dash_hit(5, pc, false)
			else:
				RetroAudio.play_explosion(0.75)
				pc.take_damage()
				queue_free()
		elif body.has_method("take_hazard_hit"):
			RetroAudio.play_explosion(0.75)
			body.call("take_hazard_hit")
			queue_free()


class BomberDroneEnemy extends EnemyBase:
	var _anchor_pos: Vector3
	var _t: float = 0.0
	var _drop_timer: float = 1.1
	var _drop_interval: float = 2.3
	var _current_yaw: float = -76.0
	var _rotors: Array[Node3D] = []
	var _bay_door_l: Node3D
	var _bay_door_r: Node3D
	var _door_l_closed := Quaternion.IDENTITY
	var _door_r_closed := Quaternion.IDENTITY

	func setup(pos: Vector3, threat_tier: int = 1) -> void:
		position = pos
		_anchor_pos = pos
		hp = 2 if threat_tier >= 6 else 1
		max_hp = hp
		stompable = true
		uses_gravity = false
		patrol_ledge_check = false
		walk_speed = 2.6 + clampf(float(maxi(0, threat_tier - 2)) * 0.22, 0.0, 1.4)
		_drop_interval = maxf(1.25, 2.3 - float(maxi(0, threat_tier - 2)) * 0.14)
		_drop_timer = minf(_drop_timer, _drop_interval * 0.60)
		score_value = 400
		fusion_reward = 14.0
		ammo_drop_chance = 0.85
		powerup_drop_chance = 0.22

	func _ready() -> void:
		super._ready()
		_anchor_pos = position
		_setup_box_collider(Vector3(1.05, 0.72, 0.9))
		_visual = SciFiVisual3D.instantiate_model("BomberDrone")
		if _visual:
			_visual.scale = Vector3.ONE * 0.56
			_visual.rotation_degrees.y = -76.0
			add_child(_visual)
			for n in ["BD_Rotor_L", "BD_Rotor_R"]:
				var r := _visual.find_child(n, true, false) as Node3D
				if r: _rotors.append(r)
			_bay_door_l = _visual.find_child("BD_BayDoor_L", true, false) as Node3D
			_bay_door_r = _visual.find_child("BD_BayDoor_R", true, false) as Node3D
			if _bay_door_l: _door_l_closed = _bay_door_l.quaternion
			if _bay_door_r: _door_r_closed = _bay_door_r.quaternion

	func _tick_ai(delta: float) -> void:
		_t += delta
		var next_x := _anchor_pos.x + sin(_t * 2.6 * 0.55) * 4.2
		var next_y := _anchor_pos.y + sin(_t * 3.8) * 0.32
		var vx_dir := cos(_t * 2.6 * 0.55)
		global_position = Vector3(next_x, next_y, 0.0)
		if _visual:
			var target_yaw := 76.0 if vx_dir >= 0.0 else -76.0
			_current_yaw = lerpf(_current_yaw, target_yaw, minf(1.0, delta * 8.0))
			_visual.rotation_degrees = Vector3(0.0, _current_yaw, -vx_dir * 12.0)
		if _rotors.size() >= 1 and is_instance_valid(_rotors[0]):
			_rotors[0].rotation.y += 25.0 * delta
		if _rotors.size() >= 2 and is_instance_valid(_rotors[1]):
			_rotors[1].rotation.y -= 25.0 * delta

		if player_provider.is_valid():
			var tgt: Node3D = player_provider.call(global_position, 13.0)
			if is_instance_valid(tgt):
				_drop_timer -= delta
				var bay_open := clampf((0.45 - _drop_timer) / 0.25, 0.0, 1.0) * 32.0 if _drop_timer < 0.45 else 0.0
				if _bay_door_l: _bay_door_l.quaternion = _door_l_closed * Quaternion(Vector3.UP, deg_to_rad(-bay_open))
				if _bay_door_r: _bay_door_r.quaternion = _door_r_closed * Quaternion(Vector3.UP, deg_to_rad(bay_open))
				if _drop_timer <= 0.0:
					_drop_timer = _drop_interval
					RetroAudio.play_enemy_shot(0.72)
					var mine := ShockMine.new()
					mine.global_position = global_position + Vector3(0.0, -0.45, 0.0)
					get_parent().add_child(mine)


class HeavyMechEnemy extends EnemyBase:
	var _leg_l: Node3D
	var _leg_r: Node3D
	var _anim_t: float = 0.0

	func setup(pos: Vector3, threat_tier: int = 1) -> void:
		position = pos
		var base_hp := 2 + clampi(maxi(0, threat_tier - 3) / 2, 0, 3)
		hp = int(ceil(float(base_hp) * (1.5 if CoopSessionConfig.is_coop else 1.0)))
		max_hp = hp
		gravity = -31.392 # Unity HeavyMech2D gravityScale 3.2
		stompable = true
		walk_speed = 1.9 + clampf(float(maxi(0, threat_tier - 3)) * 0.18, 0.0, 1.2)
		score_value = 500
		fusion_reward = 20.0
		ammo_drop_chance = 1.0
		powerup_drop_chance = 0.28

	func _ready() -> void:
		super._ready()
		_setup_box_collider(Vector3(1.05, 1.40, 1.0))
		_visual = SciFiVisual3D.instantiate_model("HeavyMech")
		if _visual:
			_visual.position = Vector3(0.0, -0.70, 0.0)
			_visual.scale = Vector3.ONE * 0.92
			add_child(_visual)
			_leg_l = _visual.find_child("Leg_L", true, false) as Node3D
			_leg_r = _visual.find_child("Leg_R", true, false) as Node3D

	func _tick_ai(delta: float) -> void:
		super._tick_ai(delta)
		_anim_t += delta * walk_speed * 2.2
		if _leg_l: _leg_l.rotation_degrees.x = sin(_anim_t) * 24.0
		if _leg_r: _leg_r.rotation_degrees.x = -sin(_anim_t) * 24.0

	func _on_stomped_by(pc: PlayerController) -> void:
		pc.bounce(12.5)
		_take_hit(1, true)
