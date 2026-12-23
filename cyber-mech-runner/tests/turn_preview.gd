extends SceneTree

const OUT_DIR := "/tmp/opencode/wyrm_preview"
const MODEL_SCALE := 14.5 / 32.14

var model: Node3D
var anim: AnimationPlayer
var pose_root: Node3D
var step_index := 0
var applied := false
var frames_since_apply := 0
var steps: Array = []
var out_paths: Array[String] = []

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	var world := Node3D.new()
	root.add_child(world)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.045, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.78)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	world.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28.0, 22.0, 0.0)
	key.light_energy = 1.6
	key.light_color = Color(1.0, 0.93, 0.86)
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

	var half_h := 6.5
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

	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	anim.play("TurnAround", 0.0)
	anim.pause()

	# Raw TurnAround clip seen from the game camera, with a horizontal flip at the apex.
	steps.append({ "type": "clip_mirror", "u": 0.44, "t": 0.88 })
	steps.append({ "type": "clip_mirror", "u": 0.50, "t": 1.0 })
	steps.append({ "type": "clip_mirror", "u": 0.55, "t": 1.1 })

func _apply_step(step: Dictionary) -> void:
	var u: float = step["u"]
	var t: float = step["t"]
	anim.play("TurnAround", 0.0)
	anim.seek(t, true)
	anim.pause()
	pose_root.scale = Vector3.ONE
	pose_root.rotation_degrees = Vector3.ZERO
	match step["type"]:
		"clip_mirror":
			var flip := -1.0 if u >= 0.5 else 1.0
			pose_root.scale = Vector3(flip, 1.0, 1.0)
		"clip_yaw":
			pose_root.rotation_degrees = Vector3(0.0, lerpf(0.0, -180.0, u), 0.0)

func _process(_delta: float) -> bool:
	if step_index >= steps.size():
		print("DONE ", out_paths)
		quit()
		return true
	if not applied:
		_apply_step(steps[step_index])
		applied = true
		frames_since_apply = 0
		return false
	frames_since_apply += 1
	if frames_since_apply < 5:
		return false
	var img := root.get_texture().get_image()
	if img == null:
		push_error("No image")
		quit(1)
		return true
	var step: Dictionary = steps[step_index]
	var path := "%s/%02d_%s_u%02d.png" % [OUT_DIR, step_index, step["type"], int(step["u"] * 100.0)]
	img.save_png(path)
	out_paths.append(path)
	print("SAVED ", path)
	applied = false
	step_index += 1
	return false
