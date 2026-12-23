class_name PlasmaBolt3D
extends RefCounted

class PlayerBolt extends Area3D:
	var dir: Vector2 = Vector2.RIGHT
	var speed: float = 18.0
	var damage: int = 1
	var piercing: bool = false
	var homing: bool = false
	var custom_tint: Color = Color(-1.0, -1.0, -1.0)
	var owner_slot: int = 0
	var _life: float = 1.6
	var _active: bool = true
	var _spin_node: Node3D
	var _hit_ids: Dictionary = {}

	func setup(wpos: Vector3, d: Vector2, slot: int, spd: float = 18.0, dmg: int = 1, is_pierce: bool = false, sc: float = 1.0, is_homing: bool = false, tint_col: Color = Color(-1.0, -1.0, -1.0)) -> void:
		position = Vector3(wpos.x, wpos.y, 0.0)
		dir = d.normalized() if d.length_squared() > 0.001 else Vector2.RIGHT
		owner_slot = slot
		speed = spd
		damage = dmg
		piercing = is_pierce
		homing = is_homing
		custom_tint = tint_col
		_hit_ids.clear()
		scale = Vector3.ONE * sc
		rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(atan2(dir.y, dir.x)))

	func _ready() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		reset_physics_interpolation()
		collision_layer = SciFiVisual3D.LAYER_PLAYER_PROJ
		collision_mask = SciFiVisual3D.LAYER_WORLD | SciFiVisual3D.LAYER_ENEMY | SciFiVisual3D.LAYER_DESTRUCTIBLE
		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.25
		col.shape = sph
		add_child(col)

		_spin_node = Node3D.new()
		_spin_node.name = "Bullet3D"
		# Unity PlasmaBolt2D aligns cylinder +Y axis along velocity via -90 deg Z offset
		_spin_node.rotation_degrees = Vector3(0.0, 0.0, -90.0)
		add_child(_spin_node)

		var brass_mat := SciFiVisual3D.get_mat("bullet_brass", Color(0.85, 0.65, 0.22), 0.55, 0.72)
		var steel_mat := SciFiVisual3D.get_mat("bullet_steel", Color(0.55, 0.60, 0.68), 0.60, 0.80)
		var tracer_col := Color(1.0, 0.55, 0.12) if owner_slot == 0 else Color(0.22, 1.0, 0.58)
		var tracer_em := Color(2.2, 0.9, 0.15) if owner_slot == 0 else Color(0.25, 2.0, 0.9)
		if custom_tint.r >= 0.0:
			tracer_col = custom_tint
			tracer_em = Color(custom_tint.r * 2.4, custom_tint.g * 2.4, custom_tint.b * 2.4)
		elif piercing and damage >= 2:
			tracer_col = Color(1.0, 0.72, 0.18)
			tracer_em = Color(3.2, 1.4, 0.25)
		var mat_key := "bullet_tracer_%d_%d_%d" % [owner_slot, 1 if (piercing and damage >= 2) else 0, tracer_col.to_rgba32()]
		var tracer_mat := SciFiVisual3D.get_mat(mat_key, tracer_col, 0.2, 0.9, tracer_em)
		var trail_mat := SciFiVisual3D.create_unlit_mat(Color(tracer_col.r, tracer_col.g, tracer_col.b, 0.55), true, true, 1.8)

		var tracer_base := SciFiVisual3D.make_cylinder(0.055, 0.10, tracer_mat, false)
		tracer_base.position = Vector3(0.0, -0.22, 0.0)
		_spin_node.add_child(tracer_base)

		var casing := SciFiVisual3D.make_cylinder(0.065, 0.28, brass_mat, false)
		casing.position = Vector3(0.0, -0.06, 0.0)
		_spin_node.add_child(casing)

		var slug := SciFiVisual3D.make_cylinder(0.055, 0.16, steel_mat, false)
		slug.position = Vector3(0.0, 0.10, 0.0)
		_spin_node.add_child(slug)

		var tip := SciFiVisual3D.make_sphere(0.0525, steel_mat, false)
		tip.scale = Vector3(1.0, 1.52, 1.0)
		tip.position = Vector3(0.0, 0.20, 0.0)
		_spin_node.add_child(tip)

		var trail := SciFiVisual3D.make_cone(0.005, 0.048, 0.72, trail_mat)
		trail.position = Vector3(0.0, -0.60, 0.0)
		_spin_node.add_child(trail)

		body_entered.connect(_on_hit)
		area_entered.connect(_on_area_hit)

	func _physics_process(delta: float) -> void:
		if not _active:
			return
		_life -= delta
		if _life <= 0.0:
			_recycle()
			return
		if homing:
			_steer_toward_target(delta)
		global_position += Vector3(dir.x, dir.y, 0.0) * speed * delta
		if _spin_node:
			_spin_node.rotate_object_local(Vector3.UP, deg_to_rad(1440.0) * delta)

	func _steer_toward_target(delta: float) -> void:
		var best: Node3D = null
		var best_d := 16.0
		for t in PlasmaTargetRegistry.get_targets():
			if not is_instance_valid(t):
				continue
			if "_dead" in t and bool(t.get("_dead")):
				continue
			var id := t.get_instance_id()
			if _hit_ids.has(id):
				continue
			var dv := Vector2(t.global_position.x - global_position.x, t.global_position.y + 0.55 - global_position.y)
			var d := dv.length()
			if d < best_d and d > 0.2:
				best_d = d
				best = t
		if best != null:
			var desired := Vector2(best.global_position.x - global_position.x, best.global_position.y + 0.55 - global_position.y).normalized()
			var ang_diff := dir.angle_to(desired)
			var max_turn := deg_to_rad(220.0) * delta
			dir = dir.rotated(clampf(ang_diff, -max_turn, max_turn)).normalized()
			rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(atan2(dir.y, dir.x)))

	func _on_area_hit(area: Area3D) -> void:
		_handle_hit(area)

	func _on_hit(body: Node3D) -> void:
		_handle_hit(body)

	func _handle_hit(target: Node) -> void:
		if not _active or target == null:
			return
		if target is PlayerController or target.has_method("bounce_combiner"):
			return
		if target is PickupsAndGoal.MushroomPowerup3D or target is PowerupPickup3D:
			return

		if target.has_meta("crit_boss"):
			var cb_var: Variant = target.get_meta("crit_boss")
			if cb_var is Node and is_instance_valid(cb_var):
				var boss_node := cb_var as Node
				if boss_node.has_method("on_plasma_crit_hit"):
					boss_node.call("on_plasma_crit_hit", damage)
				elif boss_node.has_method("on_plasma_hit"):
					boss_node.call("on_plasma_hit", damage)
				SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(1.0, 0.85, 0.25), 7)
				_recycle()
				return

		var hit_node: Node = null
		if target.has_method("on_plasma_hit") or target.has_method("on_plasma_hit_from"):
			hit_node = target
		elif target is Area3D and target.get_parent() and (target.get_parent().has_method("on_plasma_hit") or target.get_parent().has_method("on_plasma_hit_from")):
			hit_node = target.get_parent()

		if hit_node != null:
			var iid := hit_node.get_instance_id()
			if _hit_ids.has(iid):
				return
			_hit_ids[iid] = true
			if "_dead" in hit_node and bool(hit_node.get("_dead")):
				return
			if hit_node.has_method("on_plasma_hit_from"):
				hit_node.call("on_plasma_hit_from", damage, global_position, dir)
			else:
				hit_node.call("on_plasma_hit", damage)
			SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(0.2, 0.95, 1.0), 6)
			if not piercing or hit_node.has_method("is_boss_entity"):
				_recycle()
			return

		# Solid wall/ground/pipe
		SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(0.2, 0.95, 1.0), 4)
		_recycle()

	func _recycle() -> void:
		_active = false
		queue_free()


