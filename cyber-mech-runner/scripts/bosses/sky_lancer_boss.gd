class_name SkyLancerBoss
extends Node3D

signal boss_defeated

enum State {
	DORMANT,
	INTRO_CUTSCENE,
	HOVER_PATROL,
	BULLET_SWEEP,
	MISSILE_BARRAGE,
	SPIN_DASH,
	PLASMA_BEAM,
	ENRAGE_SURGE,
	DEFEATED,
}

var boss_title: String = "AEGIS V-12 SKY LANCER"
var hp: int = 180
var max_hp: int = 180
var is_hud_visible: bool = false

var _arena_min_x: float = 0.0
var _arena_max_x: float = 29.0
var _ground_top_y: float = -1.5
var _trigger_x: float = 9.2
var _trapped_arena: bool = true

var _state: State = State.DORMANT
var _state_timer: float = 0.0
var _patrol_timer: float = 1.35
var _attack_idx: int = 0
var _invuln_timer: float = 0.0
var _enraged: bool = false
var _beam_hurt_cd: float = 0.0
var _tracer_timer: float = 0.0
var _bomb_idx: int = 0
var _sim_time: float = 0.0
var _swoop_orbs_fired: int = 0
var _sweep_start_x: float = 0.0
var _sweep_end_x: float = 0.0
var _supply_dir := BossArenaSupplyDirector.new()

var _model: Node3D
var _anim: AnimationPlayer
var _body_area: Area3D
var _barriers: Array[Node3D] = []
var _beam_outer: MeshInstance3D
var _beam_core: MeshInstance3D
var _beam_telegraph: MeshInstance3D
var _charge_orb: MeshInstance3D
var _facing: float = -1.0
var _intro_boosted: bool = false
var _defeat_spark_cd: float = 0.0
var _attack_step_done: bool = false
var _beam_fired: bool = false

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
	boss_title = "AEGIS V-12 SKY LANCER [MK.%d]" % loop_idx

func init_arena(arena_min_x: float, arena_max_x: float, ground_top_y: float, trigger_x: float, trapped: bool = true) -> void:
	_arena_min_x = arena_min_x
	_arena_max_x = arena_max_x
	_ground_top_y = ground_top_y
	_trigger_x = trigger_x
	_trapped_arena = trapped
	max_hp = 320 if CoopSessionConfig.is_coop else 180
	hp = max_hp
	position = Vector3(_arena_max_x + 4.0, _ground_top_y + 10.5, -13.0)

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	reset_physics_interpolation()
	PlasmaTargetRegistry.register_target(self)
	_body_area = Area3D.new()
	_body_area.collision_layer = SciFiVisual3D.LAYER_ENEMY
	_body_area.collision_mask = SciFiVisual3D.LAYER_PLAYER
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.4, 2.35, 1.6)
	col.shape = box
	_body_area.add_child(col)
	add_child(_body_area)
	_body_area.body_entered.connect(_on_player_touch)

	_model = SciFiVisual3D.instantiate_model("AegisSkyLancerBoss")
	if _model:
		_model.scale = Vector3.ONE * (4.0 / 7.25)
		add_child(_model)
		_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_play_anim("IdleHover", true)

	var outer_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.22, 0.14, 0.72), true, true, 1.9)
	var core_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.94, 0.85, 0.96), true, true, 2.2)
	var tele_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.50, 0.14, 0.75), true, true, 2.0)
	_beam_outer = SciFiVisual3D.make_box(Vector3(1.0, 0.85, 0.4), outer_mat, false)
	_beam_outer.visible = false
	add_child(_beam_outer)
	_beam_core = SciFiVisual3D.make_box(Vector3(1.0, 0.28, 0.28), core_mat, false)
	_beam_core.visible = false
	add_child(_beam_core)
	_beam_telegraph = SciFiVisual3D.make_box(Vector3(1.0, 0.08, 0.08), tele_mat, false)
	_beam_telegraph.visible = false
	add_child(_beam_telegraph)
	_charge_orb = SciFiVisual3D.make_sphere(0.42, outer_mat, false)
	_charge_orb.visible = false
	add_child(_charge_orb)

