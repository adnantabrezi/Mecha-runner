extends Node3D

# Does AnimationPlayer overwrite bone poses every physics tick, or do manual
# overrides accumulate?  Applies a fixed +8 deg per bone each physics tick.

const OUT_DIR := "/tmp/opencode/wyrm_order"
const MODEL_SCALE := 14.5 / 32.14

var model: Node3D
var anim: AnimationPlayer
var skel: Skeleton3D
var chain: Array[int] = []
var tick := 0
var step := 0
var shots := [1, 2, 3, 5, 10, 20, 40, 80]

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.10, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.78)
	env.ambient_light_energy = 0.6
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28.0, 22.0, 0.0)
	key.light_energy = 1.6
	add_child(key)

	model = SciFiVisual3D.instantiate_model("CrimsonWyrmBoss")
	model.scale = Vector3.ONE * MODEL_SCALE
	add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skel = model.find_child("Skeleton3D", true, false) as Skeleton3D
	for n in ["Seg_03", "Seg_04", "Seg_05", "Seg_06", "Seg_07", "Seg_08", "Seg_09", "Seg_10", "Seg_11", "Seg_12", "Seg_13", "Seg_14", "Seg_15", "Tail"]:
		chain.append(skel.find_bone(n))

	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	anim.play("IdleSlither", 0.0)

	var focus := Vector3(0.5, 3.4, 0.0)
	var pitch := 4.2
	var dist := 7.5 / tan(deg_to_rad(38.0 * 0.5))
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.2
	cam.far = 120.0
	cam.global_position = focus + Vector3(0.0, dist * sin(deg_to_rad(pitch)), dist * cos(deg_to_rad(pitch)))
	cam.rotation_degrees = Vector3(-pitch, 0.0, 0.0)
	add_child(cam)
	cam.current = true

func _physics_process(_delta: float) -> void:
	tick += 1
	for bone in chain:
		if bone < 0:
			continue
		var parent := skel.get_bone_parent(bone)
		var pg := skel.get_bone_global_pose(parent)
		var axis := (pg.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
		var extra := Quaternion(axis, deg_to_rad(8.0))
		skel.set_bone_pose_rotation(bone, extra * skel.get_bone_pose_rotation(bone))

func _process(_delta: float) -> void:
	if step >= shots.size():
		print("DONE")
		get_tree().quit()
		return
	if tick < shots[step]:
		return
	var q := skel.get_bone_pose_rotation(chain[0])
	var img := get_viewport().get_texture().get_image()
	var path := "%s/tick_%03d.png" % [OUT_DIR, tick]
	img.save_png(path)
	print("SAVED ", path, " seg03=", q.get_euler())
	step += 1
