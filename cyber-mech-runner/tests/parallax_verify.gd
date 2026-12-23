extends Node

const OUT_DIR := "/tmp/parallax_verify"

var _svp: SubViewport
var _gm: Node

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	UpgradeState.has_seen_intro = true

	_svp = SubViewport.new()
	_svp.size = Vector2i(1280, 720)
	_svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_svp.msaa_3d = Viewport.MSAA_2X
	add_child(_svp)

	var main = load("res://scenes/main.tscn").instantiate()
	_svp.add_child(main)
	_gm = main

	await get_tree().process_frame
	await get_tree().process_frame
	_hide_game_ui()

	# 1. Verify scroll-scale math accurately across all 7 layers
	await _verify_scroll_scales()

	# 2. Capture all 5 Sectors at 1280x720
	for sec in range(1, 6):
		await _capture_sector(sec, 18.0 + float(sec - 1) * 40.0, Vector2i(1280, 720), "%s/sector_%d_1280x720.png" % [OUT_DIR, sec])

	# 3. Capture key Aspect Ratios & Resolutions (on Sector 1 & Sector 4)
	var aspect_specs := [
		["1920x1080_s1", 1, Vector2i(1920, 1080), 22.0, 1.05, 6.5],
		["1600x900_s1", 1, Vector2i(1600, 900), 22.0, 1.05, 6.5],
		["1920x1200_16x10_s1", 1, Vector2i(1920, 1200), 22.0, 1.05, 6.5],
		["2560x1080_ultrawide_s4", 4, Vector2i(2560, 1080), 48.0, 1.05, 6.5],
		["1280x600_android_s2", 2, Vector2i(1280, 600), 32.0, 1.05, 6.5],
		["boss_zoom_9_5_s5", 5, Vector2i(1280, 720), 64.0, 2.2, 9.5],
		["high_jump_s3", 3, Vector2i(1280, 720), 40.0, 5.8, 8.2],
	]
	for spec in aspect_specs:
		await _capture_view(spec[1], spec[2], spec[3], spec[4], spec[5], "%s/%s.png" % [OUT_DIR, spec[0]])

	# 4. Capture Live Sector Transition (S1 -> S2 mid-blend) & Debug Overlay
	_svp.size = Vector2i(1280, 720)
	_gm.start_endless_run(1)
	await get_tree().process_frame
	_hide_game_ui()
	_gm._parallax.set_sector_biome(2, false)
	var trans_t := 0.0
	while trans_t < 1.5:
		var dt := get_process_delta_time()
		trans_t += maxf(dt, 0.016)
		_gm._player1.global_position.x += 12.0 * maxf(dt, 0.016)
		_gm._player1.reset_physics_interpolation()
		await get_tree().process_frame
	_svp.get_texture().get_image().save_png("%s/transition_s1_to_s2.png" % OUT_DIR)
	print("Transition blend at 1.5s=", _gm._parallax._transition_blend)

	if _gm._parallax._debug_overlay:
		_gm._parallax._debug_overlay.set_debug_active(true)
		_gm._parallax.set_debug_bounds(true)
		await get_tree().process_frame
		await get_tree().process_frame
		_svp.get_texture().get_image().save_png("%s/debug_overlay_bounds.png" % OUT_DIR)
		_gm._parallax._debug_overlay.set_debug_active(false)

	print("PARALLAX_VERIFY_COMPLETE -> ", OUT_DIR)
	get_tree().quit()

func _hide_game_ui() -> void:
	for n in [_gm._hud, _gm._touch_ui, _gm._narrative_hud, _gm._menus]:
		if is_instance_valid(n):
			n.visible = false

func _capture_sector(sec: int, x_pos: float, res: Vector2i, out_path: String) -> void:
	await _capture_view(sec, res, x_pos, 1.05, 6.5, out_path)