func _exit_tree() -> void:
	_set_players_hold(false)
	PlasmaTargetRegistry.unregister_target(self)

func _set_players_hold(hold: bool) -> void:
	BossArenaPhysics.set_players_cutscene_hold(all_players_provider, hold, game_manager)

func _play_anim(clip: String, loop: bool = false, speed: float = 1.0) -> void:
	if _anim and _anim.has_animation(clip):
		var a := _anim.get_animation(clip)
		if a:
			a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		_anim.play(clip, 0.12, speed * _loop_speed_mult)

func _get_nearest_player() -> Node3D:
	if player_provider.is_valid():
		return player_provider.call(global_position, 100.0)
	return null

func _physics_process(delta: float) -> void:
	var combat_active := _state != State.DORMANT and _state != State.INTRO_CUTSCENE and _state != State.DEFEATED
	var combat_dt := delta * (_loop_speed_mult if combat_active else 1.0)
	_sim_time += combat_dt
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _beam_hurt_cd > 0.0:
		_beam_hurt_cd = maxf(0.0, _beam_hurt_cd - delta)

	if _body_area:
		_body_area.monitoring = combat_active
		_body_area.monitorable = combat_active

	var tgt := _get_nearest_player()
	if combat_active:
		_supply_dir.tick(delta, global_position.x, _enraged)
	match _state:
		State.DORMANT:
			if is_instance_valid(tgt) and tgt.global_position.x >= _trigger_x:
				_begin_intro()
		State.INTRO_CUTSCENE:
			_state_timer += delta
			var u := clampf(_state_timer / 1.55, 0.0, 1.0)
			var start_p := Vector3(_arena_max_x + 4.0, _ground_top_y + 10.5, -13.0)
			var end_p := Vector3(_arena_max_x - 7.0, _ground_top_y + 4.4, 0.0)
			global_position = start_p.lerp(end_p, Ease.out_cubic(u))
			if _model:
				_model.rotation_degrees.z = sin(u * PI) * 14.0
			if u < 0.95 and Engine.get_physics_frames() % 4 == 0:
				SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position + Vector3(1.2, 0.2, 0.0), Color(1.0, 0.55, 0.16), 3)
			if camera and u < 0.95:
				camera.zoom_to_focus(Vector3(_arena_max_x - 8.5, _ground_top_y + 3.2, 0.0), 7.6, 0.4)
			if _state_timer >= 1.55 and not _intro_boosted:
				_intro_boosted = true
				_lock_arena_barriers()
				if _model:
					_model.rotation_degrees.z = 0.0
				BossArenaPhysics.spawn_shockwave_ring(get_parent(), global_position, 7.5, Color(1.0, 0.42, 0.16), 0.45)
				SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(1.0, 0.65, 0.18), 14)
				RetroAudio.play_jet_boost()
				RetroAudio.play_boss_roar("lancer")
				if camera:
					camera.shake(0.24, 0.20)
					camera.zoom_to_focus(Vector3(_arena_max_x - 8.5, _ground_top_y + 3.2, 0.0), 7.6, 0.65)
			if _state_timer >= 2.25:
				_lock_arena_barriers()
				_set_players_hold(false)
				_state = State.HOVER_PATROL
				_patrol_timer = 1.05
				if camera: camera.release_focus()
		State.HOVER_PATROL:
			_tick_patrol(combat_dt, tgt)
		State.BULLET_SWEEP:
			_tick_bullet_sweep(combat_dt, tgt)
		State.MISSILE_BARRAGE:
			_tick_missile_barrage(combat_dt)
		State.SPIN_DASH:
			_tick_spin_dash(combat_dt)
		State.PLASMA_BEAM:
			_tick_plasma_beam(combat_dt)
		State.ENRAGE_SURGE:
			_state_timer += combat_dt
			if _state_timer >= 1.35:
				_state = State.HOVER_PATROL
				_patrol_timer = 0.75
				_play_anim("IdleHover", true)
		State.DEFEATED:
			_state_timer += delta
			position.y -= delta * 3.5
			rotation.z += delta * 2.5
			_defeat_spark_cd -= delta
			if _defeat_spark_cd <= 0.0 and _state_timer < 1.9:
				_defeat_spark_cd = 0.20
				RetroAudio.play_boss_spark()
				var sp := global_position + Vector3(randf_range(-1.4, 1.4), randf_range(-0.6, 0.8), 0.0)
				SciFiVisual3D.spawn_impact_sparks(get_parent(), sp, Color(1.0, 0.50, 0.16), 8)
				BossArenaPhysics.spawn_blast_sphere(get_parent(), sp, Color(1.0, 0.40, 0.14), 2.8, 0.26)
			if _state_timer >= 2.1:
				queue_free()

