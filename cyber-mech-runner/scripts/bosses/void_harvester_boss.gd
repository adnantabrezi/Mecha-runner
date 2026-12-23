class_name VoidHarvesterBoss
extends Node3D

signal boss_defeated

enum State {
	DORMANT,
	INTRO_CUTSCENE,
	IDLE_PATROL,
	ORBITAL_CANNON_FIRE,
	BLADE_SLASH,
	SCORPION_HARVEST,
	PHASE_DISPLACEMENT,
	STRIDER_STOMP_SLAM,
	ENRAGE_SURGE,
	DEFEATED,
}

var boss_title: String = "AEGIS X-04 VOID HARVESTER"
var hp: int = 260
var max_hp: int = 260
var is_hud_visible: bool = false

var _arena_min_x: float = 0.0
var _arena_max_x: float = 33.0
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
var _sim_time: float = 0.0
var _facing: float = -1.0
var _step1: bool = false
var _step2: bool = false
var _beam_fired: bool = false
var _leap_start: Vector3
var _leap_target_x: float = 0.0

var _model: Node3D
var _anim: AnimationPlayer
var _skel: Skeleton3D
var _bone_head: int = -1
var _bone_torso: int = -1
var _body_area: Area3D
var _hit_head: Area3D
var _hit_torso: Area3D
var _supply_timer: float = 3.0
var _active_supply: Node = null
var _supply_hint_shown: bool = false
var _supply_dir := BossArenaSupplyDirector.new()
var _barriers: Array[Node3D] = []
var _beam_outer: MeshInstance3D
var _beam_core: MeshInstance3D
var _beam_telegraph: MeshInstance3D
var _charge_orb: MeshInstance3D
var _warn_zone: MeshInstance3D
var _warp_ring: MeshInstance3D
var _warp_col: MeshInstance3D
var _defeat_spark_cd: float = 0.0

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
	boss_title = "AEGIS X-04 VOID HARVESTER [MK.%d]" % loop_idx

func init_arena(arena_min_x: float, arena_max_x: float, ground_top_y: float, trigger_x: float, trapped: bool = true) -> void:
	_arena_min_x = arena_min_x
	_arena_max_x = arena_max_x
	_ground_top_y = ground_top_y
	_trigger_x = trigger_x
	_trapped_arena = trapped
	max_hp = 440 if CoopSessionConfig.is_coop else 260
	hp = max_hp
	position = Vector3(_arena_max_x + 8.0, _ground_top_y + 10.0, -10.0)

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
	# Composite silhouette-matched hitboxes: legs contact, torso, and head crit core.
	_body_area = _create_hitbox_area(Vector3(3.4, 1.9, 2.0), false)
	_hit_torso = _create_hitbox_area(Vector3(3.2, 3.0, 2.0), false)
	_hit_head = _create_hitbox_area(Vector3(2.2, 1.6, 2.0), true)

	_model = SciFiVisual3D.instantiate_model("VoidHarvesterBoss")
	if _model:
		_model.scale = Vector3.ONE * (5.4 / 6.88)
		_model.rotation_degrees.y = 0.0
		add_child(_model)
		_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _anim:
			_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
		_skel = _model.find_child("Skeleton3D", true, false) as Skeleton3D
		if _skel:
			_bone_head = _skel.find_bone("Head")
			_bone_torso = _skel.find_bone("TorsoUpper")
		_play_anim("IdleHover", true)
	_sync_hitboxes()

	var outer_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.14, 0.24, 0.72), true, true, 1.9)
	var core_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.92, 0.90, 0.96), true, true, 2.2)
	var tele_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.44, 0.20, 0.78), true, true, 2.2)
	_beam_outer = SciFiVisual3D.make_box(Vector3(1.0, 0.92, 0.4), outer_mat, false)
	_beam_outer.visible = false
	add_child(_beam_outer)
	_beam_core = SciFiVisual3D.make_box(Vector3(1.0, 0.28, 0.28), core_mat, false)
	_beam_core.visible = false
	add_child(_beam_core)
	_beam_telegraph = SciFiVisual3D.make_box(Vector3(1.0, 0.08, 0.08), tele_mat, false)
	_beam_telegraph.visible = false
	add_child(_beam_telegraph)
	_charge_orb = SciFiVisual3D.make_sphere(0.45, outer_mat, false)
	_charge_orb.visible = false
	add_child(_charge_orb)

	_warn_zone = SciFiVisual3D.make_box(Vector3(4.6, 0.15, 1.4), outer_mat, false)
	_warn_zone.visible = false
	add_child(_warn_zone)

	var warp_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.16, 0.42, 0.85), true, true, 2.0)
	_warp_ring = SciFiVisual3D.make_torus(1.9, 2.25, warp_mat, 28)
	_warp_ring.rotation_degrees.x = 90.0
	_warp_ring.visible = false
	add_child(_warp_ring)
	_warp_col = SciFiVisual3D.make_cylinder(0.68, 7.2, SciFiVisual3D.create_unlit_mat(Color(0.95, 0.18, 0.48, 0.18), true, true, 1.25), false)
	_warp_col.visible = false
	add_child(_warp_col)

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

