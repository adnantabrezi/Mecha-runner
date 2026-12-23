class_name CrimsonWyrmBoss
extends Node3D

signal boss_defeated

enum State {
	DORMANT,
	INTRO_CUTSCENE,
	SLITHER_PATROL,
	TURN_AROUND,
	PLASMA_ROAR,
	TAIL_SMACK,
	SERPENT_LUNGE,
	DIG_BURROW,
	SURPRISE_HEAD_SMASH,
	ENRAGE_SURGE,
	DEFEATED,
}

var boss_title: String = "AEGIS R-03 CRIMSON WYRM"
var hp: int = 220
var max_hp: int = 220
var is_hud_visible: bool = false

var _arena_min_x: float = 0.0
var _arena_max_x: float = 33.0
var _ground_top_y: float = -1.5
var _trigger_x: float = 9.2
var _trapped_arena: bool = true

var _state: State = State.DORMANT
var _state_timer: float = 0.0
var _patrol_timer: float = 1.45
var _attack_idx: int = 0
var _invuln_timer: float = 0.0
var _enraged: bool = false
var _beam_hurt_cd: float = 0.0
var _sim_time: float = 0.0
var _submerged: bool = false
var _facing: float = -1.0
var _current_yaw: float = 0.0
var _current_roll: float = 0.0
var _pending_post_turn: State = State.SLITHER_PATROL
var _turn_target_facing: float = -1.0
var _turn_start_yaw: float = 0.0
var _turn_target_yaw: float = 0.0
var _turn_flipped: bool = false
var _turn_start_pos: Vector3 = Vector3.ZERO
var _turn_end_pos: Vector3 = Vector3.ZERO
var _turn_has_dest: bool = false
var _turn_speed: float = 2.20
var _anchor_pos: Vector3 = Vector3.ZERO
var _crater_warn_x: float = 0.0
var _entry_x: float = 0.0
var _burrow_dive_x: float = 0.0
var _smash_body_x: float = 0.0
var _lunge_start_x: float = 0.0
var _lunge_end_x: float = 0.0
var _lunge_anchor: Vector3 = Vector3.ZERO
var _did_impact: bool = false
var _hit_flash_timer: float = 0.0
var _lunge_orb_idx: int = 0
var _dive_sfx_done: bool = false
var _lunge_dash_sfx_done: bool = false
var _supply_dir := BossArenaSupplyDirector.new()
var _base_model_scale: Vector3 = Vector3.ONE * (14.5 / 32.14)

var _model: Node3D
var _anim: AnimationPlayer
var _skel: Skeleton3D
var _coil: WyrmCoilModifier
var _bone_torso: int = -1
var _bone_head: int = -1
var _bone_jaw: int = -1
var _bone_mid: int = -1
var _bone_tail: int = -1
var _torso_area: Area3D
var _head_area: Area3D
var _body_area: Area3D
var _tail_area: Area3D
var _barriers: Array[Node3D] = []
var _beam_outer: Node3D
var _beam_core: Node3D
var _beam_telegraph: Node3D
var _charge_orb: MeshInstance3D
var _impact_orb: MeshInstance3D
var _muzzle_light: OmniLight3D
var _impact_light: OmniLight3D
var _crater_marker: MeshInstance3D

var game_manager: Node = null
var camera: PlatformerCamera3D = null
var player_provider: Callable = Callable()
var all_players_provider: Callable = Callable()
var on_fusion_charge: Callable = Callable()
var on_spawn_powerup: Callable = Callable()
var on_spawn_timed_powerup: Callable = Callable()
var on_spawn_orb: Callable = Callable()
var narrative_hud: Node = null

func is_boss_entity() -> bool:
	return true

var _loop_speed_mult: float = 1.0

func set_loop_difficulty(loop_idx: int) -> void:
	if loop_idx <= 1:
		return
	max_hp = int(round(float(max_hp) * (1.0 + 0.45 * float(loop_idx - 1))))
	hp = max_hp
	_loop_speed_mult = clampf(1.0 + 0.14 * float(loop_idx - 1), 1.0, 1.55)
	boss_title = "AEGIS R-03 CRIMSON WYRM [MK.%d]" % loop_idx

func init_arena(arena_min_x: float, arena_max_x: float, ground_top_y: float, trigger_x: float, trapped: bool = true) -> void:
	_arena_min_x = arena_min_x
	_arena_max_x = arena_max_x
	_ground_top_y = ground_top_y
	_trigger_x = trigger_x
	_trapped_arena = trapped
	max_hp = 380 if CoopSessionConfig.is_coop else 220
	hp = max_hp
	position = Vector3(_arena_max_x + 8.0, _ground_top_y - 9.0, 0.0)

func _create_hitbox_area(size: Vector3, is_crit_head: bool) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = SciFiVisual3D.LAYER_ENEMY
	area.collision_mask = SciFiVisual3D.LAYER_PLAYER
	area.monitoring = false
	area.monitorable = false
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	area.add_child(col)
	add_child(area)
	area.body_entered.connect(_on_player_touch)
	if is_crit_head:
		area.set_meta("crit_boss", self)
	return area

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	reset_physics_interpolation()
	PlasmaTargetRegistry.register_target(self)
	_head_area = _create_hitbox_area(Vector3(2.8, 2.2, 2.2), true)
	_torso_area = _create_hitbox_area(Vector3(2.2, 2.4, 2.2), false)
	_body_area = _create_hitbox_area(Vector3(3.6, 2.0, 2.2), false)
	_tail_area = _create_hitbox_area(Vector3(3.0, 1.7, 2.2), false)

	_model = SciFiVisual3D.instantiate_model("CrimsonWyrmBoss")
	if _model:
		_base_model_scale = Vector3.ONE * (14.5 / 32.14)
		_model.scale = _base_model_scale
		_model.rotation_degrees.y = 0.0
		add_child(_model)
		_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _anim:
			_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
		_skel = _model.find_child("Skeleton3D", true, false) as Skeleton3D
		if _skel:
			_bone_torso = _skel.find_bone("TorsoCore")
			_bone_head = _skel.find_bone("Head")
			_bone_jaw = _skel.find_bone("Jaw")
			_bone_mid = _skel.find_bone("Seg_06")
			_bone_tail = _skel.find_bone("Seg_11")
			if _bone_tail < 0:
				_bone_tail = _skel.find_bone("Tail")
			_coil = WyrmCoilModifier.new()
			_skel.add_child(_coil)
			_coil.setup(_skel)
		_play_anim("IdleSlither", true)

	var outer_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.24, 0.08, 0.85), true, true, 2.8)
	var core_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.96, 0.82, 0.96), true, true, 4.4)
	var tele_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.52, 0.14, 0.78), true, true, 2.4)

	_beam_outer = _make_cyl_beam_node(0.46, outer_mat)
	_beam_outer.visible = false
	add_child(_beam_outer)
	_beam_core = _make_cyl_beam_node(0.16, core_mat)
	_beam_core.visible = false
	add_child(_beam_core)
	_beam_telegraph = _make_cyl_beam_node(0.06, tele_mat)
	_beam_telegraph.visible = false
	add_child(_beam_telegraph)

	_charge_orb = SciFiVisual3D.make_sphere(0.5, SciFiVisual3D.create_unlit_mat(Color(1.0, 0.56, 0.16, 0.94), true, true, 4.2), false)
	_charge_orb.visible = false
	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.34, 0.10)
	_muzzle_light.omni_range = 9.0
	_muzzle_light.light_energy = 0.0
	_charge_orb.add_child(_muzzle_light)
	add_child(_charge_orb)

	_impact_orb = SciFiVisual3D.make_sphere(0.5, SciFiVisual3D.create_unlit_mat(Color(1.0, 0.86, 0.32, 0.95), true, true, 4.4), false)
	_impact_orb.visible = false
	_impact_light = OmniLight3D.new()
	_impact_light.light_color = Color(1.0, 0.30, 0.10)
	_impact_light.omni_range = 8.0
	_impact_light.light_energy = 0.0
	_impact_orb.add_child(_impact_light)
	add_child(_impact_orb)

	_crater_marker = SciFiVisual3D.make_cylinder(1.8, 0.14, outer_mat, false)
	_crater_marker.visible = false
	add_child(_crater_marker)
	_sync_hitboxes()

