class_name PlatformerCamera3D
extends Camera3D

var base_y: float = 1.05
var min_x: float = 4.0
var max_x: float = 1e9
var smooth_time: float = 0.14
var perspective_pitch_deg: float = 4.2

var _default_ortho_size: float = 6.5
var _current_half_height: float = 6.5
var _half_height_vel: float = 0.0
var _focus_x: float = 4.0
var _focus_y: float = 1.05
var _vel_x: float = 0.0
var _vel_y: float = 0.0

var _has_arena_bounds: bool = false
var _arena_min_x: float = -1e9
var _arena_max_x: float = 1e9

var _has_focus_override: bool = false
var _focus_override_pos: Vector3 = Vector3.ZERO
var _focus_override_ortho: float = 5.0
var _focus_override_timer: float = 0.0

var _shake_amp: float = 0.0
var _shake_time: float = 0.0
var _shake_dur: float = 0.16

var follow_target: Node3D = null
var active_boss_provider: Callable = Callable()
var coop_camera_provider: Callable = Callable()
var parallax_city: Node3D = null
var is_boss_camera_active: bool = false
var external_disabled: bool = false

func _ready() -> void:
	process_priority = 100
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	projection = Camera3D.PROJECTION_PERSPECTIVE
	fov = 38.0
	near = 0.2
	far = 180.0
	cull_mask = SciFiVisual3D.VIS_DEFAULT
	_current_half_height = _default_ortho_size
	snap_to_pose(4.0, base_y, _default_ortho_size)

func set_default_ortho_size(sz: float) -> void:
	_default_ortho_size = clampf(sz, 3.5, 9.0)

func set_arena_bounds(a_min: float, a_max: float) -> void:
	_has_arena_bounds = true
	_arena_min_x = a_min
	_arena_max_x = a_max

func clear_arena_bounds() -> void:
	_has_arena_bounds = false
	_arena_min_x = -1e9
	_arena_max_x = 1e9

func zoom_to_focus(world_pos: Vector3, ortho_size: float, duration: float) -> void:
	_has_focus_override = true
	_focus_override_pos = world_pos
	_focus_override_ortho = clampf(ortho_size, 2.4, 9.0)
	_focus_override_timer = duration

func release_focus() -> void:
	_has_focus_override = false
	_focus_override_timer = 0.0

func shake(amplitude: float, duration: float = 0.16) -> void:
	var scaled_amp := amplitude * GraphicsSettings.camera_shake_scale
	if scaled_amp <= 0.0005:
		return
	_shake_amp = maxf(_shake_amp, scaled_amp)
	_shake_time = maxf(_shake_time, duration)
	_shake_dur = maxf(0.05, duration)

func snap_to_pose(fx: float, fy: float, half_h: float = -1.0) -> void:
	_focus_x = fx
	_focus_y = fy
	if half_h > 0.0:
		_current_half_height = half_h
	_vel_x = 0.0
	_vel_y = 0.0
	_half_height_vel = 0.0
	_apply_transform(Vector2.ZERO)

func get_current_view_half_height() -> float:
	return _current_half_height

func get_focus_point() -> Vector2:
	return Vector2(_focus_x, _focus_y)

