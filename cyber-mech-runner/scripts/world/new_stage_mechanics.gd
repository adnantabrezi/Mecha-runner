class_name NewStageMechanics
extends RefCounted

class BoostRing3D extends Area3D:
	var _cooldown: float = 0.0
	var _ring_root: Node3D
	var _holo: SciFiVisual3D.HoloArrowIndicator3D
	var game_manager: Node = null

	func _ready() -> void:
		collision_layer = SciFiVisual3D.LAYER_TRIGGER
		collision_mask = SciFiVisual3D.LAYER_PLAYER
		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.85
		col.shape = sph
		add_child(col)

		_ring_root = Node3D.new()
		add_child(_ring_root)
		# Unity BoostRing3D: 12 rotating segments (every 3rd gold, others cyan) + holo arrows
		var cyan_mat := SciFiVisual3D.get_mat("ring_cyan", Color(0.10, 0.96, 1.0), 0.2, 0.92, Color(0.25, 1.8, 2.2))
		var gold_mat := SciFiVisual3D.get_mat("ring_gold", Color(1.0, 0.78, 0.15), 0.3, 0.90, Color(1.6, 1.0, 0.15))
		const SEGS := 12
		const RAD := 0.72
		for i in SEGS:
			var ang := (float(i) / float(SEGS)) * TAU
			var seg := SciFiVisual3D.make_box(Vector3(0.14, 0.42, 0.14), gold_mat if (i % 3 == 0) else cyan_mat, false)
			seg.position = Vector3(cos(ang) * RAD, sin(ang) * RAD, 0.0)
			seg.rotation_degrees.z = rad_to_deg(ang)
			_ring_root.add_child(seg)

		var arrow_root := Node3D.new()
		arrow_root.position = Vector3(0.0, 0.0, 0.06)
		add_child(arrow_root)
		_holo = SciFiVisual3D.attach_holo_arrows(arrow_root, 2, Color(0.15, 0.98, 1.0), -0.44, 0.88, -43.0, 0.62, 1.45, true, 0.72)

		body_entered.connect(_on_body_entered)

	func _on_body_entered(body: Node3D) -> void:
		if _cooldown > 0.0:
			return
		if body is PlayerController:
			_cooldown = 0.55
			if _holo:
				_holo.trigger_surge(0.45)
			RetroAudio.play_boost_ring()
			(body as PlayerController).apply_ring_boost(14.5, 15.5)
			if game_manager and game_manager.has_method("register_combo_action"):
				game_manager.register_combo_action(150, global_position, "AERO BOOST!")
		elif body.has_method("bounce_combiner"):
			_cooldown = 0.55
			if _holo:
				_holo.trigger_surge(0.45)
			RetroAudio.play_boost_ring()
			body.call("bounce_combiner", 16.0)
			if game_manager and game_manager.has_method("register_combo_action"):
				game_manager.register_combo_action(150, global_position, "AERO BOOST!")

	func _process(delta: float) -> void:
		if _cooldown > 0.0:
			_cooldown = maxf(0.0, _cooldown - delta)
		if _ring_root and SciFiVisual3D.is_near_camera_x(self, 22.0):
			_ring_root.rotation.z += deg_to_rad(130.0) * delta