func _make_cyl_beam_node(radius: float, mat: Material) -> Node3D:
	var pivot := Node3D.new()
	var cyl := SciFiVisual3D.make_cylinder(radius, 1.0, mat, false)
	cyl.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	pivot.add_child(cyl)
	return pivot

func _hide_beam_vfx() -> void:
	if _beam_outer: _beam_outer.visible = false
	if _beam_core: _beam_core.visible = false
	if _beam_telegraph: _beam_telegraph.visible = false
	if _charge_orb: _charge_orb.visible = false
	if _impact_orb: _impact_orb.visible = false
	if _muzzle_light: _muzzle_light.light_energy = 0.0
	if _impact_light: _impact_light.light_energy = 0.0

func _exit_tree() -> void:
	_set_players_hold(false)
	PlasmaTargetRegistry.unregister_target(self)

func _set_players_hold(hold: bool) -> void:
	BossArenaPhysics.set_players_cutscene_hold(all_players_provider, hold, game_manager)

func _play_anim(clip: String, loop: bool = false, speed: float = 1.0, fade: float = 0.12, start_offset: float = 0.0) -> void:
	if _anim and _anim.has_animation(clip):
		var a := _anim.get_animation(clip)
		if a:
			a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		if not loop and _anim.current_animation == clip:
			_anim.seek(0.0, true)
		_anim.play(clip, fade, speed * _loop_speed_mult)
		if start_offset > 0.0 and a and a.length > 0.01:
			_anim.seek(start_offset * a.length, true)

func _get_nearest_player() -> Node3D:
	if player_provider.is_valid():
		return player_provider.call(global_position, 100.0)
	return null

func _normalize_back_arc_yaw(y: float) -> float:
	var r := fposmod(y, 360.0)
	if r > 0.5 and r <= 180.0:
		return -r
	if r > 180.0:
		return r - 360.0
	return 0.0

func _apply_yaw_and_roll(yaw: float, roll: float) -> void:
	_current_yaw = yaw
	_current_roll = roll
	if _model:
		_model.rotation_degrees = Vector3(0.0, yaw, -roll)

func _update_facing_smooth(delta: float, target_x: float, target_roll: float) -> void:
	var dx := target_x - global_position.x
	if absf(dx) > 1.2:
		_facing = 1.0 if dx >= 0.0 else -1.0
	var desired_yaw := -180.0 if _facing > 0.0 else 0.0
	var next_yaw := move_toward(_normalize_back_arc_yaw(_current_yaw), desired_yaw, 380.0 * delta)
	var next_roll := lerpf(_current_roll, target_roll, minf(1.0, delta * 7.0))
	_apply_yaw_and_roll(next_yaw, next_roll)

func _sync_model_facing() -> void:
	_apply_yaw_and_roll(-180.0 if _facing > 0.0 else 0.0, 0.0)

func _bone_local_pos(bone_idx: int, fallback: Vector3) -> Vector3:
	if _model and _skel and bone_idx >= 0:
		var origin: Vector3 = _skel.get_bone_global_pose(bone_idx).origin
		if _coil and not _coil.is_clear() and _coil.has_cached_origin(bone_idx):
			origin = _coil.get_cached_origin(bone_idx)
		var p := _model.transform * origin
		return Vector3(p.x, p.y, 0.0)
	return fallback

func _sync_hitboxes() -> void:
	var fight_active := _state != State.DORMANT and _state != State.INTRO_CUTSCENE and _state != State.DEFEATED and not _submerged
	var fwd := -cos(deg_to_rad(_current_yaw))
	var torso_p := _bone_local_pos(_bone_torso, Vector3(fwd * 3.79, 0.05, 0.0)) + Vector3(fwd * 0.14, 0.92, 0.0)
	var head_p := _bone_local_pos(_bone_head, Vector3(fwd * 5.12, 0.07, 0.0)) + Vector3(fwd * 0.45, 1.15, 0.0)
	var body_p := _bone_local_pos(_bone_mid, Vector3(fwd * 0.41, 0.0, 0.0)) + Vector3(0.0, 0.65, 0.0)
	var tail_p := _bone_local_pos(_bone_tail, Vector3(-fwd * 3.20, 0.0, 0.0)) + Vector3(0.0, 0.72, 0.0)

	for pair in [
		[_torso_area, torso_p],
		[_head_area, head_p],
		[_body_area, body_p],
		[_tail_area, tail_p],
	]:
		var area := pair[0] as Area3D
		var lp := pair[1] as Vector3
		if area == null:
			continue
		area.position = lp
		var active := fight_active and (global_position.y + lp.y > _ground_top_y - 0.35)
		area.monitoring = active
		area.monitorable = active

