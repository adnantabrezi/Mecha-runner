class_name BossArenaSupplyDirector
extends RefCounted

var arena_min_x: float = 0.0
var arena_max_x: float = 46.0
var ground_top_y: float = -1.5
var parent: Node = null
var game_manager: Node = null
var player_provider: Callable = Callable()
var all_players_provider: Callable = Callable()
var on_fusion_charge: Callable = Callable()
var accent_color: Color = Color(0.20, 0.96, 1.0)
var manage_ammo_and_core: bool = true

var _powerup_timer: float = 2.2
var _shield_orb_timer: float = 5.5
var _cell_arc_timer: float = 4.0
var _core_timer: float = 12.0
var _ammo_timer: float = 2.0
var _last_pu_kind: int = -1
var _spawn_side_seq: int = 0
var _arc_high_toggle: bool = false

var _active_powerups: Array[Node] = []
var _active_shield_orbs: Array[Node] = []
var _active_cores: Array[Node] = []
var _active_ammos: Array[Node] = []
var _active_cells: Array[Node] = []

func configure(
	p_parent: Node,
	a_min: float,
	a_max: float,
	g_top_y: float,
	gm: Node,
	p_provider: Callable,
	all_p_provider: Callable,
	fusion_cb: Callable,
	col: Color = Color(0.20, 0.96, 1.0),
	p_manage_ammo_and_core: bool = true
) -> void:
	parent = p_parent
	arena_min_x = a_min
	arena_max_x = a_max
	ground_top_y = g_top_y
	game_manager = gm
	player_provider = p_provider
	all_players_provider = all_p_provider
	on_fusion_charge = fusion_cb
	accent_color = col
	manage_ammo_and_core = p_manage_ammo_and_core

func tick(delta: float, boss_x: float, enraged: bool) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	_prune(_active_powerups)
	_prune(_active_shield_orbs)
	_prune(_active_cores)
	_prune(_active_ammos)
	_prune(_active_cells)

	var players := _get_living_players()
	var tempo_mult := 1.25 if (enraged or CoopSessionConfig.is_coop) else 1.0

	# 1. Timed Powerups (Overdrive, Hyper, Aegis, Magnet, Overclock)
	_powerup_timer -= delta * tempo_mult
	if _powerup_timer <= 0.0:
		if _active_powerups.size() < 2:
			_spawn_timed_powerup(boss_x, _active_powerups.is_empty() and _need_combat_overdrive(players))
		_powerup_timer = 9.2

	# 2. Shield / Energy Restore Orbs
	var needs_shield := _any_missing_shield(players)
	_shield_orb_timer -= delta * (1.55 if needs_shield else 1.0)
	if _shield_orb_timer <= 0.0:
		if _active_shield_orbs.size() < 1:
			_spawn_shield_orb(boss_x)
		_shield_orb_timer = 11.5

	# 3. Energy Cell Orb Arcs (reward traversing the open ground & high sky)
	_cell_arc_timer -= delta * tempo_mult
	if _cell_arc_timer <= 0.0:
		if _active_cells.size() <= 4:
			_spawn_cell_arc(boss_x)
		_cell_arc_timer = 8.5

	if not manage_ammo_and_core:
		return

	# 4. Upgrade Reactor Core Orbs (recover lost stages or climb toward Overlord)
	var no_gun := _any_cannot_shoot(players)
	var sub_max := _any_below_max_stage(players)
	if no_gun:
		_core_timer = minf(_core_timer, 1.8)
	_core_timer -= delta
	if _core_timer <= 0.0:
		if _active_cores.is_empty() and (no_gun or sub_max):
			_spawn_upgrade_core(boss_x)
		_core_timer = 4.0 if no_gun else 15.0

	# 5. Ammo Supply Drops
	var low_ammo := _any_low_ammo(players, 7)
	if low_ammo:
		_ammo_timer -= delta
		if _ammo_timer <= 0.0:
			if _active_ammos.size() < 2:
				_spawn_ammo_drop(boss_x)
			_ammo_timer = 5.5
	else:
		_ammo_timer = minf(_ammo_timer, 1.4)

func trigger_phase_burst(boss_x: float) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	_prune(_active_powerups)
	_prune(_active_shield_orbs)
	_prune(_active_cores)
	_prune(_active_cells)

	var players := _get_living_players()
	if _active_powerups.size() < 2:
		_spawn_timed_powerup(boss_x, _need_combat_overdrive(players))
	if _active_shield_orbs.is_empty():
		_spawn_shield_orb(boss_x)
	if manage_ammo_and_core and _active_cores.is_empty() and _any_below_max_stage(players):
		_spawn_upgrade_core(boss_x)
	if _active_cells.size() <= 4:
		_spawn_cell_arc(boss_x)

