class_name StageElements3D
extends RefCounted

class JumpPad3D extends Area3D:
	var launch_velocity: float = 26.5
	var biome: int = 0
	var _top_plate: MeshInstance3D
	var _holo: SciFiVisual3D.HoloArrowIndicator3D
	var _pop_t: float = 0.0
	var _steel_meshes: Array[MeshInstance3D] = []

	func _ready() -> void:
		collision_layer = SciFiVisual3D.LAYER_TRIGGER
		collision_mask = SciFiVisual3D.LAYER_PLAYER
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.1, 0.35, 1.2)
		col.shape = box
		add_child(col)

		var pal := TerrainVisual3D.get_theme_colors(biome)
		var steel := SciFiVisual3D.get_mat("steel_jpad_%d" % biome, pal["mid"], 0.72, 0.58)
		var base := SciFiVisual3D.make_box(Vector3(1.16, 0.16, 0.96), steel, false)
		base.position = Vector3(0.0, -0.08, 0.0)
		add_child(base)
		var em_l := SciFiVisual3D.make_box(Vector3(0.10, 0.22, 0.72), steel, false)
		em_l.position = Vector3(-0.54, 0.04, 0.0)
		em_l.rotation_degrees = Vector3(0.0, 0.0, 14.0)
		add_child(em_l)
		var em_r := SciFiVisual3D.make_box(Vector3(0.10, 0.22, 0.72), steel, false)
		em_r.position = Vector3(0.54, 0.04, 0.0)
		em_r.rotation_degrees = Vector3(0.0, 0.0, -14.0)
		add_child(em_r)
		_steel_meshes = [base, em_l, em_r]

		var gcol: Color = pal["glow"]
		var ghdr: Color = pal["glow_hdr"]
		var top_mat := SciFiVisual3D.get_mat("jpad_glow_%d" % biome, gcol, 0.2, 0.9, ghdr)
		_top_plate = SciFiVisual3D.make_box(Vector3(0.92, 0.12, 0.80), top_mat, false)
		_top_plate.position = Vector3(0.0, 0.06, 0.0)
		add_child(_top_plate)

		var arrow_root := Node3D.new()
		arrow_root.position = Vector3(0.0, 0.24, 0.06)
		add_child(arrow_root)
		_holo = SciFiVisual3D.attach_holo_arrows(arrow_root, 3, gcol, 0.0, 1.55, 0.0, 0.90, 1.25, true, 0.96)

		body_entered.connect(_on_body_entered)
		add_to_group("respawn_avoid_triggers")
		set_meta("terrain_biome", clampi(biome, 0, 4))

	func set_theme_biome(p_biome: int) -> void:
		biome = clampi(p_biome, 0, 4)
		set_meta("terrain_biome", biome)
		var pal := TerrainVisual3D.get_theme_colors(biome)
		var steel := SciFiVisual3D.get_mat("steel_jpad_%d" % biome, pal["mid"], 0.72, 0.58)
		for m in _steel_meshes:
			if m:
				m.material_override = steel
		var top_mat := SciFiVisual3D.get_mat("jpad_glow_%d" % biome, pal["glow"], 0.2, 0.9, pal["glow_hdr"])
		if _top_plate:
			_top_plate.material_override = top_mat
		if _holo:
			_holo.set_color(pal["glow"])

	func set_theme_blend(from_biome: int, to_biome: int, t: float) -> void:
		var pal_a := TerrainVisual3D.get_theme_colors(from_biome)
		var pal_b := TerrainVisual3D.get_theme_colors(to_biome)
		var steel := TerrainVisual3D.get_blended_mat("tr_jpad_steel", (pal_a["mid"] as Color).lerp(pal_b["mid"], t), 0.72, 0.58)
		for m in _steel_meshes:
			if m:
				m.material_override = steel
		var gcol := (pal_a["glow"] as Color).lerp(pal_b["glow"], t)
		var ghdr := (pal_a["glow_hdr"] as Color).lerp(pal_b["glow_hdr"], t)
		var top_mat := TerrainVisual3D.get_blended_mat("tr_jpad_glow", gcol, 0.2, 0.9, ghdr)
		if _top_plate:
			_top_plate.material_override = top_mat
		if _holo:
			_holo.set_color(gcol)

	func _on_body_entered(body: Node3D) -> void:
		if body is PlayerController:
			(body as PlayerController).bounce(launch_velocity)
			if _holo:
				_holo.trigger_surge(0.38)
			RetroAudio.play_jet_boost()
			_pop_t = 0.20
		elif body.has_method("bounce_combiner"):
			body.call("bounce_combiner", launch_velocity * 0.95)
			if _holo:
				_holo.trigger_surge(0.38)
			RetroAudio.play_jet_boost()
			_pop_t = 0.20

	func _process(delta: float) -> void:
		if _pop_t > 0.0:
			_pop_t = maxf(0.0, _pop_t - delta)
			var u := _pop_t / 0.20
			_top_plate.position.y = 0.05 + sin(u * PI) * 0.28


