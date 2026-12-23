class_name ParallaxDepthLayer3D
extends Node3D

## Independent 2.5D parallax depth plane in 3D space (analogous to Parallax2D).
## Computes exact camera-depth compensation so apparent horizontal screen scroll
## equals `scroll_scale.x` (0.00 = locked sky .. 1.00 = gameplay plane) and
## vertical camera jump/pitch motion remains cleanly restrained by `scroll_scale.y`.

@export var layer_index: int = 0
@export var scroll_scale: Vector2 = Vector2(0.18, 0.06)
@export var z_depth: float = -34.0
@export var repeat_size: float = 0.0
@export var autoscroll_speed: float = 0.0
@export var aerial_factor: float = 0.35
@export var base_horizon_y: float = -2.0
@export var mist_bot_y: float = -12.0
@export var mist_top_y: float = -1.5
@export var mist_strength: float = 0.65

var debug_enabled: bool = false
var _autoscroll_acc: float = 0.0
var _last_depth_ratio: float = 1.0
var _last_cam_local_x: float = 0.0
var _repeating_items: Array[Dictionary] = []
var _static_batches: Array[Dictionary] = []
var _hero_groups: Array[Dictionary] = [] # Supports smooth off-screen sector swaps per slot!
var _active_sector_id: int = 1
var _debug_seam_markers: Array[MeshInstance3D] = []
var _prev_cam_local_x: float = 0.0
var _has_prev_cam: bool = false

func register_repeating_node(node: Node3D, base_x: float, base_y: float = 0.0, base_z: float = 0.0) -> void:
	_repeating_items.append({
		"node": node,
		"base_x": base_x,
		"base_y": base_y,
		"base_z": base_z,
	})

static func _precompute_bases(scales: Array[Vector3], rot_y: PackedFloat32Array) -> Array[Basis]:
	var bases: Array[Basis] = []
	bases.resize(scales.size())
	for i in scales.size():
		bases[i] = Basis.from_euler(Vector3(0.0, rot_y[i], 0.0)).scaled(scales[i])
	return bases

func register_multimesh_batch(mmi: MultiMeshInstance3D, xs: PackedFloat32Array, ys: PackedFloat32Array, zs: PackedFloat32Array, scales: Array[Vector3], rot_y: PackedFloat32Array) -> void:
	_static_batches.append({
		"mmi": mmi,
		"base_xs": xs,
		"base_ys": ys,
		"base_zs": zs,
		"bases": _precompute_bases(scales, rot_y),
	})

func register_sector_hero_group(sector_mmis: Dictionary, xs: PackedFloat32Array, ys: PackedFloat32Array, zs: PackedFloat32Array, scales: Array[Vector3], rot_y: PackedFloat32Array) -> void:
	var slot_sectors := PackedInt32Array()
	slot_sectors.resize(xs.size())
	slot_sectors.fill(_active_sector_id)
	var prev_xs := PackedFloat32Array()
	prev_xs.resize(xs.size())
	for i in xs.size():
		prev_xs[i] = xs[i]
	var sector_counts: Dictionary = {}
	for sid_key in sector_mmis:
		sector_counts[int(sid_key)] = 0
	var wrapped_xs := PackedFloat32Array()
	wrapped_xs.resize(xs.size())
	var slot_owners := PackedInt32Array()
	slot_owners.resize(xs.size())
	_hero_groups.append({
		"mmis": sector_mmis, # int sector_id -> MultiMeshInstance3D
		"base_xs": xs,
		"base_ys": ys,
		"base_zs": zs,
		"bases": _precompute_bases(scales, rot_y),
		"slot_sectors": slot_sectors,
		"prev_wrapped_xs": prev_xs,
		"sector_counts": sector_counts,
		"wrapped_xs": wrapped_xs,
		"slot_owners": slot_owners,
	})

