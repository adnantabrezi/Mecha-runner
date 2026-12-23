class_name EndgameElites
extends RefCounted

## High-threat endgame enemy archetypes spawned in late sectors (Sector 4+)
## and endlessly scaled Overdrive Loops (2500m+).

static func _tint_model_hull(root: Node, armor_col: Color, accent_col: Color, key_prefix: String) -> void:
	if root == null:
		return
	var dark_mat := SciFiVisual3D.get_mat(key_prefix + "_armor", armor_col, 0.58, 0.62)
	var glow_mat := SciFiVisual3D.get_mat(key_prefix + "_glow", accent_col, 0.15, 0.90, accent_col * 2.4)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_surface_override_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).emission_enabled:
				mi.set_surface_override_material(s, glow_mat)
			else:
				mi.set_surface_override_material(s, dark_mat)


class AegisVanguardEnemy extends EnemyBase:
	## Heavily armored, non-stompable vanguard with a directional frontal Energy Shield.
	## Deflects frontal standard plasma bolts while guarding; counter by flapping/shooting from
	## behind, dashing through its barrier, or punishing its laser-burst reload window.
	var on_spawn_orb: Callable = Callable()
	var _threat_tier: int = 5
	var _shield_up: bool = true
	var _burst_cd: float = 2.4
	var _windup_t: float = 0.0
	var _exposed_t: float = 0.0
	var _shots_left: int = 0
	var _shot_gap_t: float = 0.0
	var _anim_t: float = 0.0

	var _leg_l: Node3D
	var _leg_r: Node3D
	var _shield_panel: MeshInstance3D
	var _warn_beacon: MeshInstance3D
	var _mat_shield_on: StandardMaterial3D
	var _mat_shield_weak: StandardMaterial3D
	var _mat_beacon_idle: StandardMaterial3D
	var _mat_beacon_warn: StandardMaterial3D

	func setup(pos: Vector3, threat_tier: int = 5) -> void:
		position = pos
		_threat_tier = maxi(1, threat_tier)
		var base_hp := 5 + clampi((_threat_tier - 5), 0, 5)
		hp = int(ceil(float(base_hp) * (1.5 if CoopSessionConfig.is_coop else 1.0)))
		max_hp = hp
		gravity = -31.392
		stompable = false
		walk_speed = 2.6 + clampf(float(maxi(0, _threat_tier - 4)) * 0.22, 0.0, 1.35)
		score_value = 950
		fusion_reward = 28.0
		ammo_drop_chance = 1.0
		powerup_drop_chance = 0.45

	func _ready() -> void:
		super._ready()
		_setup_box_collider(Vector3(1.18, 1.56, 1.05))
		_visual = SciFiVisual3D.instantiate_model("HeavyMech")
		if _visual:
			_visual.position = Vector3(0.0, -0.78, 0.0)
			_visual.scale = Vector3.ONE * 1.12
			add_child(_visual)
			EndgameElites._tint_model_hull(_visual, Color(0.11, 0.12, 0.16), Color(1.0, 0.22, 0.28), "vanguard_mk")
			_leg_l = _visual.find_child("Leg_L", true, false) as Node3D
			_leg_r = _visual.find_child("Leg_R", true, false) as Node3D

			_mat_shield_on = SciFiVisual3D.get_mat("vanguard_shield_on", Color(0.10, 0.85, 1.0, 0.48), 0.15, 0.90, Color(0.25, 1.65, 2.2), true)
			_mat_shield_weak = SciFiVisual3D.get_mat("vanguard_shield_weak", Color(1.0, 0.48, 0.16, 0.14), 0.10, 0.80, Color(1.1, 0.4, 0.1), true)
			_shield_panel = SciFiVisual3D.make_box(Vector3(0.92, 1.36, 0.12), _mat_shield_on, false)
			_shield_panel.position = Vector3(0.0, 0.82, 0.72)
			_visual.add_child(_shield_panel)

			var rim_mat := SciFiVisual3D.get_mat("vanguard_rim", Color(0.20, 0.95, 1.0), 0.2, 0.95, Color(0.35, 2.0, 2.4))
			for dy in [-0.66, 0.66]:
				var bar := SciFiVisual3D.make_box(Vector3(0.98, 0.08, 0.16), rim_mat, false)
				bar.position = Vector3(0.0, 0.82 + dy, 0.72)
				_visual.add_child(bar)

			_mat_beacon_idle = SciFiVisual3D.create_unlit_mat(Color(1.0, 0.35, 0.18), false, false, 1.5)
			_mat_beacon_warn = SciFiVisual3D.create_unlit_mat(Color(1.0, 0.12, 0.18), false, false, 2.8)
			_warn_beacon = SciFiVisual3D.make_sphere(0.16, _mat_beacon_idle, false)
			_warn_beacon.position = Vector3(0.0, 1.62, 0.18)
			_visual.add_child(_warn_beacon)

	func _sync_shield_vis() -> void:
		if _shield_panel:
			_shield_panel.visible = _shield_up or _windup_t > 0.0
			_shield_panel.material_override = _mat_shield_on if _shield_up else _mat_shield_weak

	func on_plasma_hit_from(dmg: int, hit_pos: Vector3, bolt_dir: Vector2) -> void:
		if _dead:
			return
		var from_front := ((hit_pos.x - global_position.x) * dir >= -0.15) or (bolt_dir.x * dir < -0.15)
		if _shield_up and from_front:
			RetroAudio.play_bump()
			SciFiVisual3D.spawn_impact_sparks(get_parent(), hit_pos, Color(0.25, 0.96, 1.0), 6)
			if dmg >= 2:
				# High-caliber/piercing bolt still chips through armor
				_take_hit(1, false)
			elif game_manager and game_manager.has_method("spawn_float_text"):
				game_manager.spawn_float_text("SHIELDED!", global_position + Vector3(0.0, 1.15, 0.0), Color(0.35, 0.95, 1.0))
			return
		_take_hit(dmg, false)

	func on_dash_hit(dmg: int = 3, pc: Node3D = null, _crit: bool = false) -> void:
		if _dead:
			return
		if _shield_up:
			_shield_up = false
			_exposed_t = 1.65
			_sync_shield_vis()
			RetroAudio.play_shield_break()
			UpgradeState.record_shield_shatter()
			SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position + Vector3(dir * 0.6, 0.4, 0.0), Color(0.25, 0.96, 1.0), 14)
			if game_manager and game_manager.has_method("spawn_float_text"):
				game_manager.spawn_float_text("SHIELD SHATTER!", global_position + Vector3(0.0, 1.25, 0.0), Color(1.0, 0.78, 0.22))
		super.on_dash_hit(dmg, pc, _crit)

	func _tick_ai(delta: float) -> void:
		if _exposed_t > 0.0:
			_exposed_t -= delta
			_shield_up = false
			if _exposed_t <= 0.0:
				_shield_up = true
		if _warn_beacon:
			var warn := _windup_t > 0.0 and (int(_windup_t * 18.0) % 2 == 0)
			_warn_beacon.material_override = _mat_beacon_warn if warn else _mat_beacon_idle
		_sync_shield_vis()

		var tgt: Node3D = player_provider.call(global_position, 13.5) if player_provider.is_valid() else null
		if is_instance_valid(tgt) and _windup_t <= 0.0 and _shots_left <= 0:
			var dx := tgt.global_position.x - global_position.x
			if absf(dx) > 0.7:
				dir = 1.0 if dx > 0.0 else -1.0
			_burst_cd -= delta
			if _burst_cd <= 0.0 and absf(dx) <= 11.5:
				_windup_t = 0.68
				RetroAudio.play_enemy_warn(0.84)

		if _windup_t > 0.0:
			_windup_t -= delta
			velocity.x = 0.0
			velocity.y = maxf(MAX_FALL_SPEED, velocity.y + gravity * delta)
			move_and_slide()
			global_position.z = 0.0
			if _visual:
				_visual.rotation_degrees.y = 76.0 if dir > 0.0 else -76.0
			if _windup_t <= 0.0:
				_shield_up = false
				_shots_left = 3 if _threat_tier >= 7 else 2
				_shot_gap_t = 0.0
			if global_position.y < -12.0:
				queue_free()
			return

		if _shots_left > 0:
			_shot_gap_t -= delta
			velocity.x = 0.0
			velocity.y = maxf(MAX_FALL_SPEED, velocity.y + gravity * delta)
			move_and_slide()
			global_position.z = 0.0
			if _shot_gap_t <= 0.0:
				_shots_left -= 1
				_shot_gap_t = 0.16
				if on_spawn_orb.is_valid():
					RetroAudio.play_enemy_shot(0.86)
					var orb_spd := 7.6 + clampf(float(_threat_tier - 5) * 0.45, 0.0, 3.0)
					var vy := 0.10 if _shots_left == 1 else -0.04
					on_spawn_orb.call(global_position + Vector3(dir * 0.85, 0.25, 0.0), Vector2(dir, vy).normalized(), orb_spd)
				if _shots_left <= 0:
					_exposed_t = 0.90
					_burst_cd = maxf(1.55, 2.75 - float(maxi(0, _threat_tier - 5)) * 0.15)
			if global_position.y < -12.0:
				queue_free()
			return

		var saved_spd := walk_speed
		if is_instance_valid(tgt) and _shield_up:
			walk_speed = saved_spd * 1.38
		var hold_ledge := false
		if is_instance_valid(tgt) and patrol_ledge_check and is_on_floor():
			var chase_lookahead := maxf(0.16, absf(walk_speed) * delta + 0.08)
			if not _has_ground_ahead(dir, chase_lookahead):
				hold_ledge = true
		if hold_ledge:
			# Stand ground with shield facing the player instead of reversing away or walking off cliffs.
			velocity.x = 0.0
			if uses_gravity:
				velocity.y = maxf(MAX_FALL_SPEED, velocity.y + gravity * delta)
			move_and_slide()
			global_position.z = 0.0
			_stuck_timer = 0.0
			_last_x = global_position.x
			if _visual:
				_visual.rotation_degrees.y = 76.0 if dir > 0.0 else -76.0
			if global_position.y < -12.0:
				queue_free()
		else:
			super._tick_ai(delta)
		walk_speed = saved_spd
		_anim_t += delta * absf(velocity.x) * 2.2
		if _leg_l: _leg_l.rotation_degrees.x = sin(_anim_t) * 24.0
		if _leg_r: _leg_r.rotation_degrees.x = -sin(_anim_t) * 24.0