func _lock_arena_barriers() -> void:
	if _trapped_arena and _barriers.is_empty():
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_min_x - 0.5, _ground_top_y))
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_max_x + 0.5, _ground_top_y))
		RetroAudio.play_boss_barrier_slam()

func _begin_intro() -> void:
	_state = State.INTRO_CUTSCENE
	_state_timer = 0.0
	_intro_boosted = false
	is_hud_visible = true
	_set_players_hold(true)
	BossArenaPhysics.corral_players_into_arena(all_players_provider, _arena_min_x, _arena_max_x, _ground_top_y)
	_supply_dir.configure(get_parent(), _arena_min_x, _arena_max_x, _ground_top_y, game_manager, player_provider, all_players_provider, on_fusion_charge, Color(1.0, 0.42, 0.16), true)
	if camera:
		camera.set_arena_bounds(_arena_min_x + 8.5, _arena_max_x - 8.5)
		camera.zoom_to_focus(Vector3(_arena_max_x - 8.5, _ground_top_y + 3.2, 0.0), 7.6, 1.0)
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "ALERT // V-12 SKY LANCER", "Aerial gunship descending into Shield Foundry arena!", 2.8)
	RetroAudio.play_boss_alarm()
	RetroAudio.play_boss_swoop(1.15)

func _tick_patrol(delta: float, tgt: Node3D) -> void:
	var t := _sim_time * (1.55 if _enraged else 1.15)
	var center_x := (_arena_min_x + _arena_max_x) * 0.5
	var half_span := maxf(6.0, (_arena_max_x - _arena_min_x) * 0.5 - 5.5)
	var side_offset := -half_span * 0.52 if (is_instance_valid(tgt) and tgt.global_position.x >= center_x) else half_span * 0.52
	var target_x := clampf(center_x + side_offset + sin(t) * (half_span * 0.40), _arena_min_x + 4.5, _arena_max_x - 4.5)
	var target_y := _ground_top_y + 4.85 + cos(t * 2.0) * 0.42
	var speed := 12.2 if _enraged else 9.2
	var next_pos := Vector3(target_x, target_y, 0.0)
	global_position = _resolve_move(global_position.move_toward(next_pos, speed * delta))
	if is_instance_valid(tgt):
		_facing = -1.0 if tgt.global_position.x < global_position.x else 1.0
		if _model:
			_model.rotation_degrees.y = 0.0 if _facing < 0.0 else 180.0

	_patrol_timer -= delta
	if _patrol_timer <= 0.0:
		var mode := _attack_idx % 4
		_attack_idx += 1
		_state_timer = 0.0
		_tracer_timer = 0.0
		_bomb_idx = 0
		_swoop_orbs_fired = 0
		_attack_step_done = false
		_beam_fired = false
		match mode:
			0:
				_state = State.BULLET_SWEEP
				RetroAudio.play_boss_charge(1.22)
				_play_anim("BulletSweep", false, 1.40 if _enraged else 1.18)
			1:
				_state = State.MISSILE_BARRAGE
				_sweep_start_x = global_position.x
				var mid_x := (_arena_min_x + _arena_max_x) * 0.5
				_sweep_end_x = (_arena_min_x + 5.0) if global_position.x >= mid_x else (_arena_max_x - 5.0)
				RetroAudio.play_boss_alarm()
				_play_anim("MissileBarrage", false, 1.35 if _enraged else 1.10)
			2:
				_state = State.SPIN_DASH
				_sweep_start_x = global_position.x
				var mid_x := (_arena_min_x + _arena_max_x) * 0.5
				_sweep_end_x = (_arena_min_x + 5.0) if global_position.x >= mid_x else (_arena_max_x - 5.0)
				RetroAudio.play_boss_charge(1.25)
				_play_anim("SpinDash", false, 1.38 if _enraged else 1.15)
			3:
				_state = State.PLASMA_BEAM
				RetroAudio.play_boss_charge(1.05)
				_play_anim("PlasmaBeam", false, 1.32 if _enraged else 1.12)

