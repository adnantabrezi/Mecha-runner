extends SceneTree

func _initialize() -> void:
	var model := SciFiVisual3D.instantiate_model("VoidHarvesterBoss")
	model.scale = Vector3.ONE * (5.4 / 6.88)
	var skel: Skeleton3D = model.find_child("Skeleton3D", true, false)
	for i in skel.get_bone_count():
		var rest := skel.get_bone_global_rest(i)
		print(i, " ", skel.get_bone_name(i), " parent=", skel.get_bone_parent(i), " rest_origin=", rest.origin)
	quit()