func set_active_sector(sector_id: int, immediate: bool = false) -> void:
	_active_sector_id = clampi(sector_id, 1, 5)
	if immediate:
		for g in _hero_groups:
			var ss: PackedInt32Array = g["slot_sectors"]
			ss.fill(_active_sector_id)

func tick_autoscroll(delta: float) -> void:
	if absf(autoscroll_speed) > 0.0001:
		_autoscroll_acc += autoscroll_speed * delta

func get_last_depth_ratio() -> float:
	return _last_depth_ratio

func get_cam_local_x() -> float:
	return _last_cam_local_x

const REF_HALF_HEIGHT := 6.5

func update_parallax(cam_pos: Vector3, focus_pt: Vector2, half_height: float, fov_deg: float, pitch_deg: float, origin_x: float = 4.0, rest_focus_y: float = 1.05) -> void:
	var half_fov := deg_to_rad(fov_deg * 0.5)
	var tan_half := maxf(0.05, tan(half_fov))
	var ref_d_play := REF_HALF_HEIGHT / tan_half
	var ref_d_layer := maxf(2.0, ref_d_play - z_depth)
	var ref_ratio := ref_d_layer / ref_d_play

	var d_layer := maxf(2.0, cam_pos.z - z_depth)
	var zoom_factor := maxf(0.5, half_height / REF_HALF_HEIGHT)
	var layer_scale := (d_layer / ref_d_layer) / zoom_factor
	scale = Vector3.ONE * layer_scale
	_last_depth_ratio = ref_ratio

	var cam_dx := cam_pos.x - origin_x
	var focus_dy := focus_pt.y - rest_focus_y
	var pitch_rad := deg_to_rad(pitch_deg)

	# Keep ref_ratio constant so camera zoom on high jumps never lurches horizontal parallax.
	var scroll_world_x := (cam_dx * scroll_scale.x + _autoscroll_acc) * ref_ratio
	var layer_x := cam_pos.x - scroll_world_x * layer_scale

	var center_y_at_depth := cam_pos.y - d_layer * tan(pitch_rad)
	var layer_y := center_y_at_depth + (base_horizon_y - focus_dy * scroll_scale.y) * ref_ratio * layer_scale

	global_position = Vector3(layer_x, layer_y, z_depth)
	_last_cam_local_x = scroll_world_x

	if repeat_size > 0.001:
		var cam_local_x := scroll_world_x
		var half_span := repeat_size * 0.5
		var cam_moved_fwd := (not _has_prev_cam) or (cam_local_x >= _prev_cam_local_x)
		_prev_cam_local_x = cam_local_x
		_has_prev_cam = true

		for item in _repeating_items:
			var n: Node3D = item["node"]
			if not is_instance_valid(n):
				continue
			var bx := float(item["base_x"])
			var wrapped_x := cam_local_x + fposmod(bx - cam_local_x + half_span, repeat_size) - half_span
			n.position = Vector3(wrapped_x, float(item["base_y"]), float(item["base_z"]))

		for batch in _static_batches:
			var mmi: MultiMeshInstance3D = batch["mmi"]
			if not is_instance_valid(mmi) or mmi.multimesh == null:
				continue
			var mm := mmi.multimesh
			var bxs: PackedFloat32Array = batch["base_xs"]
			var bys: PackedFloat32Array = batch["base_ys"]
			var bzs: PackedFloat32Array = batch["base_zs"]
			var bases: Array[Basis] = batch["bases"]
			for i in bxs.size():
				var wrapped_x := cam_local_x + fposmod(bxs[i] - cam_local_x + half_span, repeat_size) - half_span
				mm.set_instance_transform(i, Transform3D(bases[i], Vector3(wrapped_x, bys[i], bzs[i])))

		for g in _hero_groups:
			_update_hero_group(g, cam_local_x, half_span, cam_moved_fwd)

		if debug_enabled:
			_update_debug_markers(cam_local_x)

const _ZERO_HERO_XF := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0.0, -500.0, 0.0))