func _bone_local_pos(bone_idx: int, fallback: Vector3) -> Vector3:
	if _model and _skel and bone_idx >= 0:
		var p := _model.transform * _skel.get_bone_global_pose(bone_idx).origin
		return Vector3(p.x, p.y, 0.0)
	return fallback

func _combat_active() -> bool:
	return _state != State.DORMANT and _state != State.INTRO_CUTSCENE and _state != State.DEFEATED

func _sync_hitboxes() -> void:
	var active := _combat_active()
	# Pose bones are in skeleton space; _model.transform maps them to boss-local.
	var head_p := _bone_local_pos(_bone_head, Vector3(0.07, 3.99, 0.0)) + Vector3(0.0, 0.05, 0.0)
	var torso_p := _bone_local_pos(_bone_torso, Vector3(-0.04, 2.89, 0.0)) + Vector3(0.0, -1.05, 0.0)
	var legs_p := _bone_local_pos(_bone_torso, Vector3(-0.04, 2.89, 0.0)) + Vector3(0.0, -1.85, 0.0)
	for pair in [
		[_body_area, legs_p],
		[_hit_torso, torso_p],
		[_hit_head, head_p],
	]:
		var area := pair[0] as Area3D
		if area == null:
			continue
		area.position = pair[1] as Vector3
		area.monitoring = active
		area.monitorable = active

func _tick_supplies(delta: float, tgt: Node3D) -> void:
	if not _combat_active():
		return
	if _active_supply != null and not is_instance_valid(_active_supply):
		_active_supply = null
		_supply_timer = 0.0
	_supply_timer -= delta
	if _active_supply != null and is_instance_valid(_active_supply):
		return
	var pc: PlayerController = null
	if is_instance_valid(tgt) and tgt is PlayerController:
		pc = tgt as PlayerController
	var needs_ammo := pc != null and ((not pc.can_shoot) or pc.ammo <= 3)
	if _supply_timer > 0.0 and not needs_ammo:
		return
	_spawn_supply(pc)

func _spawn_supply(pc: PlayerController) -> void:
	var center := (_arena_min_x + _arena_max_x) * 0.5
	var anchor_x := pc.global_position.x if pc != null else center
	var side := -1.0 if anchor_x > center else 1.0
	var drop_x := clampf(anchor_x + side * 5.5, _arena_min_x + 3.0, _arena_max_x - 3.0)
	var pos := Vector3(drop_x, _ground_top_y + 1.2, 0.0)
	var use_upgrade := pc != null and not pc.can_shoot
	if use_upgrade:
		var pu := PickupsAndGoal.MushroomPowerup3D.new()
		pu.position = pos
		if on_fusion_charge.is_valid():
			pu.on_fusion_charge = on_fusion_charge
		get_parent().add_child(pu)
		_active_supply = pu
	else:
		var drop := AmmoPickup3D.new()
		drop.setup(pos, 12, false)
		drop.player_provider = player_provider
		get_parent().add_child(drop)
		_active_supply = drop
	_supply_timer = 5.0
	SciFiVisual3D.spawn_impact_sparks(get_parent(), pos, Color(0.25, 0.92, 1.0), 8)
	if not _supply_hint_shown and game_manager and game_manager.has_method("spawn_float_text"):
		_supply_hint_shown = true
		var txt := "ARENA UPGRADE DROP" if use_upgrade else "ARENA AMMO SUPPLY"
		game_manager.spawn_float_text(txt, pos + Vector3(0.0, 1.1, 0.0), Color(0.3, 0.95, 1.0))