func _capture_view(sec: int, res: Vector2i, x_pos: float, fy: float, half_h: float, out_path: String) -> void:
	_svp.size = res
	_gm.start_endless_run(sec)
	await get_tree().process_frame
	_hide_game_ui()
	_gm._player1.global_position = Vector3(x_pos - 2.0, -0.82, 0.0)
	_gm._player1.reset_physics_interpolation()
	_gm._camera.snap_to_pose(x_pos, fy, half_h)
	_gm._parallax.sync_parallax(_gm._camera)
	await get_tree().process_frame
	await get_tree().process_frame
	_svp.get_texture().get_image().save_png(out_path)
	print("Saved ", out_path)

func _verify_scroll_scales() -> void:
	_gm.start_endless_run(1)
	await get_tree().process_frame
	_hide_game_ui()
	var cam: PlatformerCamera3D = _gm._camera
	var px: ParallaxCity3D = _gm._parallax
	var layers: Array[ParallaxDepthLayer3D] = px.get_layers()

	cam.snap_to_pose(10.0, 1.05, 6.5)
	px.sync_parallax(cam)
	var x0: Array[float] = []
	for l in layers:
		x0.append(l.global_position.x)

	var cam_shift := 40.0
	cam.snap_to_pose(10.0 + cam_shift, 1.05, 6.5)
	px.sync_parallax(cam)

	for i in layers.size():
		var l := layers[i]
		if l.layer_index == 0:
			print("Layer00_Sky: sky_quad follows cam=", is_equal_approx(px._sky_quad.global_position.x, cam.global_position.x))
			continue
		var d_play := cam.global_position.z
		var d_layer := cam.global_position.z - l.z_depth
		var ratio := d_layer / d_play
		# World shift relative to camera = (layer_x1 - layer_x0 - cam_shift) -> screen equivalent shift / ratio
		var dx_layer := l.global_position.x - x0[i]
		var rel_world := cam_shift - dx_layer
		var measured_scale := rel_world / (cam_shift * ratio)
		print("L%02d (%s): target=%.2f measured=%.4f diff=%.5f" % [l.layer_index, l.name, l.scroll_scale.x, measured_scale, absf(measured_scale - l.scroll_scale.x)])

	# High-jump invariance test far downrange (x = 500.0): ground -> peak high-jump zoom
	cam.snap_to_pose(500.0, 1.05, 6.5)
	px.sync_parallax(cam)
	var g0 := cam.unproject_position(Vector3(500.0, 0.0, 0.0))
	var s0: Array[Vector2] = []
	for l in layers:
		var pt := Vector3(500.0, 2.0, l.z_depth)
		if l.layer_index == 0 and is_instance_valid(px._sky_quad):
			pt = px._sky_quad.global_position
		elif l.layer_index > 0:
			pt = l.to_global(Vector3(l.get_cam_local_x(), 2.0, 0.0))
		s0.append(cam.unproject_position(pt))

	cam.snap_to_pose(500.0, 6.2, 9.6)
	px.sync_parallax(cam)
	var g1 := cam.unproject_position(Vector3(500.0, 0.0, 0.0))
	print("HIGH_JUMP@500 WORLD_GROUND: px_dx=%.2f px_dy=%.2f" % [g1.x - g0.x, g1.y - g0.y])
	for i in layers.size():
		var l := layers[i]
		var pt := Vector3(500.0, 2.0, l.z_depth)
		if l.layer_index == 0 and is_instance_valid(px._sky_quad):
			pt = px._sky_quad.global_position
		elif l.layer_index > 0:
			pt = l.to_global(Vector3(l.get_cam_local_x(), 2.0, 0.0))
		var s1 := cam.unproject_position(pt)
		var delta := s1 - s0[i]
		print("HIGH_JUMP@500 L%02d (%s): px_dx=%.2f px_dy=%.2f scale=%.3f" % [l.layer_index, l.name, delta.x, delta.y, l.scale.x])