func _prune(arr: Array[Node]) -> void:
	var kept: Array[Node] = []
	for n in arr:
		if is_instance_valid(n):
			kept.append(n)
	arr.assign(kept)

func _get_living_players() -> Array[PlayerController]:
	var out: Array[PlayerController] = []
	if all_players_provider.is_valid():
		for p in all_players_provider.call():
			if is_instance_valid(p) and p is PlayerController:
				var pc := p as PlayerController
				if not pc.is_dead and not pc.is_downed:
					out.append(pc)
	return out

func _any_missing_shield(players: Array[PlayerController]) -> bool:
	for pc in players:
		if not pc.has_energy_shield:
			return true
	return false

func _any_cannot_shoot(players: Array[PlayerController]) -> bool:
	for pc in players:
		if not pc.can_shoot:
			return true
	return false

func _any_below_max_stage(players: Array[PlayerController]) -> bool:
	for pc in players:
		if pc.evolution_stage < 6:
			return true
	return false

func _any_low_ammo(players: Array[PlayerController], thresh: int) -> bool:
	for pc in players:
		if pc.can_shoot and pc.ammo <= thresh:
			return true
	return false

func _need_combat_overdrive(players: Array[PlayerController]) -> bool:
	for pc in players:
		if not pc.can_shoot or pc.ammo <= 3:
			return true
	return false

func _pick_open_x(boss_x: float, min_dist_from_boss: float = 6.5) -> float:
	var lo := arena_min_x + 3.5
	var hi := arena_max_x - 3.5
	var center := (lo + hi) * 0.5
	_spawn_side_seq += 1
	var side := -1.0 if ((_spawn_side_seq % 2 == 0) == (boss_x >= center)) else 1.0
	var x := clampf(center + side * randf_range(4.0, (hi - lo) * 0.36), lo, hi)
	if absf(x - boss_x) < min_dist_from_boss:
		var alt := clampf(boss_x + (-1.0 if boss_x >= center else 1.0) * min_dist_from_boss, lo, hi)
		x = alt
	return x

func _pick_boss_powerup_kind(prefer_overdrive: bool) -> int:
	if prefer_overdrive and _last_pu_kind != PowerupTypes.Kind.OVERDRIVE:
		return PowerupTypes.Kind.OVERDRIVE
	var weights := {
		PowerupTypes.Kind.OVERDRIVE: 1.45,
		PowerupTypes.Kind.HYPER: 1.25,
		PowerupTypes.Kind.AEGIS: 1.15,
		PowerupTypes.Kind.OVERCLOCK: 0.70,
		PowerupTypes.Kind.MAGNET: 0.75,
	}
	var cands: Array[int] = []
	var total := 0.0
	for k in PowerupTypes.ALL_KINDS:
		if k == _last_pu_kind:
			continue
		cands.append(k)
		total += float(weights.get(k, 1.0))
	var r := randf() * total
	var acc := 0.0
	for k in cands:
		acc += float(weights.get(k, 1.0))
		if r <= acc:
			return k
	return cands[0]

func _spawn_timed_powerup(boss_x: float, prefer_overdrive: bool) -> void:
	var kind := _pick_boss_powerup_kind(prefer_overdrive)
	_last_pu_kind = kind
	var px := _pick_open_x(boss_x, 6.0)
	var aerial := (_spawn_side_seq % 3 == 0)
	var py := ground_top_y + (3.6 if aerial else 2.0)
	var pos := Vector3(px, py, 0.0)

	var pu := PowerupPickup3D.new()
	pu.setup(pos, kind, false, not aerial, -1.0, 16.0)
	pu.game_manager = game_manager
	pu.on_fusion_charge = on_fusion_charge
	pu.player_provider = player_provider
	parent.add_child(pu)
	_active_powerups.append(pu)
	SciFiVisual3D.spawn_impact_sparks(parent, pos, PowerupTypes.get_color(kind), 10)

func _spawn_shield_orb(boss_x: float) -> void:
	var px := _pick_open_x(boss_x, 5.5)
	var aerial := (_spawn_side_seq % 2 == 1)
	var py := ground_top_y + (3.4 if aerial else 1.35)
	var pos := Vector3(px, py, 0.0)

	var orb := BossShieldOrb3D.new()
	orb.setup(pos, 16.0)
	orb.game_manager = game_manager
	orb.on_fusion_charge = on_fusion_charge
	orb.player_provider = player_provider
	parent.add_child(orb)
	_active_shield_orbs.append(orb)
	SciFiVisual3D.spawn_impact_sparks(parent, pos, Color(0.24, 1.0, 0.85), 10)