func _physics_process(delta: float) -> void:
	var combat_dt := delta * (_loop_speed_mult if _combat_active() else 1.0)
	_sim_time += combat_dt
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _beam_hurt_cd > 0.0:
		_beam_hurt_cd = maxf(0.0, _beam_hurt_cd - delta)

	var tgt := _get_nearest_player()
	_sync_hitboxes()
	_tick_supplies(delta, tgt)
	if _combat_active():
		_supply_dir.tick(delta, global_position.x, _enraged)
	match _state:
		State.DORMANT:
			if is_instance_valid(tgt) and tgt.global_position.x >= _trigger_x:
				_begin_intro()
		State.INTRO_CUTSCENE:
			_state_timer += delta
			var end_p := Vector3(_arena_max_x - 7.5, _ground_top_y, 0.0)
			if _state_timer < 0.45:
				global_position = end_p + Vector3(0.0, 4.6, 0.0)
				if _model: _model.visible = false
				if _warp_ring:
					_warp_ring.visible = true
					_warp_ring.position = Vector3(0.0, 0.6, 0.0)
					_warp_ring.rotation.z += delta * 4.5
					var s := clampf(_state_timer / 0.42, 0.15, 1.0)
					_warp_ring.scale = Vector3.ONE * s
				if _warp_col:
					_warp_col.visible = true
					_warp_col.position = Vector3(0.0, -1.6, 0.0)
					var cs := clampf(_state_timer / 0.42, 0.15, 1.0)
					_warp_col.scale = Vector3(cs, 1.0, cs)
				if Engine.get_physics_frames() % 4 == 0:
					SciFiVisual3D.spawn_impact_sparks(get_parent(), end_p + Vector3(randf_range(-1.2, 1.2), 2.5, 0.0), Color(1.0, 0.20, 0.45), 4)
			elif _state_timer < 1.60:
				var u := clampf((_state_timer - 0.45) / 1.15, 0.0, 1.0)
				var start_p := end_p + Vector3(0.0, 4.6, 0.0)
				global_position = start_p.lerp(end_p, Ease.out_cubic(u))
				if _model:
					_model.visible = true
					_model.scale = Vector3.ONE * (5.4 / 6.88) * lerpf(0.45, 1.0, Ease.out_cubic(u))
				if _warp_ring:
					_warp_ring.global_position = end_p + Vector3(0.0, 5.2, 0.0)
					_warp_ring.rotation.z += delta * 5.0
				if _warp_col:
					_warp_col.global_position = end_p + Vector3(0.0, 2.6, 0.0)
				if not _step1 and u >= 0.96:
					_step1 = true
					_lock_arena_barriers()
					BossArenaPhysics.spawn_shockwave_ring(get_parent(), end_p + Vector3(0, 0.1, 0), 11.0, Color(1.0, 0.18, 0.36))
					BossArenaPhysics.spawn_blast_sphere(get_parent(), end_p + Vector3(0, 1.6, 0), Color(1.0, 0.20, 0.44), 5.2, 0.40)
					SciFiVisual3D.spawn_impact_sparks(get_parent(), end_p + Vector3(0, 1.5, 0), Color(1.0, 0.28, 0.50), 14)
					RetroAudio.play_boss_slam(0.95)
					RetroAudio.play_boss_roar("harvester")
					if camera: camera.shake(0.32, 0.24)
			elif _state_timer < 2.25:
				global_position = end_p
				if _model:
					_model.visible = true
					_model.scale = Vector3.ONE * (5.4 / 6.88)
				var fade_w := clampf(1.0 - (_state_timer - 1.60) / 0.50, 0.0, 1.0)
				if _warp_ring:
					_warp_ring.visible = fade_w > 0.02
					_warp_ring.scale = Vector3.ONE * fade_w
				if _warp_col:
					_warp_col.visible = fade_w > 0.02
					_warp_col.scale = Vector3(fade_w, 1.0, fade_w)
			else:
				_lock_arena_barriers()
				if _warp_ring: _warp_ring.visible = false
				if _warp_col: _warp_col.visible = false
				if _model:
					_model.visible = true
					_model.scale = Vector3.ONE * (5.4 / 6.88)
				_set_players_hold(false)
				if camera: camera.release_focus()
				_state = State.IDLE_PATROL
				_patrol_timer = 0.85
		State.IDLE_PATROL:
			_tick_patrol(combat_dt, tgt)
		State.ORBITAL_CANNON_FIRE:
			_tick_orbital_cannon(combat_dt)
		State.BLADE_SLASH:
			_tick_blade_slash(combat_dt)
		State.SCORPION_HARVEST:
			_tick_scorpion_harvest(combat_dt, tgt)
		State.PHASE_DISPLACEMENT:
			_tick_phase_displacement(combat_dt)
		State.STRIDER_STOMP_SLAM:
			_tick_stomp_slam(combat_dt)
		State.ENRAGE_SURGE:
			_state_timer += combat_dt
			if _state_timer >= 1.35:
				_state = State.IDLE_PATROL
				_patrol_timer = 0.85
				_play_anim("IdleHover", true)
		State.DEFEATED:
			_state_timer += delta
			_defeat_spark_cd -= delta
			if _defeat_spark_cd <= 0.0 and _state_timer < 2.0:
				_defeat_spark_cd = 0.20
				RetroAudio.play_boss_spark()
				var sp := global_position + Vector3(randf_range(-1.4, 1.4), randf_range(0.8, 3.8), 0.0)
				SciFiVisual3D.spawn_impact_sparks(get_parent(), sp, Color(1.0, 0.20, 0.45), 9)
				BossArenaPhysics.spawn_blast_sphere(get_parent(), sp, Color(1.0, 0.16, 0.36), 3.0, 0.28)
			if _state_timer >= 2.2:
				queue_free()

