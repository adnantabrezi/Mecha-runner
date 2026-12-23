class_name VehicleStorePanel
extends Control

## Cyber Garage & Skin Store modal: live 3D SubViewport turntable across all 6 evolution stages + Co-op Combiner,
## customizable chassis color skins unlocked via Vault Cells, and customizable visor/thruster glow accents.

signal closed

const STAGE_SPECS: Array[Dictionary] = [
	{ "stage": 1, "tab": "S1 CAR", "title": "STAGE 1 // CYBER CAR", "tag": "HIGH-SPEED RECON CHASSIS", "target_y": 0.34, "cam_y": 0.88, "cam_z": 3.15, "anchor_y": 0.36 },
	{ "stage": 2, "tab": "S2 SUPER", "title": "STAGE 2 // SUPER CAR", "tag": "TURBO ARMED ROOF CANNON", "target_y": 0.36, "cam_y": 0.92, "cam_z": 3.25, "anchor_y": 0.36 },
	{ "stage": 3, "tab": "S3 OVERDRV", "title": "STAGE 3 // OVERDRIVE CAR", "tag": "APEX HYPERCAR INTERCEPTOR", "target_y": 0.36, "cam_y": 0.92, "cam_z": 3.25, "anchor_y": 0.36 },
	{ "stage": 4, "tab": "S4 TF", "title": "STAGE 4 // TRANSFORMER MECH", "tag": "BIPEDAL ASSAULT FORM", "target_y": 0.72, "cam_y": 1.12, "cam_z": 4.10, "anchor_y": 0.58 },
	{ "stage": 5, "tab": "S5 TITAN", "title": "STAGE 5 // TITAN MECH", "tag": "V-WING AIRBURST JUGGERNAUT", "target_y": 0.98, "cam_y": 1.48, "cam_z": 5.30, "anchor_y": 0.74 },
	{ "stage": 6, "tab": "S6 OVERLRD", "title": "STAGE 6 // OVERLORD MECH", "tag": "OMEGA REACTOR SUPREME", "target_y": 1.10, "cam_y": 1.62, "cam_z": 5.95, "anchor_y": 0.78 },
	{ "stage": 7, "tab": "FUSION", "title": "CO-OP // GIGA-FUSION MECH", "tag": "DUAL-PILOT COMBINER FORM", "target_y": 1.32, "cam_y": 1.88, "cam_z": 6.80, "anchor_y": 1.23 },
]

var _vault_lbl: Label
var _stage_title_lbl: Label
var _stage_tag_lbl: Label
var _selected_title_lbl: Label
var _selected_sub_lbl: Label
var _action_btn: Button
var _spin_btn: Button
var _auto_evolve_btn: Button

var _iap_panel: Control
var _iap_title_lbl: Label
var _iap_desc_lbl: Label
var _iap_confirm_btn: Button

var _stage_btns: Array[Button] = []
var _glow_btns: Dictionary = {} # glow_id -> Button
var _skin_cards: Array[Dictionary] = []

var _vp_container: SubViewportContainer
var _viewport: SubViewport
var _cam: Camera3D
var _turntable: Node3D
var _model_anchor: Node3D
var _car_vis: CarVisual3D
var _tf_vis: TransformerVisual3D
var _titan_vis: TitanVisual3D
var _overlord_vis: OverlordVisual3D
var _giga_vis: GigaFusionVisual3D
var _pedestal_mat: StandardMaterial3D

var _preview_skin_id: String = VehicleSkins.DEFAULT_SKIN_ID
var _preview_glow_id: String = VehicleSkins.DEFAULT_GLOW_ID
var _preview_stage: int = 1
var _auto_spin: bool = true
var _auto_evolve: bool = false
var _evolve_timer: float = 0.0
var _turntable_yaw_deg: float = -24.0
var _dragging: bool = false

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_build_3d_preview()
	UpgradeState.vault_changed.connect(_refresh_ui)
	UpgradeState.skin_changed.connect(_refresh_ui)
	visible = false

