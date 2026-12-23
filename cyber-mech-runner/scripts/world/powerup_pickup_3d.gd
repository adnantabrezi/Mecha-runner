class_name PowerupPickup3D
extends Area3D

var powerup_kind: int = PowerupTypes.Kind.OVERDRIVE
var duration_override: float = -1.0
var persistent: bool = true
var settle_to_ground: bool = false

var _life: float = 14.0
var _collected: bool = false
var _mesh: Node3D
var _outer_ring: Node3D
var _core: Node3D
var _label: Label3D
var _phase: float = 0.0
var _sim_t: float = 0.0
var _base_y: float = 0.0
var _target_y: float = 0.0
var _has_target_y: bool = false

var game_manager: Node = null
var on_fusion_charge: Callable = Callable()
var player_provider: Callable = Callable()

func setup(pos: Vector3, kind: int = -1, is_persistent: bool = true, drop_settle: bool = false, dur_override: float = -1.0, life_override: float = -1.0) -> void:
	position = Vector3(pos.x, pos.y, 0.0)
	powerup_kind = kind if PowerupTypes.SPECS.has(kind) else PowerupTypes.pick_weighted_kind()
	persistent = is_persistent
	settle_to_ground = drop_settle
	duration_override = dur_override
	if life_override > 0.0:
		_life = life_override

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_base_y = position.y
	_target_y = _base_y
	_phase = randf_range(0.0, TAU)
	collision_layer = SciFiVisual3D.LAYER_PICKUP
	collision_mask = SciFiVisual3D.LAYER_PLAYER

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.65
	col.shape = sph
	add_child(col)

	_build_visual()

	if settle_to_ground:
		_compute_ground_settle()
	reset_physics_interpolation()

	body_entered.connect(_on_body_entered)

func _compute_ground_settle() -> void:
	var res := SciFiVisual3D.resolve_pickup_settle_y(self, 0.46, 0.44, 10.0)
	var sp: Vector3 = res["start_pos"]
	if is_inside_tree():
		global_position = Vector3(sp.x, sp.y, 0.0)
		_base_y = global_position.y
	if bool(res["hit"]):
		_target_y = float(res["target_y"])
		_has_target_y = true
	else:
		_target_y = clampf(_base_y, 0.2, 2.4)
		_has_target_y = true

