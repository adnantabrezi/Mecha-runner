extends Node

const SHOT_DIR := "/home/adnan/.t3/userdata/providers/antigravity/ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32/antigravity-acp/brain/a16d1682-1fa9-49ed-a2af-6a2c2bb5c1c3/scratch/store_shots"

var _failures: Array[String] = []
var _gm: Node = null

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _wait_frames(n: int = 3) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.process_frame

func _snap(fname: String) -> void:
	await _wait_frames(4)
	if DisplayServer.get_name() == "headless":
		return
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(SHOT_DIR + "/" + fname)

func _find_first_active_mat(root: Node3D, mat_orig_name: String, match_substring: bool = false) -> Material:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(s)
			if orig:
				var hit := (orig.resource_name.contains(mat_orig_name)) if match_substring else (orig.resource_name == mat_orig_name)
				if hit:
					return mi.get_active_material(s)
	return null

func _find_first_mat_albedo(root: Node3D, mat_orig_name: String) -> Color:
	var act := _find_first_active_mat(root, mat_orig_name)
	if act is StandardMaterial3D:
		return (act as StandardMaterial3D).albedo_color
	return Color(-1, -1, -1)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)

	var abs_save := ProjectSettings.globalize_path(UpgradeState.SAVE_PATH)
	var had_save := FileAccess.file_exists(abs_save)
	var prev_save := FileAccess.get_file_as_bytes(abs_save) if had_save else PackedByteArray()
	if had_save:
		DirAccess.remove_absolute(abs_save)
	UpgradeState.vault_cells = 0
	UpgradeState.unlocked_skins = [VehicleSkins.DEFAULT_SKIN_ID]
	UpgradeState.equipped_skin = VehicleSkins.DEFAULT_SKIN_ID
	UpgradeState.equipped_glow = VehicleSkins.DEFAULT_GLOW_ID
	UpgradeState.has_seen_intro = true
	UpgradeState.save_all()

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	_gm = main_ps.instantiate()
	add_child(_gm)
	await _wait_frames(8)

	var menus := _gm.get("_menus") as MenusUI
	var p1 := _gm.get("_player1") as PlayerController
	_assert(menus != null and p1 != null, "MenusUI and Player1 initialized cleanly")
	menus.show_title()
	await _snap("01_title_with_store.png")

	# 1. Verify Car & Mech 2.5D angles & grounded pitch
	var car := p1.get_node("VisualRoot").get_child(0) as CarVisual3D
	var tf := p1.get_node("VisualRoot").get_child(1) as TransformerVisual3D
	var titan := p1.get_node("VisualRoot").get_child(2) as TitanVisual3D
	var ol := p1.get_node("VisualRoot").get_child(3) as OverlordVisual3D
	car.update_visual(0.05, 10.0, 0.0, true, 1.0, false)
	_assert(car.yaw_right_deg >= 82.0 and car.yaw_left_deg <= -82.0, "Car 2.5D yaw toned down (>= 82 deg)")
	_assert(absf(car._current_pitch) < 0.1, "Car grounded pitch stays flat at 0.0 deg")
	_assert(tf.yaw_right_deg >= 78.0 and titan.yaw_right_deg >= 78.0 and ol.yaw_right_deg >= 78.0, "Stage 4-6 mechs unified hero 2.5D yaw")

	# 2. Verify Combiner 2.5D angle & animation states (Idle vs Run vs Shoot)
	var giga := GigaFusionVisual3D.new()
	add_child(giga)
	await _wait_frames(2)
	_assert(giga.yaw_right_deg >= 78.0 and giga.yaw_left_deg <= -78.0, "GigaFusion Combiner 2.5D yaw fixed (>= 78 deg)")
	giga.update_visual(0.25, 0.0, 0.0, true, 1.0)
	var sh_idle := giga._shoulder_r.quaternion
	var hip_idle := giga._hip_l.quaternion
	for _i in 8:
		giga.update_visual(0.02, 11.0, 0.0, true, 1.0)
	var sh_run := giga._shoulder_r.quaternion
	var hip_run := giga._hip_l.quaternion
	_assert(not sh_idle.is_equal_approx(sh_run), "Combiner arms swing dynamically during run vs idle")
	_assert(not hip_idle.is_equal_approx(hip_run), "Combiner legs stride dynamically during run vs idle")
	giga.trigger_fire_pose()
	giga.set_aim_direction(Vector2(1.0, 0.0))
	for _i in 6:
		giga.update_visual(0.02, 11.0, 0.0, true, 1.0)
	var sh_shoot := giga._shoulder_r.quaternion
	_assert(not sh_run.is_equal_approx(sh_shoot), "Combiner shoot pose overrides run arm pose only while firing")
	giga.queue_free()

	# 3. Verify Store purchase gating, equip, glow, & save/reload persistence
	UpgradeState.vault_cells = 10
	_assert(not UpgradeState.try_buy_skin("cobalt_apex"), "Insufficient Vault Cells cleanly blocks skin purchase")
	UpgradeState.vault_cells = 300
	_assert(UpgradeState.try_buy_skin("cobalt_apex"), "Purchasing Cobalt Apex succeeds with sufficient Vault Cells")
	_assert(UpgradeState.vault_cells == 260, "Vault Cells accurately deducted (300 - 40 = 260)")
	_assert(UpgradeState.equipped_skin == "cobalt_apex" and UpgradeState.is_skin_unlocked("cobalt_apex"), "Purchased skin unlocked and equipped")
	_assert(UpgradeState.set_equipped_glow("gold"), "Free visor glow accent customization updates cleanly")

	# Reload persistence from disk
	UpgradeState.equipped_skin = VehicleSkins.DEFAULT_SKIN_ID
	UpgradeState.equipped_glow = VehicleSkins.DEFAULT_GLOW_ID
	UpgradeState.unlocked_skins = [VehicleSkins.DEFAULT_SKIN_ID]
	UpgradeState.load_all()
	_assert(UpgradeState.equipped_skin == "cobalt_apex" and UpgradeState.is_skin_unlocked("cobalt_apex") and UpgradeState.equipped_glow == "gold", "Store purchases & equipped glow persist cleanly across save/load")

	# 4. Verify equipped skin recolors ALL 6 evolution stages + P2 isolation
	_assert(_find_first_mat_albedo(car._sports_root, "Car_Paint_Red").b > 0.85, "Stage 1 Cyber Car adopts Cobalt Blue paint")
	car.set_car_stage(2)
	_assert(_find_first_mat_albedo(car._super_root, "SC_Body_Gold").b > 0.85, "Stage 2 SuperCar adopts Cobalt skin secondary blue")
	car.set_car_stage(3)
	_assert(_find_first_mat_albedo(car._super_root, "SC_Body_Gold").b > 0.85, "Stage 3 Overdrive adopts Cobalt Blue primary paint")
	_assert(_find_first_mat_albedo(tf, "Car_Paint_Red").b > 0.85, "Stage 4 Transformer Mech adopts Cobalt Blue armor")
	_assert(_find_first_mat_albedo(titan, "Titan_Armor_Crimson").b > 0.85, "Stage 5 Titan Mech adopts Cobalt Blue armor")
	_assert(_find_first_mat_albedo(ol, "Overlord_Armor_Crimson").b > 0.85, "Stage 6 Overlord Mech adopts Cobalt Blue armor")

	var p2 := PlayerController.new()
	p2.visible = false
	add_child(p2)
	p2.configure_as_p2()
	var p2_car := p2.get_node("VisualRoot").get_child(0) as CarVisual3D
	_assert(_find_first_mat_albedo(p2_car._sports_root, "Car_Paint_Red").g > _find_first_mat_albedo(p2_car._sports_root, "Car_Paint_Red").r, "P2 keeps emerald co-op contrast independent of P1 skin")
	p2.queue_free()

	# 5. Open Store UI, test Esc back-nav, stage switching 1..7, and capture visual showcase
	UpgradeState.try_buy_skin("emerald_striker")
	UpgradeState.equip_skin("cobalt_apex")
	UpgradeState.set_equipped_glow("auto")

	menus.open_store("title")
	var store := menus.get_store_panel()
	_assert(store != null and store.visible, "Store opens cleanly from Title Hub")
	store.select_skin("cobalt_apex")
	store.select_stage(1)
	await _snap("02_store_blue_s1_car.png")
	store.select_stage(2)
	await _snap("03_store_blue_s2_supercar.png")
	store.select_stage(4)
	await _snap("04_store_blue_s4_transformer.png")
	store.select_stage(5)
	await _snap("05_store_blue_s5_titan.png")
	store.select_stage(6)
	await _snap("06_store_blue_s6_overlord.png")
	store.select_stage(7)
	await _snap("07_store_blue_fusion.png")

	store.select_skin("emerald_striker")
	store.select_stage(1)
	await _snap("08_store_green_s1_car.png")
	store.select_skin("solar_gold")
	store.select_stage(6)
	await _snap("09_store_gold_s6_overlord.png")

	# 6. Verify 2 Paid Skins (Chrono Prism $1.99 & Inferno Eclipse $2.99) + Animated Shaders + Checkout
	_assert(VehicleSkins.is_paid_skin("chrono_prism") and VehicleSkins.get_price_usd("chrono_prism") == "$1.99", "Chrono Prism registered as Paid $1.99 skin")
	_assert(VehicleSkins.is_paid_skin("inferno_eclipse") and VehicleSkins.get_price_usd("inferno_eclipse") == "$2.99", "Inferno Eclipse registered as Paid $2.99 skin")
	_assert(not UpgradeState.try_buy_skin("chrono_prism"), "Vault Cells cannot unlock Paid skin directly")

	store.select_skin("chrono_prism")
	store.select_stage(1)
	await _snap("10_paid_prism_s1_car.png")
	store.select_stage(6)
	await _snap("11_paid_prism_s6_overlord.png")
	store._on_action_pressed()
	_assert(store.is_checkout_open(), "Clicking Purchase on Paid Skin opens Storefront Checkout overlay")
	_assert(menus.handle_cancel_if_submodal() and not store.is_checkout_open() and store.visible, "Esc cancels Checkout overlay first while keeping Store open")

	store.open_checkout_for_selected()
	_assert(store.confirm_paid_purchase(), "Confirming Chrono Prism paid checkout unlocks and equips it")
	_assert(UpgradeState.is_skin_unlocked("chrono_prism") and UpgradeState.equipped_skin == "chrono_prism", "Chrono Prism unlocked and equipped in UpgradeState")

	_assert(_find_first_active_mat(car._sports_root, "Car_Paint_Red") is ShaderMaterial, "Stage 1 Cyber Car uses animated ShaderMaterial for Chrono Prism")
	car.set_car_stage(2)
	_assert(_find_first_active_mat(car._super_root, "SC_Body_Gold") is ShaderMaterial, "Stage 2 SuperCar uses animated ShaderMaterial for Chrono Prism")
	car.set_car_stage(3)
	_assert(_find_first_active_mat(car._super_root, "SC_Body_Gold") is ShaderMaterial, "Stage 3 Overdrive uses animated ShaderMaterial for Chrono Prism")
	_assert(_find_first_active_mat(tf, "Car_Paint_Red") is ShaderMaterial, "Stage 4 Transformer uses animated ShaderMaterial for Chrono Prism")
	_assert(_find_first_active_mat(titan, "Titan_Armor_Crimson") is ShaderMaterial, "Stage 5 Titan uses animated ShaderMaterial for Chrono Prism")
	_assert(_find_first_active_mat(ol, "Overlord_Armor_Crimson") is ShaderMaterial, "Stage 6 Overlord uses animated ShaderMaterial for Chrono Prism")

	var paid_giga := GigaFusionVisual3D.new()
	add_child(paid_giga)
	paid_giga.apply_skin("inferno_eclipse", "auto")
	_assert(_find_first_active_mat(paid_giga, "Red_Secondary", true) is ShaderMaterial or _find_first_active_mat(paid_giga, "AutoPaint", true) is ShaderMaterial, "Combiner P1 uses ShaderMaterial for Inferno Eclipse")
	paid_giga.apply_skin("cobalt_apex", "auto")
	_assert(_find_first_active_mat(paid_giga, "Red_Secondary", true) is StandardMaterial3D, "Combiner restores StandardMaterial3D cleanly when switching back from Paid shader skin")
	paid_giga.queue_free()

	store.select_skin("inferno_eclipse")
	store.select_stage(1)
	store.open_checkout_for_selected()
	await _snap("12_paid_checkout_inferno.png")
	_assert(store.confirm_paid_purchase(), "Confirming Inferno Eclipse paid checkout unlocks and equips it")
	await _snap("13_paid_inferno_s1_car.png")
	store.select_stage(5)
	await _snap("14_paid_inferno_s5_titan.png")
	store.select_stage(7)
	await _snap("15_paid_inferno_fusion.png")

	# Reload persistence verification for Paid skins
	UpgradeState.equipped_skin = VehicleSkins.DEFAULT_SKIN_ID
	UpgradeState.unlocked_skins = [VehicleSkins.DEFAULT_SKIN_ID]
	UpgradeState.load_all()
	_assert(UpgradeState.is_skin_unlocked("chrono_prism") and UpgradeState.is_skin_unlocked("inferno_eclipse") and UpgradeState.equipped_skin == "inferno_eclipse", "Both Paid skins survive save/load reload")

	_assert(menus.handle_cancel_if_submodal() and not store.visible and menus.get("_title_panel").visible, "Esc closes Store cleanly and returns to Title Hub")

	menus.open_store("hangar")
	_assert(store.visible, "Store opens from Hangar")
	_assert(menus.handle_cancel_if_submodal() and not store.visible and menus.get("_hangar_panel").visible, "Closing Store from Hangar returns cleanly to Hangar")

	# Restore user's original save file
	if had_save:
		var fw := FileAccess.open(abs_save, FileAccess.WRITE)
		fw.store_buffer(prev_save)
		fw.close()
	elif FileAccess.file_exists(abs_save):
		DirAccess.remove_absolute(abs_save)
	UpgradeState.vault_cells = 0
	UpgradeState.unlocked_skins = [VehicleSkins.DEFAULT_SKIN_ID]
	UpgradeState.equipped_skin = VehicleSkins.DEFAULT_SKIN_ID
	UpgradeState.equipped_glow = VehicleSkins.DEFAULT_GLOW_ID
	UpgradeState.load_all()

	print("=== STORE & VISUALS SUMMARY: %d failures ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
