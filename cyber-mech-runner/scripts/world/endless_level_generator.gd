class_name EndlessLevelGenerator
extends Node3D

const UNITS_TO_METERS := 2.0
const SPAWN_AHEAD := 48.0
const CLEANUP_BEHIND := 72.0
const COOP_COIN_GOAL := 400

var _rng := RandomNumberGenerator.new()
var _coop_mission: bool = false
var _coop_goal_spawned: bool = false
var _boss_rush_mode: bool = false
var _boss_rush_idx: int = 0
var _vault_offset_meters: int = 0
var _mutator_id: int = RunModesConfig.Mutator.NONE
var _enemy_speed_mult: float = 1.0
var _elite_boost: bool = false
var _next_x: int = 12
var _start_x: float = 1.5
var _chunk_index: int = 0
var _chunks_since_powerup: int = 0
var _last_powerup_kind: int = -1
var _last_pattern: int = -1
var _current_top_y: int = -2
var _chunk_pu_pos: Vector3 = Vector3.ZERO
var _next_vault_sector: int = 2
var _best_flag_spawned: bool = false
var _best_dist_meters: int = 0
var _active: bool = false
var _active_theme_phase: int = 1
var _threat_tier: int = 1
var _theme_wave_active: bool = false
var _theme_wave_x: float = 0.0
var _theme_wave_last_fx_x: float = -999999.0
var _wave_from_biome: int = 0
var _wave_elapsed: float = 0.0
var _last_transition_blend: float = 0.0
var _last_mat_blend: float = -1.0
var _last_lead_x: float = 1.5
var _target_theme_biome: int = 0
var _pending_theme_items: Array[Dictionary] = []
var _pending_theme_idx: int = 0
var _active_trans_pairs: Array[Vector2i] = []

class ChunkEntry:
	var node: Node3D
	var end_x: float
var _chunks: Array[ChunkEntry] = []

var game_manager: Node = null
var camera: PlatformerCamera3D = null
var parallax_city: Node3D = null
var player_provider: Callable = Callable()
var all_players_provider: Callable = Callable()
var lead_player_provider: Callable = Callable()
var on_fusion_charge: Callable = Callable()
var on_spawn_orb: Callable = Callable()
var on_spawn_powerup: Callable = Callable()
var on_spawn_timed_powerup: Callable = Callable()
var on_vault_completed: Callable = Callable()
var on_coop_puzzle_spawned: Callable = Callable()
var on_boss_rush_stage_advanced: Callable = Callable()
var on_boss_rush_completed: Callable = Callable()
var narrative_hud: Node = null
var active_boss: Node = null

func _apply_mutator_settings(mutator: int) -> void:
	_mutator_id = mutator
	var spec := RunModesConfig.get_mutator_spec(mutator)
	_enemy_speed_mult = float(spec.get("enemy_speed_mult", 1.0))
	_elite_boost = bool(spec.get("elite_boost", false))

func configure_endless(seed_val: int = -1, best_dist: int = 0, start_phase: int = 1, mutator: int = RunModesConfig.Mutator.NONE) -> void:
	_coop_mission = false
	_coop_goal_spawned = false
	_boss_rush_mode = false
	_boss_rush_idx = 0
	_apply_mutator_settings(mutator)
	_active_theme_phase = clampi(start_phase, 1, 5)
	_vault_offset_meters = (_active_theme_phase - 1) * BOSS_INTERVAL_METERS
	_next_vault_sector = clampi(_active_theme_phase + 1, 2, 10)
	_best_dist_meters = best_dist
	_best_flag_spawned = best_dist <= 0 or _active_theme_phase > 1
	_rng.seed = seed_val if seed_val >= 0 else Time.get_ticks_usec()
	_reset_world(58)

func configure_coop_mission(seed_val: int = -1, endless_coop: bool = false) -> void:
	_boss_rush_mode = false
	_boss_rush_idx = 0
	_apply_mutator_settings(RunModesConfig.Mutator.NONE)
	_coop_mission = not endless_coop
	_coop_goal_spawned = false
	_active_theme_phase = 1
	_vault_offset_meters = 0
	_next_vault_sector = 2
	_best_flag_spawned = true
	_rng.seed = seed_val if seed_val >= 0 else 11337
	_reset_world(58 if endless_coop else 34)

func configure_boss_rush(mutator: int = RunModesConfig.Mutator.NONE) -> void:
	_coop_mission = false
	_coop_goal_spawned = false
	_boss_rush_mode = true
	_boss_rush_idx = 0
	_apply_mutator_settings(mutator)
	_active_theme_phase = 1
	_vault_offset_meters = 0
	_next_vault_sector = 2
	_best_flag_spawned = true
	_rng.seed = Time.get_ticks_usec()
	_reset_world(0)
	_spawn_boss_rush_stage(0)

func _spawn_boss_rush_stage(idx: int) -> void:
	if idx < 0 or idx >= RunModesConfig.BOSS_RUSH_ORDER.size():
		return
	var bsec: int = RunModesConfig.BOSS_RUSH_ORDER[idx]
	_active_theme_phase = mini(5, bsec)
	if bsec == 5:
		_spawn_mega_warden_arena(idx + 1)
	else:
		_spawn_boss_arena(bsec, idx + 1, 1)

func _on_boss_rush_vault_entered() -> void:
	if not _boss_rush_mode:
		return
	_boss_rush_idx += 1
	if _boss_rush_idx < RunModesConfig.BOSS_RUSH_ORDER.size():
		var next_bsec: int = RunModesConfig.BOSS_RUSH_ORDER[_boss_rush_idx]
		var next_biome_sec := mini(5, next_bsec)
		if on_boss_rush_stage_advanced.is_valid():
			on_boss_rush_stage_advanced.call(_boss_rush_idx, next_biome_sec, RunModesConfig.get_boss_rush_title(next_bsec))
		_spawn_boss_rush_stage(_boss_rush_idx)
	else:
		_boss_rush_mode = false
		if on_boss_rush_completed.is_valid():
			on_boss_rush_completed.call()

func stop_generation() -> void:
	_active = false
	clear_chunks()

func clear_chunks() -> void:
	for ce in _chunks:
		if is_instance_valid(ce.node):
			ce.node.process_mode = Node.PROCESS_MODE_DISABLED
			ce.node.visible = false
			ce.node.queue_free()
	_chunks.clear()
	_pending_theme_items.clear()
	_active_trans_pairs.clear()
	_pending_theme_idx = 0
	_theme_wave_active = false
	_last_transition_blend = 0.0
	if is_instance_valid(active_boss):
		active_boss.process_mode = Node.PROCESS_MODE_DISABLED
		active_boss.visible = false
		active_boss.queue_free()
	active_boss = null

