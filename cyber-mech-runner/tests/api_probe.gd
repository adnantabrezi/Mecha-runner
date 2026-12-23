extends SceneTree

func _initialize() -> void:
	print("SkeletonModifier3D exists: ", ClassDB.class_exists("SkeletonModifier3D"))
	for m in ClassDB.class_get_method_list("SkeletonModifier3D", true):
		print(m["name"], " ", m["args"])
	print("--- Skeleton3D bone pose methods")
	for m in ClassDB.class_get_method_list("Skeleton3D", true):
		if "bone_pose" in m["name"] or "global_pose" in m["name"]:
			print(m["name"], " ", m["args"])
	quit()