func _build_visual() -> void:
	var spec := PowerupTypes.get_spec(powerup_kind)
	var col_main: Color = spec["color"]
	var col_glow: Color = spec["glow"]
	var key_id: String = str(spec["id"])

	var neon_mat := SciFiVisual3D.get_mat("pu_neon_" + key_id, col_main, 0.2, 0.92, col_glow)
	var dark_mat := SciFiVisual3D.get_mat("pu_dark_frame", Color(0.08, 0.12, 0.18), 0.72, 0.62)
	var white_mat := SciFiVisual3D.get_mat("pu_core_white", Color(0.92, 0.98, 1.0), 0.1, 0.92, Color(1.5, 1.7, 1.9))

	_mesh = Node3D.new()
	add_child(_mesh)

	# Outer rotating cyber ring + dark backing ring for high contrast
	_outer_ring = Node3D.new()
	_mesh.add_child(_outer_ring)
	var back_ring := SciFiVisual3D.make_torus(0.45, 0.56, dark_mat, 24)
	back_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_outer_ring.add_child(back_ring)

	var glow_ring := SciFiVisual3D.make_torus(0.47, 0.54, neon_mat, 24)
	glow_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	glow_ring.position = Vector3(0.0, 0.0, 0.02)
	_outer_ring.add_child(glow_ring)

	# 4 small node caps around the halo ring
	for i in 4:
		var a := float(i) * PI * 0.5
		var cap := SciFiVisual3D.make_box(Vector3(0.11, 0.11, 0.16), white_mat if i % 2 == 0 else neon_mat, false)
		cap.position = Vector3(cos(a) * 0.51, sin(a) * 0.51, 0.0)
		cap.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(a) + 45.0)
		_outer_ring.add_child(cap)

	# Distinct 3D inner silhouette per powerup type
	_core = Node3D.new()
	_mesh.add_child(_core)
	match powerup_kind:
		PowerupTypes.Kind.OVERDRIVE:
			# Triple plasma barrel / bolt fan
			for idx in [-1, 0, 1]:
				var ang := float(idx) * 22.0
				var bolt := SciFiVisual3D.make_cone(0.09, 0.01, 0.44 if idx == 0 else 0.34, white_mat if idx == 0 else neon_mat)
				bolt.position = Vector3(float(idx) * 0.14, 0.04, 0.0)
				bolt.rotation_degrees = Vector3(0.0, 0.0, -ang)
				_core.add_child(bolt)
			var base_orb := SciFiVisual3D.make_sphere(0.15, neon_mat, false)
			base_orb.position = Vector3(0.0, -0.14, 0.0)
			_core.add_child(base_orb)
		PowerupTypes.Kind.HYPER:
			# Twin stacked upward/forward turbo chevrons + emerald jet crystal
			for row in [-0.10, 0.12]:
				var wing_l := SciFiVisual3D.make_box(Vector3(0.24, 0.09, 0.12), neon_mat, false)
				wing_l.position = Vector3(-0.08, row, 0.0)
				wing_l.rotation_degrees = Vector3(0.0, 0.0, 32.0)
				_core.add_child(wing_l)
				var wing_r := SciFiVisual3D.make_box(Vector3(0.24, 0.09, 0.12), white_mat if row > 0.0 else neon_mat, false)
				wing_r.position = Vector3(0.08, row, 0.0)
				wing_r.rotation_degrees = Vector3(0.0, 0.0, -32.0)
				_core.add_child(wing_r)
		PowerupTypes.Kind.AEGIS:
			# Armored golden octahedron shield core + inner tilted ring
			var diamond := SciFiVisual3D.make_box(Vector3(0.32, 0.32, 0.32), neon_mat, false)
			diamond.rotation_degrees = Vector3(45.0, 45.0, 0.0)
			_core.add_child(diamond)
			var inner_ring := SciFiVisual3D.make_torus(0.26, 0.31, white_mat, 20)
			inner_ring.rotation_degrees = Vector3(35.0, 35.0, 0.0)
			_core.add_child(inner_ring)
		PowerupTypes.Kind.MAGNET:
			# U-shaped cyber magnet with bright cyan pole tips
			var cyan_tip := SciFiVisual3D.get_mat("pu_mag_tip", Color(0.18, 0.96, 1.0), 0.2, 0.92, Color(0.35, 2.0, 2.4))
			var bridge := SciFiVisual3D.make_box(Vector3(0.42, 0.12, 0.14), neon_mat, false)
			bridge.position = Vector3(0.0, -0.18, 0.0)
			_core.add_child(bridge)
			for sx in [-0.15, 0.15]:
				var arm := SciFiVisual3D.make_box(Vector3(0.12, 0.28, 0.14), neon_mat, false)
				arm.position = Vector3(sx, -0.02, 0.0)
				_core.add_child(arm)
				var tip := SciFiVisual3D.make_box(Vector3(0.13, 0.12, 0.15), cyan_tip, false)
				tip.position = Vector3(sx, 0.16, 0.0)
				_core.add_child(tip)
		_:
			# 2X Overclock: twin interlocking glowing diamond crystals
			var p1 := SciFiVisual3D.make_box(Vector3(0.30, 0.30, 0.14), neon_mat, false)
			p1.rotation_degrees = Vector3(0.0, 0.0, 45.0)
			_core.add_child(p1)
			var p2 := SciFiVisual3D.make_box(Vector3(0.20, 0.20, 0.20), white_mat, false)
			p2.rotation_degrees = Vector3(45.0, 45.0, 0.0)
			_core.add_child(p2)

	# Crisp mini label above the pod
	_label = Label3D.new()
	_label.text = str(spec["world_tag"])
	_label.font_size = 30
	_label.pixel_size = 0.0085
	_label.position = Vector3(0.0, 0.78, 0.15)
	_label.modulate = col_main.lerp(Color.WHITE, 0.25)
	_label.outline_size = 7
	_label.outline_modulate = Color(0.02, 0.04, 0.08, 0.95)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_mesh.add_child(_label)

func _on_body_entered(body: Node3D) -> void:
	if _collected:
		return
	if body is PlayerController:
		_collect_for_player(body as PlayerController)
	elif body.has_method("on_collect_timed_powerup"):
		var dur := duration_override if duration_override > 0.0 else PowerupTypes.get_duration(powerup_kind)
		_collected = true
		body.call("on_collect_timed_powerup", powerup_kind, dur)
		_play_collect_feedback(dur)
		queue_free()

