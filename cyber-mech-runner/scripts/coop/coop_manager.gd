class_name CoopManager
extends Node

const MAX_FUSION_CHARGE := 100.0
const FUSION_DURATION := 25.0
const TETHER_LAG_THRESHOLD := 14.5
const REVIVE_RANGE := 2.6
const TOUCH_REVIVE_DURATION := 1.0
const AUTO_REBOOT_DURATION := 8.5

var player1: PlayerController = null
var player2: PlayerController = null
var active_combiner: GiantCombinerController = null
var game_manager: Node = null
var world_root: Node3D = null
var briefing: CoopBriefingOverlay = null

var fusion_charge: float = 25.0
var is_fused: bool = false
var fusion_time_left: float = 0.0
var _tether_cd: float = 0.0
var _prox_timer: float = 0.0
var on_spawn_bolt: Callable = Callable()

func start_coop_session(p1: PlayerController, world: Node3D, gm: Node) -> void:
	player1 = p1
	world_root = world
	game_manager = gm
	fusion_charge = 25.0
	is_fused = false
	fusion_time_left = 0.0
	if is_instance_valid(active_combiner):
		active_combiner.queue_free()
	active_combiner = null

	player1.show_p1_coop_tag(true)
	player1.on_player_died = Callable(self, "_on_player_fatal")
	player1.add_to_group("players")
	if CoopSessionConfig.is_online_coop and not CoopSessionConfig.is_host:
		player1.is_remote_mirror = true

	if is_instance_valid(player2):
		player2.queue_free()
	player2 = PlayerController.new()
	player2.name = "Player_2_MECHA02"
	player2.position = player1.global_position + Vector3(-1.35, 0.15, 0.0)
	player2.game_manager = gm
	player2.on_spawn_bolt = on_spawn_bolt
	player2.on_player_died = Callable(self, "_on_player_fatal")
	if CoopSessionConfig.is_online_coop and CoopSessionConfig.is_host:
		player2.network_input_only = true
	elif CoopSessionConfig.is_online_coop and not CoopSessionConfig.is_host:
		player2.is_remote_mirror = true
	world_root.add_child(player2)
	player2.reset_for_run()
	player2.configure_as_p2()
	player2.add_to_group("players")

	if briefing == null:
		briefing = CoopBriefingOverlay.new()
		add_child(briefing)

func cleanup_coop() -> void:
	if is_instance_valid(player2):
		player2.process_mode = Node.PROCESS_MODE_DISABLED
		player2.visible = false
		player2.queue_free()
	player2 = null
	if is_instance_valid(active_combiner):
		active_combiner.process_mode = Node.PROCESS_MODE_DISABLED
		active_combiner.visible = false
		active_combiner.queue_free()
	active_combiner = null
	if is_instance_valid(player1):
		player1.show_p1_coop_tag(false)
		player1.set_fusion_suspended(false)
	is_fused = false

func add_fusion_charge(amount: float) -> void:
	if not CoopSessionConfig.is_coop or is_fused:
		return
	var prev := fusion_charge
	fusion_charge = clampf(fusion_charge + amount, 0.0, MAX_FUSION_CHARGE)
	if prev < MAX_FUSION_CHARGE and fusion_charge >= MAX_FUSION_CHARGE:
		RetroAudio.play_powerup()
		if game_manager and game_manager.has_method("spawn_float_text") and is_instance_valid(player1):
			game_manager.spawn_float_text("GIGA-FUSION READY! PRESS [C]", player1.global_position + Vector3(0, 2.0, 0), Color(0.2, 1.0, 0.9))

func can_single_player_fallback() -> bool:
	if is_fused:
		return true
	if not is_instance_valid(player1) or not is_instance_valid(player2):
		return true
	return player1.is_downed or player1.is_dead or player2.is_downed or player2.is_dead

func get_lead_and_tail_x() -> Array[float]:
	if is_fused and is_instance_valid(active_combiner):
		return [active_combiner.global_position.x, active_combiner.global_position.x]
	var x1 := player1.global_position.x if is_instance_valid(player1) else 0.0
	var x2 := player2.global_position.x if is_instance_valid(player2) else x1
	return [maxf(x1, x2), minf(x1, x2)]

func get_nearest_living_player(from_pos: Vector3, max_range: float) -> Node3D:
	if is_fused and is_instance_valid(active_combiner):
		if absf(active_combiner.global_position.x - from_pos.x) <= max_range:
			return active_combiner
		return null
	var best: Node3D = null
	var best_d := max_range
	for p in [player1, player2]:
		if is_instance_valid(p) and not p.is_dead and not p.is_downed and not p.is_suspended_in_fusion:
			var d := Vector2(p.global_position.x - from_pos.x, p.global_position.y - from_pos.y).length()
			if d <= best_d:
				best_d = d
				best = p
	return best