func _physics_process(delta: float) -> void:
	var combat_active := _state != State.DORMANT and _state != State.INTRO_CUTSCENE and _state != State.DEFEATED
	var combat_dt := delta * (_loop_speed_mult if combat_active else 1.0)
	_sim_time += combat_dt
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _beam_hurt_cd > 0.0:
		_beam_hurt_cd = maxf(0.0, _beam_hurt_cd - delta)
	if _state != State.PLASMA_ROAR and ((_beam_outer and _beam_outer.visible) or (_beam_telegraph and _beam_telegraph.visible) or (_charge_orb and _charge_orb.visible)):
		_hide_beam_vfx()
	if _hit_flash_timer > 0.0 and _model:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		var pulse := 1.0 + sin((_hit_flash_timer / 0.14) * PI) * 0.045
		_model.scale = _base_model_scale * pulse
	elif _model and _model.scale != _base_model_scale:
		_model.scale = _base_model_scale

	var tgt := _get_nearest_player()
	match _state:
		State.DORMANT:
			if is_instance_valid(tgt) and tgt.global_position.x >= _trigger_x:
				_begin_intro()
		State.INTRO_CUTSCENE:
			_state_timer += delta
			if _state_timer < 0.45:
				_crater_marker.visible = true
				_crater_marker.global_position = Vector3(_entry_x, _ground_top_y + 0.08, 0.0)
				_crater_marker.scale = Vector3.ONE * (0.75 + 0.35 * sin(_state_timer * 24.0))
				if Engine.get_physics_frames() % 3 == 0:
					SciFiVisual3D.spawn_impact_sparks(get_parent(), Vector3(_entry_x, _ground_top_y + 0.15, 0.0), Color(1.0, 0.38, 0.12), 4)
			else:
				_crater_marker.visible = false
				var u := clampf((_state_timer - 0.45) / 1.50, 0.0, 1.0)
				var start_p := Vector3(_entry_x, _ground_top_y - 6.5, -0.35)
				var end_p := Vector3(_entry_x, _ground_top_y + 3.6, 0.0)
				global_position = start_p.lerp(end_p, Ease.out_cubic(u))
				var intro_roll := lerpf(16.0, 0.0, smoothstep(0.35, 1.0, u))
				_apply_yaw_and_roll(0.0, intro_roll)
				if not _did_impact and u >= 0.32:
					_did_impact = true
					_lock_arena_barriers()
					_play_anim("PlasmaRoar", false, 1.25, 0.14)
					RetroAudio.play_boss_burrow(true)
					RetroAudio.play_boss_roar("wyrm")
					BossArenaPhysics.spawn_blast_sphere(get_parent(), Vector3(_entry_x, _ground_top_y + 0.35, 0.0), Color(1.0, 0.32, 0.10), 6.2, 0.48)
					BossArenaPhysics.spawn_shockwave_ring(get_parent(), Vector3(_entry_x, _ground_top_y + 0.15, 0.0), 10.5, Color(1.0, 0.35, 0.12))
					SciFiVisual3D.spawn_impact_sparks(get_parent(), Vector3(_entry_x, _ground_top_y + 0.35, 0.0), Color(1.0, 0.45, 0.12), 14)
					if camera:
						camera.shake(0.35, 0.25)
			if _state_timer >= 2.40:
				_lock_arena_barriers()
				_apply_yaw_and_roll(0.0, 0.0)
				_set_players_hold(false)
				if camera: camera.release_focus()
				_enter_patrol(0.85)
		State.SLITHER_PATROL:
			_tick_patrol(combat_dt, tgt)
		State.TURN_AROUND:
			_tick_turn_around(combat_dt, tgt)
		State.PLASMA_ROAR:
			_tick_plasma_roar(combat_dt)
		State.TAIL_SMACK:
			_tick_tail_smack(combat_dt)
		State.SERPENT_LUNGE:
			_tick_lunge(combat_dt)
		State.DIG_BURROW:
			_tick_burrow(combat_dt, tgt)
		State.SURPRISE_HEAD_SMASH:
			_tick_head_smash(combat_dt)
		State.ENRAGE_SURGE:
			_state_timer += combat_dt
			var hover_y := _ground_top_y + 5.90 + sin(_state_timer * 10.0) * 0.25
			global_position = _resolve_move(global_position.move_toward(Vector3(clampf(global_position.x, _arena_min_x + 7.2, _arena_max_x - 7.2), hover_y, 0.0), 8.0 * delta))
			if is_instance_valid(tgt):
				_update_facing_smooth(delta, tgt.global_position.x, 0.0)
			if Engine.get_physics_frames() % 4 == 0:
				var tp := global_position + _bone_local_pos(_bone_torso, Vector3(_facing * 3.8, 0.0, 0.0))
				SciFiVisual3D.spawn_impact_sparks(get_parent(), tp, Color(1.0, 0.45, 0.15), 4)
			if _state_timer >= 1.35:
				_enter_patrol(0.65)
		State.DEFEATED:
			_state_timer += delta
			if _model:
				_model.visible = _state_timer < 2.1
			position += Vector3(_facing * 1.4 * delta, -1.8 * delta, 0.0)
			_apply_yaw_and_roll(_current_yaw, sin(_state_timer * 16.0) * 18.0)
			var fno := Engine.get_physics_frames()
			if fno % 4 == 0 and _state_timer < 2.1:
				var tp := global_position + _bone_local_pos(_bone_torso, Vector3.ZERO) + Vector3(randf_range(-4.5, 4.5), randf_range(-1.2, 1.2), 0.0)
				SciFiVisual3D.spawn_impact_sparks(get_parent(), tp, Color(1.0, 0.45, 0.12), 5)
				RetroAudio.play_boss_spark()
				if fno % 12 == 0:
					RetroAudio.play_explosion(0.92)
					BossArenaPhysics.spawn_blast_sphere(get_parent(), tp, Color(1.0, 0.35, 0.10), 4.2, 0.35)
			if not _did_impact and _state_timer >= 2.05:
				_did_impact = true
				RetroAudio.play_explosion(1.25)
				BossArenaPhysics.spawn_blast_sphere(get_parent(), global_position + Vector3(0.0, 0.5, 0.0), Color(1.0, 0.52, 0.14), 7.8, 0.60)
				SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(1.0, 0.90, 0.25), 14)
			if _state_timer >= 2.2:
				queue_free()

	_sync_hitboxes()
	if _state != State.DORMANT and _state != State.INTRO_CUTSCENE and _state != State.DEFEATED:
		_supply_dir.tick(delta, global_position.x, _enraged)

func _lock_arena_barriers() -> void:
	if _trapped_arena and _barriers.is_empty():
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_min_x - 0.5, _ground_top_y))
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_max_x + 0.5, _ground_top_y))
		RetroAudio.play_boss_barrier_slam()

func _begin_intro() -> void:
	_state = State.INTRO_CUTSCENE
	_state_timer = 0.0
	_did_impact = false
	is_hud_visible = true
	_facing = -1.0
	_sync_model_facing()
	if _model:
		_model.visible = true
	_entry_x = BossArenaPhysics.find_clear_vertical_x(
		get_world_3d(), (_arena_min_x + _arena_max_x) * 0.5 + 2.0,
		_arena_min_x + 7.2, _arena_max_x - 7.2, _ground_top_y, 3.0, _ground_top_y + 5.2
	)
	global_position = Vector3(_entry_x, _ground_top_y - 6.5, -0.35)
	reset_physics_interpolation()
	_play_anim("SurpriseHeadSmash", false, 0.85, 0.06)
	_set_players_hold(true)
	BossArenaPhysics.corral_players_into_arena(all_players_provider, _arena_min_x, _arena_max_x, _ground_top_y)
	_supply_dir.configure(get_parent(), _arena_min_x, _arena_max_x, _ground_top_y, game_manager, player_provider, all_players_provider, on_fusion_charge, Color(1.0, 0.30, 0.14), true)
	if camera:
		camera.set_arena_bounds(_arena_min_x + 8.5, _arena_max_x - 8.5)
		camera.zoom_to_focus(Vector3(_entry_x, _ground_top_y + 1.8, 0.0), 7.4, 2.4)
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "ALERT // CRIMSON WYRM", "Subterranean serpent breaching Plasma Reactor floor!", 2.8)
	RetroAudio.play_boss_alarm()
	RetroAudio.play_boss_burrow(false)

func _enter_patrol(dur: float) -> void:
	_hide_beam_vfx()
	_crater_marker.visible = false
	_submerged = false
	if _coil:
		_coil.clear()
	if _model:
		_model.visible = true
	_state = State.SLITHER_PATROL
	_patrol_timer = dur
	_play_anim("IdleSlither", true, 1.45 if _enraged else 1.15, 0.14)

