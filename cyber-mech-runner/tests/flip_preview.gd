extends SceneTree

# Full turn preview: curl in-plane into a ring, coin-flip the ring through
# a short yaw window at max coil, then uncurl facing the other way.

const OUT_DIR := "/tmp/opencode/wyrm_flip"
const MODEL_SCALE := 14.5 / 32.14
const BODY := ["Seg_03", "Seg_04", "Seg_05", "Seg_06", "Seg_07", "Seg_08", "Seg_09", "Seg_10", "Seg_11", "Seg_12", "Seg_13", "Seg_14", "Seg_15", "Tail"]
const MAX_CURL := 360.0
const NECK_TUCK := -95.0
const FLIP_START := 0.46
const FLIP_END := 0.54

class Coil extends SkeletonModifier3D:
	var body_rad := 0.0
	var neck_rad := 0.0
	var bones: Array[int] = []

	func setup(skel: Skeleton3D) -> void:
		for b in ["Seg_03", "Seg_04", "Seg_05", "Seg_06", "Seg_07", "Seg_08", "Seg_09", "Seg_10", "Seg_11", "Seg_12", "Seg_13", "Seg_14", "Seg_15", "Tail"]:
			bones.append(skel.find_bone(b))

	func _process_modification() -> void:
		var skel := get_skeleton()
		if skel == null:
			return
		var per := body_rad / float(bones.size())
		for bone in bones:
			if bone < 0:
				continue
			var parent := skel.get_bone_parent(bone)
			var pg := skel.get_bone_global_pose(parent)
			var axis := (pg.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
			skel.set_bone_pose_rotation(bone, Quaternion(axis, per) * skel.get_bone_pose_rotation(bone))
		var neck := skel.find_bone("Neck")
		if neck >= 0 and absf(neck_rad) > 0.00001:
			var parent := skel.get_bone_parent(neck)
			var pg := skel.get_bone_global_pose(parent)
			var axis := (pg.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
			skel.set_bone_pose_rotation(neck, Quaternion(axis, neck_rad) * skel.get_bone_pose_rotation(neck))

var model: Node3D
var anim: AnimationPlayer
var skel: Skeleton3D
var coil: Coil
var step_index := 0
var frames := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.055)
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
	coil = Coil.new()
	skel.add_child(coil)
	coil.setup(skel)

	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.2
	cam.far = 120.0
	var focus := Vector3(-2.5, 0.0, 0.0)
	var pitch := 4.2
	var dist := 9.5 / tan(deg_to_rad(38.0 * 0.5))
	cam.global_position = focus + Vector3(0.0, dist * sin(deg_to_rad(pitch)), dist * cos(deg_to_rad(pitch)))
	cam.rotation_degrees = Vector3(-pitch, 0.0, 0.0)
	world.add_child(cam)
	cam.current = true

	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	anim.play("IdleSlither", 0.0)
	anim.pause()
	anim.seek(0.5, true)

func _apply(u: float) -> void:
	var w := sin(u * PI)
	w = w * w
	coil.body_rad = deg_to_rad(MAX_CURL) * w
	coil.neck_rad = deg_to_rad(NECK_TUCK) * w
	var flip := smoothstep(FLIP_START, FLIP_END, u)
	model.rotation_degrees = Vector3(0.0, -180.0 * flip, 0.0)

func _process(_d: float) -> bool:
	if step_index >= 49:
		print("DONE")
		quit()
		return true
	if frames == 0:
		_apply(float(step_index) / 48.0)
		anim.pause()
		anim.seek(0.5, true)
	frames += 1
	if frames < 2:
		return false
	var u := float(step_index) / 48.0
	var img := root.get_texture().get_image()
	img.save_png("%s/%02d_u%03d.png" % [OUT_DIR, step_index, int(u * 100.0)])
	print("SAVED ", step_index)
	step_index += 1
	frames = 0
	return false