func open_menu(initial_stage: int = 1) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview_skin_id = UpgradeState.equipped_skin
	_preview_glow_id = UpgradeState.equipped_glow
	_preview_stage = clampi(initial_stage, 1, 7)
	_auto_evolve = false
	_evolve_timer = 0.0
	_turntable_yaw_deg = -40.0
	if _iap_panel:
		_iap_panel.visible = false
	visible = true
	if _viewport:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_apply_preview_stage(_preview_stage)
	_apply_preview_skin()
	_refresh_ui()

func close_menu() -> void:
	if _iap_panel:
		_iap_panel.visible = false
	visible = false
	_auto_evolve = false
	if _viewport:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	closed.emit()

func is_checkout_open() -> bool:
	return _iap_panel != null and _iap_panel.visible

func close_checkout() -> void:
	if _iap_panel:
		_iap_panel.visible = false

var _play_billing: Object = null
var _pending_play_skin_id: String = ""

func _ensure_play_billing() -> Object:
	if _play_billing != null:
		return _play_billing
	if OS.has_feature("android") and Engine.has_singleton("GodotGooglePlayBilling"):
		_play_billing = Engine.get_singleton("GodotGooglePlayBilling")
		if _play_billing.has_signal("purchases_updated"):
			_play_billing.connect("purchases_updated", Callable(self, "_on_play_purchases_updated"))
		if _play_billing.has_method("startConnection"):
			_play_billing.call("startConnection")
	return _play_billing

func _on_play_purchases_updated(purchases: Array) -> void:
	for p in purchases:
		if p is Dictionary:
			var sku := str(p.get("sku", ""))
			for sk in VehicleSkins.SKIN_CATALOG:
				if str(sk.get("product_id", "")) == sku:
					UpgradeState.complete_paid_skin_purchase(str(sk["id"]))
					UpgradeState.set_equipped_glow(_preview_glow_id)
					RetroAudio.play_powerup()
					if _iap_panel:
						_iap_panel.visible = false
					_apply_preview_skin()
					_refresh_ui()
					return

func open_checkout_for_selected() -> void:
	if _iap_panel == null or not VehicleSkins.is_paid_skin(_preview_skin_id):
		return
	var cur := VehicleSkins.get_skin(_preview_skin_id)
	var price := VehicleSkins.get_price_usd(_preview_skin_id)
	var badge := VehicleSkins.get_badge(_preview_skin_id)
	var pb := _ensure_play_billing()
	var mode_note := "(Google Play Billing Ready)" if pb != null else "(Preview Storefront Unlock — No Real Charge)"
	_iap_title_lbl.text = "PREMIUM STORE CHECKOUT // %s" % badge
	_iap_desc_lbl.text = "%s (%s)\n%s\n\nIncludes animated custom 3D shader effects across Car, SuperCar, Overdrive, Transformer, Titan, Overlord & Co-op Combiner.\n%s" % [
		str(cur["name"]), price, str(cur["subtitle"]), mode_note
	]
	_iap_confirm_btn.text = "CONFIRM PURCHASE (%s)" % price
	_iap_panel.visible = true

func confirm_paid_purchase() -> bool:
	if not VehicleSkins.is_paid_skin(_preview_skin_id):
		return false
	var pb := _ensure_play_billing()
	if pb != null and pb.has_method("purchase") and pb.has_method("isReady") and bool(pb.call("isReady")):
		var sk := VehicleSkins.get_skin(_preview_skin_id)
		var pid := str(sk.get("product_id", ""))
		if pid != "":
			_pending_play_skin_id = _preview_skin_id
			pb.call("purchase", pid)
			return true
	if UpgradeState.complete_paid_skin_purchase(_preview_skin_id):
		UpgradeState.set_equipped_glow(_preview_glow_id)
		RetroAudio.play_powerup()
		if _iap_panel:
			_iap_panel.visible = false
		_apply_preview_skin()
		_refresh_ui()
		return true
	return false

func select_stage(stage: int) -> void:
	_preview_stage = clampi(stage, 1, 7)
	_evolve_timer = 0.0
	_apply_preview_stage(_preview_stage)
	_refresh_ui()

func select_skin(skin_id: String) -> void:
	if not VehicleSkins.has_skin(skin_id):
		return
	_preview_skin_id = skin_id
	_apply_preview_skin()
	_refresh_ui()