class FragileHoloBridge3D extends StaticBody3D:
	var width: float = 2.6
	var biome: int = 0
	var shake_duration: float = 0.58
	var _col: CollisionShape3D
	var _mesh: MeshInstance3D
	var _trigger: Area3D
	var _state: int = 0 # 0=solid, 1=shaking, 2=collapsed
	var _timer: float = 0.0
	var _base_pos: Vector3
	var _mat_idle: StandardMaterial3D
	var _mat_warn: StandardMaterial3D
	var _cap_meshes: Array[MeshInstance3D] = []

	func setup(pos: Vector3, w: float = 2.6, p_biome: int = 0) -> void:
		position = pos
		_base_pos = pos
		width = w
		biome = p_biome

	func _ready() -> void:
		_base_pos = position
		collision_layer = SciFiVisual3D.LAYER_WORLD
		collision_mask = 0
		_col = CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width, 0.34, 1.2)
		_col.shape = box
		add_child(_col)

		var pal := TerrainVisual3D.get_theme_colors(biome)
		var steel_mat := SciFiVisual3D.get_mat("holo_cap_%d" % biome, pal["trim"], 0.75, 0.60)
		var gcol: Color = pal["glow"]
		var ghdr: Color = pal["glow_hdr"]
		_mat_idle = SciFiVisual3D.get_mat("holo_bridge_idle_%d" % biome, Color(gcol.r, gcol.g, gcol.b, 0.76), 0.2, 0.85, ghdr, true)
		_mat_warn = SciFiVisual3D.get_mat("holo_bridge_warn", Color(1.0, 0.65, 0.14, 0.85), 0.2, 0.85, Color(1.65, 0.8, 0.1), true)
		_mesh = SciFiVisual3D.make_box(Vector3(width, 0.28, 1.12), _mat_idle, false)
		add_child(_mesh)
		for sx in [-width * 0.48, width * 0.48]:
			var node_cap := SciFiVisual3D.make_box(Vector3(0.20, 0.34, 1.24), steel_mat, false)
			node_cap.position = Vector3(sx, 0.0, 0.0)
			add_child(node_cap)
			_cap_meshes.append(node_cap)

		_trigger = Area3D.new()
		_trigger.collision_layer = SciFiVisual3D.LAYER_TRIGGER
		_trigger.collision_mask = SciFiVisual3D.LAYER_PLAYER
		var tcol := CollisionShape3D.new()
		var tbox := BoxShape3D.new()
		tbox.size = Vector3(width * 0.96, 0.25, 1.2)
		tcol.shape = tbox
		tcol.position = Vector3(0.0, 0.22, 0.0)
		_trigger.add_child(tcol)
		add_child(_trigger)
		_trigger.body_entered.connect(_on_stepped)
		set_meta("terrain_biome", clampi(biome, 0, 4))

	func set_theme_biome(p_biome: int) -> void:
		biome = clampi(p_biome, 0, 4)
		set_meta("terrain_biome", biome)
		var pal := TerrainVisual3D.get_theme_colors(biome)
		var steel_mat := SciFiVisual3D.get_mat("holo_cap_%d" % biome, pal["trim"], 0.75, 0.60)
		var gcol: Color = pal["glow"]
		_mat_idle = SciFiVisual3D.get_mat("holo_bridge_idle_%d" % biome, Color(gcol.r, gcol.g, gcol.b, 0.76), 0.2, 0.85, pal["glow_hdr"], true)
		if _state == 0 and _mesh:
			_mesh.material_override = _mat_idle
		for c in _cap_meshes:
			if c:
				c.material_override = steel_mat

	func set_theme_blend(from_biome: int, to_biome: int, t: float) -> void:
		var pal_a := TerrainVisual3D.get_theme_colors(from_biome)
		var pal_b := TerrainVisual3D.get_theme_colors(to_biome)
		var steel_mat := TerrainVisual3D.get_blended_mat("tr_holo_cap", (pal_a["trim"] as Color).lerp(pal_b["trim"], t), 0.75, 0.60)
		var gcol := (pal_a["glow"] as Color).lerp(pal_b["glow"], t)
		var ghdr := (pal_a["glow_hdr"] as Color).lerp(pal_b["glow_hdr"], t)
		_mat_idle = TerrainVisual3D.get_blended_mat("tr_holo_idle", Color(gcol.r, gcol.g, gcol.b, 0.76), 0.2, 0.85, ghdr, true)
		if _state == 0 and _mesh:
			_mesh.material_override = _mat_idle
		for c in _cap_meshes:
			if c:
				c.material_override = steel_mat

	func _on_stepped(body: Node3D) -> void:
		if _state != 0:
			return
		if body is PlayerController or body.has_method("bounce_combiner"):
			if body.global_position.y <= global_position.y + 0.1:
				return
			if body is CharacterBody3D and (body as CharacterBody3D).velocity.y > 0.5:
				return
			_state = 1
			_timer = shake_duration
			RetroAudio.play_holo_warn()

	func _process(delta: float) -> void:
		if _state == 1:
			_timer -= delta
			var blink := int(_timer * 18.0) % 2 == 0
			_mesh.material_override = _mat_warn if blink else _mat_idle
			position = _base_pos + Vector3(randf_range(-0.04, 0.04), randf_range(-0.04, 0.04), 0.0)
			if _timer <= 0.0:
				_state = 2
				_timer = 2.8
				_col.disabled = true
				_mesh.visible = false
				position = _base_pos
				RetroAudio.play_holo_break()
		elif _state == 2:
			_timer -= delta
			if _timer <= 0.0:
				_state = 0
				_col.disabled = false
				_mesh.visible = true
				_mesh.material_override = _mat_idle


