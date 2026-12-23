extends Node

var _snap_dir: String = ""

func _step_sec(sec: float) -> void:
	var frames := int(ceil(sec * 50.0))
	var tree := get_tree()
	for _i in frames:
		await tree.physics_frame

func _snap(fname: String) -> void:
	if _snap_dir == "":
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(_snap_dir + "/" + fname)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snap="):
			_snap_dir = a.substr(7)
			DirAccess.make_dir_recursive_absolute(_snap_dir)

	var root := Node3D.new()
	add_child(root)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.06, 0.09, 0.16)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.90, 1.0)
	e.ambient_light_energy = 0.85
	env.environment = e
	root.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, 28.0, 0.0)
	sun.light_energy = 1.6
	root.add_child(sun)

	var floor_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(24.0, 0.4, 3.0)
	floor_mesh.mesh = bm
	floor_mesh.position = Vector3(1.5, -1.38, 0.0)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.18, 0.22, 0.28)
	floor_mesh.material_override = fm
	root.add_child(floor_mesh)

	var cam := PlatformerCamera3D.new()
	root.add_child(cam)
	cam.snap_to_pose(4.0, 1.05, 6.5)
	cam.make_current()

	var p_anchor := Node3D.new()
	p_anchor.position = Vector3(1.5, -0.82, 0.0)
	root.add_child(p_anchor)

	var car := CarVisual3D.new()
	p_anchor.add_child(car)

	var tf := TransformerVisual3D.new()
	tf.visible = false
	p_anchor.add_child(tf)

	var titan := TitanVisual3D.new()
	titan.visible = false
	p_anchor.add_child(titan)

	var ol := OverlordVisual3D.new()
	ol.visible = false
	p_anchor.add_child(ol)

	var g_anchor := Node3D.new()
	g_anchor.position = Vector3(1.5, 0.05, 0.0)
	root.add_child(g_anchor)

	var giga := GigaFusionVisual3D.new()
	giga.visible = false
	g_anchor.add_child(giga)

	await _step_sec(0.1)
	cam.snap_to_pose(2.0, 0.05, 5.2)

	car.set_car_stage(1)
	car.update_visual(0.02, 8.0, 0.0, true, 1.0, false)
	await _snap("after_s1_car.png")

	car.set_car_stage(2)
	car.update_visual(0.02, 8.0, 0.0, true, 1.0, false)
	await _snap("after_s2_supercar.png")

	car.set_car_stage(3)
	car.update_visual(0.02, 8.0, 0.0, true, 1.0, false)
	await _snap("after_s3_overdrive.png")

	car.visible = false
	p_anchor.position.y = -0.605
	tf.visible = true
	tf.update_visual(0.02, 0.0, 0.0, true, 1.0, false)
	await _snap("after_s4_tf.png")

	tf.visible = false
	p_anchor.position.y = -0.44
	titan.visible = true
	titan.update_visual(0.02, 0.0, 0.0, true, 1.0, false)
	await _snap("after_s5_titan.png")

	titan.visible = false
	p_anchor.position.y = -0.40
	ol.visible = true
	ol.update_visual(0.02, 0.0, 0.0, true, 1.0, false)
	await _snap("after_s6_overlord.png")

	ol.visible = false
	giga.visible = true
	cam.snap_to_pose(2.2, 0.5, 5.8)
	for _i in 45:
		giga.update_visual(0.02, 0.0, 0.0, true, 1.0)
	await _snap("after_giga_idle.png")

	# Step until peak stride wave (~0.15s)
	for _i in 9:
		giga.update_visual(0.02, 10.5, 0.0, true, 1.0)
	await _snap("after_giga_run.png")

	giga.trigger_double_jump_boost()
	for _i in 12:
		giga.update_visual(0.02, 9.0, 7.0, false, 1.0)
	await _snap("after_giga_jump.png")

	giga.trigger_fire_pose()
	giga.set_aim_direction(Vector2(1.0, 0.10))
	for _i in 8:
		giga.update_visual(0.02, 10.0, 0.0, true, 1.0)
	await _snap("after_giga_shoot.png")

	get_tree().quit(0)