func _resolve_move(next_pos: Vector3) -> Vector3:
	return BossArenaPhysics.resolve_solid_movement(
		self, global_position, next_pos, Vector2(4.4, 2.35), Vector2(0.0, 0.05), 0.14, 1.6
	)

func _tick_bullet_sweep(delta: float, tgt: Node3D = null) -> void:
	_state_timer += delta
	var spd := 1.40 if _enraged else 1.18
	var dur := 3.29 / spd
	var u := clampf(_state_timer / dur, 0.0, 1.0)
	var strafe_x := clampf(global_position.x + (-_facing) * 1.4 * delta, _arena_min_x + 4.5, _arena_max_x - 4.5)
	var target_y := _ground_top_y + 4.85 + sin(_state_timer * 5.0) * 0.28
	global_position = _resolve_move(global_position.move_toward(Vector3(strafe_x, target_y, 0.0), 8.5 * delta))
	if is_instance_valid(tgt):
		_facing = -1.0 if tgt.global_position.x < global_position.x else 1.0
		if _model:
			_model.rotation_degrees.y = 0.0 if _facing < 0.0 else 180.0
	_tracer_timer -= delta
	if _tracer_timer <= 0.0 and u < 0.85:
		_tracer_timer = 0.165 if _enraged else 0.22
		var ang := lerpf(-58.0, -14.0, u)
		var b_dir := Vector2(_facing * cos(deg_to_rad(ang)), sin(deg_to_rad(ang))).normalized()
		if on_spawn_orb.is_valid():
			on_spawn_orb.call(global_position + Vector3(_facing * 1.1, -0.4, 0.0), b_dir, 14.2 if _enraged else 11.8)
			RetroAudio.play_boss_orb(1.20)
	if u >= 1.0:
		_end_attack()

func _tick_missile_barrage(delta: float) -> void:
	_state_timer += delta
	var spd := 1.35 if _enraged else 1.10
	var dur := 4.13 / spd
	var u := clampf(_state_timer / dur, 0.0, 1.0)
	var next_x := lerpf(_sweep_start_x, _sweep_end_x, smoothstep(0.0, 1.0, u))
	_facing = -1.0 if _sweep_end_x < _sweep_start_x else 1.0
	if _model:
		_model.rotation_degrees.y = 0.0 if _facing < 0.0 else 180.0
	var next_y := move_toward(global_position.y, _ground_top_y + 6.00, 8.0 * delta)
	global_position = _resolve_move(Vector3(next_x, next_y, 0.0))
	var total_bombs := 8 if _enraged else 6
	var next_u := float(_bomb_idx + 1) / float(total_bombs + 1)
	if _bomb_idx < total_bombs and u >= next_u:
		_bomb_idx += 1
		RetroAudio.play_boss_missile()
		var bomb := _SkyBomb.new()
		bomb.setup(global_position + Vector3(0.0, -1.15, 0.0), _ground_top_y, false, Vector2(_facing * 2.8, -1.6))
		get_parent().add_child(bomb)
		if _enraged and (_bomb_idx % 2 == 0):
			var extra := _SkyBomb.new()
			extra.setup(global_position + Vector3(_facing * 0.6, -1.15, 0.0), _ground_top_y, false, Vector2(_facing * 5.2, -1.2))
			get_parent().add_child(extra)
	if u >= 1.0:
		_end_attack()