func _update_hero_group(g: Dictionary, cam_local_x: float, half_span: float, _cam_moved_fwd: bool) -> void:
	var mmis: Dictionary = g["mmis"]
	var bxs: PackedFloat32Array = g["base_xs"]
	var bys: PackedFloat32Array = g["base_ys"]
	var bzs: PackedFloat32Array = g["base_zs"]
	var bases: Array[Basis] = g["bases"]
	var slot_sectors: PackedInt32Array = g["slot_sectors"]
	var prev_wrapped: PackedFloat32Array = g["prev_wrapped_xs"]
	var sector_counts: Dictionary = g["sector_counts"]
	var wrapped_xs: PackedFloat32Array = g["wrapped_xs"]
	var slot_owners: PackedInt32Array = g["slot_owners"]

	for sid_key in sector_counts:
		sector_counts[sid_key] = 0

	for i in bxs.size():
		var wrapped_x := cam_local_x + fposmod(bxs[i] - cam_local_x + half_span, repeat_size) - half_span
		var rel_prev := prev_wrapped[i] - cam_local_x
		var rel_now := wrapped_x - cam_local_x
		# When slot wraps across the off-screen boundary (jump > 0.65 * repeat_size), update to active sector!
		if absf(wrapped_x - prev_wrapped[i]) > repeat_size * 0.55:
			slot_sectors[i] = _active_sector_id
		elif absf(rel_now) > half_span * 0.88 and absf(rel_prev) > half_span * 0.88:
			slot_sectors[i] = _active_sector_id
		prev_wrapped[i] = wrapped_x
		wrapped_xs[i] = wrapped_x

		var owner_sid := slot_sectors[i]
		if not mmis.has(owner_sid):
			owner_sid = _active_sector_id
		slot_owners[i] = owner_sid
		sector_counts[owner_sid] = int(sector_counts.get(owner_sid, 0)) + 1

	for sid_key in mmis:
		var sid := int(sid_key)
		var mmi: MultiMeshInstance3D = mmis[sid]
		if not is_instance_valid(mmi):
			continue
		var active_count := int(sector_counts.get(sid, 0))
		if active_count <= 0 or mmi.multimesh == null:
			mmi.visible = false
			continue
		mmi.visible = true
		var mm := mmi.multimesh
		for i in bxs.size():
			if slot_owners[i] == sid:
				mm.set_instance_transform(i, Transform3D(bases[i], Vector3(wrapped_xs[i], bys[i], bzs[i])))
			else:
				mm.set_instance_transform(i, _ZERO_HERO_XF)

func set_debug_visuals(enabled: bool) -> void:
	debug_enabled = enabled
	if enabled and _debug_seam_markers.is_empty():
		_create_debug_markers()
	for m in _debug_seam_markers:
		if is_instance_valid(m):
			m.visible = enabled

func _create_debug_markers() -> void:
	if repeat_size <= 0.001:
		return
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_mat.albedo_color = Color.from_hsv(fmod(float(layer_index) * 0.14, 1.0), 0.88, 1.0, 0.72)
	line_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for side in [-0.5, 0.5, 0.0]:
		var m := MeshInstance3D.new()
		m.name = "DebugRepeatBoundary_%s" % str(side)
		var qm := QuadMesh.new()
		qm.size = Vector2(0.24 if side != 0.0 else 0.10, 42.0)
		m.mesh = qm
		m.material_override = line_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_debug_seam_markers.append(m)

func _update_debug_markers(cam_local_x: float) -> void:
	if _debug_seam_markers.size() < 3 or repeat_size <= 0.001:
		return
	var half_span := repeat_size * 0.5
	var center_cell := floorf((cam_local_x + half_span) / repeat_size) * repeat_size
	_debug_seam_markers[0].position = Vector3(center_cell - half_span, 6.0, 1.0)
	_debug_seam_markers[1].position = Vector3(center_cell + half_span, 6.0, 1.0)
	_debug_seam_markers[2].position = Vector3(center_cell, 6.0, 1.0)