func _lock_arena_barriers() -> void:
	if _trapped_arena and _barriers.is_empty():
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_min_x - 0.5, _ground_top_y))
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_max_x + 0.5, _ground_top_y))
		RetroAudio.play_boss_barrier_slam()

func _begin_intro() -> void:
	_state = State.INTRO_CUTSCENE
	_state_timer = 0.0
	_step1 = false
	is_hud_visible = true
	_set_players_hold(true)
	BossArenaPhysics.corral_players_into_arena(all_players_provider, _arena_min_x, _arena_max_x, _ground_top_y)
	_supply_dir.configure(get_parent(), _arena_min_x, _arena_max_x, _ground_top_y, game_manager, player_provider, all_players_provider, on_fusion_charge, Color(1.0, 0.22, 0.36), false)
	if camera:
		camera.set_arena_bounds(_arena_min_x + 8.5, _arena_max_x - 8.5)
		camera.zoom_to_focus(Vector3(_arena_max_x - 8.5, _ground_top_y + 2.4, 0.0), 6.8, 2.2)
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "ALERT // VOID HARVESTER", "AEGIS X-04 Void Harvester warping into Orbital Gauntlet!", 2.8)
	RetroAudio.play_boss_alarm()
	RetroAudio.play_boss_warp()

func _tick_patrol(delta: float, tgt: Node3D) -> void:
	# Unity VoidHarvesterBoss2D.UpdateIdlePatrol: MoveTowards + BossArenaPhysics sweep.
	var center := (_arena_min_x + _arena_max_x) * 0.5
	var half_span := maxf(7.5, (_arena_max_x - _arena_min_x) * 0.5 - 6.0)
	var t := _sim_time * (1.55 if _enraged else 1.15)
	var px := tgt.global_position.x if is_instance_valid(tgt) else center
	var side_offset := -half_span * 0.45 if px >= center else half_span * 0.45
	var target_x := clampf(center + side_offset + sin(t) * 3.0, _arena_min_x + 5.2, _arena_max_x - 5.2)
	var target_y := _ground_top_y + sin(t * 2.0) * 0.18
	var speed := 11.8 if _enraged else 8.6
	global_position = _resolve_move(global_position.move_toward(Vector3(target_x, target_y, 0.0), speed * delta))
	if is_instance_valid(tgt):
		_facing = -1.0 if tgt.global_position.x < global_position.x else 1.0
		if _model:
			_model.rotation_degrees.y = 0.0 if _facing < 0.0 else 180.0

	_patrol_timer -= delta
	if _patrol_timer <= 0.0:
		var mode := _attack_idx % 5
		_attack_idx += 1
		_state_timer = 0.0
		_step1 = false
		_step2 = false
		_beam_fired = false
		match mode:
			0:
				_state = State.ORBITAL_CANNON_FIRE
				RetroAudio.play_boss_charge(0.92)
				_play_anim("OrbitalCannonFire", false, 1.28 if _enraged else 1.08)
			1:
				_state = State.BLADE_SLASH
				RetroAudio.play_boss_charge(1.12)
				_play_anim("BladeSlash", false, 1.32 if _enraged else 1.15)
			2:
				_state = State.SCORPION_HARVEST
				RetroAudio.play_boss_charge(1.18)
				_play_anim("ScorpionHarvest", false, 1.32 if _enraged else 1.12)
			3:
				_state = State.PHASE_DISPLACEMENT
				_leap_start = global_position
				_leap_target_x = (_arena_max_x - 5.2) if global_position.x < (_arena_min_x + _arena_max_x) * 0.5 else (_arena_min_x + 5.2)
				RetroAudio.play_boss_warp()
				_play_anim("PhaseDisplacement", false, 1.38 if _enraged else 1.18)
			4:
				_state = State.STRIDER_STOMP_SLAM
				_leap_start = global_position
				_leap_target_x = clampf(tgt.global_position.x if is_instance_valid(tgt) else global_position.x, _arena_min_x + 4.5, _arena_max_x - 4.5)
				RetroAudio.play_boss_swoop(0.90)
				_play_anim("StriderStompSlam", false, 1.30 if _enraged else 1.12)

