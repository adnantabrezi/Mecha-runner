extends SceneTree

# Preview of the new in-plane coil turn:
#   u 0..0.5  : spine curls in the screen plane while squash.x compresses
#   u = 0.5   : instant hidden 180 yaw flip at maximum coil
#   u 0.5..1  : spine uncurls, worm is now facing the other way

const OUT_DIR := "/tmp/opencode/wyrm_turn2d"
const MODEL_SCALE := 14.5 / 32.14
const CHAIN := ["Seg_03", "Seg_04", "Seg_05", "Seg_06", "Seg_07", "Seg_08", "Seg_09", "Seg_10", "Seg_11", "Seg_12", "Seg_13", "Seg_14", "Seg_15", "Tail"]
const MAX_CURL_DEG := 330.0

class CurlModifier extends SkeletonModifier3D:
	var total_rad := 0.0
	var bones: Array[int] = []

	func setup(skel: Skeleton3D, bone_names: Array) -> void:
		for n in bone_names:
			bones.append(skel.find_bone(n))

	func _process_modification() -> void:
		var skel := get_skeleton()
		if skel == null or absf(total_rad) < 0.00001:
			return
		var per := total_rad / float(bones.size())
		for bone in bones:
			if bone < 0:
				continue
			var parent := skel.get_bone_parent(bone)
			var pg := skel.get_bone_global_pose(parent)
			var axis := (pg.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
			var extra := Quaternion(axis, per)
			skel.set_bone_pose_rotation(bone, extra * skel.get_bone_pose_rotation(bone))

var model: Node3D
var anim: AnimationPlayer
var skel: Skeleton3D
var mod: CurlModifier
var step_index := 0
var frames := 0
var applied := false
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

	model = SciFiVisual3D.instantiate_model("CrimsonWyrmBoss")
	model.scale = Vector3.ONE * MODEL_SCALE
	world.add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skel = model.find_child("Skeleton3D", true, false) as Skeleton3D
	mod = CurlModifier.new()
	skel.add_child(mod)
	mod.setup(skel, CHAIN)

	var focus := Vector3(0.5, 3.4, 0.0)
	var pitch := 4.2
	var dist := 7.5 / tan(deg_to_rad(38.0 * 0.5))
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.2
	cam.far = 120.0
	cam.global_position = focus + Vector3(0.0, dist * sin(deg_to_rad(pitch)), dist * cos(deg_to_rad(pitch)))
	cam.rotation_degrees = Vector3(-pitch, 0.0, 0.0)
	world.add_child(cam)
	cam.current = true

	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	anim.play("IdleSlither", 0.0)
	anim.pause()
	anim.seek(0.5, true)

	for u in [0.0, 0.1, 0.22, 0.34, 0.44, 0.49, 0.5, 0.51, 0.58, 0.68, 0.8, 0.92, 1.0]:
		steps.append({ "u": u })

func _apply(u: float) -> void:
	var curl := sin(u * PI)
	mod.total_rad = deg_to_rad(MAX_CURL_DEG) * curl
	var squash := exp(-pow((u - 0.5) / 0.055, 2.0))
	model.scale = Vector3(MODEL_SCALE * (1.0 - 0.85 * squash), MODEL_SCALE, MODEL_SCALE)
	model.rotation_degrees = Vector3(0.0, -180.0 if u >= 0.5 else 0.0, 0.0)
	anim.pause()
	anim.seek(0.5, true)

func _process(_delta: float) -> bool:
	if step_index >= steps.size():
		print("DONE")
		quit()
		return true
	if not applied:
		_apply(steps[step_index]["u"])
		applied = true
		frames = 0
		return false
	frames += 1
	if frames < 4:
		return false
	var img := root.get_texture().get_image()
	var step: Dictionary = steps[step_index]
	var path := "%s/%02d_u%03d.png" % [OUT_DIR, step_index, int(step["u"] * 100.0)]
	img.save_png(path)
	print("SAVED ", path)
	applied = false
	step_index += 1
	return false