class MovingPlatform3D extends AnimatableBody3D:
	var width: float = 3.0
	var move_axis: Vector3 = Vector3(3.5, 0.0, 0.0)
	var speed: float = 1.6
	var phase: float = 0.0
	var biome: int = 0
	var platform_delta: Vector3 = Vector3.ZERO
	var platform_velocity: Vector3 = Vector3.ZERO
	var _start_pos: Vector3
	var _sim_time: float = 0.0
	var _initialized: bool = false
	var _last_target: Vector3
	var _holo: SciFiVisual3D.HoloArrowIndicator3D
	var _themed_parts: Array = []

	func _compute_dir_angle(sign_val: float) -> float:
		var d := Vector2(move_axis.x, move_axis.y) * (1.0 if sign_val >= 0.0 else -1.0)
		if d.length_squared() < 0.0001:
			return -90.0
		return -rad_to_deg(atan2(d.x, d.y))

	func setup(pos: Vector3, w: float = 3.0, axis: Vector3 = Vector3(3.5, 0.0, 0.0), spd: float = 1.6, ph: float = 0.0, p_biome: int = 0) -> void:
		_start_pos = pos
		width = w
		move_axis = axis
		speed = spd
		phase = ph
		biome = p_biome
		_initialized = true
		# Match Unity: seat the platform on its patrol curve before the first physics step.
		_last_target = pos + axis * sin(ph)
		position = _last_target

	func _ready() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		sync_to_physics = true
		collision_layer = SciFiVisual3D.LAYER_WORLD
		collision_mask = 0
		if not _initialized:
			_start_pos = position
			_last_target = position
			_initialized = true

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width, 0.42, 1.3)
		col.shape = box
		add_child(col)

		var pal := TerrainVisual3D.get_theme_colors(biome)
		var deck_mat := SciFiVisual3D.get_mat("deck_mp_%d" % biome, pal["dark"], 0.62, 0.58)
		var rail_mat := SciFiVisual3D.get_mat("rail_mp_%d" % biome, pal["trim"], 0.58, 0.52)
		var trim_mat := SciFiVisual3D.get_mat("glow_mp_%d" % biome, pal["glow"], 0.2, 0.85, pal["glow_hdr"])
		var pod_mat := SciFiVisual3D.get_mat("pod_mp_%d" % biome, pal["accent"], 0.2, 0.85, pal["accent_hdr"])
		var deck_mesh := SciFiVisual3D.make_box(Vector3(width, 0.42, 1.15), deck_mat, true)
		add_child(deck_mesh)
		var under_rib := SciFiVisual3D.make_box(Vector3(width * 0.84, 0.14, 0.90), rail_mat, false)
		under_rib.position = Vector3(0.0, -0.22, 0.0)
		add_child(under_rib)
		var trim := SciFiVisual3D.make_box(Vector3(width + 0.04, 0.09, 1.20), trim_mat, false)
		trim.position = Vector3(0.0, 0.18, 0.0)
		add_child(trim)
		_themed_parts = [[deck_mesh, 0], [under_rib, 1], [trim, 2]]
		for sx in [-width * 0.35, width * 0.35]:
			var pod := SciFiVisual3D.make_cylinder(0.16, 0.24, pod_mat, false)
			pod.position = Vector3(sx, -0.25, 0.0)
			add_child(pod)
			_themed_parts.append([pod, 3])

		var arrow_root := Node3D.new()
		arrow_root.position = Vector3(0.0, 0.50, 0.10)
		add_child(arrow_root)
		var init_deg := _compute_dir_angle(cos(phase))
		_holo = SciFiVisual3D.attach_holo_arrows(arrow_root, 2, pal["glow"], -0.34, 0.68, init_deg, 0.48, 1.15, false, 0.5)
		set_meta("terrain_biome", clampi(biome, 0, 4))
		reset_physics_interpolation()

	func set_theme_biome(p_biome: int) -> void:
		biome = clampi(p_biome, 0, 4)
		set_meta("terrain_biome", biome)
		var pal := TerrainVisual3D.get_theme_colors(biome)
		var mats := [
			SciFiVisual3D.get_mat("deck_mp_%d" % biome, pal["dark"], 0.62, 0.58),
			SciFiVisual3D.get_mat("rail_mp_%d" % biome, pal["trim"], 0.58, 0.52),
			SciFiVisual3D.get_mat("glow_mp_%d" % biome, pal["glow"], 0.2, 0.85, pal["glow_hdr"]),
			SciFiVisual3D.get_mat("pod_mp_%d" % biome, pal["accent"], 0.2, 0.85, pal["accent_hdr"]),
		]
		for pair in _themed_parts:
			var mi := pair[0] as MeshInstance3D
			if mi:
				mi.material_override = mats[int(pair[1])]
		if _holo:
			_holo.set_color(pal["glow"])

	func set_theme_blend(from_biome: int, to_biome: int, t: float) -> void:
		var pal_a := TerrainVisual3D.get_theme_colors(from_biome)
		var pal_b := TerrainVisual3D.get_theme_colors(to_biome)
		var gcol := (pal_a["glow"] as Color).lerp(pal_b["glow"], t)
		var mats := [
			TerrainVisual3D.get_blended_mat("tr_mp_deck", (pal_a["dark"] as Color).lerp(pal_b["dark"], t), 0.62, 0.58),
			TerrainVisual3D.get_blended_mat("tr_mp_rail", (pal_a["trim"] as Color).lerp(pal_b["trim"], t), 0.58, 0.52),
			TerrainVisual3D.get_blended_mat("tr_mp_glow", gcol, 0.2, 0.85, (pal_a["glow_hdr"] as Color).lerp(pal_b["glow_hdr"], t)),
			TerrainVisual3D.get_blended_mat("tr_mp_pod", (pal_a["accent"] as Color).lerp(pal_b["accent"], t), 0.2, 0.85, (pal_a["accent_hdr"] as Color).lerp(pal_b["accent_hdr"], t)),
		]
		for pair in _themed_parts:
			var mi := pair[0] as MeshInstance3D
			if mi:
				mi.material_override = mats[int(pair[1])]
		if _holo:
			_holo.set_color(gcol)

	func _physics_process(delta: float) -> void:
		_sim_time += delta
		var next_pos := _start_pos + move_axis * sin(_sim_time * speed + phase)
		platform_delta = next_pos - _last_target
		platform_velocity = platform_delta / delta if delta > 0.0 else Vector3.ZERO
		_last_target = next_pos
		global_position = next_pos
		if _holo:
			_holo.set_angle(_compute_dir_angle(cos(_sim_time * speed + phase)), false)