class PhantomStalkerEnemy extends EnemyBase:
	## Telegraphed blink-lunge aerial assassin drone that tracks altitude, fires aimed orbs,
	## paints a red lock-line, and slashes through the player's lane.
	enum PState { STALK, TELEGRAPH, LUNGE, RECOVER }
	var on_spawn_orb: Callable = Callable()
	var _threat_tier: int = 5
	var _pstate: PState = PState.STALK
	var _state_t: float = 0.0
	var _fire_cd: float = 1.9
	var _lunge_cd: float = 2.5
	var _lunge_dir: Vector2 = Vector2.LEFT
	var _anchor_pos: Vector3
	var _t: float = 0.0

	var _wing_l: Node3D
	var _wing_r: Node3D
	var _halo: MeshInstance3D
	var _telegraph_beam: MeshInstance3D

	func setup(pos: Vector3, threat_tier: int = 5) -> void:
		position = pos
		_anchor_pos = pos
		_threat_tier = maxi(1, threat_tier)
		hp = 3 + clampi((_threat_tier - 5) / 2, 0, 3)
		if CoopSessionConfig.is_coop:
			hp += 1
		max_hp = hp
		stompable = true
		uses_gravity = false
		patrol_ledge_check = false
		walk_speed = 3.2 + clampf(float(maxi(0, _threat_tier - 4)) * 0.25, 0.0, 1.5)
		score_value = 900
		fusion_reward = 26.0
		ammo_drop_chance = 0.90
		powerup_drop_chance = 0.42

	func _ready() -> void:
		super._ready()
		_anchor_pos = position
		_setup_box_collider(Vector3(1.05, 0.84, 0.95))
		_visual = SciFiVisual3D.instantiate_model("HunterDrone")
		if _visual:
			_visual.position = Vector3(0.0, -0.45, 0.0)
			_visual.scale = Vector3.ONE * 1.12
			add_child(_visual)
			EndgameElites._tint_model_hull(_visual, Color(0.14, 0.07, 0.20), Color(1.0, 0.14, 0.55), "stalker_void")
			_wing_l = _visual.find_child("Wing_L", true, false) as Node3D
			_wing_r = _visual.find_child("Wing_R", true, false) as Node3D

			var halo_mat := SciFiVisual3D.get_mat("stalker_halo", Color(1.0, 0.16, 0.58), 0.15, 0.92, Color(2.6, 0.24, 1.25))
			_halo = SciFiVisual3D.make_torus(0.55, 0.62, halo_mat, 18)
			_halo.position = Vector3(0.0, 0.48, 0.0)
			_halo.rotation_degrees = Vector3(72.0, 0.0, 0.0)
			_visual.add_child(_halo)

			var beam_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.16, 0.36, 0.85), true, true, 2.4)
			_telegraph_beam = SciFiVisual3D.make_cylinder(0.04, 6.2, beam_mat, false)
			_telegraph_beam.rotation_degrees = Vector3(0.0, 0.0, -90.0)
			_telegraph_beam.visible = false
			add_child(_telegraph_beam)

	func _on_player_touch(body: Node3D) -> void:
		if _dead or not _is_game_running():
			return
		# Active blink-lunge slashes cleanly unless player dashes/Aegis-clears or stomps directly overhead
		if _pstate == PState.LUNGE and body is PlayerController:
			var pc := body as PlayerController
			if pc.is_dashing:
				if pc.try_claim_dash_hit(self):
					on_dash_hit(pc.get_dash_damage(), pc, false)
				return
			if pc.is_invincible_active():
				on_dash_hit(5, pc, false)
				return
			if pc.global_position.y > global_position.y + 0.38 and pc.velocity.y <= 0.0:
				_on_stomped_by(pc)
			else:
				pc.take_damage()
			return
		super._on_player_touch(body)

	func _tick_ai(delta: float) -> void:
		_t += delta
		var flap := sin(_t * 22.0) * (28.0 if _pstate != PState.LUNGE else 8.0)
		if _wing_l: _wing_l.rotation_degrees.z = flap
		if _wing_r: _wing_r.rotation_degrees.z = -flap
		if _halo:
			_halo.rotation.y += delta * (7.0 if _pstate == PState.LUNGE else 2.8)

		var tgt: Node3D = player_provider.call(global_position, 15.5) if player_provider.is_valid() else null
		match _pstate:
			PState.STALK:
				if _telegraph_beam:
					_telegraph_beam.visible = false
				if is_instance_valid(tgt):
					var to_p := Vector2(tgt.global_position.x - global_position.x, tgt.global_position.y + 1.15 - global_position.y)
					dir = 1.0 if to_p.x >= 0.0 else -1.0
					var hover_floor := minf(_anchor_pos.y - 3.5, -1.5)
					var desired := Vector2(tgt.global_position.x - dir * 5.2, maxf(hover_floor, tgt.global_position.y + 1.45) + sin(_t * 3.0) * 0.55)
					var step := desired - Vector2(global_position.x, global_position.y)
					if step.length() > 0.15:
						global_position += Vector3(step.normalized().x, step.normalized().y, 0.0) * walk_speed * delta
					_fire_cd -= delta
					if _fire_cd <= 0.0 and on_spawn_orb.is_valid():
						_fire_cd = maxf(1.55, 2.55 - float(maxi(0, _threat_tier - 5)) * 0.14)
						RetroAudio.play_enemy_shot(1.22)
						var aim_v := Vector2(tgt.global_position.x - global_position.x, tgt.global_position.y - global_position.y).normalized()
						var spd := 7.8 + clampf(float(_threat_tier - 5) * 0.40, 0.0, 2.8)
						on_spawn_orb.call(global_position + Vector3(aim_v.x * 0.5, aim_v.y * 0.5, 0.0), aim_v, spd)
					_lunge_cd -= delta
					if _lunge_cd <= 0.0 and to_p.length() <= 10.5:
						_pstate = PState.TELEGRAPH
						_state_t = maxf(0.48, 0.72 - float(maxi(0, _threat_tier - 5)) * 0.03)
						RetroAudio.play_enemy_warn(1.25)
						_lunge_dir = Vector2(tgt.global_position.x - global_position.x, tgt.global_position.y + 0.1 - global_position.y).normalized()
						if _lunge_dir.length_squared() < 0.01:
							_lunge_dir = Vector2(dir, 0.0)
				else:
					global_position = Vector3(_anchor_pos.x + sin(_t * 1.4) * 3.0, _anchor_pos.y + sin(_t * 2.6) * 0.75, 0.0)
			PState.TELEGRAPH:
				_state_t -= delta
				# Track player cleanly for the first 60% of windup, then lock aim so dodge feels fair
				if _state_t > 0.26 and is_instance_valid(tgt):
					var d := Vector2(tgt.global_position.x - global_position.x, tgt.global_position.y - global_position.y)
					if d.length_squared() > 0.05:
						_lunge_dir = d.normalized()
						dir = 1.0 if _lunge_dir.x >= 0.0 else -1.0
				if _telegraph_beam:
					_telegraph_beam.visible = true
					_telegraph_beam.scale = Vector3(1.5 if _state_t <= 0.25 else 1.0, 1.0, 1.5 if _state_t <= 0.25 else 1.0)
					_telegraph_beam.position = Vector3(_lunge_dir.x * 3.1, _lunge_dir.y * 3.1, 0.0)
					_telegraph_beam.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(atan2(_lunge_dir.y, _lunge_dir.x)) - 90.0)
				if _state_t <= 0.0:
					_pstate = PState.LUNGE
					_state_t = 0.36
					if _telegraph_beam:
						_telegraph_beam.visible = false
						_telegraph_beam.scale = Vector3.ONE
					RetroAudio.play_elite_warp()
			PState.LUNGE:
				_state_t -= delta
				var lunge_spd := 15.8 + clampf(float(maxi(0, _threat_tier - 5)) * 0.75, 0.0, 4.0)
				var motion := Vector3(_lunge_dir.x, _lunge_dir.y, 0.0) * lunge_spd * delta
				var col := move_and_collide(motion)
				if col != null:
					var n := col.get_normal()
					if n.y > 0.35:
						_lunge_dir.y = maxf(0.0, _lunge_dir.y)
						var skim := Vector3(col.get_remainder().x, maxf(0.0, col.get_remainder().y), 0.0)
						if skim.length_squared() > 0.0001:
							move_and_collide(skim)
					elif absf(n.x) > 0.6:
						_state_t = 0.0
				var lunge_floor := minf(_anchor_pos.y - 5.2, -2.5)
				if global_position.y < lunge_floor:
					global_position.y = lunge_floor
					_lunge_dir.y = maxf(0.0, _lunge_dir.y)
				if _state_t <= 0.0:
					_pstate = PState.RECOVER
					_state_t = 0.78
					_lunge_cd = maxf(1.8, 2.75 - float(maxi(0, _threat_tier - 5)) * 0.14)
			PState.RECOVER:
				_state_t -= delta
				if _state_t <= 0.0:
					_pstate = PState.STALK
		global_position.z = 0.0
		if _visual:
			_visual.rotation_degrees.y = 76.0 if dir > 0.0 else -76.0