func _begin_turn_around(desired_facing: float, next_state: State, has_dest: bool = false, dest: Vector3 = Vector3.ZERO) -> void:
	_state = State.TURN_AROUND
	_state_timer = 0.0
	_submerged = false
	_turn_flipped = false
	_hide_beam_vfx()
	_crater_marker.visible = false
	if _model:
		_model.visible = true

	_pending_post_turn = next_state
	_turn_target_facing = 1.0 if desired_facing >= 0.0 else -1.0
	_turn_start_yaw = _normalize_back_arc_yaw(_current_yaw)
	_turn_target_yaw = -180.0 if _turn_target_facing > 0.0 else 0.0
	_turn_start_pos = global_position
	_turn_has_dest = has_dest
	_turn_end_pos = dest if has_dest else Vector3(
		clampf(global_position.x, _arena_min_x + 7.2, _arena_max_x - 7.2),
		_ground_top_y + 5.80,
		0.0
	)
	_turn_speed = 2.15 if _enraged else 1.75
	_play_anim("IdleSlither", true, 1.45 if _enraged else 1.15, 0.12)
	RetroAudio.play_boss_swoop(0.94)

func _tick_turn_around(_delta: float, tgt: Node3D) -> void:
	_state_timer += _delta
	var dur := 1.958 / _turn_speed
	var u := clampf(_state_timer / dur, 0.0, 1.0)
	if _turn_has_dest or absf(global_position.x - _turn_end_pos.x) > 0.2 or absf(global_position.y - _turn_end_pos.y) > 0.2:
		var next_turn := _turn_start_pos.lerp(_turn_end_pos, smoothstep(0.0, 1.0, u))
		global_position = _resolve_move(next_turn)

	# Curl the spine into a flat ring in the view plane (the old version swept
	# the whole body through -90 yaw, which read as a 3D propeller turn).  At
	# maximum coil the ring coin-flips through a short yaw window; it is
	# edge-on to the camera for those frames, which hides the reversal.  Then
	# the coil unwinds and the serpent is left facing the other way.
	var coil := sin(u * PI)
	coil *= coil
	if _coil:
		_coil.body_radians = deg_to_rad(360.0) * coil
		_coil.neck_radians = deg_to_rad(-95.0) * coil
	var flip := smoothstep(0.46, 0.54, u)
	_apply_yaw_and_roll(_turn_start_yaw - 180.0 * flip, 0.0)

	if not _turn_flipped and u >= 0.5:
		_turn_flipped = true
		_facing = _turn_target_facing
		_snap_turn_burst()

	if _state_timer < dur * 0.94:
		return

	if _coil:
		_coil.clear()
	_facing = _turn_target_facing
	_apply_yaw_and_roll(_turn_target_yaw, 0.0)
	match _pending_post_turn:
		State.PLASMA_ROAR:
			_start_roar_now()
		State.TAIL_SMACK:
			_start_tail_smack_now()
		State.SERPENT_LUNGE:
			_start_lunge_now()
		_:
			_enter_patrol(0.55 if _enraged else 0.80)

func _snap_turn_burst() -> void:
	var core := global_position + _bone_local_pos(_bone_torso, Vector3.ZERO)
	RetroAudio.play_boss_spark()
	SciFiVisual3D.spawn_impact_sparks(get_parent(), core, Color(1.0, 0.46, 0.14), 12)
	BossArenaPhysics.spawn_blast_sphere(get_parent(), core, Color(1.0, 0.55, 0.18), 2.8, 0.20)
	BossArenaPhysics.spawn_shockwave_ring(get_parent(), core, 5.4, Color(1.0, 0.30, 0.12))
	if camera:
		camera.shake(0.16, 0.14)

func _tick_patrol(delta: float, tgt: Node3D) -> void:
	# Unity CrimsonWyrmBoss2D.UpdateSlitherPatrol: MoveTowards + BossArenaPhysics + coiled TurnAround.
	var center := (_arena_min_x + _arena_max_x) * 0.5
	var half_span := maxf(8.0, (_arena_max_x - _arena_min_x) * 0.5 - 7.5)
	var t := _sim_time * (1.50 if _enraged else 1.15)
	var px := tgt.global_position.x if is_instance_valid(tgt) else center
	var side_offset := half_span * 0.42 if px >= center else -half_span * 0.42
	var target_x := clampf(center + side_offset + sin(t) * 3.0, _arena_min_x + 7.2, _arena_max_x - 7.2)
	var target_y := _ground_top_y + 5.20 + cos(t * 2.0) * 0.35
	var speed := 11.4 if _enraged else 8.6

	if is_instance_valid(tgt):
		var desired := 1.0 if tgt.global_position.x >= global_position.x else -1.0
		if absf(tgt.global_position.x - global_position.x) > 2.4 and desired != _facing:
			_begin_turn_around(desired, State.SLITHER_PATROL, true, Vector3(target_x, _ground_top_y + 5.20, 0.0))
			return

	global_position = _resolve_move(global_position.move_toward(Vector3(target_x, target_y, 0.0), speed * delta))
	if is_instance_valid(tgt):
		var bank_roll := clampf((target_x - global_position.x) * _facing * 1.8, -8.0, 8.0)
		_update_facing_smooth(delta, tgt.global_position.x, bank_roll)

	_patrol_timer -= delta
	if _patrol_timer <= 0.0:
		var mode := _attack_idx % 4
		_attack_idx += 1
		_state_timer = 0.0
		_did_impact = false
		match mode:
			0:
				var stay_right := px < center
				var dest := Vector3(_arena_max_x - 7.8 if stay_right else _arena_min_x + 7.8, _ground_top_y + 5.70, 0.0)
				var d_face := -1.0 if stay_right else 1.0
				var d_yaw := -180.0 if d_face > 0.0 else 0.0
				if d_face != _facing or absf(_normalize_back_arc_yaw(_current_yaw) - d_yaw) > 18.0:
					_begin_turn_around(d_face, State.PLASMA_ROAR, true, dest)
				else:
					_start_roar_now()
			1:
				var dest := Vector3(clampf(center, _arena_min_x + 9.0, _arena_max_x - 9.0), _ground_top_y + 5.70, 0.0)
				var d_face := 1.0 if px >= dest.x else -1.0
				var d_yaw := -180.0 if d_face > 0.0 else 0.0
				if d_face != _facing or absf(_normalize_back_arc_yaw(_current_yaw) - d_yaw) > 18.0:
					_begin_turn_around(d_face, State.TAIL_SMACK, true, dest)
				else:
					_start_tail_smack_now()
			2:
				var start_right := global_position.x >= center
				var dash_start := Vector3(_arena_max_x - 6.8 if start_right else _arena_min_x + 6.8, _ground_top_y + 5.80, 0.0)
				var dash_end_x := _arena_min_x + 6.8 if start_right else _arena_max_x - 6.8
				var d_face := 1.0 if dash_end_x >= dash_start.x else -1.0
				var d_yaw := -180.0 if d_face > 0.0 else 0.0
				if d_face != _facing or absf(_normalize_back_arc_yaw(_current_yaw) - d_yaw) > 18.0:
					_begin_turn_around(d_face, State.SERPENT_LUNGE, true, dash_start)
				else:
					_start_lunge_now()
			3:
				_burrow_dive_x = _find_clear_dive_x()
				_dive_sfx_done = false
				_state = State.DIG_BURROW
				RetroAudio.play_boss_swoop(0.84)
				_play_anim("DigBurrow", false, 1.30 if _enraged else 1.12, 0.10)