class LaserGate3D extends Area3D:
	var height: float = 3.2
	var on_duration: float = 1.7
	var off_duration: float = 1.8
	var warning_window: float = 0.72
	var _phase_offset: float = 0.0
	var _sim_time: float = 0.0
	var _beam_span: float = 2.8
	var _beam_mid_y: float = 0.0
	var _beam_mesh: MeshInstance3D
	var _core_mesh: MeshInstance3D
	var _pulse_ring: MeshInstance3D
	var _guide_mesh: MeshInstance3D
	var _beacon_top: MeshInstance3D
	var _beacon_bot: MeshInstance3D
	var _col: CollisionShape3D
	var _was_on: bool = false
	var _was_warn: bool = false

	var _mat_red: StandardMaterial3D
	var _mat_core: StandardMaterial3D
	var _mat_safe: StandardMaterial3D
	var _mat_warn: StandardMaterial3D

	func setup(pos: Vector3, h: float = 3.2, phase_off: float = -1.0) -> void:
		position = pos
		height = h
		_phase_offset = phase_off if phase_off >= 0.0 else randf_range(0.0, 3.5)

	func _ready() -> void:
		collision_layer = SciFiVisual3D.LAYER_TRIGGER
		collision_mask = SciFiVisual3D.LAYER_PLAYER
		_col = CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.28, height, 1.2)
		_col.shape = box
		add_child(_col)

		# Unity SciFiVisual3D.AttachLaserGate
		var steel := SciFiVisual3D.get_mat("steel_lg", Color(0.22, 0.28, 0.36), 0.75, 0.6)
		var dark_chassis := SciFiVisual3D.get_mat("dark_chassis_lg", Color(0.10, 0.13, 0.19), 0.7, 0.45)
		var hazard_amber := SciFiVisual3D.get_mat("amber_glow_lg", Color(1.0, 0.65, 0.05), 0.2, 0.90, Color(1.4, 0.8, 0.05))
		_mat_red = SciFiVisual3D.create_unlit_mat(Color(1.0, 0.15, 0.24, 0.92), true, true, 1.9)
		_mat_core = SciFiVisual3D.create_unlit_mat(Color(1.0, 0.92, 0.95, 1.0), false, false, 2.4)
		_mat_safe = SciFiVisual3D.create_unlit_mat(Color(0.12, 0.96, 0.68, 0.55), true, true, 1.3)
		_mat_warn = SciFiVisual3D.create_unlit_mat(Color(1.0, 0.66, 0.06, 0.90), true, true, 1.8)

		var bot_y := -height * 0.5 + 0.14
		var top_y := height * 0.5
		var bot_tip := bot_y + 0.20
		var top_tip := top_y - 0.18
		_beam_span = maxf(0.8, top_tip - bot_tip)
		_beam_mid_y = (bot_tip + top_tip) * 0.5

		_beacon_bot = _build_emitter(bot_y, 1.0, steel, dark_chassis, hazard_amber)
		_beacon_top = _build_emitter(top_y, -1.0, steel, dark_chassis, hazard_amber)

		_beam_mesh = SciFiVisual3D.make_cylinder(0.09, _beam_span, _mat_red, false)
		_beam_mesh.position = Vector3(0.0, _beam_mid_y, 0.0)
		add_child(_beam_mesh)
		_core_mesh = SciFiVisual3D.make_cylinder(0.034, _beam_span, _mat_core, false)
		_core_mesh.position = Vector3(0.0, _beam_mid_y, 0.02)
		add_child(_core_mesh)
		_pulse_ring = SciFiVisual3D.make_cylinder(0.16, 0.11, _mat_red, false)
		_pulse_ring.position = Vector3(0.0, _beam_mid_y, 0.0)
		add_child(_pulse_ring)
		_guide_mesh = SciFiVisual3D.make_cylinder(0.035, _beam_span, _mat_safe, false)
		_guide_mesh.position = Vector3(0.0, _beam_mid_y, 0.0)
		add_child(_guide_mesh)

		body_entered.connect(_on_body_entered)
		add_to_group("respawn_avoid_triggers")
		var cycle := on_duration + off_duration
		var t0 := fmod(_phase_offset, cycle)
		_was_on = t0 < on_duration
		_was_warn = (not _was_on) and ((cycle - t0) <= warning_window)

	func _build_emitter(local_y: float, inward: float, steel: StandardMaterial3D, dark_c: StandardMaterial3D, amber: StandardMaterial3D) -> MeshInstance3D:
		var unit := Node3D.new()
		unit.position = Vector3(0.0, local_y, 0.0)
		add_child(unit)
		unit.add_child(SciFiVisual3D.make_box(Vector3(0.76, 0.20, 0.56), steel, false))
		var core_cap := SciFiVisual3D.make_box(Vector3(0.84, 0.10, 0.44), dark_c, false)
		core_cap.position = Vector3(0.0, -0.02 * inward, 0.0)
		unit.add_child(core_cap)
		for sx in [-1.0, 1.0]:
			var fin := SciFiVisual3D.make_box(Vector3(0.10, 0.24, 0.48), steel, false)
			fin.position = Vector3(sx * 0.42, 0.06 * inward, 0.0)
			fin.rotation_degrees.z = sx * 14.0 * inward
			unit.add_child(fin)
		var collar := SciFiVisual3D.make_box(Vector3(0.62, 0.06, 0.58), _mat_safe, false)
		collar.position = Vector3(0.0, 0.11 * inward, 0.0)
		unit.add_child(collar)
		var nozzle := SciFiVisual3D.make_cylinder(0.18, 0.12, dark_c, false)
		nozzle.position = Vector3(0.0, 0.15 * inward, 0.0)
		unit.add_child(nozzle)
		var trim := SciFiVisual3D.make_box(Vector3(0.56, 0.05, 0.06), amber, false)
		trim.position = Vector3(0.0, -0.08 * inward, 0.26)
		unit.add_child(trim)
		var bezel := SciFiVisual3D.make_cylinder(0.12, 0.08, dark_c, false)
		bezel.position = Vector3(0.0, 0.02 * inward, 0.28)
		bezel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		unit.add_child(bezel)
		var bulb := SciFiVisual3D.make_sphere(0.09, _mat_safe, false)
		bulb.position = Vector3(0.0, 0.02 * inward, 0.32)
		unit.add_child(bulb)
		return bulb

	func _on_body_entered(body: Node3D) -> void:
		if _col.disabled:
			return
		if body is PlayerController:
			(body as PlayerController).take_damage()
		elif body.has_method("take_hazard_hit"):
			body.call("take_hazard_hit")

	func _process(delta: float) -> void:
		_sim_time += delta
		var cycle := on_duration + off_duration
		var t := fmod(_sim_time + _phase_offset, cycle)
		var is_on := t < on_duration
		_col.disabled = not is_on
		if not SciFiVisual3D.is_near_camera_x(self, 22.0):
			_was_on = is_on
			_was_warn = (not is_on) and ((cycle - t) <= warning_window)
			return
		_beam_mesh.visible = is_on
		_core_mesh.visible = is_on
		_pulse_ring.visible = is_on
		_guide_mesh.visible = not is_on

		if is_on:
			if not _was_on:
				RetroAudio.play_laser_gate_fire()
			_was_on = true
			_was_warn = false
			var pulse := 0.88 + 0.12 * sin(_sim_time * 38.0)
			_beam_mesh.scale = Vector3(pulse, 1.0, pulse)
			var scan := absf(fmod(_sim_time * 3.8, 2.0) - 1.0) - 0.5
			_pulse_ring.position.y = _beam_mid_y + scan * (_beam_span * 0.88)
			_beacon_bot.material_override = _mat_red
			_beacon_top.material_override = _mat_red
		else:
			_was_on = false
			var rem := cycle - t
			if rem <= warning_window:
				if not _was_warn:
					RetroAudio.play_laser_gate_warn()
				_was_warn = true
				var blink := sin(_sim_time * 36.0) > 0.0
				var m := _mat_warn if blink else _mat_red
				_beacon_bot.material_override = m
				_beacon_top.material_override = m
				_guide_mesh.material_override = m
			else:
				_was_warn = false
				_beacon_bot.material_override = _mat_safe
				_beacon_top.material_override = _mat_safe
				_guide_mesh.material_override = _mat_safe