func _tick_spin_dash(delta: float) -> void:
	_state_timer += delta
	var spd := 1.38 if _enraged else 1.15
	var windup := 0.42
	var dur := 3.29 / spd + windup
	var dir_sign := -1.0 if _sweep_end_x < _sweep_start_x else 1.0
	if _state_timer < windup:
		_facing = dir_sign
		if _model:
			_model.rotation_degrees.y = 0.0 if _facing < 0.0 else 180.0
		_charge_orb.visible = true
		_charge_orb.position = Vector3(_facing * 1.1, -0.2, 0.0)
		_charge_orb.scale = Vector3.ONE * (0.5 + 0.6 * sin(_state_timer * 24.0))
		return
	_charge_orb.visible = false
	if not _attack_step_done:
		_attack_step_done = true
		RetroAudio.play_boss_swoop(1.18)
	var u := clampf((_state_timer - windup) / maxf(0.1, dur - windup), 0.0, 1.0)
	var next_x := lerpf(_sweep_start_x, _sweep_end_x, smoothstep(0.0, 1.0, u))
	var swoop_y := _ground_top_y + 2.35 + pow(absf(u - 0.5) * 2.0, 1.4) * 2.6
	global_position = _resolve_move(Vector3(next_x, swoop_y, 0.0))
	if _bomb_idx == 0 and u > 0.30:
		_bomb_idx = 1
		RetroAudio.play_boss_missile()
		var b := _SkyBomb.new()
		b.setup(global_position + Vector3(0.0, -0.8, 0.0), _ground_top_y, false, Vector2(-_facing * 2.0, -1.0))
		get_parent().add_child(b)
	elif _bomb_idx == 1 and u > 0.68:
		_bomb_idx = 2
		RetroAudio.play_boss_missile()
		var b := _SkyBomb.new()
		b.setup(global_position + Vector3(0.0, -0.8, 0.0), _ground_top_y, false, Vector2(-_facing * 2.0, -1.0))
		get_parent().add_child(b)
	if _enraged and _swoop_orbs_fired == 0 and u > 0.50 and on_spawn_orb.is_valid():
		_swoop_orbs_fired = 1
		RetroAudio.play_boss_orb(1.22)
		on_spawn_orb.call(global_position, Vector2(-0.6, -0.5).normalized(), 11.5)
		on_spawn_orb.call(global_position, Vector2(0.6, -0.5).normalized(), 11.5)
	if u >= 1.0:
		_end_attack()