func _process(delta: float) -> void:
	if external_disabled:
		return

	var target_fx := _focus_x
	var target_fy := base_y
	var target_hh := _default_ortho_size
	var cur_smooth := smooth_time
	var zoom_smooth := 0.22
	is_boss_camera_active = false

	if _has_focus_override:
		if _focus_override_timer > 0.0:
			_focus_override_timer -= delta
			if _focus_override_timer <= 0.0:
				_has_focus_override = false
		if _has_focus_override:
			target_fx = _focus_override_pos.x
			if _has_arena_bounds:
				target_fx = clampf(target_fx, _arena_min_x, _arena_max_x)
			target_fx = clampf(target_fx, min_x, max_x)
			target_fy = _focus_override_pos.y
			target_hh = _focus_override_ortho
			cur_smooth = 0.14

	if not _has_focus_override:
		var anchor_pos := Vector3(_focus_x, base_y, 0.0)
		var has_coop_res := false
		if coop_camera_provider.is_valid():
			var res: Dictionary = coop_camera_provider.call()
			if not res.is_empty():
				has_coop_res = true
				target_fx = float(res.get("fx", _focus_x))
				target_fy = float(res.get("fy", base_y))
				target_hh = float(res.get("ortho", _default_ortho_size))
				anchor_pos = Vector3(target_fx - 2.0, target_fy, 0.0)
		if not has_coop_res and is_instance_valid(follow_target):
			anchor_pos = follow_target.get_global_transform_interpolated().origin if follow_target.is_inside_tree() else follow_target.global_position
			var high_jump_u := clampf((anchor_pos.y - 2.8) / 6.0, 0.0, 1.0)
			var high_jump_extra := Ease.smooth_step(high_jump_u) * 3.2
			target_fx = clampf(anchor_pos.x + 2.0, min_x, max_x)
			target_fy = maxf(base_y, anchor_pos.y - 1.5 - high_jump_extra * 0.55)
			target_hh = _default_ortho_size + high_jump_extra

		if active_boss_provider.is_valid():
			var binfo: Dictionary = active_boss_provider.call(anchor_pos.x)
			if binfo.get("active", false):
				is_boss_camera_active = true
				var bpos: Vector3 = binfo.get("pos", anchor_pos)
				var sep_x := absf(anchor_pos.x - bpos.x)
				var sep_y := absf(anchor_pos.y - bpos.y)
				var vp := get_viewport().get_visible_rect().size
				var aspect := maxf(1.0, vp.x / maxf(1.0, vp.y))
				target_fx = (anchor_pos.x + bpos.x) * 0.5
				var boss_hh := maxf(_default_ortho_size + 1.45, maxf((sep_x * 0.5 + 4.4) / aspect, sep_y * 0.5 + 3.0))
				target_hh = clampf(boss_hh, _default_ortho_size, 11.4)
				var sky_lift := maxf(0.0, target_hh - _default_ortho_size) * 0.85
				target_fy = maxf(base_y + sky_lift, lerpf(anchor_pos.y, bpos.y, 0.36) + 0.55 + sky_lift * 0.4)

		if _has_arena_bounds:
			target_fx = clampf(target_fx, _arena_min_x, _arena_max_x)
		target_fx = clampf(target_fx, min_x, max_x)
		zoom_smooth = 0.16 if target_hh > _current_half_height else 0.26

	var dt := minf(delta, 0.05)
	var damp_x := _smooth_damp(_focus_x, target_fx, _vel_x, cur_smooth, dt)
	_focus_x = damp_x[0]
	_vel_x = damp_x[1]
	var damp_y := _smooth_damp(_focus_y, target_fy, _vel_y, cur_smooth, dt)
	_focus_y = damp_y[0]
	_vel_y = damp_y[1]
	var damp_z := _smooth_damp(_current_half_height, target_hh, _half_height_vel, zoom_smooth, dt)
	_current_half_height = damp_z[0]
	_half_height_vel = damp_z[1]

	var shake_off := Vector2.ZERO
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		var falloff := _shake_time / maxf(0.01, _shake_dur)
		var ang := randf_range(0.0, TAU)
		var mag := randf_range(0.3, 1.0) * _shake_amp * falloff
		shake_off = Vector2(cos(ang) * mag, sin(ang) * mag)
		if _shake_time <= 0.0:
			_shake_amp = 0.0

	_apply_transform(shake_off)
	if is_instance_valid(parallax_city) and parallax_city.has_method("sync_parallax"):
		parallax_city.call("sync_parallax", self)

func _apply_transform(shake_off: Vector2) -> void:
	var half_fov := deg_to_rad(fov * 0.5)
	var dist := _current_half_height / tan(half_fov)
	var pitch_rad := deg_to_rad(perspective_pitch_deg)
	global_position = Vector3(
		_focus_x + shake_off.x,
		_focus_y + dist * sin(pitch_rad) + shake_off.y,
		dist * cos(pitch_rad)
	)
	rotation_degrees = Vector3(-perspective_pitch_deg, 0.0, 0.0)

static func _smooth_damp(current: float, target: float, cur_vel: float, smooth_t: float, dt: float) -> Array[float]:
	if dt <= 0.00001:
		return [current, cur_vel]
	var st := maxf(0.0001, smooth_t)
	var omega := 2.0 / st
	var x := omega * dt
	var exp_factor := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := current - target
	var temp := (cur_vel + omega * change) * dt
	var new_vel := (cur_vel - omega * temp) * exp_factor
	var output := target + (change + temp) * exp_factor
	return [output, new_vel]