func _collect_for_player(pc: PlayerController) -> void:
	if pc.is_dead or pc.is_downed or pc.is_suspended_in_fusion:
		return
	_collected = true
	var dur := duration_override if duration_override > 0.0 else PowerupTypes.get_duration(powerup_kind)
	pc.activate_powerup(powerup_kind, dur)
	_play_collect_feedback(dur)
	queue_free()

func _play_collect_feedback(dur: float) -> void:
	var spec := PowerupTypes.get_spec(powerup_kind)
	var col: Color = spec["color"]
	if powerup_kind == PowerupTypes.Kind.AEGIS:
		RetroAudio.play_shield_up()
	else:
		RetroAudio.play_powerup()
	SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, col, 14)
	if on_fusion_charge.is_valid():
		on_fusion_charge.call(12.0)
	if game_manager and game_manager.has_method("add_score"):
		game_manager.add_score(250, global_position + Vector3(0.0, 0.45, 0.0), "%s! %.0fs" % [str(spec["world_tag"]), dur], col)

func _process(delta: float) -> void:
	if _collected:
		return
	var cutscene_hold := game_manager != null and is_instance_valid(game_manager) and game_manager.has_method("is_cutscene_hold_active") and bool(game_manager.call("is_cutscene_hold_active"))
	if not persistent and not cutscene_hold:
		_life -= delta
		if _life <= 0.0:
			queue_free()
			return
	if not persistent and _mesh:
		_mesh.visible = (_life > 3.0) or cutscene_hold or (int(_life * 10.0) % 2 == 0)

	_sim_t += delta
	if _mesh and SciFiVisual3D.is_near_camera_x(self, 24.0):
		_mesh.position.y = sin(_sim_t * 3.8 + _phase) * 0.14
		if _outer_ring:
			_outer_ring.rotation.y += deg_to_rad(110.0) * delta
			_outer_ring.rotation.z += deg_to_rad(45.0) * delta
		if _core:
			_core.rotation.y -= deg_to_rad(140.0) * delta

func _physics_process(delta: float) -> void:
	if _collected:
		return
	var cutscene_hold := game_manager != null and is_instance_valid(game_manager) and game_manager.has_method("is_cutscene_hold_active") and bool(game_manager.call("is_cutscene_hold_active"))
	if not cutscene_hold and player_provider.is_valid():
		var mag_lv := UpgradeState.magnet_level
		var query_rng := 10.5
		var target: Node3D = player_provider.call(global_position, query_rng)
		if is_instance_valid(target) and not bool(target.get("external_cutscene_hold")):
			var has_mag_pu: bool = (target is PlayerController) and (target as PlayerController).has_powerup(PowerupTypes.Kind.MAGNET)
			var base_rng := (2.4 + float(mag_lv) * 1.2) if mag_lv > 0 else 0.0
			var dir := target.global_position - global_position
			dir.z = 0.0
			var dist := dir.length()
			var eff_rng := (10.5 + float(mag_lv) * 1.2) if has_mag_pu else base_rng
			if eff_rng > 0.0 and dist <= eff_rng:
				if dist < 0.72:
					_on_body_entered(target)
					return
				elif dist > 0.001:
					var pull_spd := (18.0 + float(mag_lv) * 2.5) if has_mag_pu else (6.5 + float(mag_lv) * 2.5)
					SciFiVisual3D.move_pickup_with_collision(self, (dir / dist) * pull_spd * delta, 0.46)
					_base_y = global_position.y
					_target_y = _base_y
					return

	if not cutscene_hold and _has_target_y and absf(global_position.y - _target_y) > 0.01:
		var next_y := move_toward(global_position.y, _target_y, 7.5 * delta)
		SciFiVisual3D.move_pickup_with_collision(self, Vector3(0.0, next_y - global_position.y, 0.0), 0.46)
		_base_y = global_position.y

static func try_drop(parent: Node, world_pos: Vector3, base_chance: float, p_provider: Callable, gm: Node = null, fusion_cb: Callable = Callable(), rng: RandomNumberGenerator = null) -> bool:
	if parent == null or not is_instance_valid(parent):
		return false
	var roll := rng.randf() if rng != null else randf()
	if roll > base_chance:
		return false
	var drop := PowerupPickup3D.new()
	var kind := PowerupTypes.pick_weighted_kind(rng)
	drop.setup(Vector3(world_pos.x, world_pos.y + 0.45, 0.0), kind, false, true)
	drop.player_provider = p_provider
	drop.game_manager = gm
	drop.on_fusion_charge = fusion_cb
	parent.add_child(drop)
	return true
