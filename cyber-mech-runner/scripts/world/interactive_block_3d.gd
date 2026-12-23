class_name InteractiveBlock3D
extends StaticBody3D

enum BlockKind {
	QUESTION_COIN = 0,
	QUESTION_MUSHROOM = 1,
	BRICK = 2,
}

var kind: BlockKind = BlockKind.BRICK
var coin_count: int = 1
var biome: int = 0
var game_manager: Node = null
var on_fusion_charge: Callable = Callable()
var on_spawn_powerup: Callable = Callable()
var on_spawn_timed_powerup: Callable = Callable()

var _used: bool = false
var _cracked: bool = false
var _rest_pos: Vector3
var _bump_t: float = 0.0
var _bumping: bool = false
var _visual: Node3D
var _core_spin: Node3D
var _used_lock: MeshInstance3D

func setup(pos: Vector3, b_kind: BlockKind, b_biome: int = 0, coins: int = 1) -> void:
	position = pos
	_rest_pos = pos
	kind = b_kind
	biome = b_biome
	coin_count = coins

func set_theme_biome(b_biome: int) -> void:
	biome = clampi(b_biome, 0, 4)
	set_meta("terrain_biome", biome)
	if kind == BlockKind.BRICK and _visual:
		TerrainVisual3D.remap_model_materials(_visual, biome)
		if _cracked:
			var mortar := _visual.find_child("CB_MortarCore", true, false) as MeshInstance3D
			if mortar:
				mortar.material_override = SciFiVisual3D.get_mat("brick_crack", Color(1.0, 0.36, 0.06), 0.1, 0.9, Color(3.6, 0.95, 0.12))

func set_theme_blend(from_biome: int, to_biome: int, t: float) -> void:
	if kind == BlockKind.BRICK and _visual:
		TerrainVisual3D.remap_model_materials_blended(_visual, from_biome, to_biome, t, "tr_brick")
		if _cracked:
			var mortar := _visual.find_child("CB_MortarCore", true, false) as MeshInstance3D
			if mortar:
				mortar.material_override = SciFiVisual3D.get_mat("brick_crack", Color(1.0, 0.36, 0.06), 0.1, 0.9, Color(3.6, 0.95, 0.12))

func _ready() -> void:
	_rest_pos = position
	set_meta("terrain_biome", clampi(biome, 0, 4))
	collision_layer = SciFiVisual3D.LAYER_WORLD | SciFiVisual3D.LAYER_DESTRUCTIBLE
	collision_mask = 0
	PlasmaTargetRegistry.register_target(self)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.0, 1.2)
	col.shape = box
	add_child(col)

	var model_name := "CyberBrick"
	if kind == BlockKind.QUESTION_COIN:
		model_name = "SupplyPod"
	elif kind == BlockKind.QUESTION_MUSHROOM:
		model_name = "UpgradePod"

	_visual = SciFiVisual3D.instantiate_model(model_name)
	if _visual:
		add_child(_visual)
		if kind == BlockKind.BRICK:
			TerrainVisual3D.remap_model_materials(_visual, biome)
		elif kind == BlockKind.QUESTION_COIN:
			_core_spin = _visual.find_child("SP_CoreSpin", true, false) as Node3D
		elif kind == BlockKind.QUESTION_MUSHROOM:
			_core_spin = _visual.find_child("UP_CoreSpin", true, false) as Node3D
	else:
		var mat := SciFiVisual3D.get_mat("block_fb_%d" % kind, Color(0.85, 0.55, 0.15) if kind != BlockKind.BRICK else Color(0.32, 0.36, 0.42), 0.4, 0.6)
		_visual = SciFiVisual3D.make_box(Vector3(0.96, 0.96, 0.96), mat, true)
		add_child(_visual)

func _exit_tree() -> void:
	PlasmaTargetRegistry.unregister_target(self)

func _process(delta: float) -> void:
	if _core_spin and not _used:
		var t := Time.get_ticks_msec() * 0.0036
		if kind == BlockKind.QUESTION_COIN:
			_core_spin.rotation_degrees.y += 115.0 * delta
		else:
			_core_spin.rotation_degrees += Vector3(24.0, 130.0, 18.0) * delta
		_core_spin.position.y = sin(t + _rest_pos.x * 0.7) * 0.032

	if _bumping:
		_bump_t += delta
		if _bump_t < 0.07:
			var u := _bump_t / 0.07
			position.y = _rest_pos.y + Ease.out_cubic(u) * 0.28
		elif _bump_t < 0.15:
			var u := (_bump_t - 0.07) / 0.08
			position.y = _rest_pos.y + (1.0 - Ease.out_cubic(u)) * 0.28
		else:
			position = _rest_pos
			_bumping = false