func select_glow(glow_id: String) -> void:
	if not VehicleSkins.has_glow(glow_id):
		return
	_preview_glow_id = glow_id
	if UpgradeState.is_skin_unlocked(_preview_skin_id) and UpgradeState.equipped_skin == _preview_skin_id:
		UpgradeState.set_equipped_glow(glow_id)
	_apply_preview_skin()
	_refresh_ui()

func get_preview_skin_id() -> String:
	return _preview_skin_id

func get_preview_glow_id() -> String:
	return _preview_glow_id

func get_preview_stage() -> int:
	return _preview_stage

func _process(delta: float) -> void:
	if not visible:
		return
	var dt := clampf(delta, 0.0, 0.05)
	if _auto_spin and not _dragging and _turntable:
		_turntable_yaw_deg = fmod(_turntable_yaw_deg + dt * 26.0, 360.0)
	if _turntable:
		_turntable.rotation_degrees.y = _turntable_yaw_deg

	if _auto_evolve:
		_evolve_timer += dt
		if _evolve_timer >= 2.0:
			_evolve_timer = 0.0
			var next_s := (_preview_stage % 6) + 1
			_preview_stage = next_s
			_apply_preview_stage(_preview_stage)
			_refresh_ui()

	# Keep active model lightly breathing in preview
	if _preview_stage <= 3 and _car_vis and _car_vis.visible:
		_car_vis.update_visual(dt, 0.0, 0.0, true, 1.0, false)
	elif _preview_stage == 4 and _tf_vis and _tf_vis.visible:
		_tf_vis.update_visual(dt, 0.0, 0.0, true, 1.0, false)
	elif _preview_stage == 5 and _titan_vis and _titan_vis.visible:
		_titan_vis.update_visual(dt, 0.0, 0.0, true, 1.0, false)
	elif _preview_stage == 6 and _overlord_vis and _overlord_vis.visible:
		_overlord_vis.update_visual(dt, 0.0, 0.0, true, 1.0, false)
	elif _preview_stage == 7 and _giga_vis and _giga_vis.visible:
		_giga_vis.update_visual(dt, 0.0, 0.0, true, 1.0)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = CyberUIStyle.BACKDROP_SCRIM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1080, 616)
	card.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.03, 0.06, 0.14, 0.92), CyberUIStyle.CYAN_BORDER, 10, 2))
	center.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	card.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_v.add_child(hdr)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	hdr.add_child(title_box)
	title_box.add_child(CyberUIStyle.make_label("CYBER GARAGE // SKIN & EVOLUTION STORE", 24, CyberUIStyle.CYAN_BRIGHT, true))
	title_box.add_child(CyberUIStyle.make_label("CUSTOMIZE CAR & MECH PAINTS ACROSS ALL 6 EVOLUTION STAGES", 12, Color(0.72, 0.86, 0.98), false))

	var vault_badge := PanelContainer.new()
	vault_badge.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 6, 1))
	hdr.add_child(vault_badge)
	_vault_lbl = CyberUIStyle.make_label("VAULT: 0 CELLS", 15, CyberUIStyle.GOLD_RIM, true, HORIZONTAL_ALIGNMENT_CENTER)
	vault_badge.add_child(_vault_lbl)

	var close_btn := Button.new()
	close_btn.text = "BACK"
	close_btn.custom_minimum_size = Vector2(116, 42)
	CyberUIStyle.style_button(close_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 15)
	close_btn.pressed.connect(close_menu)
	hdr.add_child(close_btn)

	# Main split body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root_v.add_child(body)

	# Left Showcase
	var left_v := VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(548, 490)
	left_v.add_theme_constant_override("separation", 8)
	body.add_child(left_v)

	var vp_frame := PanelContainer.new()
	vp_frame.custom_minimum_size = Vector2(548, 326)
	vp_frame.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.02, 0.04, 0.10, 0.96), CyberUIStyle.CYAN_BORDER, 8, 2))
	left_v.add_child(vp_frame)

	var vp_stack := Control.new()
	vp_stack.custom_minimum_size = Vector2(512, 298)
	vp_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_frame.add_child(vp_stack)

	_vp_container = SubViewportContainer.new()
	_vp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_container.stretch = true
	_vp_container.gui_input.connect(_on_preview_gui_input)
	vp_stack.add_child(_vp_container)

	_viewport = SubViewport.new()
	_viewport.size = Vector2i(512, 298)
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.msaa_3d = Viewport.MSAA_2X
	_vp_container.add_child(_viewport)

	# Overlay stage info & spin toggle inside viewport corner
	var ov_top := VBoxContainer.new()
	ov_top.set_anchors_preset(Control.PRESET_TOP_LEFT)
	ov_top.offset_left = 10
	ov_top.offset_top = 8
	ov_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp_stack.add_child(ov_top)
	_stage_title_lbl = CyberUIStyle.make_label("STAGE 1 // CYBER CAR", 15, CyberUIStyle.CYAN_BRIGHT, true)
	ov_top.add_child(_stage_title_lbl)
	_stage_tag_lbl = CyberUIStyle.make_label("HIGH-SPEED RECON CHASSIS", 11, Color(0.76, 0.88, 0.98), false)
	ov_top.add_child(_stage_tag_lbl)

	var ov_btns := HBoxContainer.new()
	ov_btns.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ov_btns.offset_left = -210
	ov_btns.offset_right = -8
	ov_btns.offset_top = 8
	ov_btns.alignment = BoxContainer.ALIGNMENT_END
	ov_btns.add_theme_constant_override("separation", 6)
	vp_stack.add_child(ov_btns)

	_spin_btn = Button.new()
	_spin_btn.text = "SPIN: ON"
	_spin_btn.custom_minimum_size = Vector2(90, 28)
	CyberUIStyle.style_button(_spin_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 11)
	_spin_btn.pressed.connect(func():
		_auto_spin = not _auto_spin
		_refresh_ui()
	)
	ov_btns.add_child(_spin_btn)

	_auto_evolve_btn = Button.new()
	_auto_evolve_btn.text = "EVOLVE: OFF"
	_auto_evolve_btn.custom_minimum_size = Vector2(106, 28)
	CyberUIStyle.style_button(_auto_evolve_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 11)
	_auto_evolve_btn.pressed.connect(func():
		_auto_evolve = not _auto_evolve
		_evolve_timer = 0.0
		if _auto_evolve and _preview_stage > 6:
			select_stage(1)
		_refresh_ui()
	)
	ov_btns.add_child(_auto_evolve_btn)

	# Evolution Stage tabs
	left_v.add_child(CyberUIStyle.make_label("PREVIEW EVOLUTION STAGE (DRAG 3D VIEW TO ROTATE)", 11, Color(0.68, 0.85, 0.98), true))
	var st_row := HBoxContainer.new()
	st_row.add_theme_constant_override("separation", 5)
	left_v.add_child(st_row)
	for spec in STAGE_SPECS:
		var st_num: int = int(spec["stage"])
		var b := Button.new()
		b.text = str(spec["tab"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(68, 34)
		CyberUIStyle.style_button(b, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 11)
		b.pressed.connect(func():
			_auto_evolve = false
			select_stage(st_num)
		)
		st_row.add_child(b)
		_stage_btns.append(b)

	# Glow / Visor Accent customization row
	left_v.add_child(CyberUIStyle.make_label("VISOR & THRUSTER ENERGY ACCENT (FREE CUSTOMIZATION)", 11, Color(0.68, 0.85, 0.98), true))
	var glow_row := HBoxContainer.new()
	glow_row.add_theme_constant_override("separation", 6)
	left_v.add_child(glow_row)
	for gspec in VehicleSkins.GLOW_PRESETS:
		var gid: String = str(gspec["id"])
		var gb := Button.new()
		gb.text = str(gspec["name"])
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gb.custom_minimum_size = Vector2(82, 32)
		CyberUIStyle.style_button(gb, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 10)
		gb.pressed.connect(func(): select_glow(gid))
		glow_row.add_child(gb)
		_glow_btns[gid] = gb

	# Right Skin Selection Catalog
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	body.add_child(right_v)

	right_v.add_child(CyberUIStyle.make_label("CHASSIS PAINT COLLECTION (%d SKINS)" % VehicleSkins.SKIN_CATALOG.size(), 14, CyberUIStyle.CYAN_BRIGHT, true))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_v.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)

	for sk in VehicleSkins.SKIN_CATALOG:
		var sid: String = str(sk["id"])
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.custom_minimum_size = Vector2(216, 62)
		grid.add_child(pc)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		pc.add_child(cv)

		var top_line := HBoxContainer.new()
		top_line.add_theme_constant_override("separation", 6)
		cv.add_child(top_line)

		# Swatch pill (Primary + Stage 2 + Glow)
		var sw_row := HBoxContainer.new()
		sw_row.add_theme_constant_override("separation", 2)
		top_line.add_child(sw_row)
		for col_key in ["primary", "stage2_paint", "glow"]:
			var cr := ColorRect.new()
			cr.color = sk[col_key] as Color
			cr.custom_minimum_size = Vector2(9 if col_key != "primary" else 14, 15)
			sw_row.add_child(cr)

		var name_lbl := CyberUIStyle.make_label(str(sk["name"]), 12, Color.WHITE, true)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_line.add_child(name_lbl)

		var badge_txt := str(sk.get("badge", ""))
		if badge_txt != "":
			var badge_col := Color(0.98, 0.42, 1.0) if bool(sk.get("paid", false)) else CyberUIStyle.CYAN_BRIGHT
			var p_badge := CyberUIStyle.make_label(badge_txt, 10, badge_col, true)
			top_line.add_child(p_badge)

		var bot_line := HBoxContainer.new()
		bot_line.add_theme_constant_override("separation", 6)
		cv.add_child(bot_line)

		var status_lbl := CyberUIStyle.make_label("OWNED", 11, CyberUIStyle.EMERALD_RIM, true)
		status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bot_line.add_child(status_lbl)

		var pick_btn := Button.new()
		pick_btn.text = "PREVIEW"
		pick_btn.custom_minimum_size = Vector2(82, 24)
		CyberUIStyle.style_button(pick_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 10)
		pick_btn.pressed.connect(func(): select_skin(sid))
		bot_line.add_child(pick_btn)

		_skin_cards.append({
			"id": sid,
			"panel": pc,
			"name_lbl": name_lbl,
			"status_lbl": status_lbl,
			"pick_btn": pick_btn,
		})

	# Selected info + main CTA bar
	var footer := PanelContainer.new()
	footer.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.05, 0.11, 0.22, 0.80), CyberUIStyle.CYAN_BORDER, 8, 2))
	right_v.add_child(footer)

	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 6)
	footer.add_child(fv)

	_selected_title_lbl = CyberUIStyle.make_label("CRIMSON ZERO", 16, Color.WHITE, true)
	fv.add_child(_selected_title_lbl)
	_selected_sub_lbl = CyberUIStyle.make_label("FACTORY OVERDRIVE EDITION", 12, Color(0.75, 0.88, 1.0), false)
	fv.add_child(_selected_sub_lbl)

	_action_btn = Button.new()
	_action_btn.text = "EQUIPPED"
	_action_btn.custom_minimum_size = Vector2(360, 44)
	CyberUIStyle.style_button(_action_btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 15)
	_action_btn.pressed.connect(_on_action_pressed)
	fv.add_child(_action_btn)

	_build_iap_checkout_modal()