func _start_roar_now() -> void:
	_state = State.PLASMA_ROAR
	_state_timer = 0.0
	_did_impact = false
	_submerged = false
	var stay_right := _facing < 0.0
	_anchor_pos = Vector3(_arena_max_x - 7.8 if stay_right else _arena_min_x + 7.8, _ground_top_y + 5.70, 0.0)
	_sync_model_facing()
	RetroAudio.play_boss_charge(0.86)
	_play_anim("PlasmaRoar", false, 1.28 if _enraged else 1.08, 0.08)

func _start_tail_smack_now() -> void:
	_state = State.TAIL_SMACK
	_state_timer = 0.0
	_did_impact = false
	_submerged = false
	_crater_marker.scale = Vector3.ONE
	var center := (_arena_min_x + _arena_max_x) * 0.5
	_anchor_pos = Vector3(clampf(center, _arena_min_x + 9.0, _arena_max_x - 9.0), _ground_top_y + 5.70, 0.0)
	_sync_model_facing()
	RetroAudio.play_boss_charge(0.75)
	_play_anim("TailSmack", false, 1.32 if _enraged else 1.12, 0.10)

func _start_lunge_now() -> void:
	_state = State.SERPENT_LUNGE
	_state_timer = 0.0
	_did_impact = false
	_lunge_orb_idx = 0
	_lunge_dash_sfx_done = false
	_submerged = false
	var center := (_arena_min_x + _arena_max_x) * 0.5
	var start_right := global_position.x >= center
	_lunge_anchor = global_position
	_lunge_start_x = _arena_max_x - 6.8 if start_right else _arena_min_x + 6.8
	_lunge_end_x = _arena_min_x + 6.8 if start_right else _arena_max_x - 6.8
	_facing = 1.0 if _lunge_end_x >= _lunge_start_x else -1.0
	_sync_model_facing()
	RetroAudio.play_boss_charge(1.05)
	_play_anim("SerpentLunge", false, 1.38 if _enraged else 1.15, 0.08)

func _resolve_move(next_pos: Vector3) -> Vector3:
	var fwd := -cos(deg_to_rad(_current_yaw))
	var res := BossArenaPhysics.resolve_solid_movement(
		self, global_position, next_pos, Vector2(3.6, 2.0), Vector2(0.0, 0.65), 0.14, 1.6
	)
	if absf(fwd) > 0.25:
		res = BossArenaPhysics.resolve_solid_movement(
			self, global_position, res, Vector2(4.2, 2.2), Vector2(fwd * 4.1, 0.90), 0.14, 1.6
		)
		res = BossArenaPhysics.resolve_solid_movement(
			self, global_position, res, Vector2(3.2, 1.7), Vector2(-fwd * 4.2, 0.65), 0.14, 1.6
		)
	return res

func _resolve_breach_move(next_pos: Vector3) -> Vector3:
	return BossArenaPhysics.resolve_solid_movement(
		self, global_position, next_pos, Vector2(3.6, 2.2), Vector2(_facing * 4.3, 0.90), 0.14, 1.6
	)

func _tick_plasma_roar(delta: float) -> void:
	_state_timer += delta
	var spd := 1.28 if _enraged else 1.08
	var dur := 3.958 / spd
	var charge_end := 1.38 / spd
	var beam_end := 2.85 / spd
	if _state_timer < charge_end * 0.65:
		global_position = _resolve_move(global_position.move_toward(_anchor_pos, 11.0 * delta))
	else:
		var bob := _anchor_pos + Vector3(-_facing * sin(_state_timer * 7.0) * 0.06, sin(_state_timer * 5.5) * 0.14, 0.0)
		global_position = _resolve_move(bob)

	var mouth_local := _bone_local_pos(_bone_jaw if _bone_jaw >= 0 else _bone_head, Vector3(_facing * 5.2, 0.0, 0.0)) + Vector3(_facing * 0.55, 0.45, 0.0)
	var muzzle := global_position + mouth_local

	var u := clampf((_state_timer - charge_end) / maxf(0.1, beam_end - charge_end), 0.0, 1.0)
	var pitch := lerpf(-56.0, -6.0, smoothstep(0.0, 1.0, u)) if not _enraged else (lerpf(-58.0, -6.0, smoothstep(0.0, 1.0, u / 0.65)) if u < 0.65 else lerpf(-6.0, -34.0, smoothstep(0.0, 1.0, (u - 0.65) / 0.35)))
	var b_dir := Vector2(_facing * cos(deg_to_rad(pitch)), sin(deg_to_rad(pitch))).normalized()
	var dist := BossArenaPhysics.raycast_solid_distance(get_world_3d(), muzzle, b_dir, 56.0)

	if _state_timer < charge_end:
		var ct := clampf(_state_timer / maxf(0.1, charge_end), 0.0, 1.0)
		var orb_s := lerpf(0.32, 1.10, ct * ct) + sin(_sim_time * 28.0) * 0.07
		_charge_orb.visible = true
		_charge_orb.position = mouth_local
		_charge_orb.scale = Vector3.ONE * orb_s
		_muzzle_light.light_energy = lerpf(1.4, 4.2, ct)
		_impact_orb.visible = false
		_impact_light.light_energy = 0.0

		_beam_outer.visible = false
		_beam_core.visible = false
		_beam_telegraph.visible = true
		var tele_w := 0.85 + absf(sin(_sim_time * 22.0)) * 0.95
		_beam_telegraph.position = mouth_local + Vector3(b_dir.x, b_dir.y, 0.0) * (dist * 0.5)
		_beam_telegraph.scale = Vector3(dist, tele_w, tele_w)
		_beam_telegraph.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(atan2(b_dir.y, b_dir.x)))
	elif _state_timer <= beam_end:
		if not _did_impact:
			_did_impact = true
			if camera:
				camera.shake(0.36, 0.36)
			RetroAudio.play_boss_roar("wyrm")
			RetroAudio.play_boss_beam(0.84)
			if on_spawn_orb.is_valid():
				var impact_pt := muzzle + Vector3(b_dir.x, b_dir.y, 0.0) * dist + Vector3(0.0, 0.35, 0.0)
				for sgn in [-1.0, 1.0]:
					var v := Vector2(sgn * 4.2, 8.6)
					on_spawn_orb.call(impact_pt, v.normalized(), v.length(), 1.4)
		_beam_telegraph.visible = false
		_beam_outer.visible = true
		_beam_core.visible = true
		var wave := sin(_sim_time * 48.0)
		var ow := 1.0 + wave * 0.16
		var cw := 1.0 + wave * 0.16
		var mid := mouth_local + Vector3(b_dir.x, b_dir.y, 0.0) * (dist * 0.5)
		var ang := rad_to_deg(atan2(b_dir.y, b_dir.x))
		_beam_outer.position = mid
		_beam_outer.scale = Vector3(dist, ow, ow)
		_beam_outer.rotation_degrees = Vector3(0.0, 0.0, ang)
		_beam_core.position = mid
		_beam_core.scale = Vector3(dist, cw, cw)
		_beam_core.rotation_degrees = Vector3(0.0, 0.0, ang)

		_charge_orb.visible = true
		_charge_orb.position = mouth_local
		_charge_orb.scale = Vector3.ONE * (0.95 + wave * 0.18)
		_muzzle_light.light_energy = 4.2

		var hit_local := mouth_local + Vector3(b_dir.x, b_dir.y, 0.0) * dist
		var isc := 0.85 + sin(_sim_time * 36.0) * 0.20
		_impact_orb.visible = true
		_impact_orb.position = hit_local
		_impact_orb.scale = Vector3(isc * 1.35, isc * 0.82, isc * 1.35)
		_impact_light.light_energy = 4.6
		if Engine.get_physics_frames() % 3 == 0:
			SciFiVisual3D.spawn_impact_sparks(get_parent(), muzzle + Vector3(b_dir.x, b_dir.y, 0.0) * dist + Vector3(0.0, 0.1, 0.0), Color(1.0, 0.36, 0.10), 4)

		if _beam_hurt_cd <= 0.0 and BossArenaPhysics.check_beam_hit_players(all_players_provider, muzzle, b_dir, dist, 0.58):
			_beam_hurt_cd = 0.75
	else:
		_hide_beam_vfx()

	if _state_timer >= dur:
		_hide_beam_vfx()
		_end_attack()

