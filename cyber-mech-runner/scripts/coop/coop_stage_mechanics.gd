class_name CoopStageMechanics
extends RefCounted

static func spawn_puzzle(parent: Node3D, sx: int, variant: int, game_manager: Node, on_fusion_charge: Callable, can_fallback: Callable, briefing: Node) -> void:
	match variant:
		0:
			var p := CoopDualSwitchGate.new()
			p.setup(sx, game_manager, on_fusion_charge, can_fallback, briefing)
			parent.add_child(p)
		1:
			var p := CoopHoldBridgePuzzle.new()
			p.setup(sx, game_manager, on_fusion_charge, can_fallback, briefing)
			parent.add_child(p)
		_:
			var p := CoopShieldRelayDisruptor.new()
			p.setup(sx, game_manager, on_fusion_charge, can_fallback, briefing)
			parent.add_child(p)

static func _make_pad(pos: Vector3, col: Color) -> Node3D:
	var n := SciFiVisual3D.instantiate_model("coop/CoopSwitchPad")
	if n == null:
		n = SciFiVisual3D.make_box(Vector3(1.5, 0.2, 1.2), SciFiVisual3D.create_unlit_mat(col, false, false, 1.4), false)
	n.position = pos
	return n

static func _make_pylon(pos: Vector3) -> Node3D:
	var n := SciFiVisual3D.instantiate_model("coop/CoopRelayPylon")
	if n == null:
		n = SciFiVisual3D.make_cylinder(0.3, 2.0, SciFiVisual3D.create_unlit_mat(Color(0.2, 0.95, 1.0), false, false, 1.4), false)
	else:
		n.scale = Vector3.ONE * 0.95
	n.position = pos
	return n

static func _make_gate(pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "CoopSecurityGate"
	body.collision_layer = SciFiVisual3D.LAYER_WORLD
	body.collision_mask = 0
	body.set_meta("coop_gate", true)
	body.add_to_group("respawn_barriers")
	body.position = pos
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 9.5, 1.4)
	col.shape = box
	col.position = Vector3(0.0, 4.75, 0.0)
	body.add_child(col)
	var vis := SciFiVisual3D.instantiate_model("coop/CoopSecurityGate")
	if vis:
		vis.scale = Vector3.ONE * 1.25
		body.add_child(vis)
	else:
		var m := SciFiVisual3D.make_box(Vector3(0.8, 4.4, 1.2), SciFiVisual3D.create_unlit_mat(Color(1.0, 0.2, 0.28), false, false, 1.5), false)
		m.position = Vector3(0.0, 2.2, 0.0)
		body.add_child(m)
	return body

static func _detect_slot(area: Area3D) -> int:
	for b in area.get_overlapping_bodies():
		if b is PlayerController:
			var pc := b as PlayerController
			if not pc.is_downed and not pc.is_dead and not pc.is_suspended_in_fusion:
				return pc.player_slot
		elif b.has_method("bounce_combiner"):
			return 2
	return -1

class CoopDualSwitchGate extends Node3D:
	var _sx: int
	var _gm: Node
	var _on_fusion: Callable
	var _can_fallback: Callable
	var _briefing: Node
	var _area_a: Area3D
	var _area_b: Area3D
	var _gate: StaticBody3D
	var _solved: bool = false
	var _solo_a_latched: bool = false
	var _hint_timer: float = 0.0

	func setup(sx: int, gm: Node, on_fus: Callable, fb: Callable, br: Node) -> void:
		_sx = sx; _gm = gm; _on_fusion = on_fus; _can_fallback = fb; _briefing = br

	func _ready() -> void:
		TerrainVisual3D.build_ground_span(self, _sx, _sx + 19, -2, -7, 0, false, false)
		TerrainVisual3D.build_mech_platform(self, _sx + 8, _sx + 11, 1.8)
		add_child(CoopStageMechanics._make_pad(Vector3(float(_sx) + 6.0, -1.45, 0.0), Color(0.2, 0.92, 1.0)))
		add_child(CoopStageMechanics._make_pad(Vector3(float(_sx) + 9.5, 2.35, 0.0), Color(1.0, 0.82, 0.15)))

		_area_a = _make_trigger(Vector3(float(_sx) + 6.0, -1.0, 0.0), Vector3(1.75, 1.15, 1.4))
		_area_b = _make_trigger(Vector3(float(_sx) + 9.5, 2.9, 0.0), Vector3(1.75, 1.15, 1.4))
		add_child(_area_a)
		add_child(_area_b)
		_gate = CoopStageMechanics._make_gate(Vector3(float(_sx) + 16.5, -1.5, 0.0))
		add_child(_gate)

	func _make_trigger(pos: Vector3, sz: Vector3) -> Area3D:
		var a := Area3D.new()
		a.position = pos
		a.collision_layer = SciFiVisual3D.LAYER_TRIGGER
		a.collision_mask = SciFiVisual3D.LAYER_PLAYER
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new(); b.size = sz
		c.shape = b
		a.add_child(c)
		return a

	func _process(delta: float) -> void:
		if _solved:
			return
		var sa := CoopStageMechanics._detect_slot(_area_a)
		var sb := CoopStageMechanics._detect_slot(_area_b)
		if sa >= 0:
			_solo_a_latched = true
		var fb: bool = _can_fallback.is_valid() and bool(_can_fallback.call())
		if (sa >= 0 and sb >= 0 and sa != sb) or (fb and (_solo_a_latched and sb >= 0 or sa == 2 or sb == 2)):
			_solved = true
			if is_instance_valid(_gate): _gate.queue_free()
			RetroAudio.play_coop_solve()
			if _on_fusion.is_valid(): _on_fusion.call(22.0)
			if _gm and _gm.has_method("add_coin"):
				_gm.add_coin(10, Vector3(float(_sx) + 16.5, 1.0, 0.0), "CO-OP GATE BREACHED! +600")
			if _gm and _gm.has_method("add_score"):
				_gm.add_score(600, Vector3(float(_sx) + 16.5, 2.0, 0.0), "")
		else:
			_hint_timer += delta
			if _hint_timer > 4.5 and _briefing and _briefing.has_method("push_hint"):
				_hint_timer = -10.0
				_briefing.call("push_hint", "DUAL SWITCH GATE: One player stands on the lower pad while the partner jumps onto the upper pad!")