func _tick_plasma_beam(delta: float) -> void:
	_state_timer += delta
	var spd := 1.32 if _enraged else 1.12
	var dur := 4.13 / spd
	var charge_end := 1.38 / spd
	var beam_end := 3.55 / spd
	var muzzle := global_position + Vector3(_facing * 1.2, -0.4, 0.0)

	if _state_timer < charge_end:
		_beam_outer.visible = false
		_beam_core.visible = false
		_charge_orb.visible = true
		_charge_orb.position = Vector3(_facing * 1.2, -0.4, 0.0)
		_charge_orb.scale = Vector3.ONE * (0.4 + 0.8 * (_state_timer / maxf(0.1, charge_end)))
		_beam_telegraph.visible = true
		var init_dir := Vector2(_facing * cos(deg_to_rad(-72.0)), sin(deg_to_rad(-72.0))).normalized()
		var t_dist := BossArenaPhysics.raycast_solid_distance(get_world_3d(), muzzle, init_dir, 56.0)
		_beam_telegraph.position = Vector3(init_dir.x, init_dir.y, 0.0) * (t_dist * 0.5) + Vector3(_facing * 1.2, -0.4, 0.0)
		_beam_telegraph.scale = Vector3(t_dist, 1.0 + absf(sin(_state_timer * 22.0)) * 0.9, 1.0)
		_beam_telegraph.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(atan2(init_dir.y, init_dir.x)))
	elif _state_timer < beam_end:
		if not _beam_fired:
			_beam_fired = true
			RetroAudio.play_boss_beam(1.12)
		_charge_orb.visible = false
		_beam_telegraph.visible = false
		var u := (_state_timer - charge_end) / maxf(0.1, beam_end - charge_end)
		var pitch := lerpf(-72.0, -10.0, u)
		var b_dir := Vector2(_facing * cos(deg_to_rad(pitch)), sin(deg_to_rad(pitch))).normalized()
		var dist := BossArenaPhysics.raycast_solid_distance(get_world_3d(), muzzle, b_dir, 56.0)
		_beam_outer.visible = true
		_beam_core.visible = true
		var mid := Vector3(b_dir.x, b_dir.y, 0.0) * (dist * 0.5) + Vector3(_facing * 1.2, -0.4, 0.0)
		var ang := rad_to_deg(atan2(b_dir.y, b_dir.x))
		_beam_outer.position = mid
		_beam_outer.scale = Vector3(dist, 1.0, 1.0)
		_beam_outer.rotation_degrees = Vector3(0.0, 0.0, ang)
		_beam_core.position = mid
		_beam_core.scale = Vector3(dist, 1.0, 1.0)
		_beam_core.rotation_degrees = Vector3(0.0, 0.0, ang)
		if Engine.get_physics_frames() % 3 == 0:
			SciFiVisual3D.spawn_impact_sparks(get_parent(), muzzle + Vector3(b_dir.x, b_dir.y, 0.0) * dist, Color(1.0, 0.42, 0.14), 3)

		if _beam_hurt_cd <= 0.0 and BossArenaPhysics.check_beam_hit_players(all_players_provider, muzzle, b_dir, dist, 0.55):
			_beam_hurt_cd = 0.75
	else:
		_beam_outer.visible = false
		_beam_core.visible = false
		_beam_telegraph.visible = false
		_charge_orb.visible = false

	if _state_timer >= dur:
		_beam_outer.visible = false
		_beam_core.visible = false
		_beam_telegraph.visible = false
		_charge_orb.visible = false
		_end_attack()

func _end_attack() -> void:
	_beam_outer.visible = false
	_beam_core.visible = false
	_beam_telegraph.visible = false
	_charge_orb.visible = false
	_state = State.HOVER_PATROL
	_patrol_timer = 0.70 if _enraged else 1.05
	_play_anim("IdleHover", true)

func _on_player_touch(body: Node3D) -> void:
	if _state == State.DORMANT or _state == State.INTRO_CUTSCENE or _state == State.DEFEATED:
		return
	if body.has_method("bounce_combiner"):
		body.call("bounce_combiner", 14.0)
		take_hit(4, true)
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
		if pc.global_position.y > global_position.y + 0.4 and pc.velocity.y <= 1.2:
			pc.bounce(15.5)
			take_hit(4, true)
		else:
			pc.take_damage()

func on_dash_hit(dmg: int = 4, _pc: Node3D = null, _crit: bool = false) -> void:
	_invuln_timer = 0.0
	take_hit(dmg, false)

func on_plasma_hit(dmg: int = 1) -> void:
	take_hit(dmg, false)

func on_blast_hit() -> void:
	take_hit(5, false)

