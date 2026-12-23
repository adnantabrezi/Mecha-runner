class_name EnemyBase
extends CharacterBody3D

const GRAVITY := -29.43 # Unity Physics2D gravity -9.81 * enemy gravityScale 3.0
const MAX_FALL_SPEED := -100.0 # Unity Physics2D m_MaxTranslationSpeed

var hp: int = 1
var max_hp: int = 1
var gravity: float = GRAVITY
var walk_speed: float = 2.3
var dir: float = -1.0
var stompable: bool = true
var score_value: int = 200
var fusion_reward: float = 10.0
var ammo_drop_chance: float = 0.45
var powerup_drop_chance: float = 0.16
var training_dummy: bool = false
var uses_gravity: bool = true
var patrol_ledge_check: bool = true

var _dead: bool = false
var _squash_timer: float = 0.0
var _invuln_timer: float = 0.0
var _stuck_timer: float = 0.0
var _last_x: float = 0.0

var _col_shape: CollisionShape3D
var _visual: Node3D
var _hurt_area: Area3D

var game_manager: Node = null
var on_fusion_charge: Callable = Callable()
var player_provider: Callable = Callable()

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	reset_physics_interpolation()
	axis_lock_linear_z = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	axis_lock_angular_z = true
	collision_layer = SciFiVisual3D.LAYER_ENEMY
	collision_mask = SciFiVisual3D.LAYER_WORLD
	PlasmaTargetRegistry.register_target(self)
	_last_x = global_position.x

func _exit_tree() -> void:
	PlasmaTargetRegistry.unregister_target(self)

func _setup_box_collider(sz: Vector3, offset: Vector3 = Vector3.ZERO) -> void:
	_col_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = sz
	_col_shape.shape = box
	_col_shape.position = offset
	add_child(_col_shape)

	_hurt_area = Area3D.new()
	_hurt_area.collision_layer = SciFiVisual3D.LAYER_ENEMY
	_hurt_area.collision_mask = SciFiVisual3D.LAYER_PLAYER
	var acol := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = sz + Vector3(0.08, 0.08, 0.2)
	acol.shape = abox
	acol.position = offset
	_hurt_area.add_child(acol)
	add_child(_hurt_area)
	_hurt_area.body_entered.connect(_on_player_touch)

func _is_game_running() -> bool:
	if game_manager and game_manager.has_method("is_running"):
		return game_manager.is_running()
	return true

func _physics_process(delta: float) -> void:
	if _dead:
		if _squash_timer > 0.0:
			_squash_timer -= delta
			if _squash_timer <= 0.0:
				queue_free()
		return

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)

	if not _is_game_running():
		return

	_tick_ai(delta)

func _tick_ai(delta: float) -> void:
	if training_dummy:
		if _visual:
			_visual.rotation_degrees.y = 76.0 if dir > 0.0 else -76.0
		if uses_gravity:
			velocity.y = maxf(MAX_FALL_SPEED, velocity.y + gravity * delta)
			move_and_slide()
			global_position.z = 0.0
		return

	var can_move := true
	if patrol_ledge_check and is_on_floor():
		var lookahead := maxf(0.14, absf(walk_speed) * delta + 0.06)
		if not _has_ground_ahead(dir, lookahead):
			if _has_ground_ahead(-dir, lookahead):
				dir = -dir
				_stuck_timer = 0.0
			else:
				can_move = false

	velocity.x = (dir * walk_speed) if can_move else 0.0
	if uses_gravity:
		velocity.y = maxf(MAX_FALL_SPEED, velocity.y + gravity * delta)
	move_and_slide()
	global_position.z = 0.0

	if is_on_wall():
		dir = -dir
		_stuck_timer = 0.0
	elif patrol_ledge_check and is_on_floor():
		var post_lookahead := maxf(0.14, absf(walk_speed) * delta + 0.06)
		if not _has_ground_ahead(dir, post_lookahead):
			if _has_ground_ahead(-dir, post_lookahead):
				dir = -dir
			else:
				velocity.x = 0.0
	if can_move and absf(global_position.x - _last_x) < 0.01 * walk_speed:
		_stuck_timer += delta
		if _stuck_timer > 0.14:
			dir = -dir
			_stuck_timer = 0.0
	else:
		_stuck_timer = 0.0
	_last_x = global_position.x

	if _visual:
		_visual.rotation_degrees.y = 76.0 if dir > 0.0 else -76.0

	if global_position.y < -12.0:
		queue_free()

func _ground_half_extents() -> Vector2:
	if _col_shape and _col_shape.shape is BoxShape3D:
		var box := _col_shape.shape as BoxShape3D
		return Vector2(box.size.x * 0.5, box.size.y * 0.5)
	return Vector2(0.42, 0.45)

