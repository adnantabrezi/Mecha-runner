class_name WyrmCoilModifier
extends SkeletonModifier3D

## In-plane coil used by CrimsonWyrmBoss while it turns around.
##
## Every spine segment gets an incremental rotation about the screen normal
## (the skeleton-local +Z axis) instead of the old out-of-plane yaw sweep, so
## the serpent visibly curls into a flat ring in the 2D view. The neck gets an
## extra tuck that pulls the head inside the coil while it is closed.
##
## The modifier runs after the AnimationPlayer has posed the skeleton, so the
## idle slither keeps playing underneath the coil.

const BODY_CHAIN := [
	"Seg_03", "Seg_04", "Seg_05", "Seg_06", "Seg_07", "Seg_08", "Seg_09",
	"Seg_10", "Seg_11", "Seg_12", "Seg_13", "Seg_14", "Seg_15", "Tail",
]

var body_radians: float = 0.0
var neck_radians: float = 0.0

var _body_bones: Array[int] = []
var _neck_bone: int = -1
var _cache_bones: Array[int] = []
var _cached_origins: Dictionary = {}

func setup(skel: Skeleton3D) -> void:
	_body_bones.clear()
	for bone_name in BODY_CHAIN:
		_body_bones.append(skel.find_bone(bone_name))
	# Fallback for a skeleton that only has the tail tip named differently.
	if _body_bones.is_empty() or _body_bones[_body_bones.size() - 1] < 0:
		_body_bones.append(skel.find_bone("Tail"))
	_neck_bone = skel.find_bone("Neck")
	_cache_bones.clear()
	for bone_name in ["TorsoCore", "Head", "Seg_06", "Seg_11", "Tail", "Neck"]:
		_cache_bones.append(skel.find_bone(bone_name))

func clear() -> void:
	body_radians = 0.0
	neck_radians = 0.0
	_cached_origins.clear()

func is_clear() -> bool:
	return absf(body_radians) < 0.00001 and absf(neck_radians) < 0.00001

func has_cached_origin(bone_idx: int) -> bool:
	return _cached_origins.has(bone_idx)

func get_cached_origin(bone_idx: int) -> Vector3:
	return _cached_origins.get(bone_idx, Vector3.ZERO)

func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	if absf(body_radians) > 0.00001:
		var per := body_radians / float(_body_bones.size())
		for bone in _body_bones:
			if bone >= 0:
				_rotate_bone(skel, bone, per)
	if _neck_bone >= 0 and absf(neck_radians) > 0.00001:
		_rotate_bone(skel, _neck_bone, neck_radians)
	# External readers see the unmodified animation pose, so cache the posed
	# origins here for the boss hitboxes while the coil is active.
	_cached_origins.clear()
	for bone in _cache_bones:
		if bone >= 0:
			_cached_origins[bone] = skel.get_bone_global_pose(bone).origin

func _rotate_bone(skel: Skeleton3D, bone: int, angle: float) -> void:
	var parent := skel.get_bone_parent(bone)
	if parent < 0:
		return
	var parent_pose := skel.get_bone_global_pose(parent)
	var axis := (parent_pose.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
	if axis.length_squared() < 0.5:
		return
	skel.set_bone_pose_rotation(bone, Quaternion(axis, angle) * skel.get_bone_pose_rotation(bone))