class CoopHoldBridgePuzzle extends Node3D:
	var _sx: int
	var _gm: Node
	var _on_fusion: Callable
	var _can_fallback: Callable
	var _briefing: Node
	var _hold_area: Area3D
	var _pylon_area: Area3D
	var _bridge_body: StaticBody3D
	var _bridge_col: CollisionShape3D
	var _bridge_mesh: MeshInstance3D
	var _mat_off: StandardMaterial3D
	var _mat_on: StandardMaterial3D
	var _mat_locked: StandardMaterial3D
	var _latch_timer: float = 0.0
	var _locked: bool = false

	func setup(sx: int, gm: Node, on_fus: Callable, fb: Callable, br: Node) -> void:
		_sx = sx; _gm = gm; _on_fusion = on_fus; _can_fallback = fb; _briefing = br

	func _ready() -> void:
		TerrainVisual3D.build_ground_span(self, _sx, _sx + 4, -2, -7, 0, false, true)
		TerrainVisual3D.build_ground_span(self, _sx + 14, _sx + 21, -2, -7, 0, true, false)
		add_child(CoopStageMechanics._make_pad(Vector3(float(_sx) + 3.8, -1.45, 0.0), Color(0.2, 0.92, 1.0)))
		add_child(CoopStageMechanics._make_pylon(Vector3(float(_sx) + 16.0, -0.5, 0.0)))

		_hold_area = _make_trig(Vector3(float(_sx) + 3.8, -1.0, 0.0), Vector3(1.85, 1.15, 1.4))
		_pylon_area = _make_trig(Vector3(float(_sx) + 16.0, -0.5, 0.0), Vector3(1.5, 2.2, 1.4))
		add_child(_hold_area)
		add_child(_pylon_area)

		_mat_off = SciFiVisual3D.create_unlit_mat(Color(0.25, 0.35, 0.45, 0.25), true, false, 1.0)
		_mat_on = SciFiVisual3D.get_mat("coop_bridge_on", Color(0.14, 0.92, 1.0, 0.85), 0.3, 0.9, Color(0.35, 1.7, 2.2), true)
		_mat_locked = SciFiVisual3D.get_mat("coop_bridge_locked", Color(0.15, 1.0, 0.55), 0.3, 0.9, Color(0.3, 1.9, 0.85))

		_bridge_body = StaticBody3D.new()
		_bridge_body.position = Vector3(float(_sx) + 9.2, -1.7, 0.0)
		_bridge_body.collision_layer = SciFiVisual3D.LAYER_WORLD
		_bridge_body.collision_mask = 0
		_bridge_body.set_meta("coop_hold_bridge", true)
		_bridge_col = CollisionShape3D.new()
		var box := BoxShape3D.new(); box.size = Vector3(8.4, 0.45, 1.3)
		_bridge_col.shape = box
		_bridge_col.disabled = true
		_bridge_body.add_child(_bridge_col)
		_bridge_mesh = SciFiVisual3D.make_box(Vector3(8.4, 0.40, 1.25), _mat_off, false)
		_bridge_body.add_child(_bridge_mesh)
		add_child(_bridge_body)

	func _make_trig(pos: Vector3, sz: Vector3) -> Area3D:
		var a := Area3D.new(); a.position = pos
		a.collision_layer = SciFiVisual3D.LAYER_TRIGGER
		a.collision_mask = SciFiVisual3D.LAYER_PLAYER
		var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = sz
		c.shape = b; a.add_child(c); return a

	func _process(delta: float) -> void:
		if _locked:
			return
		var h_slot := CoopStageMechanics._detect_slot(_hold_area)
		var p_slot := CoopStageMechanics._detect_slot(_pylon_area)
		var fb: bool = _can_fallback.is_valid() and bool(_can_fallback.call())
		if h_slot >= 0:
			_latch_timer = 5.5 if fb else 0.2
		else:
			_latch_timer = maxf(0.0, _latch_timer - delta)

		var on := _latch_timer > 0.0
		_bridge_col.disabled = not on
		_bridge_mesh.material_override = _mat_on if on else _mat_off

		if on and p_slot >= 0 and (p_slot != h_slot or fb):
			_locked = true
			_bridge_col.disabled = false
			_bridge_mesh.material_override = _mat_locked
			RetroAudio.play_coop_solve()
			if _on_fusion.is_valid(): _on_fusion.call(22.0)
			if _gm and _gm.has_method("add_coin"):
				_gm.add_coin(10, Vector3(float(_sx) + 16.0, 1.0, 0.0), "BRIDGE LOCKED! +650")
			if _gm and _gm.has_method("add_score"):
				_gm.add_score(650, Vector3(float(_sx) + 16.0, 2.0, 0.0), "")


