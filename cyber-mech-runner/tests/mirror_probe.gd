extends SceneTree

const OUT_DIR := "/tmp/opencode/wyrm_preview3"
const MODEL_SCALE := 14.5 / 32.14

var model: Node3D
var anim: AnimationPlayer
var pose_root: Node3D
var step_index := 0
var applied := false
var frames_since_apply := 0
var steps: Array = []

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	var world := Node3D.new()
	root.add_child(world)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.10, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.78)
	env.ambient_light_energy = 0.6
	we.environment = env
	world.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28.0, 22.0, 0.0)
	key.light_energy = 1.6
	world.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-12.0, 160.0, 0.0)
	rim.light_energy = 0.8
	rim.light_color = Color(0.35, 0.55, 1.0)
	world.add_child(rim)

	pose_root = Node3D.new()
	world.add_child(pose_root)

	model = SciFiVisual3D.instantiate_model("CrimsonWyrmBoss")
	model.scale = Vector3.ONE * MODEL_SCALE
	pose_root.add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer

	var half_h := 7.5
	var pitch := 4.2
	var dist := half_h / tan(deg_to_rad(38.0 * 0.5))
	var focus := Vector3(0.0, 3.4, 0.0)
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.2
	cam.far = 120.0
	cam.global_position = focus + Vector3(0.0, dist * sin(deg_to_rad(pitch)), dist * cos(deg_to_rad(pitch)))
	cam.rotation_degrees = Vector3(-pitch, 0.0, 0.0)
	world.add_child(cam)
	cam.current = true

	anim.play("IdleSlither", 0.0)
	anim.seek(0.5, true)
	anim.pause()

	steps = [
		{ "name": "normal_front", "flip": 1.0, "mode": "normal" },
		{ "name": "mirror_default", "flip": -1.0, "mode": "normal" },
		{ "name": "mirror_cull_front", "flip": -1.0, "mode": "cull_front" },
		{ "name": "mirror_cull_disabled", "flip": -1.0, "mode": "cull_disabled" },
	]

func _apply_step(step: Dictionary) -> void:
	pose_root.scale = Vector3(step["flip"], 1.0, 1.0)
	pose_root.rotation_degrees = Vector3.ZERO
	var mode: String = step["mode"]
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := mi as MeshInstance3D
		mesh_inst.material_override = null
		var mesh: Mesh = mesh_inst.mesh
		for s in mesh.get_surface_count():
			var mat := mesh_inst.get_active_material(s)
			var cull := BaseMaterial3D.CULL_BACK
			match mode:
				"cull_front": cull = BaseMaterial3D.CULL_FRONT
				"cull_disabled": cull = BaseMaterial3D.CULL_DISABLED
			if cull != BaseMaterial3D.CULL_BACK and mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.cull_mode = cull
				mesh_inst.set_surface_override_material(s, dup)

func _process(_delta: float) -> bool:
	if step_index >= steps.size():
		print("DONE")
		quit()
		return true
	if not applied:
		_apply_step(steps[step_index])
		applied = true
		frames_since_apply = 0
		return false
	frames_since_apply += 1
	if frames_since_apply < 6:
		return false
	var img := root.get_texture().get_image()
	var step: Dictionary = steps[step_index]
	var path := "%s/%02d_%s.png" % [OUT_DIR, step_index, step["name"]]
	img.save_png(path)
	print("SAVED ", path, img.get_size())
	applied = false
	step_index += 1
	return false