func _tick_tail_smack(delta: float) -> void:
	_state_timer += delta
	var spd := 1.32 if _enraged else 1.12
	var impact_t := 1.56 / spd
	var dur := 3.708 / spd
	var dip := clampf(sin(clampf(_state_timer / dur, 0.0, 1.0) * PI), 0.0, 1.0)
	var target_y := lerpf(_ground_top_y + 5.70, _ground_top_y + 4.10, dip * 0.85)
	global_position = _resolve_move(global_position.move_toward(Vector3(_anchor_pos.x, target_y, 0.0), 9.0 * delta))

	var tail_local := _bone_local_pos(_bone_tail, Vector3(-_facing * 4.5, -2.5, 0.0))
	var tail_x := clampf(global_position.x + tail_local.x, _arena_min_x + 2.0, _arena_max_x - 2.0)
	if not _did_impact and _state_timer >= 0.45 / spd and _state_timer < impact_t:
		_crater_marker.visible = true
		_crater_marker.global_position = Vector3(tail_x, _ground_top_y + 0.08, 0.0)

	if not _did_impact and _state_timer >= impact_t:
		_did_impact = true
		_crater_marker.visible = false
		RetroAudio.play_boss_slam(0.88)
		if camera: camera.shake(0.30, 0.22)
		var slam_vfx := Vector3(tail_x, _ground_top_y + 0.25, 0.0)
		BossArenaPhysics.spawn_blast_sphere(get_parent(), slam_vfx, Color(1.0, 0.32, 0.10), 5.0, 0.42)
		SciFiVisual3D.spawn_impact_sparks(get_parent(), slam_vfx, Color(1.0, 0.42, 0.12), 10)
		var wave_spd := 13.8 if _enraged else 11.2
		for sgn in [-1.0, 1.0]:
			var w := BossArenaPhysics.BossWaveProjectile.new()
			w.setup(Vector3(tail_x + sgn * 1.2, _ground_top_y + 0.7, 0.0), sgn, wave_spd, Color(1.0, 0.24, 0.14), 0.95, 1.4)
			get_parent().add_child(w)
		if on_spawn_orb.is_valid():
			if _enraged:
				for ang_deg in [-55.0, -25.0, 25.0, 55.0]:
					var v := Vector2(sin(deg_to_rad(ang_deg)) * 8.2, cos(deg_to_rad(ang_deg)) * 10.2)
					on_spawn_orb.call(Vector3(tail_x, _ground_top_y + 0.6, 0.0), v.normalized(), v.length(), 1.45)
			else:
				for sgn in [-1.0, 1.0]:
					var v := Vector2(sgn * 4.8, 9.0)
					on_spawn_orb.call(Vector3(tail_x, _ground_top_y + 0.6, 0.0), v.normalized(), v.length(), 1.45)
	if _state_timer >= dur:
		_crater_marker.visible = false
		_end_attack()

func _tick_lunge(_delta: float) -> void:
	_state_timer += _delta
	var spd := 1.38 if _enraged else 1.15
	var dur := 3.458 / spd
	var coil_end := 0.95 / spd
	var dash_end := 1.95 / spd
	var dash_start := Vector3(_lunge_start_x, _ground_top_y + 5.80, 0.0)
	var dash_end_p := Vector3(_lunge_end_x, _ground_top_y + 5.80, 0.0)

	if _state_timer < coil_end:
		var u := smoothstep(0.0, 1.0, _state_timer / maxf(0.1, coil_end))
		global_position = _resolve_move(_lunge_anchor.lerp(dash_start, u))
		_apply_yaw_and_roll(-180.0 if _facing > 0.0 else 0.0, 8.0)
		return

	if _state_timer <= dash_end:
		if not _lunge_dash_sfx_done:
			_lunge_dash_sfx_done = true
			RetroAudio.play_boss_roar("wyrm")
			RetroAudio.play_boss_swoop(1.06)
		var du := smoothstep(0.0, 1.0, (_state_timer - coil_end) / maxf(0.2, dash_end - coil_end))
		var pos := dash_start.lerp(dash_end_p, du)
		pos.y -= sin(du * PI) * 2.15
		global_position = _resolve_move(pos)
		_apply_yaw_and_roll(-180.0 if _facing > 0.0 else 0.0, -10.0)
		if Engine.get_physics_frames() % 3 == 0:
			var h_pos := global_position + _bone_local_pos(_bone_head, Vector3(_facing * 5.2, 0.0, 0.0))
			SciFiVisual3D.spawn_impact_sparks(get_parent(), h_pos, Color(1.0, 0.25, 0.12), 4)
		var orb_count := 5 if _enraged else 3
		var next_u := float(_lunge_orb_idx + 1) / float(orb_count + 1)
		if _lunge_orb_idx < orb_count and du >= next_u and on_spawn_orb.is_valid():
			_lunge_orb_idx += 1
			RetroAudio.play_boss_orb(0.92)
			var m_pos := global_position + _bone_local_pos(_bone_head, Vector3(_facing * 5.2, 0.0, 0.0))
			var v := Vector2(_facing * 6.5, -2.0)
			on_spawn_orb.call(m_pos, v.normalized(), v.length(), 1.35)
		return

	var rec_u := clampf((_state_timer - dash_end) / maxf(0.15, dur - dash_end), 0.0, 1.0)
	var settle := dash_end_p.lerp(Vector3(_lunge_end_x, _ground_top_y + 5.80, 0.0), smoothstep(0.0, 1.0, rec_u))
	global_position = _resolve_move(settle)
	_apply_yaw_and_roll(-180.0 if _facing > 0.0 else 0.0, lerpf(-10.0, 0.0, rec_u))
	if _state_timer >= dur:
		_apply_yaw_and_roll(-180.0 if _facing > 0.0 else 0.0, 0.0)
		_end_attack()

func _find_clear_dive_x() -> float:
	var lo := _arena_min_x + 7.0
	var hi := _arena_max_x - 7.0
	var world := get_world_3d()
	var center := (_arena_min_x + _arena_max_x) * 0.5
	var ideal := clampf(center - _facing * 4.8, lo, hi)
	var cands := [0.0, 1.5, -1.5, 3.0, -3.0, 4.5, -4.5, 6.0, -6.0, 8.0, -8.0, 10.0, -10.0]
	for off in cands:
		var bx := clampf(global_position.x + float(off), lo, hi)
		var spire_x := bx + _facing * 4.5
		if BossArenaPhysics.is_vertical_corridor_clear(world, bx, _ground_top_y + 0.35, _ground_top_y + 5.20, 3.6) and BossArenaPhysics.is_vertical_corridor_clear(world, spire_x, _ground_top_y + 0.35, _ground_top_y + 5.20, 3.4):
			return bx
	return ideal