func take_hit(base_dmg: int, from_stomp: bool) -> void:
	if _state == State.DORMANT or _state == State.INTRO_CUTSCENE or _state == State.DEFEATED:
		return
	var cd := 0.14 if from_stomp else (0.01 if CoopSessionConfig.is_coop else 0.05)
	if _invuln_timer > 0.0:
		return
	_invuln_timer = cd
	var dmg := maxi(4, base_dmg * 4) if from_stomp else base_dmg
	hp = maxi(0, hp - dmg)
	RetroAudio.play_boss_hit(from_stomp)
	if hp <= 0:
		_defeat()
		return
	if not _enraged and float(hp) <= float(max_hp) * 0.5:
		_enraged = true
		_state = State.ENRAGE_SURGE
		_state_timer = 0.0
		_beam_outer.visible = false
		_beam_core.visible = false
		_beam_telegraph.visible = false
		_charge_orb.visible = false
		RetroAudio.play_boss_enrage()
		RetroAudio.play_boss_roar("lancer")
		_play_anim("PlasmaBeam", false, 1.5)
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), global_position, 8.0, Color(1.0, 0.35, 0.15))
		if on_spawn_orb.is_valid():
			for i in 5:
				var ang := deg_to_rad(lerpf(-155.0, -25.0, float(i) / 4.0))
				on_spawn_orb.call(global_position, Vector2(cos(ang), sin(ang)), 10.5)
		_supply_dir.trigger_phase_burst(global_position.x)

func _defeat() -> void:
	_set_players_hold(false)
	_state = State.DEFEATED
	_state_timer = 0.0
	_defeat_spark_cd = 0.0
	is_hud_visible = false
	_beam_outer.visible = false
	_beam_core.visible = false
	_beam_telegraph.visible = false
	_charge_orb.visible = false
	PlasmaTargetRegistry.unregister_target(self)
	for b in _barriers:
		if is_instance_valid(b):
			b.queue_free()
	_barriers.clear()
	if camera:
		camera.clear_arena_bounds()
		camera.shake(0.35, 0.30)
	var banked := UpgradeState.bank_cargo(2, 14)
	UpgradeState.record_boss_defeated("sky_lancer")
	if game_manager and game_manager.has_method("register_combo_action"):
		game_manager.register_combo_action(3000, global_position, "SKY LANCER DOWN! +%d CELLS" % banked)
	if on_fusion_charge.is_valid():
		on_fusion_charge.call(45.0)
	if on_spawn_powerup.is_valid():
		on_spawn_powerup.call(Vector3((_arena_min_x + _arena_max_x) * 0.5, _ground_top_y + 1.5, 0.0))
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "VICTORY // AIRSPACE SECURED", "Aegis Sky Lancer destroyed! Enter the Extraction Vault.", 3.0)
	RetroAudio.play_boss_defeat()
	boss_defeated.emit()