func _reset_world(pregen_ahead: int) -> void:
	clear_chunks()
	_next_x = 12
	_start_x = 1.5
	_chunk_index = 0
	_chunks_since_powerup = 0
	_last_powerup_kind = -1
	_last_pattern = -1
	_current_top_y = -2
	_active = true
	_active_theme_phase = clampi(_active_theme_phase, 1, 5)
	_target_theme_biome = TerrainVisual3D.get_biome_for_sector(_active_theme_phase)
	_wave_from_biome = _target_theme_biome
	_theme_wave_active = false
	_wave_elapsed = 0.0
	_last_transition_blend = 0.0
	_pending_theme_items.clear()
	_pending_theme_idx = 0
	_active_trans_pairs.clear()

	var biome := _target_theme_biome

	# Starting runway (-4 .. 11, y=-2..-7)
	var start_chunk := Node3D.new()
	start_chunk.name = "Chunk_Start"
	add_child(start_chunk)
	TerrainVisual3D.build_ground_span(start_chunk, -4, 11, -2, -7, biome, false, false, _rng, 6, 10)
	_spawn_block(start_chunk, Vector3(7.0, 2.0, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
	_spawn_block(start_chunk, Vector3(8.0, 2.0, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, biome)
	var ce := ChunkEntry.new()
	ce.node = start_chunk
	ce.end_x = 12.0
	_chunks.append(ce)

	if not _boss_rush_mode:
		while float(_next_x) < _start_x + float(pregen_ahead):
			_spawn_next_chunk()

func notify_coop_coin_goal_reached() -> void:
	if _coop_mission and not _coop_goal_spawned:
		_coop_goal_spawned = true
		_spawn_boss_arena(1)

func spawn_boss_arena_now(boss_sector: int) -> void:
	_coop_goal_spawned = true
	_next_vault_sector = maxi(_next_vault_sector, boss_sector + 2)
	_spawn_boss_arena(boss_sector)

func _process(delta: float) -> void:
	if not _active:
		return
	var lead_x := _start_x
	var tail_x := _start_x
	if lead_player_provider.is_valid():
		var lt: Array = lead_player_provider.call()
		lead_x = float(lt[0])
		tail_x = float(lt[1])
	_last_lead_x = lead_x

	if _theme_wave_active:
		_tick_theme_wave(delta, lead_x)

	var mobile := GraphicsSettings.is_mobile_profile()
	var ahead := 36.0 if mobile else 42.0
	if _coop_mission and not _coop_goal_spawned:
		ahead = minf(ahead, 24.0)

	if not _boss_rush_mode:
		while float(_next_x) < lead_x + ahead:
			_spawn_next_chunk()

	var cleanup_dist := 28.0 if mobile else 36.0
	while not _chunks.is_empty() and _chunks[0].end_x < tail_x - cleanup_dist:
		var old: ChunkEntry = _chunks.pop_front()
		if is_instance_valid(old.node):
			old.node.queue_free()

func _get_transition_view_bounds(lead_x: float) -> Vector2:
	if is_instance_valid(camera):
		var cam_x := camera.global_position.x
		var half_h := camera.get_current_view_half_height()
		var vp := get_viewport().get_visible_rect().size
		var aspect := maxf(1.33, vp.x / maxf(1.0, vp.y))
		var half_w := half_h * aspect + 2.5
		return Vector2(cam_x - half_w, cam_x + half_w)
	return Vector2(lead_x - 14.0, lead_x + 16.0)

func _get_spawn_biome_for_x(sx: int) -> int:
	if _theme_wave_active:
		var bounds := _get_transition_view_bounds(_last_lead_x)
		if float(sx) >= bounds.y + 2.0:
			return _target_theme_biome
		return _wave_from_biome
	return TerrainVisual3D.get_biome_for_sector(_active_theme_phase)

func _register_trans_pair(from_b: int, to_b: int) -> void:
	var pair := Vector2i(from_b, to_b)
	if not _active_trans_pairs.has(pair):
		_active_trans_pairs.append(pair)
		TerrainVisual3D.prepare_transition_pair(from_b, to_b)

func _enqueue_chunk_theme_items(chunk: Node3D, chunk_start_x: float = -999999.0) -> void:
	if not _theme_wave_active:
		return
	if chunk_start_x > -900000.0:
		var bounds := _get_transition_view_bounds(_last_lead_x)
		if chunk_start_x >= bounds.y + 2.0:
			return
	var extra: Array[Dictionary] = []
	TerrainVisual3D.collect_chunk_theme_items(chunk, extra)
	for it in extra:
		var raw = it.get("node", null)
		if not is_instance_valid(raw):
			continue
		var node := raw as Node
		if TerrainVisual3D.begin_item_transition(node, _target_theme_biome, _last_transition_blend):
			_register_trans_pair(int(node.get_meta("trans_from_biome", _wave_from_biome)), _target_theme_biome)
			it["is_tile"] = node.has_meta("terrain_tile_suffix")
			it["is_prop"] = node.has_meta("prop_role")
			TerrainVisual3D.update_item_transition(node, _last_transition_blend, false)
			_pending_theme_items.append(it)

func transition_active_chunks_to_sector(phase: int, immediate: bool = false) -> void:
	var next_phase := clampi(phase, 1, 5)
	var prev_blend := _last_transition_blend if _theme_wave_active else 0.0
	if not _theme_wave_active:
		_wave_from_biome = _target_theme_biome
	else:
		_wave_from_biome = _target_theme_biome if prev_blend >= 0.5 else _wave_from_biome
	_active_theme_phase = next_phase
	_target_theme_biome = TerrainVisual3D.get_biome_for_sector(_active_theme_phase)
	_pending_theme_items.clear()
	_active_trans_pairs.clear()
	_pending_theme_idx = 0

	var lead_x := _start_x
	if lead_player_provider.is_valid():
		var lt: Array = lead_player_provider.call()
		lead_x = float(lt[0])
	_last_lead_x = lead_x
	var bounds := _get_transition_view_bounds(lead_x)

	for ce in _chunks:
		if is_instance_valid(ce.node):
			TerrainVisual3D.collect_chunk_theme_items(ce.node, _pending_theme_items)

	if immediate:
		for it in _pending_theme_items:
			var raw = it.get("node", null)
			if is_instance_valid(raw):
				TerrainVisual3D.apply_biome_to_item(raw as Node, _target_theme_biome)
		_pending_theme_items.clear()
		_theme_wave_active = false
		_last_transition_blend = 0.0
		_last_mat_blend = -1.0
		_wave_from_biome = _target_theme_biome
		return

	var active_items: Array[Dictionary] = []
	for it in _pending_theme_items:
		var raw = it.get("node", null)
		if not is_instance_valid(raw):
			continue
		var node := raw as Node
		if TerrainVisual3D.begin_item_transition(node, _target_theme_biome, prev_blend):
			_register_trans_pair(int(node.get_meta("trans_from_biome", _wave_from_biome)), _target_theme_biome)
			it["is_tile"] = node.has_meta("terrain_tile_suffix")
			it["is_prop"] = node.has_meta("prop_role")
			active_items.append(it)
	_pending_theme_items = active_items
	_wave_elapsed = 0.0
	_last_transition_blend = 0.0
	_last_mat_blend = -1.0
	_theme_wave_active = true
	_tick_theme_wave(0.0, lead_x)

func _tick_theme_wave(delta: float, lead_x: float) -> void:
	_wave_elapsed += delta
	var blend := clampf(_wave_elapsed / 2.8, 0.0, 1.0)
	if is_instance_valid(parallax_city) and parallax_city.has_method("get_target_sector") and parallax_city.has_method("get_transition_blend"):
		if int(parallax_city.call("get_target_sector")) == _active_theme_phase:
			blend = clampf(float(parallax_city.call("get_transition_blend")), 0.0, 1.0)
	_last_transition_blend = blend

	var bounds := _get_transition_view_bounds(lead_x)
	var center_x := 0.5 * (bounds.x + bounds.y)
	var half_w := maxf(4.0, 0.5 * (bounds.y - bounds.x))
	for pair in _active_trans_pairs:
		TerrainVisual3D.update_transition_shader_params(pair.x, pair.y, blend, center_x, half_w)

	var mobile := GraphicsSettings.is_mobile_profile()
	var mat_step := 0.025 if mobile else 0.0
	var do_mat_update := (blend >= 1.0) or (_last_mat_blend < 0.0) or (absf(blend - _last_mat_blend) >= mat_step)
	if do_mat_update:
		_last_mat_blend = blend

	var p_smooth := blend * blend * (3.0 - 2.0 * blend)
	var max_prop_swaps := 1 if mobile else 2
	var max_tile_swaps := 4 if mobile else 8
	var prop_swaps_used := 0
	var tile_swaps_used := 0
	var view_min_x := bounds.x - 4.0
	var view_max_x := bounds.y + 4.0

	var alive_items: Array[Dictionary] = []
	for it in _pending_theme_items:
		var raw = it.get("node", null)
		if not is_instance_valid(raw):
			continue
		var node := raw as Node
		var wx := float(it.get("x", center_x))
		var is_tile := bool(it.get("is_tile", false))
		var is_prop := bool(it.get("is_prop", false))

		if blend >= 1.0:
			if is_prop and not bool(node.get_meta("prop_swapped", false)):
				var prole := String(node.get_meta("prop_role", ""))
				if prole == "landmark" or prole == "micro":
					if prop_swaps_used >= max_prop_swaps:
						alive_items.append(it)
						continue
					prop_swaps_used += 1
			TerrainVisual3D.finish_item_transition(node, _target_theme_biome)
			continue

		if is_tile:
			if not bool(node.get_meta("trans_mid_swapped", false)):
				var rel_x := clampf((wx - center_x) / half_w, -0.65, 0.65)
				var local_t := clampf(p_smooth * 1.48 - 0.24 - rel_x * 0.22, 0.0, 1.0)
				if local_t >= 0.5 and tile_swaps_used < max_tile_swaps:
					if TerrainVisual3D.swap_tile_to_incoming(node):
						tile_swaps_used += 1
		elif is_prop:
			if wx >= view_min_x and wx <= view_max_x:
				if TerrainVisual3D.update_item_transition(node, blend, prop_swaps_used < max_prop_swaps):
					prop_swaps_used += 1
			elif wx > view_max_x and blend >= 0.35 and not bool(node.get_meta("prop_swapped", false)):
				var prole := String(node.get_meta("prop_role", ""))
				if prole != "landmark" and prole != "micro":
					TerrainVisual3D.finish_item_transition(node, _target_theme_biome)
					continue
				if prop_swaps_used < max_prop_swaps:
					TerrainVisual3D.finish_item_transition(node, _target_theme_biome)
					prop_swaps_used += 1
					continue
		elif do_mat_update and wx >= view_min_x and wx <= view_max_x:
			TerrainVisual3D.update_item_transition(node, blend, false)
		alive_items.append(it)

	if blend >= 1.0 and alive_items.is_empty():
		_pending_theme_items.clear()
		_active_trans_pairs.clear()
		_pending_theme_idx = 0
		_theme_wave_active = false
		_last_transition_blend = 0.0
		_last_mat_blend = -1.0
		_wave_from_biome = _target_theme_biome
	else:
		_pending_theme_items = alive_items

func _get_current_phase_for_x(_x: int) -> int:
	return _active_theme_phase

const BOSS_INTERVAL_METERS := 500

func _get_vault_threshold(sec: int) -> int:
	return maxi(1, sec - 1) * BOSS_INTERVAL_METERS

func _spawn_next_chunk() -> void:
	var sx := _next_x
	var raw_meters := int(maxf(0.0, (float(sx) - _start_x) * UNITS_TO_METERS))
	var meters := raw_meters + _vault_offset_meters

	# Best-distance flag in Endless
	if not _coop_mission and not _best_flag_spawned and _best_dist_meters > 0:
		var flag_x := int(round(_start_x + float(_best_dist_meters) / UNITS_TO_METERS))
		if sx >= flag_x - 2:
			_best_flag_spawned = true
			_ensure_entry_height(-2)
			_spawn_best_flag_chunk(_next_x)
			return

	# Endless vault/boss thresholds (all 5 story sectors & Overdrive Loop 2+ boss remixes)
	if not _coop_mission and meters >= _get_vault_threshold(_next_vault_sector):
		var vs := _next_vault_sector
		_next_vault_sector += 1
		_ensure_entry_height(-2)
		if vs <= 5:
			_spawn_boss_arena(vs - 1, vs, 1)
		elif vs == 6:
			_spawn_mega_warden_arena(vs)
		else:
			var loop_idx := 2 + (vs - 7) / 6
			var slot := (vs - 7) % 6
			if slot == 0:
				_spawn_boss_arena(6, vs, loop_idx)
			elif slot == 5:
				_spawn_mega_warden_arena(vs)
			else:
				_spawn_boss_arena(slot, vs, loop_idx)
		return

	# Coop coordination chunks every 3rd chunk
	if (_coop_mission or CoopSessionConfig.is_coop) and _chunk_index >= 3 and _chunk_index % 3 == 0:
		_ensure_entry_height(-2)
		_spawn_coop_puzzle_chunk(_next_x)
		return

	# Coop opening runway
	if _coop_mission and sx < 20:
		_spawn_intro_chunk(sx)
		return

	var phase := _get_current_phase_for_x(sx)
	var biome := _get_spawn_biome_for_x(sx)
	var dist_tier := 1 + maxi(0, meters) / BOSS_INTERVAL_METERS
	var threat_tier := maxi(phase, dist_tier)
	if _elite_boost:
		threat_tier = maxi(threat_tier, 5)
	_threat_tier = threat_tier
	var diff := clampf(float(meters) / 2200.0 + float(maxi(0, phase - 1)) * 0.14, 0.0, 1.0)
	var pat := _pick_weighted_pattern(threat_tier)
	_last_pattern = pat

	var chunk := Node3D.new()
	chunk.name = "Chunk_%d_P%d" % [_chunk_index, pat]
	add_child(chunk)
	_chunk_index += 1

	var entry_top_y := _current_top_y
	var length := _build_pattern_chunk(chunk, sx, pat, phase, biome, diff, threat_tier)
	_chunks_since_powerup += 1
	var pu_gap := 4 if threat_tier >= 6 else 3
	var should_spawn_pu := (_chunk_index == 1) or (_chunks_since_powerup >= pu_gap) or (_chunks_since_powerup >= (pu_gap - 1) and _rng.randf() < (0.50 if threat_tier >= 4 else 0.65))
	if should_spawn_pu:
		_chunks_since_powerup = 0
		_spawn_timed_powerup_in_chunk(chunk, _chunk_pu_pos)
	if _coop_mission:
		var surf_base := maxf(_ground_surf(entry_top_y), _ground_surf(_current_top_y))
		_spawn_coin_arc(chunk, float(sx) + 2.5, surf_base + 2.3, 6)
		_spawn_coin_arc(chunk, float(sx) + 9.2, surf_base + 3.0, 6)
		if CoopSessionConfig.is_coop:
			_spawn_coin_arc(chunk, float(sx) + 5.8, surf_base + 1.8, 5)
	if _theme_wave_active:
		_enqueue_chunk_theme_items(chunk, float(sx))

	_next_x = sx + length
	var ce := ChunkEntry.new()
	ce.node = chunk
	ce.end_x = float(_next_x)
	_chunks.append(ce)

func _spawn_intro_chunk(sx: int) -> void:
	var biome := _get_spawn_biome_for_x(sx)
	var chunk := Node3D.new()
	chunk.name = "Chunk_Intro_%d" % _chunk_index
	add_child(chunk)
	_chunk_index += 1
	TerrainVisual3D.build_ground_span(chunk, sx, sx + 13, -2, -7, biome, false, false, _rng)
	_spawn_coin_arc(chunk, float(sx) + 3.0, 0.8, 5)
	if _theme_wave_active:
		_enqueue_chunk_theme_items(chunk, float(sx))
	_next_x = sx + 14
	var ce := ChunkEntry.new()
	ce.node = chunk
	ce.end_x = float(_next_x)
	_chunks.append(ce)

func _spawn_best_flag_chunk(sx: int) -> void:
	var biome := _get_spawn_biome_for_x(sx)
	var chunk := Node3D.new()
	chunk.name = "Chunk_BestFlag"
	add_child(chunk)
	TerrainVisual3D.build_ground_span(chunk, sx, sx + 7, -2, -7, biome, false, false, _rng)
	var flag := NewStageMechanics.DistanceFlag3D.new()
	flag.position = Vector3(float(sx) + 3.5, -1.5, 0.0)
	flag.best_meters = _best_dist_meters
	flag.game_manager = game_manager
	chunk.add_child(flag)
	if _theme_wave_active:
		_enqueue_chunk_theme_items(chunk, float(sx))
	_next_x = sx + 8
	var ce := ChunkEntry.new()
	ce.node = chunk
	ce.end_x = float(_next_x)
	_chunks.append(ce)

func _spawn_coop_puzzle_chunk(sx: int) -> void:
	var variant := (_chunk_index / 3) % 3
	var chunk := Node3D.new()
	chunk.name = "Chunk_CoopPuzzle_%d" % variant
	add_child(chunk)
	_chunk_index += 1
	var len_u := 22 if variant == 1 else 20
	if on_coop_puzzle_spawned.is_valid():
		on_coop_puzzle_spawned.call(chunk, sx, variant)
	else:
		TerrainVisual3D.build_ground_span(chunk, sx, sx + len_u - 1, -2, -7, _get_spawn_biome_for_x(sx), false, false, _rng)
	if _theme_wave_active:
		_enqueue_chunk_theme_items(chunk, float(sx))
	_next_x = sx + len_u
	var ce := ChunkEntry.new()
	ce.node = chunk
	ce.end_x = float(_next_x)
	_chunks.append(ce)

static func _ground_surf(top_y: int) -> float:
	return float(top_y) + 0.5

func _build_sloped_step(parent: Node3D, start_x: int, from_y: int, to_y: int, biome: int) -> int:
	if from_y == to_y:
		return 0
	var step := 1 if to_y > from_y else -1
	var cx := start_x
	var cur_y := from_y
	while cur_y != to_y:
		var slope_y := cur_y + 1 if step > 0 else cur_y
		TerrainVisual3D.build_slope(parent, cx, slope_y, step > 0, biome)
		cur_y += step
		cx += 1
	return cx - start_x

func _ensure_entry_height(target_y: int) -> void:
	if _current_top_y == target_y:
		return
	var sx := _next_x
	var biome := _get_spawn_biome_for_x(sx)
	var chunk := Node3D.new()
	chunk.name = "Chunk_HeightBridge_%d_to_%d" % [_current_top_y, target_y]
	add_child(chunk)
	_chunk_index += 1
	var steps := _build_sloped_step(chunk, sx, _current_top_y, target_y, biome)
	TerrainVisual3D.build_ground_span(chunk, sx + steps, sx + steps + 1, target_y, -7, biome, false, false, _rng)
	if _theme_wave_active:
		_enqueue_chunk_theme_items(chunk, float(sx))
	_current_top_y = target_y
	_next_x = sx + steps + 2
	var ce := ChunkEntry.new()
	ce.node = chunk
	ce.end_x = float(_next_x)
	_chunks.append(ce)

func _pick_weighted_pattern(threat_tier: int) -> int:
	# Kick off right after Chunk_Start with a guaranteed multi-elevation showcase chunk.
	if _chunk_index == 0:
		var openers := [3, 4, 11, 12, 17, 18]
		return openers[_rng.randi_range(0, openers.size() - 1)]

	var t := clampf(float(threat_tier - 1) / 6.0, 0.0, 1.0)
	var weights := PackedFloat32Array()
	weights.resize(20)
	var total := 0.0
	for p in 20:
		var w := 2.0
		match p:
			0, 2, 16:
				w = lerpf(2.1, 1.2, t)
			1, 3, 4, 7, 11, 17, 18, 19:
				w = lerpf(2.8, 2.2, t)
			5, 9, 10, 12, 14:
				w = lerpf(1.9, 2.7, t)
			6, 8, 13, 15:
				w = lerpf(1.0, 2.9, t)
		# Bias elevation transitions to keep macro height cycling smoothly across [-3, +1].
		if _current_top_y <= -3 and p in [1, 3, 5, 9, 11, 12, 14, 15, 17, 18]:
			w *= 1.45
		elif _current_top_y >= 1 and p in [1, 2, 7, 8, 12, 16, 18, 19]:
			w *= 1.45
		if p == _last_pattern:
			w = 0.0
		weights[p] = w
		total += w
	var roll := _rng.randf_range(0.0, maxf(0.01, total))
	var acc := 0.0
	for p in 20:
		acc += weights[p]
		if roll <= acc:
			return p
	return (_last_pattern + 1) % 20

func _build_pattern_chunk(chunk: Node3D, sx: int, pat: int, phase: int, biome: int, diff: float, threat_tier: int = 1) -> int:
	var base_y := clampi(_current_top_y, -3, 1)
	var surf0 := _ground_surf(base_y)
	var dip_y := maxi(-3, base_y - 1)
	var dip_surf := _ground_surf(dip_y)
	var plat_spd_mult := 1.0 + clampf(float(maxi(0, threat_tier - 1)) * 0.08, 0.0, 0.65)
	var holo_shake := maxf(0.32, 0.58 - float(maxi(0, threat_tier - 1)) * 0.03)
	var lg_on := 1.7 + clampf(float(maxi(0, threat_tier - 1)) * 0.05, 0.0, 0.45)
	var lg_off := maxf(1.18, 1.8 - float(maxi(0, threat_tier - 1)) * 0.08)
	var lg_warn := maxf(0.48, 0.72 - float(maxi(0, threat_tier - 1)) * 0.03)

	match pat:
		0: # Terraced Outpost + High Catwalk
			var out_y := (base_y + 1) if base_y < 1 else (base_y - 1)
			var surf1 := _ground_surf(out_y)
			TerrainVisual3D.build_ground_span(chunk, sx, sx + 5, base_y, -7, biome, false, false, _rng)
			var jp := StageElements3D.JumpPad3D.new()
			jp.biome = biome
			jp.position = Vector3(float(sx) + 1.6, surf0 + 0.15, 0.0)
			chunk.add_child(jp)
			var h1 := _rng.randi_range(2, 3) if diff > 0.35 else 2
			TerrainVisual3D.build_pipe(chunk, float(sx) + 4.1, surf0, h1, biome)
			var s_len := _build_sloped_step(chunk, sx + 6, base_y, out_y, biome)
			var tx := sx + 6 + s_len
			TerrainVisual3D.build_ground_span(chunk, tx, tx + 9, out_y, -7, biome, false, false, _rng, tx + 1, tx + 7)
			TerrainVisual3D.build_mech_platform(chunk, tx + 1, tx + 6, surf1 + 4.0, biome)
			_spawn_coin_arc(chunk, float(tx) + 1.5, surf1 + 5.2, 5)
			_spawn_block(chunk, Vector3(float(tx) + 3.0, surf1 + 7.2, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM if _rng.randf() < 0.55 else InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
			_spawn_block(chunk, Vector3(float(tx) + 4.0, surf1 + 7.2, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
			_spawn_barrel(chunk, Vector3(float(tx) + 4.5, surf1 + 0.52, 0.0))
			_spawn_phase_enemy(chunk, Vector3(float(tx) + 7.2, surf1 + 0.70, 0.0), threat_tier)
			if phase >= 2:
				_spawn_bomber(chunk, Vector3(float(tx) + 5.0, surf1 + 7.8, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(tx) + 3.5, surf1 + 5.5, 0.0)
			_current_top_y = out_y
			return 6 + s_len + 10

		1: # Waterfall Gorge Step Cliff + Sky Perch
			var out_y := (base_y + 1) if base_y <= 0 else (base_y - 2)
			var surf1 := _ground_surf(out_y)
			var pit_w := 5 if diff >= 0.35 else 4
			TerrainVisual3D.build_ground_span(chunk, sx, sx + 4, base_y, -7, biome, false, true, _rng)
			_spawn_block(chunk, Vector3(float(sx) + 2.5, surf0 + 3.5, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
			var mid_plat_y := maxf(surf0, surf1) + 1.4
			TerrainVisual3D.build_mech_platform(chunk, sx + 6, sx + 8, mid_plat_y, biome)
			TerrainVisual3D.spawn_waterfall(chunk, float(sx) + 5.0 + float(pit_w) * 0.5, float(mini(base_y, out_y)), biome)
			_spawn_coin_arc(chunk, float(sx) + 5.2, mid_plat_y + 1.5, 5)
			var lx := sx + 5 + pit_w
			TerrainVisual3D.build_ground_span(chunk, lx, lx + 7, out_y, -7, biome, true, false, _rng)
			_spawn_phase_enemy(chunk, Vector3(float(lx) + 4.5, surf1 + 0.70, 0.0), threat_tier)
			if phase >= 2:
				_spawn_flyer(chunk, Vector3(float(lx) + 1.5, surf1 + 3.8, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(sx) + 7.0, mid_plat_y + 1.6, 0.0)
			_current_top_y = out_y
			return 5 + pit_w + 8

		2: # Sunken Valley Triple-Deck Overpass
			var x_cur := sx
			if base_y > dip_y:
				TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
				x_cur += 3
				x_cur += _build_sloped_step(chunk, x_cur, base_y, dip_y, biome)
			else:
				TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 3, dip_y, -7, biome, false, false, _rng)
				x_cur += 4
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 9, dip_y, -7, biome, false, false, _rng, x_cur + 1, x_cur + 8)
			for i in 6:
				var k := InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM if i == 2 else (InteractiveBlock3D.BlockKind.QUESTION_COIN if i == 4 else InteractiveBlock3D.BlockKind.BRICK)
				_spawn_block(chunk, Vector3(float(x_cur) + 2.0 + float(i), dip_surf + 3.8, 0.0), k, biome)
				_spawn_coin(chunk, Vector3(float(x_cur) + 2.0 + float(i), dip_surf + 5.1, 0.0))
			TerrainVisual3D.build_mech_platform(chunk, x_cur + 3, x_cur + 7, dip_surf + 6.8, biome)
			_spawn_coin_arc(chunk, float(x_cur) + 3.5, dip_surf + 8.0, 4)
			_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 4.0, dip_surf + 0.70, 0.0), threat_tier)
			if phase >= 2:
				_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 7.5, dip_surf + 0.70, 0.0), threat_tier)
			if phase >= 3:
				_spawn_flyer(chunk, Vector3(float(x_cur) + 5.5, dip_surf + 8.6, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(x_cur) + 5.0, dip_surf + 8.3, 0.0)
			x_cur += 10
			if base_y > dip_y:
				x_cur += _build_sloped_step(chunk, x_cur, dip_y, base_y, biome)
				TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
				x_cur += 3
			_current_top_y = base_y
			return x_cur - sx

		3: # Ascending Two-Tier Mesa & Chasm Leap
			var mid_y := clampi(base_y + 1, -3, 1)
			var peak_y := clampi(base_y + 2, -2, 1)
			if base_y >= 1:
				mid_y = 0
				peak_y = -1
			var end_y := maxi(-3, peak_y - 1)
			var x_cur := sx
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
			x_cur += 3
			x_cur += _build_sloped_step(chunk, x_cur, base_y, mid_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 1, mid_y, -7, biome, false, false)
			x_cur += 2
			x_cur += _build_sloped_step(chunk, x_cur, mid_y, peak_y, biome)
			var peak_surf := _ground_surf(peak_y)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 3, peak_y, -7, biome, false, true, _rng, x_cur, x_cur + 2)
			_spawn_block(chunk, Vector3(float(x_cur) + 1.5, peak_surf + 3.4, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
			x_cur += 4
			TerrainVisual3D.spawn_waterfall(chunk, float(x_cur) + 1.5, float(end_y), biome)
			_spawn_coin_arc(chunk, float(x_cur) - 0.3, peak_surf + 1.4, 4)
			_chunk_pu_pos = Vector3(float(x_cur) + 1.5, peak_surf + 2.6, 0.0)
			x_cur += 4 # 4-unit chasm
			var end_surf := _ground_surf(end_y)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 5, end_y, -7, biome, true, false, _rng)
			_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 3.0, end_surf + 0.70, 0.0), threat_tier)
			x_cur += 6
			_current_top_y = end_y
			return x_cur - sx

		4: # Anti-Grav Twin Skyway over Sunken Basin
			var x_cur := sx
			var basin_y := dip_y
			var bsurf := _ground_surf(basin_y)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 3, base_y, -7, biome, false, false, _rng, x_cur + 1, x_cur + 3)
			var jp := StageElements3D.JumpPad3D.new()
			jp.biome = biome
			jp.position = Vector3(float(x_cur) + 2.5, surf0 + 0.15, 0.0)
			chunk.add_child(jp)
			x_cur += 4
			if base_y > basin_y:
				x_cur += _build_sloped_step(chunk, x_cur, base_y, basin_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 10, basin_y, -7, biome, false, false, _rng)
			TerrainVisual3D.build_mech_platform(chunk, x_cur, x_cur + 4, bsurf + 4.4, biome)
			TerrainVisual3D.build_mech_platform(chunk, x_cur + 6, x_cur + 10, bsurf + 6.0, biome)
			_spawn_coin_arc(chunk, float(x_cur) + 0.5, bsurf + 5.6, 4)
			_spawn_coin_arc(chunk, float(x_cur) + 6.5, bsurf + 7.2, 4)
			_spawn_block(chunk, Vector3(float(x_cur) + 8.0, bsurf + 9.2, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, biome)
			if biome == TerrainVisual3D.TerrainBiome.OVERGROWN_RUINS:
				TerrainVisual3D.spawn_hanging_vines(chunk, float(x_cur) + 1.5, bsurf + 3.6, biome)
				TerrainVisual3D.spawn_hanging_vines(chunk, float(x_cur) + 8.5, bsurf + 5.2, biome)
			_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 3.5, bsurf + 0.70, 0.0), threat_tier)
			_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 8.5, bsurf + 0.70, 0.0), threat_tier)
			if threat_tier >= 4:
				_spawn_sniper(chunk, Vector3(float(x_cur) + 8.5, bsurf + 7.2, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(x_cur) + 2.5, bsurf + 5.8, 0.0)
			x_cur += 11
			var out_y := base_y if base_y == basin_y else clampi(basin_y + _rng.randi_range(0, 1), -3, 1)
			x_cur += _build_sloped_step(chunk, x_cur, basin_y, out_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, out_y, -7, biome, false, false, _rng)
			x_cur += 3
			_current_top_y = out_y
			return x_cur - sx

		5: # Diagonal Lift Canyon Crossing
			var out_y := clampi(base_y + (1 if base_y < 1 else -2), -3, 1)
			var surf1 := _ground_surf(out_y)
			TerrainVisual3D.build_ground_span(chunk, sx, sx + 4, base_y, -7, biome, false, true, _rng)
			TerrainVisual3D.build_ground_span(chunk, sx + 16, sx + 21, out_y, -7, biome, true, false, _rng)
			var mid_h := 0.5 * (surf0 + surf1) + 0.5
			var lift_dy := clampf((surf1 - surf0) * 0.55, -1.6, 1.6)
			var mp := StageElements3D.MovingPlatform3D.new()
			mp.setup(Vector3(float(sx) + 10.2, mid_h, 0.0), 4.4, Vector3(2.8, lift_dy, 0.0), 1.5 * plat_spd_mult, 0.0, biome)
			chunk.add_child(mp)
			TerrainVisual3D.spawn_waterfall(chunk, float(sx) + 10.5, float(mini(base_y, out_y)), biome)
			_spawn_coin_arc(chunk, float(sx) + 8.2, maxf(surf0, surf1) + 2.4, 5)
			if phase >= 2:
				_spawn_flyer(chunk, Vector3(float(sx) + 11.0, maxf(surf0, surf1) + 4.6, 0.0), threat_tier)
			_spawn_phase_enemy(chunk, Vector3(float(sx) + 18.5, surf1 + 0.70, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(sx) + 10.2, maxf(surf0, surf1) + 4.0, 0.0)
			_current_top_y = out_y
			return 22

		6: # Dual-Level Laser Bypass Corridor
			var x_cur := sx
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng, x_cur + 1, x_cur + 2)
			var jp := StageElements3D.JumpPad3D.new()
			jp.biome = biome
			jp.position = Vector3(float(x_cur) + 1.8, surf0 + 0.15, 0.0)
			chunk.add_child(jp)
			x_cur += 3
			if base_y > dip_y:
				x_cur += _build_sloped_step(chunk, x_cur, base_y, dip_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 11, dip_y, -7, biome, false, false, _rng)
			TerrainVisual3D.build_mech_platform(chunk, x_cur + 1, x_cur + 9, dip_surf + 4.3, biome)
			_spawn_coin_arc(chunk, float(x_cur) + 3.0, dip_surf + 5.6, 5)
			_spawn_block(chunk, Vector3(float(x_cur) + 5.0, dip_surf + 7.4, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
			_spawn_block(chunk, Vector3(float(x_cur) + 6.0, dip_surf + 7.4, 0.0), InteractiveBlock3D.BlockKind.BRICK, biome)
			var l1 := StageElements3D.LaserGate3D.new()
			l1.setup(Vector3(float(x_cur) + 2.5, dip_surf + 1.6, 0.0), 3.2, 0.0)
			l1.on_duration = lg_on; l1.off_duration = lg_off; l1.warning_window = lg_warn
			chunk.add_child(l1)
			var l2 := StageElements3D.LaserGate3D.new()
			l2.setup(Vector3(float(x_cur) + 8.5, dip_surf + 1.6, 0.0), 3.2, 1.7)
			l2.on_duration = lg_on; l2.off_duration = lg_off; l2.warning_window = lg_warn
			chunk.add_child(l2)
			_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 5.5, dip_surf + 0.70, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(x_cur) + 5.5, dip_surf + 5.8, 0.0)
			x_cur += 12
			if base_y > dip_y:
				x_cur += _build_sloped_step(chunk, x_cur, dip_y, base_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
			x_cur += 3
			_current_top_y = base_y
			return x_cur - sx

		7: # Sloped Boost Ramp & Aerial Canyon Launch
			var launch_y := clampi(base_y + 1, -3, 1)
			var end_y := maxi(-3, launch_y - 2)
			var lsurf := _ground_surf(launch_y)
			var esurf := _ground_surf(end_y)
			var x_cur := sx
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 1, base_y, -7, biome, false, false, _rng)
			x_cur += 2
			x_cur += _build_sloped_step(chunk, x_cur, base_y, launch_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 4, launch_y, -7, biome, false, true, _rng, x_cur + 1, x_cur + 4)
			var bs := StageElements3D.BoostStrip3D.new()
			bs.setup(Vector3(float(x_cur) + 2.8, lsurf + 0.06, 0.0), 3.0, biome)
			chunk.add_child(bs)
			x_cur += 5
			var br := NewStageMechanics.BoostRing3D.new()
			br.position = Vector3(float(x_cur) + 2.2, lsurf + 2.4, 0.0)
			br.game_manager = game_manager
			chunk.add_child(br)
			TerrainVisual3D.spawn_waterfall(chunk, float(x_cur) + 2.5, float(end_y), biome)
			_spawn_coin_arc(chunk, float(x_cur) + 0.4, lsurf + 2.2, 5)
			_chunk_pu_pos = Vector3(float(x_cur) + 2.2, lsurf + 4.1, 0.0)
			x_cur += 5
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 6, end_y, -7, biome, true, false, _rng, x_cur + 1, x_cur + 3)
			_spawn_block(chunk, Vector3(float(x_cur) + 2.0, esurf + 3.5, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, biome)
			_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 4.5, esurf + 0.70, 0.0), threat_tier)
			x_cur += 7
			_current_top_y = end_y
			return x_cur - sx

		8: # Sunken Turret Bunker & Rooftop Deck
			var x_cur := sx
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
			x_cur += 3
			if base_y > dip_y:
				x_cur += _build_sloped_step(chunk, x_cur, base_y, dip_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 10, dip_y, -7, biome, false, false, _rng, x_cur + 1, x_cur + 9)
			TerrainVisual3D.build_mech_platform(chunk, x_cur + 2, x_cur + 7, dip_surf + 3.8, biome)
			_spawn_block(chunk, Vector3(float(x_cur) + 4.0, dip_surf + 7.0, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
			_spawn_block(chunk, Vector3(float(x_cur) + 5.0, dip_surf + 7.0, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
			_spawn_barrel(chunk, Vector3(float(x_cur) + 2.2, dip_surf + 0.52, 0.0))
			_spawn_turret(chunk, Vector3(float(x_cur) + 6.8, dip_surf + 0.55, 0.0), threat_tier)
			if threat_tier >= 4:
				_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 9.2, dip_surf + 0.70, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(x_cur) + 4.5, dip_surf + 5.2, 0.0)
			x_cur += 11
			if base_y > dip_y:
				x_cur += _build_sloped_step(chunk, x_cur, dip_y, base_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
			x_cur += 3
			_current_top_y = base_y
			return x_cur - sx

		9: # Triple-Elevation Skyrail Canyon
			var out_y := clampi(base_y + (1 if base_y < 1 else -1), -3, 1)
			var surf1 := _ground_surf(out_y)
			TerrainVisual3D.build_ground_span(chunk, sx, sx + 4, base_y, -7, biome, false, true, _rng)
			TerrainVisual3D.build_ground_span(chunk, sx + 20, sx + 25, out_y, -7, biome, true, false, _rng)
			var mv := StageElements3D.MovingPlatform3D.new()
			mv.setup(Vector3(float(sx) + 7.6, surf0 + 1.1, 0.0), 4.2, Vector3(0.0, 2.0, 0.0), 1.7 * plat_spd_mult, 0.0, biome)
			chunk.add_child(mv)
			var mh := StageElements3D.MovingPlatform3D.new()
			mh.setup(Vector3(float(sx) + 13.8, surf0 + 2.6, 0.0), 4.2, Vector3(2.2, 0.6, 0.0), 1.6 * plat_spd_mult, 1.0, biome)
			chunk.add_child(mh)
			TerrainVisual3D.build_mech_platform(chunk, sx + 16, sx + 18, maxf(surf0 + 3.4, surf1 + 2.2), biome)
			if threat_tier >= 5:
				_spawn_stalker(chunk, Vector3(float(sx) + 13.0, surf0 + 5.6, 0.0), threat_tier)
			_spawn_coin_arc(chunk, float(sx) + 12.2, surf0 + 4.4, 4)
			_spawn_block(chunk, Vector3(float(sx) + 22.0, surf1 + 3.5, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, biome)
			_chunk_pu_pos = Vector3(float(sx) + 17.0, maxf(surf0 + 4.8, surf1 + 3.6), 0.0)
			_current_top_y = out_y
			return 26

		10: # Sunken Combat Bowl + High Balcony
			var x_cur := sx
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 3, base_y, -7, biome, false, false, _rng, x_cur + 1, x_cur + 3)
			var jp := StageElements3D.JumpPad3D.new()
			jp.biome = biome
			jp.position = Vector3(float(x_cur) + 2.4, surf0 + 0.15, 0.0)
			chunk.add_child(jp)
			x_cur += 4
			if base_y > dip_y:
				x_cur += _build_sloped_step(chunk, x_cur, base_y, dip_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 9, dip_y, -7, biome, false, false, _rng, x_cur + 2, x_cur + 8)
			TerrainVisual3D.build_mech_platform(chunk, x_cur + 1, x_cur + 7, dip_surf + 4.5, biome)
			_spawn_block(chunk, Vector3(float(x_cur) + 3.5, dip_surf + 7.6, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
			_spawn_block(chunk, Vector3(float(x_cur) + 4.5, dip_surf + 7.6, 0.0), InteractiveBlock3D.BlockKind.BRICK, biome)
			_spawn_heavy_mech(chunk, Vector3(float(x_cur) + 5.2, dip_surf + 0.90, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(x_cur) + 4.0, dip_surf + 6.0, 0.0)
			x_cur += 10
			if base_y > dip_y:
				x_cur += _build_sloped_step(chunk, x_cur, dip_y, base_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
			x_cur += 3
			_current_top_y = base_y
			return x_cur - sx

		11: # Cascading Tier Climb & Upper Cliff
			var mid_y := clampi(base_y + 1, -3, 1)
			var out_y := clampi(base_y + 2, -2, 1)
			if base_y >= 1:
				mid_y = 0
				out_y = -1
			var x_cur := sx
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 3, base_y, -7, biome, false, false, _rng)
			x_cur += 4
			x_cur += _build_sloped_step(chunk, x_cur, base_y, mid_y, biome)
			var mid_surf := _ground_surf(mid_y)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 8, mid_y, -7, biome, false, false, _rng, x_cur + 1, x_cur + 6)
			TerrainVisual3D.build_mech_platform(chunk, x_cur + 1, x_cur + 5, mid_surf + 3.2, biome)
			_spawn_spiny(chunk, Vector3(float(x_cur) + 3.0, mid_surf + 4.4, 0.0), threat_tier)
			TerrainVisual3D.build_mech_platform(chunk, x_cur + 5, x_cur + 9, mid_surf + 5.2, biome)
			_spawn_coin_arc(chunk, float(x_cur) + 5.5, mid_surf + 6.5, 4)
			_chunk_pu_pos = Vector3(float(x_cur) + 7.0, mid_surf + 6.6, 0.0)
			_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 7.0, mid_surf + 0.70, 0.0), threat_tier)
			x_cur += 9
			x_cur += _build_sloped_step(chunk, x_cur, mid_y, out_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 3, out_y, -7, biome, false, false, _rng)
			x_cur += 4
			_current_top_y = out_y
			return x_cur - sx

		12: # Staggered Canyon Pillars (Roller-Coaster Step Up -> Dive Down)
			var peak_y := mini(1, base_y + 2)
			var end_y := maxi(-3, peak_y - 2)
			var psurf := _ground_surf(peak_y)
			var esurf := _ground_surf(end_y)
			TerrainVisual3D.build_ground_span(chunk, sx, sx + 4, base_y, -7, biome, false, true, _rng, sx + 2, sx + 4)
			var jp := StageElements3D.JumpPad3D.new()
			jp.biome = biome
			jp.position = Vector3(float(sx) + 3.6, surf0 + 0.15, 0.0)
			chunk.add_child(jp)
			TerrainVisual3D.spawn_waterfall(chunk, float(sx) + 6.0, float(mini(base_y, peak_y)), biome)
			TerrainVisual3D.build_ground_span(chunk, sx + 8, sx + 12, peak_y, -7, biome, true, true, _rng)
			_spawn_block(chunk, Vector3(float(sx) + 10.0, psurf + 3.4, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
			_spawn_coin_arc(chunk, float(sx) + 13.0, psurf + 2.0, 4)
			TerrainVisual3D.spawn_waterfall(chunk, float(sx) + 14.5, float(mini(peak_y, end_y)), biome)
			_spawn_flyer(chunk, Vector3(float(sx) + 14.5, psurf + 3.5, 0.0), threat_tier)
			TerrainVisual3D.build_ground_span(chunk, sx + 16, sx + 20, end_y, -7, biome, true, false, _rng)
			_spawn_phase_enemy(chunk, Vector3(float(sx) + 18.2, esurf + 0.70, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(sx) + 10.0, psurf + 4.9, 0.0)
			_current_top_y = end_y
			return 21

		13: # Split-Level Orbital Gauntlet
			var x_cur := sx
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 3, base_y, -7, biome, false, false, _rng, x_cur + 1, x_cur + 3)
			var jp := StageElements3D.JumpPad3D.new()
			jp.biome = biome
			jp.position = Vector3(float(x_cur) + 2.4, surf0 + 0.15, 0.0)
			chunk.add_child(jp)
			x_cur += 4
			if base_y > dip_y:
				x_cur += _build_sloped_step(chunk, x_cur, base_y, dip_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 12, dip_y, -7, biome, false, false, _rng, x_cur + 2, x_cur + 5)
			TerrainVisual3D.build_mech_platform(chunk, x_cur + 1, x_cur + 11, dip_surf + 4.4, biome)
			_spawn_block(chunk, Vector3(float(x_cur) + 6.0, dip_surf + 7.5, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, biome)
			var lg := StageElements3D.LaserGate3D.new()
			lg.setup(Vector3(float(x_cur) + 4.5, dip_surf + 1.5, 0.0), 3.0, 0.5)
			lg.on_duration = lg_on; lg.off_duration = lg_off; lg.warning_window = lg_warn
			chunk.add_child(lg)
			_spawn_turret(chunk, Vector3(float(x_cur) + 9.5, dip_surf + 0.55, 0.0), threat_tier)
			if threat_tier >= 4:
				_spawn_sniper(chunk, Vector3(float(x_cur) + 8.5, dip_surf + 5.6, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(x_cur) + 9.5, dip_surf + 5.9, 0.0)
			x_cur += 13
			if base_y > dip_y:
				x_cur += _build_sloped_step(chunk, x_cur, dip_y, base_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
			x_cur += 3
			_current_top_y = base_y
			return x_cur - sx

		14: # Aero-Ring Sky Canyon with Mid-Air Perch
			var out_y := clampi(base_y + (1 if base_y < 1 else -1), -3, 1)
			var surf1 := _ground_surf(out_y)
			TerrainVisual3D.build_ground_span(chunk, sx, sx + 4, base_y, -7, biome, false, true, _rng, sx + 2, sx + 4)
			TerrainVisual3D.build_ground_span(chunk, sx + 17, sx + 22, out_y, -7, biome, true, false, _rng)
			var jp := StageElements3D.JumpPad3D.new()
			jp.biome = biome
			jp.position = Vector3(float(sx) + 3.4, surf0 + 0.15, 0.0)
			chunk.add_child(jp)
			var sky_h := maxf(surf0, surf1) + 3.2
			var br1 := NewStageMechanics.BoostRing3D.new()
			br1.position = Vector3(float(sx) + 7.2, sky_h, 0.0)
			br1.game_manager = game_manager
			chunk.add_child(br1)
			TerrainVisual3D.build_mech_platform(chunk, sx + 9, sx + 12, sky_h + 0.8, biome)
			var br2 := NewStageMechanics.BoostRing3D.new()
			br2.position = Vector3(float(sx) + 14.4, sky_h + 1.8, 0.0)
			br2.game_manager = game_manager
			chunk.add_child(br2)
			TerrainVisual3D.spawn_waterfall(chunk, float(sx) + 10.5, float(mini(base_y, out_y)), biome)
			if phase >= 2:
				_spawn_bomber(chunk, Vector3(float(sx) + 11.0, sky_h + 4.0, 0.0), threat_tier)
			_spawn_block(chunk, Vector3(float(sx) + 19.0, surf1 + 3.5, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, biome)
			_spawn_phase_enemy(chunk, Vector3(float(sx) + 20.5, surf1 + 0.70, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(sx) + 10.5, sky_h + 2.2, 0.0)
			_current_top_y = out_y
			return 23

		15: # Stepping Holo-Stairs over Waterfall Gorge
			var out_y := clampi(base_y + (1 if base_y < 1 else -1), -3, 1)
			var surf1 := _ground_surf(out_y)
			TerrainVisual3D.build_ground_span(chunk, sx, sx + 3, base_y, -7, biome, false, true, _rng)
			TerrainVisual3D.build_ground_span(chunk, sx + 17, sx + 21, out_y, -7, biome, true, false, _rng)
			TerrainVisual3D.spawn_waterfall(chunk, float(sx) + 10.0, float(mini(base_y, out_y)), biome)
			for step_idx in 3:
				var hx := float(sx) + 6.0 + float(step_idx) * 3.5
				var hy := surf0 + 0.7 + float(step_idx) * 1.15
				var fb := NewStageMechanics.FragileHoloBridge3D.new()
				fb.setup(Vector3(hx, hy, 0.0), 3.0, biome)
				fb.shake_duration = holo_shake
				chunk.add_child(fb)
			var br := NewStageMechanics.BoostRing3D.new()
			br.position = Vector3(float(sx) + 15.2, maxf(surf0 + 3.8, surf1 + 2.4), 0.0)
			br.game_manager = game_manager
			chunk.add_child(br)
			if phase >= 2:
				_spawn_bomber(chunk, Vector3(float(sx) + 11.0, surf0 + 5.8, 0.0), threat_tier)
			if threat_tier >= 5:
				_spawn_vanguard(chunk, Vector3(float(sx) + 19.0, surf1 + 0.90, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(sx) + 9.5, surf0 + 3.4, 0.0)
			_current_top_y = out_y
			return 22

		16: # Sunken Blast Quarry with Overhead TNT Bridge
			var x_cur := sx
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
			x_cur += 3
			if base_y > dip_y:
				x_cur += _build_sloped_step(chunk, x_cur, base_y, dip_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 11, dip_y, -7, biome, false, false, _rng, x_cur + 2, x_cur + 9)
			TerrainVisual3D.build_mech_platform(chunk, x_cur + 2, x_cur + 8, dip_surf + 4.1, biome)
			_spawn_barrel(chunk, Vector3(float(x_cur) + 2.5, dip_surf + 0.52, 0.0))
			_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 5.5, dip_surf + 0.70, 0.0), threat_tier)
			_spawn_barrel(chunk, Vector3(float(x_cur) + 8.5, dip_surf + 0.52, 0.0))
			_spawn_barrel(chunk, Vector3(float(x_cur) + 5.0, dip_surf + 5.12, 0.0))
			_spawn_heavy_mech(chunk, Vector3(float(x_cur) + 10.2, dip_surf + 0.90, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(x_cur) + 5.5, dip_surf + 6.4, 0.0)
			x_cur += 12
			if base_y > dip_y:
				x_cur += _build_sloped_step(chunk, x_cur, dip_y, base_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
			x_cur += 3
			_current_top_y = base_y
			return x_cur - sx

		17: # Alpine Ridge Summit & Sky Canopy
			var mid_y := clampi(base_y + 1, -3, 1)
			var peak_y := clampi(base_y + 2, -2, 1)
			var out_y := maxi(-3, peak_y - 1)
			if base_y >= 1:
				mid_y = 0
				peak_y = -1
				out_y = -2
			var peak_surf := _ground_surf(peak_y)
			var esurf := _ground_surf(out_y)
			var x_cur := sx
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
			x_cur += 3
			x_cur += _build_sloped_step(chunk, x_cur, base_y, mid_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur, mid_y, -7, biome, false, false)
			x_cur += 1
			x_cur += _build_sloped_step(chunk, x_cur, mid_y, peak_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 7, peak_y, -7, biome, false, false, _rng)
			TerrainVisual3D.build_mech_platform(chunk, x_cur + 1, x_cur + 5, peak_surf + 4.0, biome)
			_spawn_barrel(chunk, Vector3(float(x_cur) + 2.5, peak_surf + 0.52, 0.0))
			_spawn_block(chunk, Vector3(float(x_cur) + 4.0, peak_surf + 7.2, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, biome)
			_spawn_coin_arc(chunk, float(x_cur) + 1.5, peak_surf + 5.2, 4)
			if phase >= 2:
				_spawn_bomber(chunk, Vector3(float(x_cur) + 4.5, peak_surf + 8.0, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(x_cur) + 3.0, peak_surf + 5.5, 0.0)
			x_cur += 8
			x_cur += _build_sloped_step(chunk, x_cur, peak_y, out_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 3, out_y, -7, biome, false, false, _rng)
			_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 2.0, esurf + 0.70, 0.0), threat_tier)
			x_cur += 4
			_current_top_y = out_y
			return x_cur - sx

		18: # Double-Crest Alpine Waves
			var crest1 := mini(1, base_y + 1)
			if base_y >= 1:
				crest1 = 1
			var valley := maxi(-3, crest1 - 2)
			var out_y := clampi(valley + 1, -3, 1)
			var c1_surf := _ground_surf(crest1)
			var val_surf := _ground_surf(valley)
			var esurf := _ground_surf(out_y)
			var x_cur := sx
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 1, base_y, -7, biome, false, false, _rng)
			x_cur += 2
			x_cur += _build_sloped_step(chunk, x_cur, base_y, crest1, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 3, crest1, -7, biome, false, false, _rng, x_cur + 1, x_cur + 2)
			var jp := StageElements3D.JumpPad3D.new()
			jp.biome = biome
			jp.position = Vector3(float(x_cur) + 1.5, c1_surf + 0.15, 0.0)
			chunk.add_child(jp)
			_spawn_coin_arc(chunk, float(x_cur) + 3.0, c1_surf + 3.0, 5)
			x_cur += 4
			x_cur += _build_sloped_step(chunk, x_cur, crest1, valley, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 4, valley, -7, biome, false, false, _rng)
			_spawn_barrel(chunk, Vector3(float(x_cur) + 1.5, val_surf + 0.52, 0.0))
			_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 3.2, val_surf + 0.70, 0.0), threat_tier)
			_chunk_pu_pos = Vector3(float(x_cur) + 2.0, c1_surf + 4.2, 0.0)
			x_cur += 5
			x_cur += _build_sloped_step(chunk, x_cur, valley, out_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 3, out_y, -7, biome, false, false, _rng)
			_spawn_block(chunk, Vector3(float(x_cur) + 1.5, esurf + 3.5, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
			x_cur += 4
			_current_top_y = out_y
			return x_cur - sx

		_: # 19: Waterfall Cliff Plunge & High Sky-Bridge
			var high_y := mini(1, base_y + (1 if base_y <= -2 else 0))
			var low_y := maxi(-3, high_y - 2)
			var hsurf := _ground_surf(high_y)
			var lsurf := _ground_surf(low_y)
			var x_cur := sx
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, base_y, -7, biome, false, false, _rng)
			x_cur += 3
			x_cur += _build_sloped_step(chunk, x_cur, base_y, high_y, biome)
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 2, high_y, -7, biome, false, true, _rng)
			x_cur += 3
			TerrainVisual3D.spawn_waterfall(chunk, float(x_cur) + 3.5, float(low_y), biome)
			TerrainVisual3D.build_mech_platform(chunk, x_cur + 1, x_cur + 5, hsurf + 1.4, biome)
			var br := NewStageMechanics.BoostRing3D.new()
			br.position = Vector3(float(x_cur) + 6.5, hsurf + 3.2, 0.0)
			br.game_manager = game_manager
			chunk.add_child(br)
			_spawn_coin_arc(chunk, float(x_cur) + 1.5, hsurf + 2.6, 5)
			_chunk_pu_pos = Vector3(float(x_cur) + 3.0, hsurf + 2.8, 0.0)
			x_cur += 8
			TerrainVisual3D.build_ground_span(chunk, x_cur, x_cur + 6, low_y, -7, biome, true, false, _rng)
			_spawn_block(chunk, Vector3(float(x_cur) + 2.5, lsurf + 3.5, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, biome)
			_spawn_phase_enemy(chunk, Vector3(float(x_cur) + 4.5, lsurf + 0.70, 0.0), threat_tier)
			if phase >= 2:
				_spawn_flyer(chunk, Vector3(float(x_cur) + 1.0, lsurf + 4.2, 0.0), threat_tier)
			x_cur += 7
			_current_top_y = low_y
			return x_cur - sx

func _spawn_boss_arena(boss_sector: int, vault_sector_override: int = -1, loop_idx: int = 1) -> void:
	_ensure_entry_height(-2)
	var sx := _next_x
	var v_sec := vault_sector_override if vault_sector_override > 0 else boss_sector
	var biome := _get_spawn_biome_for_x(sx)

	var arena_len := 62 if boss_sector >= 3 else (58 if boss_sector == 2 else 56)
	var exit_buf := 8 if _coop_mission else 12
	var total_len := arena_len + exit_buf

	var chunk := Node3D.new()
	chunk.name = "Chunk_BossArena_S%d" % boss_sector
	add_child(chunk)
	_chunk_index += 1

	TerrainVisual3D.build_ground_span(chunk, sx, sx + total_len - 1, -2, -7, biome, false, false, _rng, sx + 2, sx + total_len - 2)
	_spawn_block(chunk, Vector3(float(sx) + 2.0, 2.0, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
	_spawn_block(chunk, Vector3(float(sx) + 3.0, 2.0, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, biome)
	var ammo := AmmoPickup3D.new()
	ammo.setup(Vector3(float(sx) + 4.5, -0.8, 0.0), 10, true)
	ammo.player_provider = player_provider
	chunk.add_child(ammo)
	_spawn_timed_powerup_in_chunk(chunk, Vector3(float(sx) + 2.5, 3.5, 0.0))

	var a_min := float(sx) + 6.0
	var a_max := float(sx) + float(arena_len - 6)
	var trig_x := float(sx) + 10.5
	var vault_x := float(sx) + float(arena_len - 2)

	_add_open_arena_mobility(chunk, a_min, a_max, biome, boss_sector >= 2)

	var boss: Node = null
	match boss_sector:
		1: boss = LaserMechaBoss.new()
		2: boss = SkyLancerBoss.new()
		3: boss = CrimsonWyrmBoss.new()
		4: boss = VoidHarvesterBoss.new()
		6: boss = JunkColossusBoss.new()
		_: boss = VoidHarvesterBoss.new()
	boss.init_arena(a_min, a_max, -1.5, trig_x, true)
	if loop_idx > 1 and boss.has_method("set_loop_difficulty"):
		boss.call("set_loop_difficulty", loop_idx)
	boss.game_manager = game_manager
	boss.camera = camera
	boss.player_provider = player_provider
	boss.all_players_provider = all_players_provider
	boss.on_fusion_charge = on_fusion_charge
	boss.narrative_hud = narrative_hud
	boss.on_spawn_powerup = on_spawn_powerup
	boss.on_spawn_timed_powerup = on_spawn_timed_powerup
	boss.on_spawn_orb = on_spawn_orb
	chunk.add_child(boss)
	active_boss = boss

	var vault := NewStageMechanics.SectorVaultGate3D.new()
	vault.setup(Vector3(vault_x, -1.5, 0.0), v_sec, false)
	vault.game_manager = game_manager
	vault.on_fusion_charge = on_fusion_charge
	if _boss_rush_mode:
		vault.vault_triggered.connect(func(_b): _on_boss_rush_vault_entered())
	elif _coop_mission and on_vault_completed.is_valid():
		vault.vault_triggered.connect(func(_b): on_vault_completed.call())
	chunk.add_child(vault)
	if _theme_wave_active:
		_enqueue_chunk_theme_items(chunk, float(sx))

	_next_x = sx + total_len
	var ce := ChunkEntry.new()
	ce.node = chunk
	ce.end_x = float(_next_x)
	_chunks.append(ce)

func _spawn_mega_warden_arena(vault_sector: int) -> void:
	_ensure_entry_height(-2)
	var sx := _next_x
	var biome := _get_spawn_biome_for_x(sx)
	var arena_len := 58
	var exit_buf := 8 if _coop_mission else 12
	var total_len := arena_len + exit_buf
	var chunk := Node3D.new()
	chunk.name = "Chunk_MegaWarden_%d" % vault_sector
	add_child(chunk)
	_chunk_index += 1
	TerrainVisual3D.build_ground_span(chunk, sx, sx + total_len - 1, -2, -7, biome, false, false, _rng, sx + 2, sx + total_len - 2)
	_spawn_block(chunk, Vector3(float(sx) + 2.0, 2.0, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome)
	_spawn_block(chunk, Vector3(float(sx) + 3.0, 2.0, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, biome)
	var ammo := AmmoPickup3D.new()
	ammo.setup(Vector3(float(sx) + 4.5, -0.8, 0.0), 12, true)
	ammo.player_provider = player_provider
	chunk.add_child(ammo)
	_spawn_timed_powerup_in_chunk(chunk, Vector3(float(sx) + 2.5, 3.5, 0.0))

	var a_min := float(sx) + 6.0
	var a_max := float(sx) + float(arena_len - 6)
	var trig_x := float(sx) + 10.5
	var vault_x := float(sx) + float(arena_len - 2)
	_add_open_arena_mobility(chunk, a_min, a_max, biome, true)

	var warden := MegaWardenBoss.new()
	warden.init_arena(a_min, a_max, -1.5, trig_x, vault_sector, true)
	warden.game_manager = game_manager
	warden.camera = camera
	warden.player_provider = player_provider
	warden.all_players_provider = all_players_provider
	warden.narrative_hud = narrative_hud
	warden.on_fusion_charge = on_fusion_charge
	warden.on_spawn_orb = on_spawn_orb
	warden.on_spawn_powerup = on_spawn_powerup
	warden.on_spawn_timed_powerup = on_spawn_timed_powerup
	chunk.add_child(warden)
	active_boss = warden

	var vault := NewStageMechanics.SectorVaultGate3D.new()
	vault.setup(Vector3(vault_x, -1.5, 0.0), vault_sector, false)
	vault.game_manager = game_manager
	vault.on_fusion_charge = on_fusion_charge
	if _boss_rush_mode:
		vault.vault_triggered.connect(func(_b): _on_boss_rush_vault_entered())
	elif _coop_mission and on_vault_completed.is_valid():
		vault.vault_triggered.connect(func(_b): on_vault_completed.call())
	chunk.add_child(vault)
	if _theme_wave_active:
		_enqueue_chunk_theme_items(chunk, float(sx))

	_next_x = sx + total_len
	var ce := ChunkEntry.new()
	ce.node = chunk
	ce.end_x = float(_next_x)
	_chunks.append(ce)

func _add_open_arena_mobility(chunk: Node3D, a_min: float, a_max: float, biome: int, add_aerial_rings: bool) -> void:
	for px in [a_min + 4.5, a_max - 4.5]:
		var jp := StageElements3D.JumpPad3D.new()
		jp.biome = biome
		jp.position = Vector3(float(px), -1.35, 0.0)
		chunk.add_child(jp)
	if add_aerial_rings:
		for rx in [a_min + 13.5, a_max - 13.5]:
			var br := NewStageMechanics.BoostRing3D.new()
			br.position = Vector3(float(rx), 3.8, 0.0)
			br.game_manager = game_manager
			chunk.add_child(br)

# --- Helpers ---

func _spawn_block(parent: Node3D, pos: Vector3, kind: InteractiveBlock3D.BlockKind, biome: int) -> void:
	var b := InteractiveBlock3D.new()
	b.setup(pos, kind, biome)
	b.game_manager = game_manager
	b.on_fusion_charge = on_fusion_charge
	b.on_spawn_powerup = on_spawn_powerup
	b.on_spawn_timed_powerup = on_spawn_timed_powerup
	parent.add_child(b)

func _spawn_timed_powerup_in_chunk(parent: Node3D, pos: Vector3, kind_override: int = -1) -> void:
	var k := kind_override if kind_override >= 0 else PowerupTypes.pick_weighted_kind(_rng, _last_powerup_kind)
	_last_powerup_kind = k
	var pu := PowerupPickup3D.new()
	pu.setup(pos, k, true, false)
	pu.game_manager = game_manager
	pu.on_fusion_charge = on_fusion_charge
	pu.player_provider = player_provider
	parent.add_child(pu)

func _spawn_coin(parent: Node3D, pos: Vector3) -> void:
	var c := PickupsAndGoal.CoinPickup3D.new()
	c.position = pos
	c.game_manager = game_manager
	c.on_fusion_charge = on_fusion_charge
	c.player_provider = player_provider
	parent.add_child(c)

func _spawn_coin_arc(parent: Node3D, start_x: float, base_y: float, count: int) -> void:
	for i in count:
		var u := float(i) / maxf(1.0, float(count - 1))
		var arc := sin(u * PI) * 1.15
		_spawn_coin(parent, Vector3(start_x + float(i) * 0.95, base_y + arc, 0.0))

func _spawn_barrel(parent: Node3D, pos: Vector3) -> void:
	var b := NewStageMechanics.ExplosiveBarrel3D.new()
	b.position = pos
	b.game_manager = game_manager
	b.on_fusion_charge = on_fusion_charge
	parent.add_child(b)

func _wire_enemy(e: Node, parent: Node3D, add_orb_cb: bool = false) -> void:
	e.game_manager = game_manager
	e.on_fusion_charge = on_fusion_charge
	e.player_provider = player_provider
	if _enemy_speed_mult != 1.0 and "walk_speed" in e:
		e.set("walk_speed", float(e.get("walk_speed")) * _enemy_speed_mult)
	if add_orb_cb:
		e.set("on_spawn_orb", on_spawn_orb)
	parent.add_child(e)

func _spawn_phase_enemy(parent: Node3D, pos: Vector3, threat_tier: int) -> void:
	var roll := _rng.randf()
	if threat_tier >= 4 and roll < (0.34 if threat_tier >= 6 else (0.24 if threat_tier >= 5 else 0.14)):
		_spawn_vanguard(parent, pos + Vector3(0.0, 0.25, 0.0), threat_tier)
		return
	var e: EnemyBase
	if threat_tier >= 3 and roll < 0.30:
		e = StandardEnemies.SpinyEnemy.new()
		e.setup(pos, threat_tier)
	elif threat_tier >= 2 and roll < (0.56 if threat_tier >= 5 else 0.48):
		e = StandardEnemies.HeavyMechEnemy.new()
		e.setup(pos, threat_tier)
	elif threat_tier >= 2 and roll < 0.82:
		e = StandardEnemies.KoopaEnemy.new()
		e.setup(pos, threat_tier)
	else:
		e = StandardEnemies.GoombaEnemy.new()
		e.setup(pos, threat_tier)
	_wire_enemy(e, parent)

	if CoopSessionConfig.is_coop and _rng.randf() < (0.45 if threat_tier >= 2 else 0.25):
		_spawn_flyer(parent, Vector3(pos.x + 0.8, 3.4, 0.0), threat_tier)

func _spawn_spiny(parent: Node3D, pos: Vector3, threat_tier: int = 1) -> void:
	var e := StandardEnemies.SpinyEnemy.new()
	e.setup(pos, threat_tier)
	_wire_enemy(e, parent)

func _spawn_flyer(parent: Node3D, pos: Vector3, threat_tier: int = 1) -> void:
	if threat_tier >= 4 and _rng.randf() < (0.55 if threat_tier >= 6 else (0.40 if threat_tier >= 5 else 0.22)):
		_spawn_stalker(parent, pos, threat_tier)
		return
	var e := StandardEnemies.FlyerEnemy.new()
	e.setup(pos, threat_tier)
	_wire_enemy(e, parent)

func _spawn_bomber(parent: Node3D, pos: Vector3, threat_tier: int = 1) -> void:
	if threat_tier >= 4 and _rng.randf() < (0.45 if threat_tier >= 6 else (0.32 if threat_tier >= 5 else 0.18)):
		_spawn_stalker(parent, pos, threat_tier)
		return
	var e := StandardEnemies.BomberDroneEnemy.new()
	e.setup(pos, threat_tier)
	_wire_enemy(e, parent)

func _spawn_turret(parent: Node3D, pos: Vector3, threat_tier: int = 1) -> void:
	if threat_tier >= 4 and _rng.randf() < (0.55 if threat_tier >= 6 else (0.42 if threat_tier >= 5 else 0.22)):
		_spawn_sniper(parent, pos + Vector3(0.0, 0.2, 0.0), threat_tier)
		return
	var e := StandardEnemies.TurretEnemy.new()
	e.setup(pos, threat_tier)
	_wire_enemy(e, parent, true)

func _spawn_heavy_mech(parent: Node3D, pos: Vector3, threat_tier: int = 1) -> void:
	if threat_tier >= 4 and _rng.randf() < (0.65 if threat_tier >= 6 else (0.48 if threat_tier >= 5 else 0.28)):
		_spawn_vanguard(parent, pos, threat_tier)
		return
	var e := StandardEnemies.HeavyMechEnemy.new()
	e.setup(pos, threat_tier)
	_wire_enemy(e, parent)

func _spawn_vanguard(parent: Node3D, pos: Vector3, threat_tier: int = 5) -> void:
	var e := EndgameElites.AegisVanguardEnemy.new()
	e.setup(pos, threat_tier)
	_wire_enemy(e, parent, true)

func _spawn_stalker(parent: Node3D, pos: Vector3, threat_tier: int = 5) -> void:
	var e := EndgameElites.PhantomStalkerEnemy.new()
	e.setup(pos, threat_tier)
	_wire_enemy(e, parent, true)

func _spawn_sniper(parent: Node3D, pos: Vector3, threat_tier: int = 5) -> void:
	var e := EndgameElites.PlasmaSniperEnemy.new()
	e.setup(pos, threat_tier)
	_wire_enemy(e, parent, true)