func _find_clear_smash_crater(desired_x: float, tgt_x: float) -> void:
	var lo := _arena_min_x + 3.0
	var hi := _arena_max_x - 3.0
	var world := get_world_3d()
	var cands := [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0, 4.0, -4.0, 5.5, -5.5, 7.0, -7.0, 9.0, -9.0, 11.0, -11.0]
	for off in cands:
		var cx := clampf(desired_x + float(off), lo, hi)
		for f_cand in [1.0 if tgt_x >= cx else -1.0, -1.0 if tgt_x >= cx else 1.0]:
			var f := float(f_cand)
			var bx := cx - f * 4.5
			if bx < _arena_min_x + 6.8 or bx > _arena_max_x - 6.8:
				continue
			var head_x := bx + f * 5.0
			var torso_x := bx + f * 3.8
			var mid_x := bx + f * 1.4
			if head_x < _arena_min_x + 1.5 or head_x > _arena_max_x - 1.5:
				continue
			var head_clear := BossArenaPhysics.is_vertical_corridor_clear(world, head_x, _ground_top_y + 0.30, _ground_top_y + 5.20, 1.8)
			var torso_clear := BossArenaPhysics.is_vertical_corridor_clear(world, torso_x, _ground_top_y + 0.30, _ground_top_y + 5.20, 1.8)
			var mid_clear := BossArenaPhysics.is_vertical_corridor_clear(world, bx, _ground_top_y + 0.30, _ground_top_y + 4.40, 2.2) and BossArenaPhysics.is_vertical_corridor_clear(world, mid_x, _ground_top_y + 0.30, _ground_top_y + 4.40, 2.0)
			if head_clear and torso_clear and mid_clear:
				_crater_warn_x = clampf(torso_x, lo, hi)
				_facing = f
				_smash_body_x = bx
				return
	var center := (_arena_min_x + _arena_max_x) * 0.5
	_facing = -1.0 if tgt_x < center else 1.0
	_crater_warn_x = BossArenaPhysics.find_clear_vertical_x(world, center, lo, hi, _ground_top_y, 2.4, _ground_top_y + 5.20)
	_smash_body_x = clampf(_crater_warn_x - _facing * 3.2, _arena_min_x + 6.8, _arena_max_x - 6.8)

func _tick_burrow(delta: float, tgt: Node3D) -> void:
	_state_timer += delta
	var spd := 1.30 if _enraged else 1.10
	var dive_t := 1.72 / spd
	var sub_dur := 0.72 if _enraged else 0.96
	if _state_timer < dive_t:
		_submerged = false
		if _model:
			_model.visible = true
		var align_t := dive_t * 0.38
		if _state_timer < align_t:
			global_position = _resolve_move(global_position.move_toward(Vector3(_burrow_dive_x, _ground_top_y + 5.5, 0.0), 24.0 * delta))
		else:
			if not _dive_sfx_done:
				_dive_sfx_done = true
				RetroAudio.play_boss_burrow(false)
			var d_u := (_state_timer - align_t) / maxf(0.1, dive_t - align_t)
			var next_y := lerpf(_ground_top_y + 5.5, _ground_top_y - 8.0, smoothstep(0.0, 1.0, d_u))
			var next_z := lerpf(0.0, 1.85, (d_u - 0.30) / 0.70) if d_u > 0.30 else 0.0
			_apply_yaw_and_roll(-180.0 if _facing > 0.0 else 0.0, -14.0 * d_u)
			if global_position.y >= _ground_top_y + 0.9:
				var moved := _resolve_move(Vector3(_burrow_dive_x, next_y, 0.0))
				global_position = Vector3(moved.x, moved.y, next_z)
			else:
				_submerged = true
				global_position = Vector3(_burrow_dive_x, next_y, next_z)
	elif _state_timer < dive_t + sub_dur:
		_submerged = true
		if _model:
			_model.visible = false
		if is_instance_valid(tgt):
			var p_face := (tgt as PlayerController).facing_dir if tgt is PlayerController else 1.0
			var desired := clampf(tgt.global_position.x - p_face * 5.2, _arena_min_x + 3.2, _arena_max_x - 3.2)
			_find_clear_smash_crater(desired, tgt.global_position.x)
		_crater_marker.visible = true
		_crater_marker.global_position = Vector3(_crater_warn_x, _ground_top_y + 0.1, 0.0)
		var pulse := 1.0 + sin(_sim_time * 32.0) * 0.18
		_crater_marker.scale = Vector3(pulse, 1.0, pulse)
		if not _did_impact and narrative_hud and narrative_hud.has_method("show_transmission"):
			_did_impact = true
			RetroAudio.play_boss_alarm()
			narrative_hud.call("show_transmission", "ALERT // SUBTERRANEAN BREACH", "! BEHIND YOU — HEAD SMASH !", 1.8)
	else:
		_submerged = false
		_crater_marker.visible = false
		if _model:
			_model.visible = true
		_sync_model_facing()
		global_position = Vector3(_smash_body_x, _ground_top_y + 1.40, 1.65)
		reset_physics_interpolation()
		_state = State.SURPRISE_HEAD_SMASH
		_state_timer = 0.0
		_did_impact = false
		RetroAudio.play_boss_burrow(true)
		_play_anim("SurpriseHeadSmash", false, _enraged_smash_speed(), 0.04)
		var erupt_pt := Vector3(_crater_warn_x, _ground_top_y + 0.15, 0.0)
		BossArenaPhysics.spawn_blast_sphere(get_parent(), erupt_pt, Color(1.0, 0.28, 0.08), 5.2, 0.42)
		SciFiVisual3D.spawn_impact_sparks(get_parent(), erupt_pt, Color(1.0, 0.48, 0.12), 10)

func _enraged_smash_speed() -> float:
	return 1.38 if _enraged else 1.18