class BoostStrip3D extends Area3D:
	var width: float = 2.6
	var biome: int = 0
	var _holo: SciFiVisual3D.HoloArrowIndicator3D
	var _themed_parts: Array = []

	func setup(pos: Vector3, w: float = 2.6, p_biome: int = 0) -> void:
		position = pos
		width = w
		biome = p_biome

	func _ready() -> void:
		collision_layer = SciFiVisual3D.LAYER_TRIGGER
		collision_mask = SciFiVisual3D.LAYER_PLAYER
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width, 0.30, 1.2)
		col.shape = box
		add_child(col)

		var pal := TerrainVisual3D.get_theme_colors(biome)
		var base_mat := SciFiVisual3D.get_mat("deck_bs_%d" % biome, pal["dark"], 0.6, 0.5)
		var glow_col: Color = pal["glow"]
		var glow_mat := SciFiVisual3D.get_mat("glow_bs_%d" % biome, glow_col, 0.2, 0.90, pal["glow_hdr"])
		var base_mesh := SciFiVisual3D.make_box(Vector3(width, 0.14, 1.04), base_mat, false)
		add_child(base_mesh)
		var strip := SciFiVisual3D.make_box(Vector3(width * 0.90, 0.06, 0.75), glow_mat, false)
		strip.position = Vector3(0.0, 0.07, 0.0)
		add_child(strip)
		_themed_parts = [[base_mesh, 0], [strip, 1]]
		for sx in [-width * 0.47, width * 0.47]:
			var rail := SciFiVisual3D.make_box(Vector3(0.12, 0.16, 0.90), glow_mat, false)
			rail.position = Vector3(sx, 0.08, 0.0)
			add_child(rail)
			_themed_parts.append([rail, 1])
		var arrow_root := Node3D.new()
		arrow_root.position = Vector3(0.0, 0.48, 0.08)
		add_child(arrow_root)
		_holo = SciFiVisual3D.attach_holo_arrows(arrow_root, 4, glow_col, -width * 0.40, width * 0.80, -90.0, 0.72, 1.65, true, 0.78)
		set_meta("terrain_biome", clampi(biome, 0, 4))

	func set_theme_biome(p_biome: int) -> void:
		biome = clampi(p_biome, 0, 4)
		set_meta("terrain_biome", biome)
		var pal := TerrainVisual3D.get_theme_colors(biome)
		var mats := [
			SciFiVisual3D.get_mat("deck_bs_%d" % biome, pal["dark"], 0.6, 0.5),
			SciFiVisual3D.get_mat("glow_bs_%d" % biome, pal["glow"], 0.2, 0.90, pal["glow_hdr"]),
		]
		for pair in _themed_parts:
			var mi := pair[0] as MeshInstance3D
			if mi:
				mi.material_override = mats[int(pair[1])]
		if _holo:
			_holo.set_color(pal["glow"])

	func set_theme_blend(from_biome: int, to_biome: int, t: float) -> void:
		var pal_a := TerrainVisual3D.get_theme_colors(from_biome)
		var pal_b := TerrainVisual3D.get_theme_colors(to_biome)
		var gcol := (pal_a["glow"] as Color).lerp(pal_b["glow"], t)
		var mats := [
			TerrainVisual3D.get_blended_mat("tr_bs_deck", (pal_a["dark"] as Color).lerp(pal_b["dark"], t), 0.6, 0.5),
			TerrainVisual3D.get_blended_mat("tr_bs_glow", gcol, 0.2, 0.90, (pal_a["glow_hdr"] as Color).lerp(pal_b["glow_hdr"], t)),
		]
		for pair in _themed_parts:
			var mi := pair[0] as MeshInstance3D
			if mi:
				mi.material_override = mats[int(pair[1])]
		if _holo:
			_holo.set_color(gcol)

	func _physics_process(_delta: float) -> void:
		for body in get_overlapping_bodies():
			if body is PlayerController:
				var pc := body as PlayerController
				var sign_x := 1.0 if pc.velocity.x >= -0.1 else -1.0
				pc.velocity.x = sign_x * maxf(absf(pc.velocity.x), 13.5)
				RetroAudio.play_boost_strip()
				if _holo:
					_holo.trigger_surge(0.25)