func _resolve_move(next_pos: Vector3) -> Vector3:
	return BossArenaPhysics.resolve_solid_movement(
		self, global_position, next_pos, Vector2(2.6, 2.5), Vector2(0.0, 2.7), 0.14, 1.6
	)

func _tick_orbital_cannon(delta: float) -> void:
	_state_timer += delta
	var spd := 1.28 if _enraged else 1.08
	var dur := 4.458 / spd
	var charge_end := 1.98 / spd
	var beam_end := 3.25 / spd
	var muzzle := global_position + Vector3(_facing * 1.4, 3.8, 0.0)

	if _state_timer < charge_end:
		_beam_outer.visible = false
		_beam_core.visible = false
		_charge_orb.visible = true
		_charge_orb.position = Vector3(_facing * 1.4, 3.8, 0.0)
		_charge_orb.scale = Vector3.ONE * (0.4 + 0.85 * (_state_timer / maxf(0.1, charge_end)))
		_beam_telegraph.visible = true
		var init_dir := Vector2(_facing * cos(deg_to_rad(-52.0)), sin(deg_to_rad(-52.0))).normalized()
		var t_dist := BossArenaPhysics.raycast_solid_distance(get_world_3d(), muzzle, init_dir, 56.0)
		_beam_telegraph.position = Vector3(init_dir.x, init_dir.y, 0.0) * (t_dist * 0.5) + Vector3(_facing * 1.4, 3.8, 0.0)
		_beam_telegraph.scale = Vector3(t_dist, 1.0 + absf(sin(_state_timer * 22.0)) * 0.9, 1.0)
		_beam_telegraph.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(atan2(init_dir.y, init_dir.x)))
	elif _state_timer < beam_end:
		if not _beam_fired:
			_beam_fired = true
			RetroAudio.play_boss_beam(0.94)
		_beam_telegraph.visible = false
		_charge_orb.visible = true
		_charge_orb.position = Vector3(_facing * 1.4, 3.8, 0.0)
		_charge_orb.scale = Vector3.ONE * (0.9 + sin(_sim_time * 36.0) * 0.16)
		var u := (_state_timer - charge_end) / maxf(0.1, beam_end - charge_end)
		var pitch := lerpf(-52.0, -6.0, u)
		var b_dir := Vector2(_facing * cos(deg_to_rad(pitch)), sin(deg_to_rad(pitch))).normalized()
		var dist := BossArenaPhysics.raycast_solid_distance(get_world_3d(), muzzle, b_dir, 56.0)
		_beam_outer.visible = true
		_beam_core.visible = true
		var mid := Vector3(b_dir.x, b_dir.y, 0.0) * (dist * 0.5) + Vector3(_facing * 1.4, 3.8, 0.0)
		var ang := rad_to_deg(atan2(b_dir.y, b_dir.x))
		_beam_outer.position = mid
		_beam_outer.scale = Vector3(dist, 1.0, 1.0)
		_beam_outer.rotation_degrees = Vector3(0.0, 0.0, ang)
		_beam_core.position = mid
		_beam_core.scale = Vector3(dist, 1.0, 1.0)
		_beam_core.rotation_degrees = Vector3(0.0, 0.0, ang)
		if Engine.get_physics_frames() % 3 == 0:
			SciFiVisual3D.spawn_impact_sparks(get_parent(), muzzle + Vector3(b_dir.x, b_dir.y, 0.0) * dist, Color(1.0, 0.25, 0.35), 4)
		if not _step1:
			_step1 = true
			if on_spawn_orb.is_valid():
				for ang_off in [-18.0, 18.0]:
					var ob_dir := Vector2(_facing, 0.12).normalized().rotated(deg_to_rad(ang_off))
					on_spawn_orb.call(muzzle, ob_dir, 11.5, 0.55)

		if _beam_hurt_cd <= 0.0 and BossArenaPhysics.check_beam_hit_players(all_players_provider, muzzle, b_dir, dist, 0.62):
			_beam_hurt_cd = 0.72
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