func _build_iap_checkout_modal() -> void:
	_iap_panel = Control.new()
	_iap_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_iap_panel.visible = false
	add_child(_iap_panel)

	var scrim := ColorRect.new()
	scrim.color = Color(0.01, 0.02, 0.06, 0.72)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_iap_panel.add_child(scrim)

	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_iap_panel.add_child(c)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(540, 290)
	box.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.06, 0.05, 0.16, 0.97), Color(0.94, 0.36, 1.00), 10, 2))
	c.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(v)

	_iap_title_lbl = CyberUIStyle.make_label("PREMIUM STORE CHECKOUT", 20, Color(0.98, 0.56, 1.00), true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_iap_title_lbl)

	_iap_desc_lbl = CyberUIStyle.make_label("", 14, Color(0.92, 0.96, 1.0), false, HORIZONTAL_ALIGNMENT_CENTER)
	_iap_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_iap_desc_lbl.custom_minimum_size = Vector2(480, 108)
	v.add_child(_iap_desc_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)

	_iap_confirm_btn = Button.new()
	_iap_confirm_btn.text = "CONFIRM PURCHASE"
	_iap_confirm_btn.custom_minimum_size = Vector2(240, 44)
	CyberUIStyle.style_button(_iap_confirm_btn, CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 14)
	_iap_confirm_btn.pressed.connect(func(): confirm_paid_purchase())
	row.add_child(_iap_confirm_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "CANCEL"
	cancel_btn.custom_minimum_size = Vector2(140, 44)
	CyberUIStyle.style_button(cancel_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)
	cancel_btn.pressed.connect(func(): close_checkout())
	row.add_child(cancel_btn)

func _build_3d_preview() -> void:
	var wroot := Node3D.new()
	wroot.name = "StorePreviewRoot"
	_viewport.add_child(wroot)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.05, 0.11)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.84, 1.0)
	e.ambient_light_energy = 0.85
	env.environment = e
	wroot.add_child(env)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-38.0, 28.0, 0.0)
	key_light.light_energy = 1.65
	wroot.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(20.0, -145.0, 0.0)
	rim_light.light_color = Color(0.45, 0.85, 1.0)
	rim_light.light_energy = 0.85
	wroot.add_child(rim_light)

	_cam = Camera3D.new()
	_cam.fov = 36.0
	_cam.position = Vector3(0.0, 0.85, 3.2)
	wroot.add_child(_cam)
	_cam.make_current()

	_turntable = Node3D.new()
	_turntable.name = "Turntable"
	wroot.add_child(_turntable)

	# Glowing turntable base
	_pedestal_mat = StandardMaterial3D.new()
	_pedestal_mat.albedo_color = Color(0.07, 0.12, 0.22)
	_pedestal_mat.metallic = 0.45
	_pedestal_mat.roughness = 0.30
	_pedestal_mat.emission_enabled = true
	_pedestal_mat.emission = Color(0.14, 0.85, 1.0)
	_pedestal_mat.emission_energy_multiplier = 0.45
	var ped := SciFiVisual3D.make_cylinder(1.25, 0.10, _pedestal_mat, false)
	ped.position = Vector3(0.0, -0.05, 0.0)
	_turntable.add_child(ped)

	_model_anchor = Node3D.new()
	_model_anchor.name = "ModelAnchor"
	_turntable.add_child(_model_anchor)

	_car_vis = CarVisual3D.new()
	_model_anchor.add_child(_car_vis)

	_tf_vis = TransformerVisual3D.new()
	_tf_vis.visible = false
	_model_anchor.add_child(_tf_vis)

	_titan_vis = TitanVisual3D.new()
	_titan_vis.visible = false
	_model_anchor.add_child(_titan_vis)

	_overlord_vis = OverlordVisual3D.new()
	_overlord_vis.visible = false
	_model_anchor.add_child(_overlord_vis)

	_giga_vis = GigaFusionVisual3D.new()
	_giga_vis.visible = false
	_giga_vis._transform_pop_timer = 0.0
	_model_anchor.add_child(_giga_vis)