func _spawn_upgrade_core(boss_x: float) -> void:
	var px := _pick_open_x(boss_x, 6.0)
	var pos := Vector3(px, ground_top_y + 1.45, 0.0)
	var core := PickupsAndGoal.MushroomPowerup3D.new()
	core.position = pos
	core.on_fusion_charge = on_fusion_charge
	core.player_provider = player_provider
	core.arena_min_x = arena_min_x + 1.4
	core.arena_max_x = arena_max_x - 1.4
	core._dir = -1.0 if px > (arena_min_x + arena_max_x) * 0.5 else 1.0
	parent.add_child(core)
	_active_cores.append(core)
	SciFiVisual3D.spawn_impact_sparks(parent, pos, Color(0.50, 0.45, 1.0), 10)
	if game_manager and game_manager.has_method("spawn_float_text"):
		game_manager.spawn_float_text("REACTOR CORE DROP!", pos + Vector3(0.0, 1.0, 0.0), Color(0.55, 0.72, 1.0))

func _spawn_ammo_drop(boss_x: float) -> void:
	var px := _pick_open_x(boss_x, 5.5)
	var pos := Vector3(px, ground_top_y + 1.15, 0.0)
	var drop := AmmoPickup3D.new()
	drop.setup(pos, 10 + UpgradeState.capacitor_level * 2, false)
	drop.player_provider = player_provider
	parent.add_child(drop)
	_active_ammos.append(drop)
	SciFiVisual3D.spawn_impact_sparks(parent, pos, Color(0.25, 0.95, 1.0), 8)

func _spawn_cell_arc(boss_x: float) -> void:
	_arc_high_toggle = not _arc_high_toggle
	var center_x := clampf(_pick_open_x(boss_x, 4.0), arena_min_x + 6.5, arena_max_x - 6.5)
	var base_y := ground_top_y + (3.6 if _arc_high_toggle else 1.15)
	var count := 4
	for i in count:
		var u := float(i) / float(count - 1)
		var ox := lerpf(-2.4, 2.4, u)
		var oy := sin(u * PI) * 1.25
		var c := PickupsAndGoal.CoinPickup3D.new()
		c.position = Vector3(clampf(center_x + ox, arena_min_x + 2.2, arena_max_x - 2.2), base_y + oy, 0.0)
		c.life_time = 15.0
		c.game_manager = game_manager
		c.on_fusion_charge = on_fusion_charge
		c.player_provider = player_provider
		parent.add_child(c)
		_active_cells.append(c)


