extends SceneTree

func _initialize() -> void:
	var model := SciFiVisual3D.instantiate_model("VoidHarvesterBoss")
	model.scale = Vector3.ONE * (5.4 / 6.88)
	root.add_child(model)
	var skel: Skeleton3D = model.find_child("Skeleton3D", true, false)
	print("skeleton transform: ", skel.transform, " global: ", skel.global_transform)

	var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	anim.play("IdleHover", 0.0)
	anim.seek(0.2, true)

	await process_frame
	await process_frame

	var aabb := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := mi as MeshInstance3D
		if mesh_inst.mesh == null:
			continue
		var xf := mesh_inst.global_transform
		var box := xf * mesh_inst.get_aabb()
		if first:
			aabb = box
			first = false
		else:
			aabb = aabb.merge(box)
	print("combined world AABB (boss local): ", aabb)
	for bn in ["TorsoUpper", "Head", "OrbitalCannon", "TailOrb"]:
		var bi := skel.find_bone(bn)
		var pose := skel.get_bone_global_pose(bi)
		print(bn, " pose_origin=", pose.origin, " world=", skel.global_transform * pose.origin)
	quit()
