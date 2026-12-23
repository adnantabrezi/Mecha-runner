extends SceneTree

# Throwaway preview: bend the Crimson Wyrm spine around the screen-normal
# (model-local Z) axis after the animation pose is evaluated.

const OUT_DIR := "/tmp/opencode/wyrm_curl"
const MODEL_SCALE := 14.5 / 32.14

var model: Node3D
var anim: AnimationPlayer
var skel: Skeleton3D
var step_index := 0
var frames_since_apply := 0
var applied := false
var steps: Array = [
	{ "name": "curl000", "deg": 0.0 },
	{ "name": "curl090", "deg": 90.0 },
	{ "name": "curl180", "deg": 180.0 },
	{ "name": "curl270", "deg": 270.0 },
	{ "name": "curl330", "deg": 330.0 },
	{ "name": "curl360", "deg": 360.0 },
	{ "name": "curl390", "deg": 390.0 },
	{ "name": "curl420", "deg": 420.0 },
]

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

	model = SciFiVisual3D.instantiate_model("CrimsonWyrmBoss")
	model.scale = Vector3.ONE * MODEL_SCALE
	world.add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skel = model.find_child("Skeleton3D", true, false) as Skeleton3D

	var half_h := 7.5
	var pitch := 4.2
	var dist := half_h / tan(deg_to_rad(38.0 * 0.5))
	var focus := Vector3(0.5, 3.4, 0.0)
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
	anim.seek(0.5, true)
	anim.pause()

func _chain() -> Array[int]:
	var names := ["Seg_03", "Seg_04", "Seg_05", "Seg_06", "Seg_07", "Seg_08", "Seg_09", "Seg_10", "Seg_11", "Seg_12", "Seg_13", "Seg_14", "Seg_15", "Tail"]
	var out: Array[int] = []
	for n in names:
		out.append(skel.find_bone(n))
	return out

func _apply_curl(total_deg: float) -> void:
	anim.play("IdleSlither", 0.0)
	anim.seek(0.5, true)
	anim.pause()
	var chain := _chain()
	var per := deg_to_rad(total_deg) / float(chain.size())
	for bone in chain:
		if bone < 0:
			continue
		var parent := skel.get_bone_parent(bone)
		var pg := skel.get_bone_global_pose(parent)
		var axis := (pg.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
		var extra := Quaternion(axis, per)
		skel.set_bone_pose_rotation(bone, extra * skel.get_bone_pose_rotation(bone))

func _process(_delta: float) -> bool:
	if step_index >= steps.size():
		print("DONE")
		quit()
		return true
	if not applied:
		var step: Dictionary = steps[step_index]
		_apply_curl(step["deg"])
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