class ExplosiveBarrel3D extends StaticBody3D:
	var _detonated: bool = false
	var _chain_timer: float = -1.0
	var _ring_vis: MeshInstance3D
	var game_manager: Node = null
	var on_fusion_charge: Callable = Callable()

	func _ready() -> void:
		collision_layer = SciFiVisual3D.LAYER_WORLD | SciFiVisual3D.LAYER_DESTRUCTIBLE
		collision_mask = 0
		PlasmaTargetRegistry.register_target(self)

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.86, 1.05, 1.0)
		col.shape = box
		add_child(col)

		# Unity ExplosiveBarrel3D: DrumBody + CapTop + pulsing center CoreBand
		var body_mat := SciFiVisual3D.get_mat("barrel_red", Color(0.85, 0.14, 0.16), 0.55, 0.65)
		var band_mat := SciFiVisual3D.get_mat("steel_barrel", Color(0.22, 0.28, 0.36), 0.75, 0.6)
		var ring_mat := SciFiVisual3D.get_mat("barrel_core", Color(1.0, 0.65, 0.10), 0.2, 0.90, Color(1.8, 0.75, 0.05))
		add_child(SciFiVisual3D.make_cylinder(0.38, 0.96, body_mat, true))
		var cap_top := SciFiVisual3D.make_cylinder(0.41, 0.14, band_mat, false)
		cap_top.position = Vector3(0.0, 0.44, 0.0)
		add_child(cap_top)
		_ring_vis = SciFiVisual3D.make_cylinder(0.41, 0.24, ring_mat, false)
		add_child(_ring_vis)

	func _exit_tree() -> void:
		PlasmaTargetRegistry.unregister_target(self)

	func trigger_chain_detonate(delay: float = 0.08) -> void:
		if _detonated or _chain_timer >= 0.0:
			return
		_chain_timer = delay

	func _process(delta: float) -> void:
		if _ring_vis and SciFiVisual3D.is_near_camera_x(self, 22.0):
			var t := Time.get_ticks_msec() * 0.001
			var s := 1.0 + sin(t * 7.0) * 0.048
			_ring_vis.scale = Vector3(s, 1.0, s)
		if _chain_timer >= 0.0:
			_chain_timer -= delta
			if _chain_timer <= 0.0:
				detonate()

	func on_dash_hit(_dmg: int = 3, _pc: Node3D = null, _crit: bool = false) -> void:
		detonate()

	func on_plasma_hit(_dmg: int = 1) -> void:
		detonate()

	func detonate() -> void:
		if _detonated:
			return
		_detonated = true
		collision_layer = 0
		PlasmaTargetRegistry.unregister_target(self)
		RetroAudio.play_explosion(1.1)
		SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(1.0, 0.55, 0.15), 14)
		if game_manager and game_manager.has_method("shake_camera"):
			game_manager.shake_camera(0.28, 0.20)

		var blast_pos := global_position
		for tgt in PlasmaTargetRegistry.get_targets().duplicate():
			if not is_instance_valid(tgt) or tgt == self:
				continue
			var d := Vector2(tgt.global_position.x - blast_pos.x, tgt.global_position.y - blast_pos.y).length()
			if d <= 4.2:
				if tgt is ExplosiveBarrel3D:
					(tgt as ExplosiveBarrel3D).trigger_chain_detonate(0.08)
				elif tgt.has_method("on_blast_hit"):
					tgt.call("on_blast_hit")

		if game_manager and game_manager.has_method("register_combo_action"):
			game_manager.register_combo_action(250, blast_pos, "BOOM! +250")
		if on_fusion_charge.is_valid():
			on_fusion_charge.call(15.0)
		queue_free()


