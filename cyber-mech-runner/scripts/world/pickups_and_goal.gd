class_name PickupsAndGoal
extends RefCounted

class CoinPickup3D extends Area3D:
	var cell_value: int = 1
	var life_time: float = -1.0
	var _collected: bool = false
	var _mesh: Node3D
	var _phase: float = 0.0
	var _sim_t: float = 0.0
	var _base_y: float = 0.0
	var game_manager: Node = null
	var on_fusion_charge: Callable = Callable()
	var player_provider: Callable = Callable()

	func _ready() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		reset_physics_interpolation()
		_base_y = position.y
		_phase = randf_range(0.0, TAU)
		collision_layer = SciFiVisual3D.LAYER_PICKUP
		collision_mask = SciFiVisual3D.LAYER_PLAYER
		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.45
		col.shape = sph
		add_child(col)

		# Unity SciFiVisual3D.AttachEnergyCell: cyan crystal + front-culled outline + steel caps
		var glow_mat := SciFiVisual3D.get_mat("cyan_glow", Color(0.0, 0.9, 1.0), 0.2, 0.85, Color(0.0, 1.2, 1.4))
		var cap_mat := SciFiVisual3D.get_mat("steel_cell", Color(0.22, 0.28, 0.36), 0.7, 0.6)
		var outline_mat := SciFiVisual3D.get_mat("coin_outline_back", Color(0.03, 0.05, 0.10, 1.0))
		if outline_mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			outline_mat.cull_mode = BaseMaterial3D.CULL_FRONT

		_mesh = Node3D.new()
		add_child(_mesh)
		var crystal := SciFiVisual3D.make_box(Vector3(0.42, 0.42, 0.42), glow_mat, false)
		crystal.rotation_degrees = Vector3(45.0, 45.0, 0.0)
		_mesh.add_child(crystal)
		var outline := SciFiVisual3D.make_box(Vector3(0.48, 0.48, 0.48), outline_mat, false)
		outline.rotation_degrees = Vector3(45.0, 45.0, 0.0)
		_mesh.add_child(outline)
		var top_cap := SciFiVisual3D.make_cylinder(0.14, 0.10, cap_mat, false)
		top_cap.position = Vector3(0.0, 0.34, 0.0)
		_mesh.add_child(top_cap)
		var bot_cap := SciFiVisual3D.make_cylinder(0.14, 0.10, cap_mat, false)
		bot_cap.position = Vector3(0.0, -0.34, 0.0)
		_mesh.add_child(bot_cap)
		body_entered.connect(_on_body_entered)

	func _on_body_entered(body: Node3D) -> void:
		if _collected:
			return
		if body is PlayerController or body.has_method("bounce_combiner"):
			_collect()

	func _collect() -> void:
		_collected = true
		var mult := 1
		if game_manager and game_manager.has_method("get_reward_multiplier"):
			mult = maxi(1, int(game_manager.call("get_reward_multiplier")))
		var eff_val := cell_value * mult
		UpgradeState.add_unbanked_cells(eff_val)
		if on_fusion_charge.is_valid():
			on_fusion_charge.call(3.0 * float(cell_value))
		RetroAudio.play_coin()
		if game_manager and game_manager.has_method("add_coin"):
			var txt := "+%d CELL (2X)" % eff_val if mult > 1 else ("+%d CELL (RISK)" % eff_val)
			game_manager.add_coin(eff_val, global_position, txt)
		queue_free()

	func _process(delta: float) -> void:
		if _collected:
			return
		var cutscene_hold := game_manager != null and is_instance_valid(game_manager) and game_manager.has_method("is_cutscene_hold_active") and bool(game_manager.call("is_cutscene_hold_active"))
		if life_time > 0.0 and not cutscene_hold:
			life_time -= delta
			if life_time <= 0.0:
				queue_free()
				return
		if life_time > 0.0 and _mesh:
			_mesh.visible = (life_time > 3.0) or cutscene_hold or (int(life_time * 10.0) % 2 == 0)
		_sim_t += delta
		if _mesh and SciFiVisual3D.is_near_camera_x(self, 22.0):
			_mesh.rotation.y += deg_to_rad(140.0) * delta
			_mesh.position.y = sin(_sim_t * 4.0 + _phase) * 0.12

	func _physics_process(delta: float) -> void:
		if _collected:
			return
		var cutscene_hold := game_manager != null and is_instance_valid(game_manager) and game_manager.has_method("is_cutscene_hold_active") and bool(game_manager.call("is_cutscene_hold_active"))
		var mag_lv := UpgradeState.magnet_level
		if not cutscene_hold and player_provider.is_valid():
			var base_rng := (2.6 + float(mag_lv) * 1.4) if mag_lv > 0 else 0.0
			var query_rng := maxf(base_rng, 11.5 + float(mag_lv) * 1.2)
			var target: Node3D = player_provider.call(global_position, query_rng)
			if is_instance_valid(target) and not bool(target.get("external_cutscene_hold")):
				var has_mag_pu := (target is PlayerController) and (target as PlayerController).has_powerup(PowerupTypes.Kind.MAGNET)
				var eff_rng := (11.5 + float(mag_lv) * 1.2) if has_mag_pu else base_rng
				var dir := (target.global_position - global_position)
				dir.z = 0.0
				var dist := dir.length()
				if eff_rng > 0.0 and dist <= eff_rng:
					var pull_spd := (20.0 + float(mag_lv) * 3.0) if has_mag_pu else (7.0 + float(mag_lv) * 3.0)
					if dist < 0.60:
						_collect()
					elif dist > 0.001:
						SciFiVisual3D.move_pickup_with_collision(self, (dir / dist) * pull_spd * delta, 0.28)