func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_turntable_yaw_deg = fmod(_turntable_yaw_deg + mm.relative.x * 0.65, 360.0)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_turntable_yaw_deg = fmod(_turntable_yaw_deg + sd.relative.x * 0.65, 360.0)

func _apply_preview_stage(stage: int) -> void:
	var spec: Dictionary = STAGE_SPECS[clampi(stage - 1, 0, STAGE_SPECS.size() - 1)]
	if _model_anchor:
		_model_anchor.position = Vector3(0.0, float(spec["anchor_y"]), 0.0)
	if _cam:
		var target_y := float(spec["target_y"])
		var cam_y := float(spec["cam_y"])
		var cam_z := float(spec["cam_z"])
		_cam.position = Vector3(0.0, cam_y, cam_z)
		_cam.look_at(Vector3(0.0, target_y, 0.0), Vector3.UP)
	if _car_vis:
		_car_vis.visible = (stage <= 3)
		if stage <= 3:
			_car_vis.set_car_stage(stage)
			_car_vis.sync_facing_immediate(1.0)
	if _tf_vis:
		_tf_vis.visible = (stage == 4)
		if stage == 4:
			_tf_vis.sync_facing_immediate(1.0)
	if _titan_vis:
		_titan_vis.visible = (stage == 5)
		if stage == 5:
			_titan_vis.sync_facing_immediate(1.0)
	if _overlord_vis:
		_overlord_vis.visible = (stage == 6)
		if stage == 6:
			_overlord_vis.sync_facing_immediate(1.0)
	if _giga_vis:
		_giga_vis.visible = (stage == 7)
		if stage == 7:
			_giga_vis._transform_pop_timer = 0.0
			_giga_vis.sync_facing_immediate(1.0)
	if _stage_title_lbl:
		_stage_title_lbl.text = str(spec["title"])
	if _stage_tag_lbl:
		_stage_tag_lbl.text = str(spec["tag"])