class PlasmaSniperEnemy extends EnemyBase:
	## Long-range precision marksman mech that paints an aiming laser, locks trajectory,
	## fires high-velocity 2-round diagonal bursts, and backsteps if rushed.
	var on_spawn_orb: Callable = Callable()
	var _threat_tier: int = 5
	var _aim_t: float = 0.0
	var _cooldown_t: float = 1.4
	var _burst_left: int = 0
	var _burst_gap: float = 0.0
	var _evade_cd: float = 0.0
	var _anim_t: float = 0.0
	var _aim_vec: Vector2 = Vector2.LEFT

	var _leg_l: Node3D
	var _leg_r: Node3D
	var _barrel_pivot: Node3D
	var _laser_sight: MeshInstance3D
	var _mat_laser_track: StandardMaterial3D
	var _mat_laser_lock: StandardMaterial3D

	func setup(pos: Vector3, threat_tier: int = 5) -> void:
		position = pos
		_threat_tier = maxi(1, threat_tier)
		hp = 4 + clampi((_threat_tier - 5) / 2, 0, 3)
		if CoopSessionConfig.is_coop:
			hp += 1
		max_hp = hp
		stompable = true
		uses_gravity = true
		patrol_ledge_check = true
		walk_speed = 1.65
		score_value = 850
		fusion_reward = 25.0
		ammo_drop_chance = 1.0
		powerup_drop_chance = 0.40

	func _ready() -> void:
		super._ready()
		_setup_box_collider(Vector3(0.95, 1.24, 0.95))
		_visual = SciFiVisual3D.instantiate_model("ShieldBot")
		if _visual:
			_visual.position = Vector3(0.0, -0.62, 0.0)
			_visual.scale = Vector3.ONE * 1.12
			add_child(_visual)
			EndgameElites._tint_model_hull(_visual, Color(0.16, 0.14, 0.22), Color(1.0, 0.62, 0.10), "sniper_apex")
			_leg_l = _visual.find_child("Leg_L", true, false) as Node3D
			_leg_r = _visual.find_child("Leg_R", true, false) as Node3D

		_barrel_pivot = Node3D.new()
		_barrel_pivot.position = Vector3(0.0, 0.24, 0.0)
		add_child(_barrel_pivot)
		var gun_mat := SciFiVisual3D.get_mat("sniper_rail", Color(0.18, 0.22, 0.28), 0.72, 0.65)
		var optic_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.42, 0.10), false, false, 2.2)
		var barrel := SciFiVisual3D.make_cylinder(0.075, 1.15, gun_mat, false)
		barrel.rotation_degrees = Vector3(0.0, 0.0, -90.0)
		barrel.position = Vector3(0.45, 0.0, 0.0)
		_barrel_pivot.add_child(barrel)
		var muzzle := SciFiVisual3D.make_sphere(0.11, optic_mat, false)
		muzzle.position = Vector3(1.0, 0.0, 0.0)
		_barrel_pivot.add_child(muzzle)

		_mat_laser_track = SciFiVisual3D.create_unlit_mat(Color(1.0, 0.65, 0.10, 0.55), true, true, 1.8)
		_mat_laser_lock = SciFiVisual3D.create_unlit_mat(Color(1.0, 0.12, 0.18, 0.92), true, true, 2.8)
		_laser_sight = SciFiVisual3D.make_cylinder(0.024, 14.0, _mat_laser_track, false)
		_laser_sight.rotation_degrees = Vector3(0.0, 0.0, -90.0)
		_laser_sight.position = Vector3(7.5, 0.0, 0.0)
		_laser_sight.visible = false
		_barrel_pivot.add_child(_laser_sight)

	func _on_stomped_by(pc: PlayerController) -> void:
		pc.bounce(12.5)
		_take_hit(2, true)

	func _has_safe_backstep(back_dir: float) -> bool:
		var space := get_world_3d().direct_space_state
		if space == null:
			return false
		var ext := _ground_half_extents()
		var col_y_off := _col_shape.position.y if _col_shape else 0.0
		var feet_y_rel := col_y_off - ext.y
		var d := 1.0 if back_dir >= 0.0 else -1.0
		var dists: Array[float] = [0.65, 1.25, 1.85]
		for dist: float in dists:
			var orig := global_position + Vector3(d * dist, feet_y_rel + 0.78, 0.0)
			var end := global_position + Vector3(d * dist, feet_y_rel - 0.50, 0.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(orig, end, SciFiVisual3D.LAYER_WORLD))
			if hit.is_empty():
				return false
		return true

	func _tick_ai(delta: float) -> void:
		if _evade_cd > 0.0:
			_evade_cd -= delta
		var tgt: Node3D = player_provider.call(global_position, 22.0) if player_provider.is_valid() else null
		if is_instance_valid(tgt):
			var to_p := Vector2(tgt.global_position.x - global_position.x, tgt.global_position.y - (global_position.y + 0.24))
			dir = 1.0 if to_p.x >= 0.0 else -1.0
			# Evasive backstep hop when player closes distance quickly (only when full landing span is solid)
			if _evade_cd <= 0.0 and is_on_floor() and absf(to_p.x) < 3.6 and absf(to_p.y) < 2.2 and _has_safe_backstep(-dir):
				_evade_cd = 2.6
				velocity.x = -dir * 5.4
				velocity.y = 8.4
				_aim_t = 0.0
				_burst_left = 0
				RetroAudio.play_elite_warp()
				if _laser_sight:
					_laser_sight.visible = false
			elif _burst_left > 0:
				_burst_gap -= delta
				velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
				if _burst_gap <= 0.0:
					_burst_left -= 1
					_burst_gap = 0.16
					if on_spawn_orb.is_valid():
						RetroAudio.play_enemy_shot(1.12)
						var spd := 9.2 + clampf(float(maxi(0, _threat_tier - 5)) * 0.50, 0.0, 3.2)
						var spawn_p := _barrel_pivot.global_position + Vector3(_aim_vec.x * 0.95, _aim_vec.y * 0.95, 0.0)
						on_spawn_orb.call(spawn_p, _aim_vec, spd)
					if _burst_left <= 0:
						_cooldown_t = maxf(1.45, 2.35 - float(maxi(0, _threat_tier - 5)) * 0.14)
			elif _aim_t > 0.0:
				_aim_t -= delta
				velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
				if _aim_t > 0.34 and to_p.length_squared() > 0.05:
					_aim_vec = to_p.normalized()
				if _laser_sight:
					_laser_sight.visible = true
					_laser_sight.material_override = _mat_laser_lock if _aim_t <= 0.34 else _mat_laser_track
				if _aim_t <= 0.0:
					if _laser_sight:
						_laser_sight.visible = false
					_burst_left = 2
					_burst_gap = 0.0
			else:
				velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
				_cooldown_t -= delta
				if _cooldown_t <= 0.0 and to_p.length() <= 21.0:
					_aim_vec = to_p.normalized() if to_p.length_squared() > 0.05 else Vector2(dir, 0.0)
					_aim_t = maxf(0.85, 1.18 - float(maxi(0, _threat_tier - 5)) * 0.05)
					RetroAudio.play_enemy_warn(1.38)
		else:
			if _laser_sight:
				_laser_sight.visible = false
			velocity.x = 0.0

		if absf(velocity.x) > 0.01:
			var move_dir := signf(velocity.x)
			var lookahead := maxf(0.14, absf(velocity.x) * delta + 0.06)
			if is_on_floor():
				if not _has_ground_ahead(move_dir, lookahead, 0.90):
					velocity.x = 0.0
			elif not _has_ground_ahead(move_dir, lookahead, 1.75):
				velocity.x = 0.0

		velocity.y = maxf(MAX_FALL_SPEED, velocity.y + gravity * delta)
		move_and_slide()
		global_position.z = 0.0
		if is_on_floor() and absf(velocity.x) > 0.01:
			if not _has_ground_ahead(signf(velocity.x), 0.14, 0.90):
				velocity.x = 0.0
		if _visual:
			_visual.rotation_degrees.y = 76.0 if dir > 0.0 else -76.0
		if _barrel_pivot:
			var ang := atan2(_aim_vec.y, _aim_vec.x) if is_instance_valid(tgt) else (0.0 if dir > 0.0 else PI)
			_barrel_pivot.rotation_degrees.z = rad_to_deg(ang)
		if absf(velocity.x) > 0.2:
			_anim_t += delta * 14.0
			var l_swing := sin(_anim_t) * 20.0
			if _leg_l: _leg_l.rotation_degrees.x = l_swing
			if _leg_r: _leg_r.rotation_degrees.x = -l_swing
		else:
			if _leg_l: _leg_l.rotation_degrees.x = 0.0
			if _leg_r: _leg_r.rotation_degrees.x = 0.0
		if global_position.y < -12.0:
			queue_free()