func hit_from_below(player: Node3D) -> void:
	if _used:
		RetroAudio.play_bump()
		return
	_bumping = true
	_bump_t = 0.0

	if kind == BlockKind.BRICK:
		var strong := false
		if player is PlayerController:
			strong = (player as PlayerController).is_super
		elif player.has_method("bounce_combiner"):
			strong = true
		if strong or _cracked:
			break_brick()
		else:
			_cracked = true
			RetroAudio.play_bump()
			if _visual:
				var hot_core := SciFiVisual3D.get_mat("brick_crack", Color(1.0, 0.36, 0.06), 0.1, 0.9, Color(3.6, 0.95, 0.12))
				var mortar := _visual.find_child("CB_MortarCore", true, false) as MeshInstance3D
				if mortar:
					mortar.material_override = hot_core
				var shell := _visual.find_child("CB_Shell", true, false) as Node3D
				if shell:
					shell.position += Vector3(0.02, 0.0, -0.015)
					shell.rotation_degrees.y = 2.2
				else:
					_visual.rotation_degrees.z = 5.0
	elif kind == BlockKind.QUESTION_COIN:
		coin_count -= 1
		var mult := 1
		if game_manager and game_manager.has_method("get_reward_multiplier"):
			mult = maxi(1, int(game_manager.call("get_reward_multiplier")))
		UpgradeState.add_unbanked_cells(mult)
		if on_fusion_charge.is_valid():
			on_fusion_charge.call(4.0)
		RetroAudio.play_coin()
		if game_manager and game_manager.has_method("add_coin"):
			var txt := "+%d CELL (2X)" % mult if mult > 1 else ("+%d CELL" % mult)
			game_manager.add_coin(mult, _rest_pos + Vector3(0.0, 1.4, 0.0), txt)
		if coin_count <= 0:
			_mark_used()
	elif kind == BlockKind.QUESTION_MUSHROOM:
		_mark_used()
		RetroAudio.play_powerup()
		if on_spawn_powerup.is_valid():
			on_spawn_powerup.call(_rest_pos + Vector3(0.0, 1.18, 0.0))

func on_dash_hit(_dmg: int = 3, _pc: Node3D = null, _crit: bool = false) -> void:
	if kind == BlockKind.BRICK:
		break_brick()

func on_plasma_hit(_dmg: int = 1) -> void:
	if kind == BlockKind.BRICK:
		break_brick()

func on_blast_hit() -> void:
	if kind == BlockKind.BRICK:
		break_brick()

func break_brick() -> void:
	if _used:
		return
	_used = true
	collision_layer = 0
	PlasmaTargetRegistry.unregister_target(self)
	RetroAudio.play_brick_break()
	SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(1.0, 0.65, 0.25), 10)
	if on_fusion_charge.is_valid():
		on_fusion_charge.call(5.0)
	if game_manager and game_manager.has_method("register_combo_action"):
		game_manager.register_combo_action(50, global_position, "+50")
	if on_spawn_timed_powerup.is_valid() and randf() < 0.14:
		on_spawn_timed_powerup.call(global_position + Vector3(0.0, 0.35, 0.0), -1, false)
	queue_free()

func _mark_used() -> void:
	_used = true
	var pod_used := SciFiVisual3D.get_mat("pod_used", Color(0.14, 0.17, 0.24), 0.5, 0.4)
	var pod_dim := SciFiVisual3D.get_mat("pod_dim", Color(0.25, 0.30, 0.38), 0.3, 0.3)
	if _visual:
		for m in _visual.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh:
				for s in mi.mesh.get_surface_count():
					var mat := mi.get_active_material(s)
					if mat == null:
						continue
					var mn := mat.resource_name
					if mn.contains("Glow"):
						mi.set_surface_override_material(s, pod_dim)
					elif mn.contains("TealArmor") or mn.contains("Crimson") or mn.contains("Gold"):
						mi.set_surface_override_material(s, pod_used)
	_used_lock = SciFiVisual3D.make_box(Vector3(0.66, 0.42, 0.66), pod_used, false)
	add_child(_used_lock)