class _SkyBomb extends Node3D:
	var _vel: Vector2 = Vector2.ZERO
	var _ground_y: float = -1.5
	var _non_lethal: bool = false
	var _exploded: bool = false
	var _life: float = 4.5

	func setup(pos: Vector3, gy: float, non_leth: bool = false, initial_vel: Vector2 = Vector2.ZERO) -> void:
		position = pos
		_ground_y = gy
		_non_lethal = non_leth
		_vel = initial_vel

	func _ready() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		reset_physics_interpolation()
		var mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.32, 0.10), false, false, 1.8)
		add_child(SciFiVisual3D.make_sphere(0.32, mat, false))

	func _is_ignored_collider(col: Object) -> bool:
		if col == null or not is_instance_valid(col):
			return true
		if col is SkyLancerBoss:
			return true
		if col is CollisionObject3D and (col as Node).get_parent() is SkyLancerBoss:
			return true
		return false

	func _physics_process(delta: float) -> void:
		if _exploded:
			return
		_life -= delta
		if _life <= 0.0:
			_explode()
			return
		# Unity SkyLancerBomb2D: Rigidbody2D gravityScale 1.85, initial drift velocity.
		_vel.y -= 18.1485 * delta
		var motion := Vector3(_vel.x * delta, _vel.y * delta, 0.0)
		var world := get_world_3d()
		if world != null:
			var space := world.direct_space_state
			var sph := SphereShape3D.new()
			sph.radius = 0.34
			var exclude: Array[RID] = []
			var mask := SciFiVisual3D.LAYER_WORLD | SciFiVisual3D.LAYER_DESTRUCTIBLE | SciFiVisual3D.LAYER_PLAYER | SciFiVisual3D.LAYER_ENEMY
			for _iter in 4:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = sph
				q.collision_mask = mask
				q.collide_with_bodies = true
				q.collide_with_areas = false
				q.exclude = exclude
				q.transform = Transform3D(Basis.IDENTITY, Vector3(global_position.x, global_position.y, 0.0))
				q.motion = motion
				var res := space.cast_motion(q)
				var frac_safe := res[0] if res.size() > 0 else 1.0
				var frac_unsafe := res[1] if res.size() > 1 else frac_safe
				if frac_safe >= 0.9999:
					break
				var pq := PhysicsShapeQueryParameters3D.new()
				pq.shape = sph
				pq.collision_mask = mask
				pq.collide_with_bodies = true
				pq.collide_with_areas = false
				pq.exclude = exclude
				pq.transform = Transform3D(Basis.IDENTITY, Vector3(global_position.x, global_position.y, 0.0) + motion * minf(1.0, maxf(0.0, frac_unsafe) + 0.002))
				var ignored_any := false
				var hit_solid := false
				for hit in space.intersect_shape(pq, 16):
					var col: Object = hit.get("collider")
					if _is_ignored_collider(col):
						if col is CollisionObject3D:
							var r := (col as CollisionObject3D).get_rid()
							if not exclude.has(r):
								exclude.append(r)
								ignored_any = true
					else:
						hit_solid = true
						break
				if hit_solid:
					position += motion * frac_safe
					_explode()
					return
				if ignored_any:
					continue
				break
		position += motion
		if position.y <= _ground_y + 0.3:
			_explode()

	func _explode() -> void:
		if _exploded:
			return
		_exploded = true
		RetroAudio.play_explosion(1.1)
		var boom_pos := Vector3(position.x, maxf(_ground_y + 0.15, position.y), 0.0)
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), boom_pos, 2.1, Color(1.0, 0.4, 0.12), 0.35)
		if not _non_lethal:
			var damaged: Array[Object] = []
			var world := get_world_3d()
			if world != null:
				var sph := SphereShape3D.new()
				sph.radius = 1.95
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = sph
				q.collision_mask = SciFiVisual3D.LAYER_PLAYER | SciFiVisual3D.LAYER_WORLD | SciFiVisual3D.LAYER_DESTRUCTIBLE | SciFiVisual3D.LAYER_ENEMY
				q.collide_with_bodies = true
				q.collide_with_areas = false
				q.transform = Transform3D(Basis.IDENTITY, Vector3(global_position.x, global_position.y, 0.0))
				for hit in world.direct_space_state.intersect_shape(q, 24):
					var col: Object = hit.get("collider")
					if col != null and not damaged.has(col):
						damaged.append(col)
			for p in get_tree().get_nodes_in_group("players"):
				if is_instance_valid(p) and not damaged.has(p):
					var d := Vector2((p as Node3D).global_position.x - global_position.x, (p as Node3D).global_position.y - global_position.y).length()
					if d <= 1.95:
						damaged.append(p)
			for col in damaged:
				if col is PlayerController:
					(col as PlayerController).take_damage()
				elif col.has_method("take_hazard_hit"):
					col.call("take_hazard_hit")
				elif col.has_method("detonate"):
					col.call("detonate")
				elif col is InteractiveBlock3D and (col as InteractiveBlock3D).kind == InteractiveBlock3D.BlockKind.BRICK:
					(col as InteractiveBlock3D).break_brick()
				elif col is EnemyBase and not (col is MegaWardenBoss):
					(col as EnemyBase).on_blast_hit()
		queue_free()