class BossShieldOrb3D extends Area3D:
	var _life: float = 16.0
	var _collected: bool = false
	var _mesh: Node3D
	var _ring_a: MeshInstance3D
	var _ring_b: MeshInstance3D
	var _label: Label3D
	var _sim_t: float = 0.0
	var _base_y: float = 0.0

	var game_manager: Node = null
	var on_fusion_charge: Callable = Callable()
	var player_provider: Callable = Callable()

	func setup(pos: Vector3, life_sec: float = 16.0) -> void:
		position = Vector3(pos.x, pos.y, 0.0)
		_life = life_sec

	func _ready() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		reset_physics_interpolation()
		_base_y = position.y
		collision_layer = SciFiVisual3D.LAYER_PICKUP
		collision_mask = SciFiVisual3D.LAYER_PLAYER

		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.62
		col.shape = sph
		add_child(col)

		var core_mat := SciFiVisual3D.get_mat("boss_shield_orb_core", Color(0.22, 1.0, 0.88), 0.15, 0.94, Color(0.40, 2.4, 2.2))
		var ring_mat := SciFiVisual3D.get_mat("boss_shield_orb_ring", Color(0.14, 0.85, 1.0), 0.25, 0.90, Color(0.28, 1.9, 2.5))
		var inner_mat := SciFiVisual3D.get_mat("boss_shield_orb_inner", Color(0.92, 1.0, 1.0), 0.10, 0.95, Color(1.6, 2.1, 2.2))

		_mesh = Node3D.new()
		add_child(_mesh)
		_mesh.add_child(SciFiVisual3D.make_sphere(0.32, core_mat, false))
		_mesh.add_child(SciFiVisual3D.make_sphere(0.18, inner_mat, false))
		_ring_a = SciFiVisual3D.make_torus(0.44, 0.50, ring_mat, 24)
		_ring_a.rotation_degrees = Vector3(32.0, 0.0, 24.0)
		_mesh.add_child(_ring_a)
		_ring_b = SciFiVisual3D.make_torus(0.38, 0.43, core_mat, 20)
		_ring_b.rotation_degrees = Vector3(-42.0, 0.0, -30.0)
		_mesh.add_child(_ring_b)

		_label = Label3D.new()
		_label.text = "ENERGY ORB"
		_label.font_size = 28
		_label.pixel_size = 0.0085
		_label.position = Vector3(0.0, 0.76, 0.15)
		_label.modulate = Color(0.35, 1.0, 0.92)
		_label.outline_size = 7
		_label.outline_modulate = Color(0.02, 0.05, 0.10, 0.95)
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.no_depth_test = true
		_mesh.add_child(_label)

		body_entered.connect(_on_body_entered)

	func _on_body_entered(body: Node3D) -> void:
		if _collected:
			return
		if body is PlayerController:
			_collect_player(body as PlayerController)
		elif body.has_method("on_collect_reactor_core"):
			_collected = true
			body.call("on_collect_reactor_core")
			if on_fusion_charge.is_valid():
				on_fusion_charge.call(16.0)
			if game_manager and game_manager.has_method("add_score"):
				game_manager.add_score(300, global_position + Vector3(0, 0.5, 0), "FUSION ORB +3.8s", Color(0.3, 1.0, 0.9))
			RetroAudio.play_shield_up()
			SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(0.28, 1.0, 0.88), 12)
			queue_free()

	func _collect_player(pc: PlayerController) -> void:
		if pc.is_dead or pc.is_downed or pc.is_suspended_in_fusion:
			return
		_collected = true
		var restored_shield := false
		if not pc.has_energy_shield:
			pc.has_energy_shield = true
			pc._sync_shield_visual()
			restored_shield = true
		if pc.can_shoot:
			pc.add_ammo(6)
		elif pc.evolution_stage < 2:
			pc.power_up()
		pc.state_changed.emit()

		if restored_shield:
			RetroAudio.play_shield_up()
		else:
			RetroAudio.play_ammo_pickup()
		SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(0.25, 1.0, 0.88), 14)
		if on_fusion_charge.is_valid():
			on_fusion_charge.call(15.0)
		var txt := "SHIELD RESTORED!" if restored_shield else "ENERGY ORB +6 AMMO!"
		if game_manager and game_manager.has_method("register_combo_action"):
			game_manager.register_combo_action(300, global_position + Vector3(0.0, 0.5, 0.0), txt)
		queue_free()

	func _process(delta: float) -> void:
		if _collected:
			return
		_life -= delta
		if _life <= 0.0:
			queue_free()
			return
		_sim_t += delta
		if _mesh:
			_mesh.visible = (_life > 3.0) or (int(_life * 10.0) % 2 == 0)
			_mesh.position.y = sin(_sim_t * 4.2) * 0.14
		if _ring_a:
			_ring_a.rotation.y += delta * 2.6
			_ring_a.rotation.z += delta * 1.4
		if _ring_b:
			_ring_b.rotation.y -= delta * 3.1
			_ring_b.rotation.x += delta * 1.8

	func _physics_process(delta: float) -> void:
		if _collected:
			return
		if player_provider.is_valid():
			var mag_lv := UpgradeState.magnet_level
			var query_rng := 11.0 + float(mag_lv) * 1.2
			var target: Node3D = player_provider.call(global_position, query_rng)
			if is_instance_valid(target) and not bool(target.get("external_cutscene_hold")):
				var has_mag_pu := (target is PlayerController) and (target as PlayerController).has_powerup(PowerupTypes.Kind.MAGNET)
				var base_rng := (2.6 + float(mag_lv) * 1.3) if mag_lv > 0 else 0.0
				var eff_rng := query_rng if has_mag_pu else base_rng
				var d := target.global_position - global_position
				d.z = 0.0
				var dist := d.length()
				if eff_rng > 0.0 and dist <= eff_rng:
					if dist < 0.72:
						_on_body_entered(target)
					elif dist > 0.001:
						var pull_spd := (18.5 + float(mag_lv) * 2.5) if has_mag_pu else (7.0 + float(mag_lv) * 2.5)
						SciFiVisual3D.move_pickup_with_collision(self, (d / dist) * pull_spd * delta, 0.42)