func _apply_preview_skin() -> void:
	if _car_vis: _car_vis.apply_skin(_preview_skin_id, _preview_glow_id)
	if _tf_vis: _tf_vis.apply_skin(_preview_skin_id, _preview_glow_id)
	if _titan_vis: _titan_vis.apply_skin(_preview_skin_id, _preview_glow_id)
	if _overlord_vis: _overlord_vis.apply_skin(_preview_skin_id, _preview_glow_id)
	if _giga_vis: _giga_vis.apply_skin(_preview_skin_id, _preview_glow_id)
	if _pedestal_mat:
		_pedestal_mat.emission = VehicleSkins.get_effective_glow(_preview_skin_id, _preview_glow_id)

func _on_action_pressed() -> void:
	if UpgradeState.is_skin_unlocked(_preview_skin_id):
		if UpgradeState.equipped_skin != _preview_skin_id or UpgradeState.equipped_glow != _preview_glow_id:
			UpgradeState.equip_skin(_preview_skin_id)
			UpgradeState.set_equipped_glow(_preview_glow_id)
			RetroAudio.play_powerup()
	elif VehicleSkins.is_paid_skin(_preview_skin_id):
		open_checkout_for_selected()
	else:
		if UpgradeState.try_buy_skin(_preview_skin_id):
			UpgradeState.set_equipped_glow(_preview_glow_id)
			RetroAudio.play_powerup()
		else:
			RetroAudio.play_bump()
	_refresh_ui()