func get_all_players() -> Array:
	var arr := []
	if is_fused and is_instance_valid(active_combiner):
		arr.append(active_combiner)
	else:
		if is_instance_valid(player1): arr.append(player1)
		if is_instance_valid(player2): arr.append(player2)
	return arr

func get_camera_focus_and_zoom() -> Dictionary:
	if not CoopSessionConfig.is_coop or not is_instance_valid(player1):
		return {}
	if is_fused and is_instance_valid(active_combiner):
		var pos := active_combiner.get_global_transform_interpolated().origin if active_combiner.is_inside_tree() else active_combiner.global_position
		var jump_extra := Ease.smooth_step(clampf((pos.y - 2.8) / 6.0, 0.0, 1.0)) * 3.2
		return {
			"fx": maxf(4.0, pos.x + 2.2),
			"fy": maxf(2.5, pos.y - 0.8 - jump_extra * 0.5),
			"ortho": 7.6 + jump_extra,
		}
	if not is_instance_valid(player2):
		return {}
	var p1_up := not player1.is_downed and not player1.is_dead
	var p2_up := not player2.is_downed and not player2.is_dead
	var p1_pos := player1.get_global_transform_interpolated().origin if player1.is_inside_tree() else player1.global_position
	var p2_pos := player2.get_global_transform_interpolated().origin if player2.is_inside_tree() else player2.global_position
	if p1_up and p2_up:
		var mid_x := (p1_pos.x + p2_pos.x) * 0.5
		var max_x := maxf(p1_pos.x, p2_pos.x)
		var max_y := maxf(p1_pos.y, p2_pos.y)
		var span_x := absf(p1_pos.x - p2_pos.x)
		var span_y := absf(p1_pos.y - p2_pos.y)
		var jump_extra := Ease.smooth_step(clampf((max_y - 2.8) / 6.0, 0.0, 1.0)) * 3.2
		var span_extra := maxf(maxf(0.0, span_x - 6.5) * 0.24, maxf(0.0, span_y - 3.5) * 0.35)
		return {
			"fx": maxf(4.0, lerpf(mid_x, max_x, 0.35) + 2.0),
			"fy": maxf(2.5, max_y - 1.3 - jump_extra * 0.55),
			"ortho": clampf(6.7 + span_extra + jump_extra, 6.5, 10.2),
		}
	var alive_pos := p1_pos if p1_up else p2_pos
	var j_ext := Ease.smooth_step(clampf((alive_pos.y - 2.8) / 6.0, 0.0, 1.0)) * 3.2
	return {
		"fx": maxf(4.0, alive_pos.x + 2.0),
		"fy": maxf(2.5, alive_pos.y - 1.3 - j_ext * 0.55),
		"ortho": 6.6 + j_ext,
	}

func _process(delta: float) -> void:
	if not CoopSessionConfig.is_coop or not is_instance_valid(player1) or not is_instance_valid(player2):
		return
	if game_manager and game_manager.has_method("is_running") and not game_manager.is_running():
		return

	if _tether_cd > 0.0:
		_tether_cd = maxf(0.0, _tether_cd - delta)

	if is_fused:
		if is_instance_valid(active_combiner):
			fusion_time_left = active_combiner._time_left
			fusion_charge = clampf((fusion_time_left / FUSION_DURATION) * 100.0, 0.0, 100.0)
		return

	# Hotkey C (or custom fusion key) to trigger Giga-Fusion
	if fusion_charge >= MAX_FUSION_CHARGE and InputBindingsConfig.is_key_action_held("p1_fusion"):
		try_trigger_fusion()
		return

	# Proximity fusion charge
	if not player1.is_downed and not player2.is_downed:
		var dist := Vector2(player1.global_position.x - player2.global_position.x, player1.global_position.y - player2.global_position.y).length()
		if dist <= 6.2:
			_prox_timer += delta
			if _prox_timer >= 1.0:
				_prox_timer = 0.0
				add_fusion_charge(2.5)

	_tick_tether_and_revive(delta)

