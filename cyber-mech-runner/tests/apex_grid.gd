extends SceneTree

const OUT_DIR := "/tmp/opencode/wyrm_apex"
const MODEL_SCALE := 14.5 / 32.14
const BODY := ["Seg_03", "Seg_04", "Seg_05", "Seg_06", "Seg_07", "Seg_08", "Seg_09", "Seg_10", "Seg_11", "Seg_12", "Seg_13", "Seg_14", "Seg_15", "Tail"]

class Coil extends SkeletonModifier3D:
	var angles: Dictionary = {}
	var sign := 1.0

	func _process_modification() -> void:
		var skel := get_skeleton()
		if skel == null:
			return
		for bone_name in angles:
			var bone := skel.find_bone(bone_name)
			if bone < 0:
				continue
			var parent := skel.get_bone_parent(bone)
			var pg := skel.get_bone_global_pose(parent)
			var axis := (pg.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
			var extra := Quaternion(axis, float(angles[bone_name]) * sign)
			skel.set_bone_pose_rotation(bone, extra * skel.get_bone_pose_rotation(bone))

var variants: Array = [
	{ "name": "a360_n000", "body": 360.0, "neck": 0.0, "head": 0.0 },
	{ "name": "a360_n045", "body": 360.0, "neck": -45.0, "head": 0.0 },
	{ "name": "a360_n090", "body": 360.0, "neck": -90.0, "head": 0.0 },
	{ "name": "a360_n135", "body": 360.0, "neck": -135.0, "head": 0.0 },
	{ "name": "a360_n090h45", "body": 360.0, "neck": -90.0, "head": -45.0 },
	{ "name": "a330_n090", "body": 330.0, "neck": -90.0, "head": 0.0 },
	{ "name": "a390_n090", "body": 390.0, "neck": -90.0, "head": 0.0 },
]

var orig: Node3D
var mir: Node3D
var orig_coil: Coil
var mir_coil: Coil
var step := 0
var phase := 0
var frames := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.025, 0.04)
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

	orig = SciFiVisual3D.instantiate_model("CrimsonWyrmBoss")
	orig.scale = Vector3.ONE * MODEL_SCALE
	world.add_child(orig)
	mir = SciFiVisual3D.instantiate_model("CrimsonWyrmBossMirror")
	mir.scale = Vector3.ONE * MODEL_SCALE
	world.add_child(mir)
	for m in [orig, mir]:
		var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
		ap.play("IdleSlither", 0.0)
		ap.seek(0.5, true)
		ap.pause()

	orig_coil = Coil.new()
	(orig.find_child("Skeleton3D", true, false) as Skeleton3D).add_child(orig_coil)
	mir_coil = Coil.new()
	(mir.find_child("Skeleton3D", true, false) as Skeleton3D).add_child(mir_coil)
	mir_coil.sign = -1.0

	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.2
	cam.far = 120.0
	var focus := Vector3(-2.0, 0.0, 0.0)
	var pitch := 4.2
	var dist := 8.5 / tan(deg_to_rad(38.0 * 0.5))
	cam.global_position = focus + Vector3(0.0, dist * sin(deg_to_rad(pitch)), dist * cos(deg_to_rad(pitch)))
	cam.rotation_degrees = Vector3(-pitch, 0.0, 0.0)
	world.add_child(cam)
	cam.current = true

	_begin_variant()

func _begin_variant() -> void:
	var v: Dictionary = variants[step]
	phase = 0
	frames = 0
	orig.visible = true
	mir.visible = false
	_set_angles(orig_coil, v["body"], v["neck"], v["head"])
	_set_angles(mir_coil, v["body"], v["neck"], v["head"])

func _set_angles(c: Coil, body_deg: float, neck_deg: float, head_deg: float) -> void:
	c.angles.clear()
	var per := deg_to_rad(body_deg) / float(BODY.size())
	for b in BODY:
		c.angles[b] = per
	c.angles["Neck"] = deg_to_rad(neck_deg)
	c.angles["Head"] = deg_to_rad(head_deg)

func _process(_d: float) -> bool:
	if step >= variants.size():
		print("DONE")
		quit()
		return true
	frames += 1
	if frames < 4:
		return false
	var name: String = variants[step]["name"]
	if phase == 0:
		root.get_texture().get_image().save_png("%s/%s_A.png" % [OUT_DIR, name])
		orig.visible = false
		mir.visible = true
		phase = 1
		frames = 0
		return false
	root.get_texture().get_image().save_png("%s/%s_B.png" % [OUT_DIR, name])
	step += 1
	if step < variants.size():
		_begin_variant()
	else:
		print("DONE")
		quit()
	return false