class MushroomPowerup3D extends CharacterBody3D:
	var speed: float = 3.0
	var _dir: float = 1.0
	var _collected: bool = false
	var _area: Area3D
	var _visual: Node3D
	var on_fusion_charge: Callable = Callable()
	var player_provider: Callable = Callable()
	var arena_min_x: float = -1e9
	var arena_max_x: float = 1e9

	func _ready() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		reset_physics_interpolation()
		axis_lock_linear_z = true
		collision_layer = SciFiVisual3D.LAYER_PICKUP
		collision_mask = SciFiVisual3D.LAYER_WORLD | SciFiVisual3D.LAYER_DESTRUCTIBLE | SciFiVisual3D.LAYER_ENEMY
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.68, 0.78, 0.8)
		col.shape = box
		add_child(col)

		# Unity SciFiVisual3D.AttachUpgradeCore: indigo sphere + tilted cyan cube ring
		var indigo_mat := SciFiVisual3D.get_mat("indigo_glow", Color(0.45, 0.35, 1.0), 0.4, 0.85, Color(0.4, 0.3, 1.2))
		var cyan_mat := SciFiVisual3D.get_mat("cyan_glow", Color(0.0, 0.9, 1.0), 0.2, 0.85, Color(0.0, 1.2, 1.4))
		_visual = Node3D.new()
		add_child(_visual)
		var core_sphere := SciFiVisual3D.make_sphere(0.325, indigo_mat, false)
		_visual.add_child(core_sphere)
		var ring := SciFiVisual3D.make_box(Vector3(0.86, 0.14, 0.86), cyan_mat, false)
		ring.rotation_degrees = Vector3(25.0, 0.0, 25.0)
		_visual.add_child(ring)

		_area = Area3D.new()
		_area.collision_layer = SciFiVisual3D.LAYER_PICKUP
		_area.collision_mask = SciFiVisual3D.LAYER_PLAYER
		var acol := CollisionShape3D.new()
		var asph := SphereShape3D.new()
		asph.radius = 0.55
		acol.shape = asph
		_area.add_child(acol)
		add_child(_area)
		_area.body_entered.connect(_on_body_entered)

	func _physics_process(delta: float) -> void:
		if _collected:
			return
		var pulled_by_magnet := false
		if player_provider.is_valid():
			var mag_lv := UpgradeState.magnet_level
			var target: Node3D = player_provider.call(global_position, 10.5 + float(mag_lv) * 1.2)
			if is_instance_valid(target) and target is PlayerController and not bool(target.get("external_cutscene_hold")):
				var pc := target as PlayerController
				if pc.has_powerup(PowerupTypes.Kind.MAGNET):
					var d := pc.global_position - global_position
					d.z = 0.0
					var dist := d.length()
					if dist < 0.72:
						_on_body_entered(pc)
						return
					elif dist > 0.001:
						pulled_by_magnet = true
						velocity = (d / dist) * (12.0 + float(mag_lv) * 2.0)
						move_and_slide()
						global_position.z = 0.0

		if not pulled_by_magnet:
			velocity.x = _dir * speed
			velocity.y = maxf(-20.0, velocity.y - 24.5 * delta)
			move_and_slide()
			global_position.z = 0.0
			if is_on_wall():
				var wall_nx := get_wall_normal().x
				if absf(wall_nx) > 0.2:
					_dir = 1.0 if wall_nx > 0.0 else -1.0
				else:
					_dir = -_dir
			if is_on_floor():
				for ci in get_slide_collision_count():
					var sc := get_slide_collision(ci)
					if sc.get_normal().y > 0.5 and sc.get_collider() is EnemyBase:
						velocity.y = 5.5
						break

		if arena_max_x > arena_min_x:
			if global_position.x <= arena_min_x:
				global_position.x = arena_min_x
				_dir = 1.0
			elif global_position.x >= arena_max_x:
				global_position.x = arena_max_x
				_dir = -1.0
		if _visual:
			_visual.basis = (_visual.basis * Basis.from_euler(Vector3(deg_to_rad(60.0 * delta), deg_to_rad(180.0 * delta), 0.0), EULER_ORDER_ZXY)).orthonormalized()
		if global_position.y < -8.0:
			queue_free()

	func _on_body_entered(body: Node3D) -> void:
		if _collected:
			return
		if body is PlayerController:
			_collected = true
			(body as PlayerController).power_up()
			queue_free()
		elif body.has_method("on_collect_reactor_core"):
			_collected = true
			body.call("on_collect_reactor_core")
			if on_fusion_charge.is_valid():
				on_fusion_charge.call(15.0)
			queue_free()