func _tick_blade_slash(delta: float) -> void:
	_state_timer += delta
	var spd := 1.32 if _enraged else 1.15
	var s1 := 1.38 / spd
	var s2 := 2.21 / spd
	var dur := 3.708 / spd
	if not _step1 and _state_timer >= s1:
		_step1 = true
		RetroAudio.play_boss_swoop(1.16)
		RetroAudio.play_boss_orb(1.05)
		var w := BossArenaPhysics.BossWaveProjectile.new()
		w.setup(Vector3(global_position.x + _facing * 1.4, _ground_top_y + 1.0, 0.0), _facing, 15.5 if _enraged else 12.8, Color(1.0, 0.16, 0.32), 1.1, 2.2)
		get_parent().add_child(w)
		if on_spawn_orb.is_valid():
			on_spawn_orb.call(global_position + Vector3(_facing * 1.6, 2.2, 0.0), Vector2(_facing, 0.20).normalized(), 11.5, 0.45)
	if not _step2 and _state_timer >= s2:
		_step2 = true
		RetroAudio.play_boss_swoop(1.24)
		RetroAudio.play_boss_orb(1.12)
		var w := BossArenaPhysics.BossWaveProjectile.new()
		w.setup(Vector3(global_position.x + _facing * 1.4, _ground_top_y + 1.0, 0.0), _facing, 16.5 if _enraged else 13.6, Color(1.0, 0.16, 0.32), 1.1, 2.2)
		get_parent().add_child(w)
		if on_spawn_orb.is_valid():
			on_spawn_orb.call(global_position + Vector3(_facing * 1.6, 2.6, 0.0), Vector2(_facing, 0.32).normalized(), 12.2, 0.55)
		if _enraged:
			var wh := BossArenaPhysics.BossWaveProjectile.new()
			wh.setup(Vector3(global_position.x + _facing * 1.4, _ground_top_y + 3.0, 0.0), _facing, 15.0, Color(1.0, 0.22, 0.42), 1.0, 1.6)
			get_parent().add_child(wh)
	if _state_timer >= dur:
		_end_attack()

func _tick_scorpion_harvest(delta: float, tgt: Node3D) -> void:
	_state_timer += delta
	var spd := 1.32 if _enraged else 1.12
	var whip_t := 1.62 / spd
	var drain_t := 2.25 / spd
	var dur := 3.958 / spd
	if _state_timer < whip_t:
		_charge_orb.visible = true
		_charge_orb.position = Vector3(0.0, 3.2, 0.0)
		_charge_orb.scale = Vector3.ONE * (0.35 + 0.7 * (_state_timer / maxf(0.1, whip_t)))
	else:
		_charge_orb.visible = false
	if not _step1 and _state_timer >= whip_t:
		_step1 = true
		RetroAudio.play_boss_roar("harvester")
		RetroAudio.play_boss_orb(1.08)
		if on_spawn_orb.is_valid():
			var base_dir := Vector2(tgt.global_position.x - global_position.x, tgt.global_position.y - (global_position.y + 3.2)).normalized() if is_instance_valid(tgt) else Vector2(_facing, -0.2)
			var cnt := 6 if _enraged else 4
			for i in cnt:
				var ang := lerpf(-26.0, 26.0, float(i) / float(cnt - 1))
				on_spawn_orb.call(global_position + Vector3(0.0, 3.2, 0.0), base_dir.rotated(deg_to_rad(ang)), 11.2, 0.72)
	if _enraged and not _step2 and _state_timer >= drain_t:
		_step2 = true
		RetroAudio.play_boss_orb(1.18)
		if on_spawn_orb.is_valid():
			for ang_off in [-12.0, 12.0]:
				on_spawn_orb.call(global_position + Vector3(0.0, 3.2, 0.0), Vector2(_facing, -0.15).normalized().rotated(deg_to_rad(ang_off)), 12.0, 0.65)
	if _state_timer >= dur:
		_charge_orb.visible = false
		_end_attack()