func _tick_head_smash(delta: float) -> void:
	_state_timer += delta
	var spd := _enraged_smash_speed()
	var apex_t := 0.62 / spd
	var slam_t := 0.90 / spd
	var lift_t := 1.42 / spd
	var dur := 2.458 / spd
	var next_y: float = global_position.y
	var z_off: float = 0.0
	if _state_timer < apex_t:
		var u := smoothstep(0.0, 1.0, _state_timer / maxf(0.05, apex_t))
		next_y = lerpf(_ground_top_y + 1.40, _ground_top_y + 4.60, u)
		z_off = 1.65 if _state_timer < apex_t * 0.72 else lerpf(1.65, 0.45, (_state_timer - apex_t * 0.72) / maxf(0.05, apex_t * 0.28))
	elif _state_timer < lift_t:
		var u := clampf((_state_timer - apex_t) / maxf(0.05, slam_t - apex_t), 0.0, 1.0)
		next_y = lerpf(_ground_top_y + 4.60, _ground_top_y + 3.05, smoothstep(0.0, 1.0, u))
		z_off = lerpf(0.45, 0.0, u) if _state_timer < slam_t else 0.0
	else:
		var u := smoothstep(0.0, 1.0, (_state_timer - lift_t) / maxf(0.2, dur - lift_t))
		next_y = lerpf(_ground_top_y + 3.05, _ground_top_y + 5.80, u)
		z_off = 0.0

	var moved := _resolve_breach_move(Vector3(_smash_body_x, next_y, 0.0)) if next_y > _ground_top_y + 0.4 else Vector3(_smash_body_x, next_y, 0.0)
	global_position = Vector3(moved.x, moved.y, z_off)

	if not _did_impact and _state_timer >= slam_t:
		_did_impact = true
		RetroAudio.play_boss_slam(0.84)
		RetroAudio.play_boss_roar("wyrm")
		if camera: camera.shake(0.35, 0.25)
		var smash_pt := Vector3(_crater_warn_x, _ground_top_y + 0.15, 0.0)
		BossArenaPhysics.spawn_blast_sphere(get_parent(), smash_pt, Color(1.0, 0.30, 0.08), 6.2, 0.48)
		SciFiVisual3D.spawn_impact_sparks(get_parent(), smash_pt, Color(1.0, 0.50, 0.14), 12)
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), smash_pt, 9.0, Color(1.0, 0.28, 0.12))
		for sgn in [-1.0, 1.0]:
			var w := BossArenaPhysics.BossWaveProjectile.new()
			w.setup(Vector3(_crater_warn_x + sgn * 1.4, _ground_top_y + 0.7, 0.0), sgn, 12.0, Color(1.0, 0.25, 0.15), 0.95, 1.4)
			get_parent().add_child(w)
		if on_spawn_orb.is_valid():
			var count := 5 if _enraged else 3
			for i in count:
				var ang := deg_to_rad(lerpf(35.0, 145.0, float(i) / maxf(1.0, float(count - 1))))
				on_spawn_orb.call(Vector3(_crater_warn_x, _ground_top_y + 2.0, 0.0), Vector2(cos(ang), sin(ang)), 9.5, 1.45)

	if _state_timer >= dur:
		global_position = Vector3(_smash_body_x, maxf(global_position.y, _ground_top_y + 5.80), 0.0)
		_end_attack()

func _end_attack() -> void:
	_apply_yaw_and_roll(-180.0 if _facing > 0.0 else 0.0, 0.0)
	_enter_patrol(0.68 if _enraged else 0.95)

func _on_player_touch(body: Node3D) -> void:
	if _submerged or _state == State.DORMANT or _state == State.INTRO_CUTSCENE or _state == State.DEFEATED:
		return
	if body.has_method("bounce_combiner"):
		body.call("bounce_combiner", 14.0)
		take_hit(5, true, false)
		return
	if body is PlayerController:
		var pc := body as PlayerController
		if pc.is_dashing:
			if pc.try_claim_dash_hit(self):
				on_dash_hit(pc.get_dash_damage(), pc, false)
			return
		if pc.is_invincible_active():
			pc._apply_contact_strike(self, 2, Color(1.0, 0.86, 0.22), true)
			return
		# Passive contact with the Wyrm never damages the player; only airborne top stomps bounce & deal damage.
		if _state != State.DIG_BURROW and not pc.is_on_floor() and pc.global_position.y > global_position.y + 0.5 and pc.velocity.y <= 1.2:
			pc.bounce(15.5)
			take_hit(5, true, false)

func on_dash_hit(dmg: int = 4, _pc: Node3D = null, is_crit: bool = false) -> void:
	_invuln_timer = 0.0
	take_hit(dmg, false, is_crit)

func on_plasma_hit(dmg: int = 1) -> void:
	take_hit(dmg, false, false)

func on_plasma_crit_hit(dmg: int = 1) -> void:
	take_hit(dmg, false, true)

func on_blast_hit() -> void:
	take_hit(6, false, false)

func take_hit(base_dmg: int, from_stomp: bool, is_crit_head: bool) -> void:
	if _submerged or _state == State.DORMANT or _state == State.INTRO_CUTSCENE or _state == State.DEFEATED:
		return
	if _invuln_timer > 0.0:
		return
	_invuln_timer = 0.14 if from_stomp else (0.01 if CoopSessionConfig.is_coop else 0.05)
	_hit_flash_timer = 0.14
	var dmg := maxi(5, base_dmg * 4) if from_stomp else (int(ceil(float(base_dmg) * 1.5)) if is_crit_head else base_dmg)
	hp = maxi(0, hp - dmg)
	RetroAudio.play_boss_hit(is_crit_head or from_stomp)
	var hit_pt := global_position + (_bone_local_pos(_bone_head, Vector3(_facing * 5.0, 0.5, 0.0)) if is_crit_head else _bone_local_pos(_bone_torso, Vector3(_facing * 3.8, 0.5, 0.0)))
	var spark_col := Color(1.0, 0.90, 0.20) if from_stomp else (Color(1.0, 0.72, 0.18) if is_crit_head else Color(1.0, 0.40, 0.16))
	SciFiVisual3D.spawn_impact_sparks(get_parent(), hit_pt, spark_col, 7)
	if is_crit_head and game_manager and game_manager.has_method("register_combo_action") and Engine.get_physics_frames() % 2 == 0:
		game_manager.register_combo_action(35, hit_pt + Vector3(0.0, 0.8, 0.0), "HEAD CRIT -%d!" % dmg)
	if hp <= 0:
		_defeat()
		return
	if not _enraged and float(hp) <= float(max_hp) * 0.5 and _state != State.ENRAGE_SURGE:
		_enraged = true
		_state = State.ENRAGE_SURGE
		_state_timer = 0.0
		_submerged = false
		if _coil:
			_coil.clear()
		_crater_marker.visible = false
		_hide_beam_vfx()
		if _model:
			_model.visible = true
		_play_anim("PlasmaRoar", false, 1.45, 0.08, 0.15)
		RetroAudio.play_boss_enrage()
		RetroAudio.play_boss_roar("wyrm")
		var core_pt := global_position + _bone_local_pos(_bone_torso, Vector3.ZERO)
		BossArenaPhysics.spawn_blast_sphere(get_parent(), core_pt, Color(1.0, 0.32, 0.10), 7.2, 0.52)
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), global_position, 9.0, Color(1.0, 0.25, 0.15))
		_supply_dir.trigger_phase_burst(global_position.x)

func _defeat() -> void:
	_set_players_hold(false)
	_state = State.DEFEATED
	_state_timer = 0.0
	_did_impact = false
	is_hud_visible = false
	if _coil:
		_coil.clear()
	_hide_beam_vfx()
	_crater_marker.visible = false
	PlasmaTargetRegistry.unregister_target(self)
	for b in _barriers:
		if is_instance_valid(b):
			b.queue_free()
	_barriers.clear()
	if camera:
		camera.clear_arena_bounds()
		camera.shake(0.35, 0.30)
	var banked := UpgradeState.bank_cargo(3, 18)
	UpgradeState.record_boss_defeated("crimson_wyrm")
	if game_manager and game_manager.has_method("register_combo_action"):
		game_manager.register_combo_action(4000, global_position, "CRIMSON WYRM SLAIN! +%d CELLS" % banked)
	if on_fusion_charge.is_valid():
		on_fusion_charge.call(50.0)
	if on_spawn_powerup.is_valid():
		on_spawn_powerup.call(Vector3((_arena_min_x + _arena_max_x) * 0.5, _ground_top_y + 1.5, 0.0))
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "VICTORY // REACTOR STABILIZED", "Crimson Wyrm neutralized! Proceed to Extraction Vault.", 3.0)
	RetroAudio.play_boss_defeat()
	boss_defeated.emit()