class SectorVaultGate3D extends Area3D:
	signal vault_triggered(banked_cells: int)

	var sector_number: int = 1
	var is_training_vault: bool = false
	var _triggered: bool = false
	var _beam_mesh: MeshInstance3D
	var _mat_secured: StandardMaterial3D
	var game_manager: Node = null
	var on_fusion_charge: Callable = Callable()

	func setup(pos: Vector3, sec: int, training: bool = false) -> void:
		position = pos
		sector_number = sec
		is_training_vault = training

	func _ready() -> void:
		collision_layer = SciFiVisual3D.LAYER_TRIGGER
		collision_mask = SciFiVisual3D.LAYER_PLAYER
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.4, 8.0, 1.5)
		col.shape = box
		col.position = Vector3(0.0, 4.0, 0.0)
		add_child(col)

		# Unity SectorVaultGate3D: diagonal PylonL/R, ArchTop, central amber VaultBeam, overhead Label3D
		var frame_mat := SciFiVisual3D.get_mat("steel_vault", Color(0.20, 0.25, 0.34), 0.78, 0.65)
		var amber_mat := SciFiVisual3D.get_mat("vault_amber", Color(1.0, 0.74, 0.12), 0.2, 0.90, Color(1.5, 0.95, 0.10))
		_mat_secured = SciFiVisual3D.get_mat("vault_secured", Color(0.15, 1.0, 0.55), 0.2, 0.90, Color(0.25, 1.8, 0.85))

		var p_l := SciFiVisual3D.make_box(Vector3(0.32, 4.4, 0.32), frame_mat, true)
		p_l.position = Vector3(-0.75, 2.1, -0.55)
		add_child(p_l)
		var p_r := SciFiVisual3D.make_box(Vector3(0.32, 4.4, 0.32), frame_mat, true)
		p_r.position = Vector3(0.75, 2.1, 0.55)
		add_child(p_r)
		var arch_frame := SciFiVisual3D.make_box(Vector3(1.85, 0.35, 1.45), frame_mat, true)
		arch_frame.position = Vector3(0.0, 4.35, 0.0)
		add_child(arch_frame)

		_beam_mesh = SciFiVisual3D.make_cylinder(0.225, 4.2, amber_mat, false)
		_beam_mesh.position = Vector3(0.0, 2.1, 0.0)
		add_child(_beam_mesh)

		var lbl := Label3D.new()
		lbl.text = "TRAINING VAULT" if is_training_vault else "SECTOR %d VAULT" % sector_number
		lbl.font_size = 42
		lbl.pixel_size = 0.012
		lbl.modulate = Color(1.0, 0.85, 0.20)
		lbl.outline_size = 4
		lbl.position = Vector3(0.0, 4.98, 0.0)
		add_child(lbl)

		body_entered.connect(_on_body_entered)

	func _on_body_entered(body: Node3D) -> void:
		if _triggered:
			return
		if body is PlayerController or body.has_method("bounce_combiner"):
			_triggered = true
			if _beam_mesh and _mat_secured:
				_beam_mesh.material_override = _mat_secured
			var flat_bonus := 0 if is_training_vault else 3
			var banked := UpgradeState.bank_cargo(sector_number, flat_bonus)
			UpgradeState.record_sector_reached(sector_number)
			if body is PlayerController and (body as PlayerController).can_shoot:
				(body as PlayerController).add_ammo(6)
			if on_fusion_charge.is_valid():
				on_fusion_charge.call(18.0)
			if game_manager and game_manager.has_method("add_score"):
				game_manager.add_score(400, global_position + Vector3(0.0, 2.1, 0.0), "VAULT BANKED! +%d CELLS" % banked)
			SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position + Vector3(0.0, 1.5, 0.0), Color(0.2, 1.0, 0.6), 10)
			RetroAudio.play_vault_unlock()
			vault_triggered.emit(banked)

	func _process(_delta: float) -> void:
		pass


class DistanceFlag3D extends Area3D:
	var best_meters: int = 0
	var _passed: bool = false
	var _banner: MeshInstance3D
	var _mat_idle: StandardMaterial3D
	var _mat_done: StandardMaterial3D
	var game_manager: Node = null

	func _ready() -> void:
		collision_layer = SciFiVisual3D.LAYER_TRIGGER
		collision_mask = SciFiVisual3D.LAYER_PLAYER
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.9, 6.0, 1.4)
		col.shape = box
		col.position = Vector3(0.0, 3.0, 0.0)
		add_child(col)

		# Unity AttachHoloBeacon: PylonBase + PylonMast + HoloBanner + BEST label
		var steel_mat := SciFiVisual3D.get_mat("steel", Color(0.22, 0.28, 0.36), 0.8, 0.6)
		_mat_idle = SciFiVisual3D.get_mat("beacon_gold", Color(1.0, 0.75, 0.10), 0.2, 0.90, Color(1.3, 0.9, 0.1))
		_mat_done = SciFiVisual3D.get_mat("beacon_passed", Color(0.16, 1.0, 0.56), 0.2, 0.90, Color(0.2, 1.6, 0.6))
		var base := SciFiVisual3D.make_cylinder(0.325, 0.50, steel_mat, true)
		base.position = Vector3(0.0, 0.25, 0.0)
		add_child(base)
		var pole := SciFiVisual3D.make_cylinder(0.08, 5.0, steel_mat, true)
		pole.position = Vector3(0.0, 2.5, 0.0)
		add_child(pole)
		_banner = SciFiVisual3D.make_box(Vector3(1.0, 0.6, 0.08), _mat_idle, false)
		_banner.position = Vector3(0.55, 4.0, 0.0)
		add_child(_banner)

		var lbl := Label3D.new()
		lbl.text = "BEST %dm" % best_meters
		lbl.font_size = 42
		lbl.pixel_size = 0.012
		lbl.modulate = Color(1.0, 0.85, 0.20)
		lbl.outline_size = 4
		lbl.position = Vector3(0.0, 5.4, 0.0)
		add_child(lbl)

		body_entered.connect(_on_body_entered)

	func _on_body_entered(body: Node3D) -> void:
		if _passed:
			return
		if body is PlayerController or body.has_method("bounce_combiner"):
			_passed = true
			_banner.material_override = _mat_done
			_banner.position.y += 0.45
			RetroAudio.play_record_flag()
			if game_manager and game_manager.has_method("add_score"):
				game_manager.add_score(500, global_position + Vector3(0.0, 3.2, 0.0), "NEW BEST! %dm +500" % best_meters)