func _tick_phase_displacement(delta: float) -> void:
	_state_timer += delta
	var spd := 1.38 if _enraged else 1.18
	var crouch := 0.72 / spd
	var dash_end := 1.85 / spd
	var dur := 3.458 / spd
	if _state_timer >= crouch and _state_timer <= dash_end:
		var u := (_state_timer - crouch) / maxf(0.1, dash_end - crouch)
		if Engine.get_physics_frames() % 3 == 0:
			SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position + Vector3(0, 2.0, 0), Color(0.95, 0.22, 0.55), 5)
		var next_x := lerpf(_leap_start.x, _leap_target_x, Ease.out_cubic(u))
		global_position = _resolve_move(Vector3(next_x, _ground_top_y, 0.0))
		if not _step1 and u > 0.88:
			_step1 = true
			RetroAudio.play_boss_slam(1.06)
			BossArenaPhysics.spawn_shockwave_ring(get_parent(), global_position + Vector3(0, 0.2, 0), 8.5, Color(0.95, 0.2, 0.45))
			for sgn in [-1.0, 1.0]:
				var w := BossArenaPhysics.BossWaveProjectile.new()
				w.setup(Vector3(global_position.x + sgn * 1.2, _ground_top_y + 0.8, 0.0), sgn, 14.5 if _enraged else 11.8, Color(0.95, 0.2, 0.35), 1.0, 1.5)
				get_parent().add_child(w)
			if on_spawn_orb.is_valid():
				var cnt := 5 if _enraged else 3
				for i in cnt:
					var ang := deg_to_rad(lerpf(35.0, 145.0, float(i) / maxf(1.0, float(cnt - 1))))
					on_spawn_orb.call(global_position + Vector3(0.0, 2.6, 0.0), Vector2(cos(ang), sin(ang)), 10.5, 1.2)
	if _state_timer >= dur:
		_end_attack()

func _tick_stomp_slam(delta: float) -> void:
	_state_timer += delta
	var spd := 1.30 if _enraged else 1.12
	var leap_s := 0.38 / spd
	var slam_t := 1.625 / spd
	var dur := 3.708 / spd
	if _state_timer >= leap_s and _state_timer < slam_t:
		_warn_zone.visible = true
		_warn_zone.global_position = Vector3(_leap_target_x, _ground_top_y + 0.1, 0.0)
		var u := (_state_timer - leap_s) / maxf(0.1, slam_t - leap_s)
		global_position = _resolve_move(Vector3(lerpf(_leap_start.x, _leap_target_x, u), _ground_top_y + sin(u * PI) * 3.4, 0.0))
	elif not _step1 and _state_timer >= slam_t:
		_step1 = true
		_warn_zone.visible = false
		global_position = _resolve_move(Vector3(_leap_target_x, _ground_top_y, 0.0))
		RetroAudio.play_boss_slam(0.86)
		if camera: camera.shake(0.36, 0.26)
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), global_position, 9.5, Color(1.0, 0.18, 0.28))
		for sgn in [-1.0, 1.0]:
			var w := BossArenaPhysics.BossWaveProjectile.new()
			w.setup(Vector3(global_position.x + sgn * 1.4, _ground_top_y + 0.8, 0.0), sgn, 14.2 if _enraged else 11.6, Color(1.0, 0.18, 0.3), 1.0, 1.5)
			get_parent().add_child(w)
		if all_players_provider.is_valid():
			for p in all_players_provider.call():
				if is_instance_valid(p) and p is PlayerController:
					var pc := p as PlayerController
					if absf(pc.global_position.x - global_position.x) <= 2.65 and pc.global_position.y <= _ground_top_y + 1.8:
						pc.take_damage()
	if _state_timer >= dur:
		_warn_zone.visible = false
		_end_attack()