class EnemyOrb extends Area3D:
	var dir: Vector2 = Vector2.LEFT
	var speed: float = 6.2
	var gravity_scale: float = 0.0
	var _vel: Vector2 = Vector2.LEFT
	var _life: float = 3.0
	var _active: bool = true

	func setup(wpos: Vector3, d: Vector2, spd: float = 6.2, col: Color = Color(1.0, 0.22, 0.28), sc: float = 0.36, grav_scale: float = 0.0) -> void:
		position = Vector3(wpos.x, wpos.y, 0.0)
		dir = d.normalized() if d.length_squared() > 0.001 else Vector2.LEFT
		speed = spd
		gravity_scale = grav_scale
		_vel = dir * speed
		scale = Vector3.ONE * sc
		set_meta("orb_col", col)

	func _ready() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		reset_physics_interpolation()
		collision_layer = SciFiVisual3D.LAYER_ENEMY_PROJ
		collision_mask = SciFiVisual3D.LAYER_WORLD | SciFiVisual3D.LAYER_PLAYER
		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.22
		col.shape = sph
		add_child(col)

		var orb_col: Color = get_meta("orb_col", Color(1.0, 0.22, 0.28))
		var outer_mat := SciFiVisual3D.create_unlit_mat(Color(orb_col.r, orb_col.g, orb_col.b, 0.88), true, true, 2.2)
		var core_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.94, 0.70, 0.96), true, true, 3.2)
		add_child(SciFiVisual3D.make_sphere(0.48, outer_mat, false))
		add_child(SciFiVisual3D.make_sphere(0.28, core_mat, false))
		body_entered.connect(_on_hit)

	func _physics_process(delta: float) -> void:
		if not _active:
			return
		_life -= delta
		if _life <= 0.0:
			_active = false
			queue_free()
			return
		if gravity_scale != 0.0:
			_vel.y -= 9.81 * gravity_scale * delta
		global_position += Vector3(_vel.x, _vel.y, 0.0) * delta

	func _on_hit(body: Node3D) -> void:
		if not _active or body == null:
			return
		if body is PlayerController:
			(body as PlayerController).take_damage()
			_active = false
			queue_free()
		elif body.has_method("take_hazard_hit"):
			body.call("take_hazard_hit")
			_active = false
			queue_free()
		elif body is StaticBody3D:
			_active = false
			queue_free()