class CoopShieldRelayDisruptor extends Node3D:
	var _sx: int
	var _gm: Node
	var _on_fusion: Callable
	var _can_fallback: Callable
	var _briefing: Node
	var _dis_area: Area3D
	var _up_area: Area3D
	var _dome: MeshInstance3D
	var _gate: StaticBody3D
	var _latch_timer: float = 0.0
	var _solved: bool = false

	func setup(sx: int, gm: Node, on_fus: Callable, fb: Callable, br: Node) -> void:
		_sx = sx; _gm = gm; _on_fusion = on_fus; _can_fallback = fb; _briefing = br

	func _ready() -> void:
		TerrainVisual3D.build_ground_span(self, _sx, _sx + 19, -2, -7, 0, false, false)
		TerrainVisual3D.build_mech_platform(self, _sx + 8, _sx + 12, 1.8)
		add_child(CoopStageMechanics._make_pylon(Vector3(float(_sx) + 5.5, -0.5, 0.0)))
		add_child(CoopStageMechanics._make_pad(Vector3(float(_sx) + 10.0, 2.35, 0.0), Color(1.0, 0.82, 0.15)))

		_dis_area = _make_trig(Vector3(float(_sx) + 5.5, -0.5, 0.0), Vector3(1.65, 2.2, 1.4))
		_up_area = _make_trig(Vector3(float(_sx) + 10.0, 2.9, 0.0), Vector3(1.75, 1.15, 1.4))
		add_child(_dis_area)
		add_child(_up_area)

		_dome = SciFiVisual3D.make_sphere(1.2, SciFiVisual3D.create_unlit_mat(Color(1.0, 0.2, 0.25, 0.42), true, true, 1.4), false)
		_dome.position = Vector3(float(_sx) + 10.0, 2.9, 0.0)
		_dome.scale = Vector3(1.8, 1.3, 1.8)
		add_child(_dome)

		_gate = CoopStageMechanics._make_gate(Vector3(float(_sx) + 15.5, -1.5, 0.0))
		add_child(_gate)

	func _make_trig(pos: Vector3, sz: Vector3) -> Area3D:
		var a := Area3D.new(); a.position = pos
		a.collision_layer = SciFiVisual3D.LAYER_TRIGGER
		a.collision_mask = SciFiVisual3D.LAYER_PLAYER
		var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = sz
		c.shape = b; a.add_child(c); return a

	func _process(delta: float) -> void:
		if _solved:
			return
		var d_slot := CoopStageMechanics._detect_slot(_dis_area)
		var u_slot := CoopStageMechanics._detect_slot(_up_area)
		var fb: bool = _can_fallback.is_valid() and bool(_can_fallback.call())
		if d_slot >= 0:
			_latch_timer = 5.5 if fb else 0.2
		else:
			_latch_timer = maxf(0.0, _latch_timer - delta)

		var shield_down: bool = _latch_timer > 0.0 or (fb and u_slot == 2)
		_dome.visible = not shield_down
		if shield_down and u_slot >= 0 and (u_slot != d_slot or fb):
			_solved = true
			if is_instance_valid(_gate): _gate.queue_free()
			RetroAudio.play_coop_solve()
			if _on_fusion.is_valid(): _on_fusion.call(25.0)
			if _gm and _gm.has_method("add_coin"):
				_gm.add_coin(12, Vector3(float(_sx) + 15.5, 1.0, 0.0), "RELAY DISRUPTED! +700")
			if _gm and _gm.has_method("add_score"):
				_gm.add_score(700, Vector3(float(_sx) + 15.5, 2.0, 0.0), "")