func _end_attack() -> void:
	_beam_outer.visible = false
	_beam_core.visible = false
	_beam_telegraph.visible = false
	_charge_orb.visible = false
	_warn_zone.visible = false
	_state = State.IDLE_PATROL
	_patrol_timer = 0.65 if _enraged else 0.90
	_play_anim("IdleHover", true)

func _on_player_touch(body: Node3D) -> void:
	if _state == State.DORMANT or _state == State.INTRO_CUTSCENE or _state == State.DEFEATED:
		return
	if body.has_method("bounce_combiner"):
		body.call("bounce_combiner", 14.0)
		take_hit(6, true, false)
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
		if pc.global_position.y > global_position.y + 2.4 and pc.velocity.y <= 1.2:
			pc.bounce(15.5)
			take_hit(6, true, false)
		else:
			pc.take_damage()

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
	if _state == State.DORMANT or _state == State.INTRO_CUTSCENE or _state == State.DEFEATED:
		return
	if _invuln_timer > 0.0:
		return
	_invuln_timer = 0.14 if from_stomp else (0.01 if CoopSessionConfig.is_coop else 0.045)
	var dmg := maxi(6, base_dmg * 4) if from_stomp else (int(ceil(float(base_dmg) * 1.5)) if is_crit_head else base_dmg)
	hp = maxi(0, hp - dmg)
	RetroAudio.play_boss_hit(is_crit_head or from_stomp)
	var hit_pt := global_position + Vector3(0.0, 3.9, 0.0)
	if _skel:
		hit_pt = global_position + _bone_local_pos(_bone_head if is_crit_head else _bone_torso, Vector3(0.0, 3.9, 0.0))
	var spark_col := Color(1.0, 0.88, 0.22) if is_crit_head else (Color(1.0, 0.55, 0.30) if from_stomp else Color(1.0, 0.32, 0.34))
	SciFiVisual3D.spawn_impact_sparks(get_parent(), hit_pt, spark_col, 9 if is_crit_head else 5)
	if is_crit_head and game_manager and game_manager.has_method("register_combo_action") and Engine.get_physics_frames() % 2 == 0:
		game_manager.register_combo_action(45, hit_pt + Vector3(0.0, 0.8, 0.0), "CORE CRIT -%d!" % dmg)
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
		_warn_zone.visible = false
		RetroAudio.play_boss_enrage()
		RetroAudio.play_boss_roar("harvester")
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), global_position, 10.0, Color(1.0, 0.15, 0.28))
		_supply_dir.trigger_phase_burst(global_position.x)

func _defeat() -> void:
	_set_players_hold(false)
	if _warp_ring: _warp_ring.visible = false
	if _warp_col: _warp_col.visible = false
	_state = State.DEFEATED
	_state_timer = 0.0
	_defeat_spark_cd = 0.0
	is_hud_visible = false
	_beam_outer.visible = false
	_beam_core.visible = false
	_beam_telegraph.visible = false
	_charge_orb.visible = false
	_warn_zone.visible = false
	PlasmaTargetRegistry.unregister_target(self)
	for b in _barriers:
		if is_instance_valid(b):
			b.queue_free()
	_barriers.clear()
	if camera:
		camera.clear_arena_bounds()
		camera.shake(0.38, 0.30)
	var banked := UpgradeState.bank_cargo(4, 24)
	UpgradeState.record_boss_defeated("void_harvester")
	if game_manager and game_manager.has_method("register_combo_action"):
		game_manager.register_combo_action(5000, global_position, "VOID HARVESTER DESTROYED! +%d CELLS" % banked)
	if on_fusion_charge.is_valid():
		on_fusion_charge.call(55.0)
	if on_spawn_powerup.is_valid():
		on_spawn_powerup.call(Vector3((_arena_min_x + _arena_max_x) * 0.5, _ground_top_y + 1.5, 0.0))
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "VICTORY // ORBITAL GAUNTLET CLEARED", "Void Harvester down! Breach the final Extraction Vault.", 3.0)
	RetroAudio.play_boss_defeat()
	boss_defeated.emit()