func _refresh_ui() -> void:
	if _vault_lbl == null:
		return
	_vault_lbl.text = "VAULT: %d CELLS" % UpgradeState.vault_cells
	if _spin_btn:
		_spin_btn.text = "SPIN: ON" if _auto_spin else "SPIN: OFF"
	if _auto_evolve_btn:
		_auto_evolve_btn.text = "EVOLVE: ON" if _auto_evolve else "EVOLVE: OFF"
		if _auto_evolve:
			CyberUIStyle.style_button(_auto_evolve_btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 11)
		else:
			CyberUIStyle.style_button(_auto_evolve_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 11)

	for i in _stage_btns.size():
		var sb := _stage_btns[i]
		var active := ((i + 1) == _preview_stage)
		if active:
			CyberUIStyle.style_button(sb, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BRIGHT, 11)
		else:
			CyberUIStyle.style_button(sb, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 11)

	for gid_var in _glow_btns.keys():
		var gid := str(gid_var)
		var gb := _glow_btns[gid_var] as Button
		if gid == _preview_glow_id:
			CyberUIStyle.style_button(gb, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 10)
		else:
			CyberUIStyle.style_button(gb, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 10)

	for c in _skin_cards:
		var sid: String = str(c["id"])
		var sk := VehicleSkins.get_skin(sid)
		var is_paid := VehicleSkins.is_paid_skin(sid)
		var unlocked := UpgradeState.is_skin_unlocked(sid)
		var equipped := (UpgradeState.equipped_skin == sid)
		var selected := (_preview_skin_id == sid)
		var pc := c["panel"] as PanelContainer
		var st_lbl := c["status_lbl"] as Label
		var pick_btn := c["pick_btn"] as Button

		if equipped:
			st_lbl.text = "EQUIPPED"
			st_lbl.add_theme_color_override("font_color", CyberUIStyle.GOLD_RIM)
		elif unlocked:
			st_lbl.text = "OWNED"
			st_lbl.add_theme_color_override("font_color", CyberUIStyle.EMERALD_RIM)
		elif is_paid:
			st_lbl.text = "PAID • %s" % VehicleSkins.get_price_usd(sid)
			st_lbl.add_theme_color_override("font_color", Color(0.98, 0.45, 1.0))
		else:
			var cost: int = int(sk["cost"])
			st_lbl.text = "%d CELLS" % cost
			st_lbl.add_theme_color_override("font_color", Color(0.88, 0.92, 1.0) if UpgradeState.vault_cells >= cost else Color(1.0, 0.45, 0.48))

		var base_fill := Color(0.14, 0.08, 0.24, 0.72) if is_paid else CyberUIStyle.TEAL_CARD_FILL
		var fill := Color(0.09, 0.30, 0.42, 0.85) if selected else base_fill
		var default_border := Color(0.84, 0.30, 0.98, 0.88) if is_paid else CyberUIStyle.CYAN_BORDER
		var border := CyberUIStyle.GOLD_RIM if equipped else (CyberUIStyle.CYAN_BRIGHT if selected else default_border)
		var sb := CyberUIStyle.make_panel_box(fill, border, 6, 3 if selected else 2)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		pc.add_theme_stylebox_override("panel", sb)
		pick_btn.text = "VIEWING" if selected else ("SELECT" if unlocked else "PREVIEW")

	var cur := VehicleSkins.get_skin(_preview_skin_id)
	_selected_title_lbl.text = "%s (%s)" % [str(cur["name"]), str(cur["subtitle"])]
	var unlocked_sel := UpgradeState.is_skin_unlocked(_preview_skin_id)
	var paid_sel := VehicleSkins.is_paid_skin(_preview_skin_id)
	var eq_sel := (UpgradeState.equipped_skin == _preview_skin_id and UpgradeState.equipped_glow == _preview_glow_id)
	if eq_sel:
		_selected_sub_lbl.text = "ACTIVE ON YOUR CAR & ALL 6 EVOLUTION STAGES"
		_action_btn.text = "CURRENTLY EQUIPPED"
		_action_btn.disabled = true
	elif unlocked_sel:
		_selected_sub_lbl.text = "UNLOCKED • APPLIES TO CAR, SUPER, OVERDRIVE & ALL MECHS"
		_action_btn.text = "EQUIP SKIN"
		_action_btn.disabled = false
		CyberUIStyle.style_button(_action_btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 15)
	elif paid_sel:
		var price := VehicleSkins.get_price_usd(_preview_skin_id)
		var badge := VehicleSkins.get_badge(_preview_skin_id)
		_selected_sub_lbl.text = "%s EDITION • ANIMATED SHADER FX ACROSS ALL 6 EVOLUTION STAGES" % badge
		_action_btn.text = "PURCHASE PAID SKIN (%s)" % price
		_action_btn.disabled = false
		CyberUIStyle.style_button(_action_btn, Color(0.32, 0.08, 0.42, 0.97), Color(0.96, 0.42, 1.00), 15)
	else:
		var c_cost: int = int(cur["cost"])
		var fx_note := "ANIMATED SHADER FX • " if VehicleSkins.has_shader_fx(_preview_skin_id) else ""
		if UpgradeState.vault_cells >= c_cost:
			_selected_sub_lbl.text = "%sUNLOCK PERMANENTLY ACROSS ALL 6 EVOLUTION STAGES" % fx_note
			_action_btn.text = "UNLOCK & EQUIP (%d CELLS)" % c_cost
			_action_btn.disabled = false
			CyberUIStyle.style_button(_action_btn, CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 15)
		else:
			var need := c_cost - UpgradeState.vault_cells
			_selected_sub_lbl.text = "%sNEED %d MORE VAULT CELLS TO UNLOCK" % [fx_note, need]
			_action_btn.text = "LOCKED (%d CELLS)" % c_cost
			_action_btn.disabled = true
