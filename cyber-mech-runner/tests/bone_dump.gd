extends SceneTree

func _initialize() -> void:
	var model := SciFiVisual3D.instantiate_model("CrimsonWyrmBoss")
	var skel: Skeleton3D = model.find_child("Skeleton3D", true, false)
	for i in skel.get_bone_count():
		print(i, " ", skel.get_bone_name(i), " parent=", skel.get_bone_parent(i), " pos=", skel.get_bone_rest(i).origin)
	quit()