func _tick_tether_and_revive(delta: float) -> void:
	var p1_up := not player1.is_downed and not player1.is_dead
	var p2_up := not player2.is_downed and not player2.is_dead
	if p1_up and p2_up:
		var dx := absf(player1.global_position.x - player2.global_position.x)
		if dx > TETHER_LAG_THRESHOLD and _tether_cd <= 0.0:
			_tether_cd = 1.6
			var leader := player1 if player1.global_position.x >= player2.global_position.x else player2
			var trailer := player2 if leader == player1 else player1
			var safe_pos := trailer.find_nearest_ground_position(Vector3(leader.global_position.x - 1.5, leader.global_position.y, 0.0), leader.global_position.x)
			trailer.recover_at_checkpoint(safe_pos)
	elif p1_up != p2_up:
		var alive := player1 if p1_up else player2
		var downed := player2 if p1_up else player1
		if absf(alive.global_position.x - downed.global_position.x) > 11.0 or downed.global_position.y < -3.5:
			downed.global_position = downed.find_nearest_ground_position(Vector3(alive.global_position.x - 1.5, alive.global_position.y, 0.0), alive.global_position.x)
			downed.reset_physics_interpolation()
		var dist := Vector2(alive.global_position.x - downed.global_position.x, alive.global_position.y - downed.global_position.y).length()
		var rate := (1.0 / TOUCH_REVIVE_DURATION) if dist <= REVIVE_RANGE else (1.0 / AUTO_REBOOT_DURATION)
		downed.revive_progress += rate * delta
		if downed.revive_progress >= 1.0:
			var space := downed.get_world_3d().direct_space_state if downed.get_world_3d() else null
			if space != null:
				var rq := PhysicsRayQueryParameters3D.create(downed.global_position, downed.global_position + Vector3(0.0, -8.0, 0.0), SciFiVisual3D.LAYER_WORLD)
				if space.intersect_ray(rq).is_empty():
					downed.global_position = downed.find_nearest_ground_position(downed.global_position)
					downed.reset_physics_interpolation()
			downed.set_downed_state(false)
			if game_manager and game_manager.has_method("add_score"):
				game_manager.add_score(100, downed.global_position, "PARTNER REVIVED!")

func _on_player_fatal(victim: PlayerController) -> void:
	var other := player2 if victim == player1 else player1
	if not is_instance_valid(other) or other.is_downed or other.is_dead:
		if game_manager and game_manager.has_method("lose"):
			game_manager.lose()
		return
	if victim.global_position.y < -4.4:
		victim.global_position = victim.find_nearest_ground_position(Vector3(other.global_position.x - 1.5, other.global_position.y, 0.0), other.global_position.x)
		victim.reset_physics_interpolation()
	victim.set_downed_state(true)

func try_trigger_fusion() -> void:
	if not CoopSessionConfig.is_coop or is_fused or fusion_charge < MAX_FUSION_CHARGE:
		return
	if CoopSessionConfig.is_online_coop and not CoopSessionConfig.is_host:
		if game_manager and game_manager.has_method("request_online_fusion"):
			game_manager.call("request_online_fusion")
		return
	is_fused = true
	fusion_time_left = FUSION_DURATION
	if player1.is_downed: player1.set_downed_state(false)
	if player2.is_downed: player2.set_downed_state(false)

	var merge_pos := (player1.global_position + player2.global_position) * 0.5
	merge_pos.y = maxf(0.5, merge_pos.y + 0.8)
	merge_pos.z = 0.0
	player1.set_fusion_suspended(true)
	player2.set_fusion_suspended(true)

	active_combiner = GiantCombinerController.new()
	active_combiner.position = merge_pos
	active_combiner.game_manager = game_manager
	active_combiner.is_remote_mirror = CoopSessionConfig.is_online_coop and not CoopSessionConfig.is_host
	active_combiner.on_spawn_bolt = on_spawn_bolt
	active_combiner.on_drain_time = func(pct: float): fusion_charge = maxf(0.0, fusion_charge - pct)
	active_combiner.fusion_ended.connect(_end_fusion)
	world_root.add_child(active_combiner)
	RetroAudio.play_fusion_online()
	if game_manager and game_manager.has_method("spawn_float_text"):
		game_manager.spawn_float_text("GIGA-FUSION ONLINE!", merge_pos + Vector3(0, 1.8, 0), Color(0.25, 1.0, 0.9))

func _end_fusion() -> void:
	if not is_fused:
		return
	is_fused = false
	fusion_charge = 0.0
	fusion_time_left = 0.0
	var split_pos := active_combiner.global_position if is_instance_valid(active_combiner) else Vector3(4.0, 1.0, 0.0)
	if is_instance_valid(active_combiner):
		active_combiner.queue_free()
	active_combiner = null

	player1.set_fusion_suspended(false)
	player2.set_fusion_suspended(false)
	if split_pos.y < -2.0:
		player1.global_position = player1.find_nearest_ground_position(split_pos + Vector3(-0.75, 0.0, 0.0))
		player2.global_position = player2.find_nearest_ground_position(split_pos + Vector3(0.75, 0.0, 0.0))
	else:
		player1.global_position = split_pos + Vector3(-0.75, 0.35, 0.0)
		player2.global_position = split_pos + Vector3(0.75, 0.35, 0.0)
	player1.reset_physics_interpolation()
	player2.reset_physics_interpolation()
	player1.bounce(10.5)
	player2.bounce(11.5)
	player1._invuln_timer = 2.0
	player2._invuln_timer = 2.0
	RetroAudio.play_fusion_end()