func _has_ground_ahead(check_dir: float = dir, extra_ahead: float = 0.14, max_drop: float = 0.90) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var ext := _ground_half_extents()
	var col_y_off := _col_shape.position.y if _col_shape else 0.0
	var feet_y_rel := col_y_off - ext.y
	var d := 1.0 if check_dir >= 0.0 else -1.0
	var probe_x := d * (ext.x + extra_ahead)
	var origin := global_position + Vector3(probe_x, feet_y_rel + 0.85, 0.0)
	var end := global_position + Vector3(probe_x, feet_y_rel - max_drop, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, end, SciFiVisual3D.LAYER_WORLD)
	var hit := space.intersect_ray(query)
	return not hit.is_empty()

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
			if has_method("is_boss_entity"):
				pc._apply_contact_strike(self, 2, Color(1.0, 0.86, 0.22), true)
			else:
				on_dash_hit(5, pc, false)
			return
		# Stomp check: player falling/above center
		var from_above := (pc.global_position.y > global_position.y + 0.18) and (pc.velocity.y <= 1.2)
		if stompable and from_above:
			_on_stomped_by(pc)
		else:
			pc.take_damage()

func on_player_collision(pc: PlayerController, normal: Vector3) -> void:
	if _dead or not _is_game_running():
		return
	if pc.is_dashing:
		if pc.try_claim_dash_hit(self):
			on_dash_hit(pc.get_dash_damage(), pc, false)
		return
	if pc.is_invincible_active():
		if has_method("is_boss_entity"):
			pc._apply_contact_strike(self, 2, Color(1.0, 0.86, 0.22), true)
		else:
			on_dash_hit(5, pc, false)
		return
	# In Godot CharacterBody3D.move_and_slide, normal.y > 0.45 means player landed ON TOP of enemy
	if stompable and normal.y > 0.45:
		_on_stomped_by(pc)
	else:
		pc.take_damage()

func _on_stomped_by(pc: PlayerController) -> void:
	if training_dummy:
		pc.bounce(7.5)
		RetroAudio.play_stomp()
		return
	pc.bounce(11.5)
	_take_hit(1, true)

func on_dash_hit(dmg: int = 3, pc: Node3D = null, _crit: bool = false) -> void:
	if _dead:
		return
	_invuln_timer = 0.0
	_take_hit(dmg, false)
	if _dead and pc is PhysicsBody3D:
		(pc as PhysicsBody3D).add_collision_exception_with(self)

func on_plasma_hit(dmg: int = 1) -> void:
	if _dead:
		return
	_take_hit(dmg, false)

func on_blast_hit() -> void:
	if _dead:
		return
	_take_hit(99, false)

func on_combiner_crush(combiner: Node3D) -> void:
	if _dead:
		return
	if combiner.has_method("bounce_combiner"):
		combiner.call("bounce_combiner", 12.0)
	_take_hit(99, true)

func _take_hit(dmg: int, from_stomp: bool) -> void:
	if _invuln_timer > 0.0:
		return
	hp -= dmg
	if hp <= 0:
		_die(from_stomp)
	else:
		_invuln_timer = 0.25
		RetroAudio.play_stomp()
		if game_manager and game_manager.has_method("add_score"):
			game_manager.add_score(100, global_position, "ARMOR CRACK!")

func _die(from_stomp: bool) -> void:
	_dead = true
	collision_layer = 0
	PlasmaTargetRegistry.unregister_target(self)
	if _col_shape:
		_col_shape.set_deferred("disabled", true)
	if _hurt_area:
		_hurt_area.set_deferred("monitoring", false)
		_hurt_area.set_deferred("monitorable", false)
	RetroAudio.play_stomp()
	SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(1.0, 0.55, 0.2), 10)
	if game_manager and game_manager.has_method("register_combo_action"):
		game_manager.register_combo_action(score_value, global_position, "+%d" % score_value)
	if not training_dummy and not has_method("is_boss_entity"):
		UpgradeState.record_enemy_kill()
	if on_fusion_charge.is_valid():
		on_fusion_charge.call(fusion_reward)
	var dropped_pu := false
	if (not training_dummy) and (not has_method("is_boss_entity")) and powerup_drop_chance > 0.0 and player_provider.is_valid():
		dropped_pu = PowerupPickup3D.try_drop(get_parent(), global_position, powerup_drop_chance, player_provider, game_manager, on_fusion_charge)
	if not dropped_pu and ammo_drop_chance > 0.0 and player_provider.is_valid():
		AmmoPickup3D.try_drop(get_parent(), global_position, ammo_drop_chance, player_provider)

	if from_stomp and _visual:
		_visual.scale = Vector3(1.25, 0.25, 1.25)
		_squash_timer = 0.45
	else:
		queue_free()
