class_name AmmoPickup3D
extends Area3D

var ammo_amount: int = 5
var persistent: bool = false
var _life: float = 12.0
var _collected: bool = false
var _mesh: Node3D
var _phase: float = 0.0
var _sim_t: float = 0.0
var _target_y: float = 0.0
var _has_target_y: bool = false
var player_provider: Callable = Callable()
var game_manager: Node = null

func setup(pos: Vector3, amount: int = 5, is_persistent: bool = false) -> void:
	position = Vector3(pos.x, pos.y, 0.0)
	ammo_amount = amount
	persistent = is_persistent

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	collision_layer = SciFiVisual3D.LAYER_PICKUP
	collision_mask = SciFiVisual3D.LAYER_PLAYER
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.55
	col.shape = sph
	add_child(col)

	_phase = randf_range(0.0, TAU)
	_mesh = Node3D.new()
	add_child(_mesh)
	# Unity SciFiVisual3D.AttachAmmoPack: dark deck box + dual cyan glow cells
	var dark_mat := SciFiVisual3D.get_mat("deck_ammo", Color(0.11, 0.15, 0.23), 0.6, 0.6)
	var cyan_mat := SciFiVisual3D.get_mat("cyan_glow", Color(0.0, 0.9, 1.0), 0.2, 0.85, Color(0.0, 1.2, 1.4))
	var crate := SciFiVisual3D.make_box(Vector3(0.55, 0.38, 0.38), dark_mat, false)
	_mesh.add_child(crate)
	for dx in [-0.12, 0.12]:
		var cell := SciFiVisual3D.make_cylinder(0.07, 0.44, cyan_mat, false)
		cell.position = Vector3(dx, 0.06, 0.0)
		_mesh.add_child(cell)
	if not persistent:
		var res := SciFiVisual3D.resolve_pickup_settle_y(self, 0.28, 0.26, 10.0)
		var sp: Vector3 = res["start_pos"]
		if is_inside_tree():
			global_position = Vector3(sp.x, sp.y, 0.0)
		if bool(res["hit"]):
			_target_y = float(res["target_y"])
			_has_target_y = true
	reset_physics_interpolation()
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if _collected:
		return
	if body is PlayerController:
		_collect(body as PlayerController)
	elif body.has_method("on_collect_ammo"):
		_collected = true
		body.call("on_collect_ammo", ammo_amount)
		RetroAudio.play_ammo_pickup()
		queue_free()

func _collect(pc: PlayerController) -> void:
	_collected = true
	pc.add_ammo(ammo_amount)
	RetroAudio.play_ammo_pickup()
	if pc.game_manager and pc.game_manager.has_method("spawn_float_text"):
		pc.game_manager.spawn_float_text("+%d AMMO" % ammo_amount, global_position + Vector3(0, 0.6, 0), Color(0.3, 1.0, 0.55))
	queue_free()

func _is_cutscene_hold() -> bool:
	if game_manager != null and is_instance_valid(game_manager) and game_manager.has_method("is_cutscene_hold_active"):
		return bool(game_manager.call("is_cutscene_hold_active"))
	var n: Node = get_parent()
	while n != null:
		if n.has_method("is_cutscene_hold_active"):
			game_manager = n
			return bool(n.call("is_cutscene_hold_active"))
		n = n.get_parent()
	return false

func _process(delta: float) -> void:
	if _collected:
		return
	var cutscene_hold := _is_cutscene_hold()
	if not persistent and not cutscene_hold:
		_life -= delta
		if _life <= 0.0:
			queue_free()
			return
	_sim_t += delta
	if _mesh:
		_mesh.position.y = sin(_sim_t * 5.0 + _phase) * 0.12
		_mesh.rotation.y += deg_to_rad(150.0) * delta

func _physics_process(delta: float) -> void:
	if _collected:
		return
	var cutscene_hold := _is_cutscene_hold()
	var mag_lv := UpgradeState.magnet_level
	if not cutscene_hold and player_provider.is_valid():
		var base_rng := (2.6 + float(mag_lv) * 1.4) if mag_lv > 0 else 0.0
		var query_rng := maxf(base_rng, 11.5 + float(mag_lv) * 1.2)
		var target: Node3D = player_provider.call(global_position, query_rng)
		if is_instance_valid(target) and not bool(target.get("external_cutscene_hold")):
			var has_mag_pu := (target is PlayerController) and (target as PlayerController).has_powerup(PowerupTypes.Kind.MAGNET)
			var eff_rng := (11.5 + float(mag_lv) * 1.2) if has_mag_pu else base_rng
			var dir := target.global_position - global_position
			dir.z = 0.0
			var dist := dir.length()
			if eff_rng > 0.0 and dist <= eff_rng:
				var pull_spd := (20.0 + float(mag_lv) * 3.0) if has_mag_pu else (7.0 + float(mag_lv) * 3.0)
				if dist < 0.65:
					_on_body_entered(target)
					return
				elif dist > 0.001:
					SciFiVisual3D.move_pickup_with_collision(self, (dir / dist) * pull_spd * delta, 0.28)
					_has_target_y = false
					return

	if not cutscene_hold and _has_target_y and absf(global_position.y - _target_y) > 0.01:
		var next_y := move_toward(global_position.y, _target_y, 7.5 * delta)
		SciFiVisual3D.move_pickup_with_collision(self, Vector3(0.0, next_y - global_position.y, 0.0), 0.28)

static func try_drop(parent: Node, world_pos: Vector3, base_chance: float, p_provider: Callable) -> void:
	var eff_chance := clampf(base_chance + float(UpgradeState.capacitor_level) * 0.12, 0.0, 1.0)
	if randf() > eff_chance:
		return
	var amt := randi_range(4, 6) + UpgradeState.capacitor_level * 2
	var drop := AmmoPickup3D.new()
	drop.setup(Vector3(world_pos.x, world_pos.y + 0.35, 0.0), amt, false)
	drop.player_provider = p_provider
	parent.add_child(drop)
