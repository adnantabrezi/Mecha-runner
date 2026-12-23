class_name GameHudUI
extends CanvasLayer

const MobilityHudPanel := preload("res://scripts/ui/mobility_hud_panel.gd")

signal pause_pressed
signal combine_pressed
signal weapon_cycle_pressed

var _root: Control
var _stage_panel: Control
var _sector_lbl: Label
var _stage_name_lbl: Label
var _stage_num_lbl: Label
var _stage_icon: TextureRect
var _stage_segs: Array[TextureRect] = []
var _seg_on_tex: Texture2D
var _seg_off_tex: Texture2D

var _shield_pips: Array[TextureRect] = []
var _pip_on_tex: Texture2D
var _pip_off_tex: Texture2D

var _ammo_lbl: Label
var _weapon_btn: Button
var _weapon_pill: PanelContainer
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _dist_val_lbl: Label
var _dist_next_lbl: Label
var _dist_fill: TextureRect

var _score_val_lbl: Label
var _vault_val_lbl: Label
var _cargo_val_lbl: Label
var _combo_lbl: Label

var _boss_panel: Control
var _boss_title_lbl: Label
var _boss_pct_lbl: Label
var _boss_fill: TextureRect

var _coop_panel: Control
var _fusion_lbl: Label
var _combine_btn: Button

var _powerup_tray: HBoxContainer
var _powerup_slots: Dictionary = {} # kind -> PowerupHudSlot

var _pause_btn: TextureButton
var _banner_lbl: Label
var _banner_timer: float = 0.0
var _mobility_panel: MobilityHudPanel

# Shield & Powerup Outline Viewport Passes (Layer 19 for P1, Layer 18 for P2)
var _shield_vp: SubViewport
var _shield_cam: Camera3D
var _shield_rect: TextureRect
var _shield_mat: ShaderMaterial
var _shield_outline_active: bool = false

var _p2_outline_vp: SubViewport
var _p2_outline_cam: Camera3D
var _p2_outline_rect: TextureRect
var _p2_outline_mat: ShaderMaterial
var _p2_outline_active: bool = false

var _perf_layer: CanvasLayer
var _perf_panel: PanelContainer
var _perf_label: Label
var _cinematic_mode: bool = false

class _PerfMonitorTicker extends Node:
	var label: Label
	var accum: float = 0.0
	var frames: int = 0

	func _process(delta: float) -> void:
		if label == null or not is_instance_valid(label):
			return
		var mode := GraphicsSettings.perf_hud_mode
		if mode <= 0:
			return
		accum += delta
		frames += 1
		if accum < 0.25:
			return
		var fps := int(round(float(frames) / maxf(0.001, accum)))
		var ms := (accum / float(maxi(1, frames))) * 1000.0
		if mode == 1:
			label.text = "%d FPS  (%.1f ms)" % [fps, ms]
		else:
			var draws := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			var prims := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			var sc := int(round(float(GraphicsSettings.get_value("render_scale")) * 100.0))
			label.text = "%d FPS  |  %.1f ms\nDRAWS: %d  |  SCALE: %d%%\nPRIMS: %d" % [fps, ms, draws, sc, prims]
		accum = 0.0
		frames = 0

func _ready() -> void:
	layer = 50
	_build_shield_outline_pass()
	_build_hud()
	_build_perf_overlay()
	apply_graphics_settings()

func _build_shield_outline_pass() -> void:
	var p1_pass := _create_outline_pass(SciFiVisual3D.VIS_SHIELD_OUTLINE)
	_shield_vp = p1_pass["vp"]
	_shield_cam = p1_pass["cam"]
	_shield_rect = p1_pass["rect"]
	_shield_mat = p1_pass["mat"]

	var p2_pass := _create_outline_pass(SciFiVisual3D.VIS_P2_OUTLINE)
	_p2_outline_vp = p2_pass["vp"]
	_p2_outline_cam = p2_pass["cam"]
	_p2_outline_rect = p2_pass["rect"]
	_p2_outline_mat = p2_pass["mat"]

func _create_outline_pass(cull_mask_bits: int) -> Dictionary:
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 360)
	vp.transparent_bg = true
	# Match the main viewport's MSAA so the mask silhouette (and therefore the
	# rim derived from it) is smooth rather than stair-stepped.
	vp.msaa_3d = Viewport.MSAA_DISABLED if GraphicsSettings.is_mobile_profile() else Viewport.MSAA_2X
	vp.positional_shadow_atlas_size = 0
	vp.mesh_lod_threshold = 4.0 if GraphicsSettings.is_mobile_profile() else 1.0
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)

	var cam := Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 38.0
	cam.near = 0.2
	cam.far = 180.0
	cam.cull_mask = cull_mask_bits
	vp.add_child(cam)

	var rect := TextureRect.new()
	rect.texture = vp.get_texture()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.visible = false
	var smat := ShaderMaterial.new()
	smat.shader = load("res://shaders/cyber_shield_outline.gdshader")
	rect.material = smat
	add_child(rect)

	return { "vp": vp, "cam": cam, "rect": rect, "mat": smat }

func _build_hud() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_mobility_panel = MobilityHudPanel.new()
	_root.add_child(_mobility_panel)

	_seg_on_tex = CyberUIStyle.get_ui_tex("hud_stage_seg_on")
	_seg_off_tex = CyberUIStyle.get_ui_tex("hud_stage_seg_off")
	_pip_on_tex = CyberUIStyle.get_ui_tex("hud_pip_on")
	_pip_off_tex = CyberUIStyle.get_ui_tex("hud_pip_off")

	# 1. Top-left Stage Panel
	_stage_panel = Control.new()
	_stage_panel.position = Vector2(12, 8)
	_stage_panel.size = Vector2(382, 80)
	_stage_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage_panel)

	var left_bg := _tex_rect("hud_left_frame", Vector2(382, 80))
	left_bg.self_modulate = Color(1.0, 1.0, 1.0, 0.58)
	_stage_panel.add_child(left_bg)

	var ring := _tex_rect("hud_portrait_ring", Vector2(66, 66))
	ring.position = Vector2(8, 7)
	_stage_panel.add_child(ring)

	var portrait := _tex_rect("icon_mech_portrait", Vector2(54, 54))
	portrait.position = Vector2(14, 13)
	_stage_panel.add_child(portrait)

	_sector_lbl = CyberUIStyle.make_label("SECTOR 01", 12, CyberUIStyle.CYAN_BRIGHT, true)
	_sector_lbl.position = Vector2(84, 8)
	_stage_panel.add_child(_sector_lbl)

	_stage_icon = _tex_rect("icon_stage_1", Vector2(44, 33))
	_stage_icon.position = Vector2(82, 26)
	_stage_panel.add_child(_stage_icon)

	_stage_name_lbl = CyberUIStyle.make_label("CYBER CAR", 15, Color.WHITE, true)
	_stage_name_lbl.position = Vector2(132, 24)
	_stage_panel.add_child(_stage_name_lbl)

	_stage_num_lbl = CyberUIStyle.make_label("STAGE 01 / 06", 11, Color(0.7, 0.85, 1.0), false)
	_stage_num_lbl.position = Vector2(132, 43)
	_stage_panel.add_child(_stage_num_lbl)

	for i in 6:
		var seg := _tex_rect("hud_stage_seg_off", Vector2(22, 11))
		seg.position = Vector2(132 + i * 24, 60)
		_stage_panel.add_child(seg)
		_stage_segs.append(seg)

	# 2. Shield Tray
	var shield_tray := _tex_rect("hud_shield_tray", Vector2(174, 24))
	shield_tray.self_modulate = Color(1.0, 1.0, 1.0, 0.58)
	shield_tray.position = Vector2(14, 90)
	_root.add_child(shield_tray)
	for i in 5:
		var pip := _tex_rect("hud_pip_off", Vector2(28, 16))
		pip.position = Vector2(12 + i * 30, 4)
		shield_tray.add_child(pip)
		_shield_pips.append(pip)

	# 3. Ammo Pill
	var ammo_pill := _tex_rect("hud_ammo_pill", Vector2(174, 28))
	ammo_pill.self_modulate = Color(1.0, 1.0, 1.0, 0.58)
	ammo_pill.position = Vector2(14, 118)
	_root.add_child(ammo_pill)
	var rifle := _tex_rect("icon_ammo_rifle", Vector2(36, 16))
	rifle.position = Vector2(10, 6)
	ammo_pill.add_child(rifle)
	_ammo_lbl = CyberUIStyle.make_label("AMMO LOCKED", 12, Color(0.75, 0.85, 0.95), true)
	_ammo_lbl.position = Vector2(52, 5)
	ammo_pill.add_child(_ammo_lbl)

	_weapon_pill = PanelContainer.new()
	_weapon_pill.position = Vector2(402, 90)
	_weapon_pill.custom_minimum_size = Vector2(170, 28)
	_weapon_pill.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.03, 0.08, 0.16, 0.72), CyberUIStyle.CYAN_BORDER, 6, 1))
	_root.add_child(_weapon_pill)
	_weapon_btn = Button.new()
	_weapon_btn.focus_mode = Control.FOCUS_NONE
	_weapon_btn.flat = true
	_weapon_btn.text = "[Q] PLASMA PULSE"
	var wb_font := CyberUIStyle.get_hud_bold_font()
	if wb_font:
		_weapon_btn.add_theme_font_override("font", wb_font)
	_weapon_btn.add_theme_font_size_override("font_size", 10)
	_weapon_btn.add_theme_color_override("font_color", CyberUIStyle.CYAN_BRIGHT)
	_weapon_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	_weapon_btn.pressed.connect(func(): weapon_cycle_pressed.emit())
	_weapon_pill.add_child(_weapon_btn)

	# 4. Top-Right Distance Card
	var dist_card := _tex_rect("hud_dist_frame", Vector2(152, 62))
	dist_card.self_modulate = Color(1.0, 1.0, 1.0, 0.58)
	dist_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dist_card.offset_left = -438; dist_card.offset_top = 8; dist_card.offset_right = -286; dist_card.offset_bottom = 70
	_root.add_child(dist_card)
	_dist_val_lbl = CyberUIStyle.make_label("DIST 0m", 14, Color.WHITE, true)
	_dist_val_lbl.position = Vector2(12, 8)
	dist_card.add_child(_dist_val_lbl)
	_dist_next_lbl = CyberUIStyle.make_label("NEXT 500m", 11, CyberUIStyle.CYAN_BRIGHT, false)
	_dist_next_lbl.position = Vector2(12, 26)
	dist_card.add_child(_dist_next_lbl)
	var d_bg := _tex_rect("hud_dist_bar_bg", Vector2(126, 9))
	d_bg.position = Vector2(12, 44)
	dist_card.add_child(d_bg)
	_dist_fill = _tex_rect("hud_dist_bar_fill", Vector2(126, 9))
	_dist_fill.custom_minimum_size = Vector2(0, 9)
	_dist_fill.position = Vector2(12, 44)
	dist_card.add_child(_dist_fill)

	# 5. Top-Right Score / Vault / Cargo Card
	var score_card := _tex_rect("hud_score_frame", Vector2(206, 62))
	score_card.self_modulate = Color(1.0, 1.0, 1.0, 0.58)
	score_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	score_card.offset_left = -276; score_card.offset_top = 8; score_card.offset_right = -70; score_card.offset_bottom = 70
	_root.add_child(score_card)
	_score_val_lbl = CyberUIStyle.make_label("SCORE 000000", 14, Color.WHITE, true)
	_score_val_lbl.position = Vector2(14, 7)
	score_card.add_child(_score_val_lbl)
	var v_ico := _tex_rect("icon_vault_cube", Vector2(16, 16))
	v_ico.position = Vector2(14, 34)
	score_card.add_child(v_ico)
	_vault_val_lbl = CyberUIStyle.make_label("VAULT 0", 12, Color(0.24, 0.96, 1.0), true)
	_vault_val_lbl.position = Vector2(34, 34)
	score_card.add_child(_vault_val_lbl)
	var c_ico := _tex_rect("icon_cargo_cube", Vector2(16, 16))
	c_ico.position = Vector2(106, 34)
	score_card.add_child(c_ico)
	_cargo_val_lbl = CyberUIStyle.make_label("+0", 12, Color(1.0, 0.82, 0.28), true)
	_cargo_val_lbl.position = Vector2(126, 34)
	score_card.add_child(_cargo_val_lbl)

	# Combo label
	_combo_lbl = CyberUIStyle.make_label("x2 COMBO", 18, Color(1.0, 0.82, 0.24), true)
	_combo_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_combo_lbl.offset_left = -210; _combo_lbl.offset_top = 74; _combo_lbl.offset_right = -70; _combo_lbl.offset_bottom = 100
	_combo_lbl.visible = false
	_root.add_child(_combo_lbl)

	# 6. Pause Button
	_pause_btn = TextureButton.new()
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.texture_normal = CyberUIStyle.get_ui_tex("hud_pause_btn")
	_pause_btn.ignore_texture_size = true
	_pause_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_btn.offset_left = -62; _pause_btn.offset_top = 9; _pause_btn.offset_right = -10; _pause_btn.offset_bottom = 61
	_pause_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		pause_pressed.emit()
	)
	_root.add_child(_pause_btn)

	# 7. Boss Bar (Top Center — cleared 12px left of Distance card)
	_boss_panel = Control.new()
	_boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -254; _boss_panel.offset_top = 8; _boss_panel.offset_right = 190; _boss_panel.offset_bottom = 74
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.visible = false
	_root.add_child(_boss_panel)
	var boss_bg := _tex_rect("hud_boss_frame", Vector2(444, 66))
	boss_bg.self_modulate = Color(1.0, 1.0, 1.0, 0.58)
	_boss_panel.add_child(boss_bg)
	var b_ring := _tex_rect("hud_boss_emblem_ring", Vector2(56, 56))
	b_ring.position = Vector2(6, 5)
	_boss_panel.add_child(b_ring)
	var b_ico := _tex_rect("icon_boss_emblem", Vector2(38, 38))
	b_ico.position = Vector2(15, 14)
	_boss_panel.add_child(b_ico)
	_boss_title_lbl = CyberUIStyle.make_label("BOSS : APEX LASER-MECH", 13, Color(1.0, 0.35, 0.40), true)
	_boss_title_lbl.position = Vector2(70, 9)
	_boss_panel.add_child(_boss_title_lbl)
	_boss_pct_lbl = CyberUIStyle.make_label("100%", 13, Color.WHITE, true)
	_boss_pct_lbl.position = Vector2(388, 9)
	_boss_panel.add_child(_boss_pct_lbl)
	var bb_bg := _tex_rect("hud_boss_bar_bg", Vector2(354, 18))
	bb_bg.position = Vector2(70, 34)
	_boss_panel.add_child(bb_bg)
	_boss_fill = _tex_rect("hud_boss_bar_fill", Vector2(354, 18))
	_boss_fill.custom_minimum_size = Vector2(0, 18)
	_boss_fill.position = Vector2(70, 34)
	_boss_panel.add_child(_boss_fill)

	# 8. Coop Fusion HUD
	_coop_panel = Control.new()
	_coop_panel.position = Vector2(14, 152)
	_coop_panel.size = Vector2(220, 44)
	_coop_panel.visible = false
	_root.add_child(_coop_panel)
	_fusion_lbl = CyberUIStyle.make_label("FUSION: 25%", 14, Color(0.24, 1.0, 0.85), true)
	_coop_panel.add_child(_fusion_lbl)
	_combine_btn = Button.new()
	_combine_btn.focus_mode = Control.FOCUS_NONE
	_combine_btn.text = "COMBINE [C]"
	_combine_btn.position = Vector2(0, 20)
	_combine_btn.custom_minimum_size = Vector2(126, 28)
	CyberUIStyle.style_button(_combine_btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 12)
	_combine_btn.pressed.connect(func(): combine_pressed.emit())
	_coop_panel.add_child(_combine_btn)

	# 8b. Active Timed Powerups Tray (below ammo pill, shifts below coop panel in co-op)
	_powerup_tray = HBoxContainer.new()
	_powerup_tray.position = Vector2(14, 152)
	_powerup_tray.add_theme_constant_override("separation", 6)
	_powerup_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_powerup_tray)

	# 9. Sector Announcement Banner
	_banner_lbl = CyberUIStyle.make_label("", 32, Color(0.22, 0.94, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_left = -380; _banner_lbl.offset_top = 180; _banner_lbl.offset_right = 380; _banner_lbl.offset_bottom = 240
	_banner_lbl.visible = false
	_root.add_child(_banner_lbl)

	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -220; _toast_panel.offset_top = 82; _toast_panel.offset_right = 220; _toast_panel.offset_bottom = 122
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.10, 0.08, 0.02, 0.92), CyberUIStyle.GOLD_RIM, 8, 2))
	_toast_panel.visible = false
	_root.add_child(_toast_panel)
	_toast_lbl = CyberUIStyle.make_label("", 13, CyberUIStyle.GOLD_RIM, true, HORIZONTAL_ALIGNMENT_CENTER)
	_toast_panel.add_child(_toast_lbl)

func _tex_rect(tex_name: String, sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture = CyberUIStyle.get_ui_tex(tex_name)
	tr.custom_minimum_size = sz
	tr.size = sz
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

func is_point_on_hud_button(pos: Vector2) -> bool:
	if _root == null or not _root.visible:
		return false
	if _pause_btn != null and _pause_btn.visible and _pause_btn.get_global_rect().has_point(pos):
		return true
	if _combine_btn != null and _combine_btn.is_visible_in_tree() and _combine_btn.get_global_rect().has_point(pos):
		return true
	if _weapon_pill != null and _weapon_pill.is_visible_in_tree() and _weapon_pill.get_global_rect().has_point(pos):
		return true
	return false

func set_hud_visible(vis: bool) -> void:
	_root.visible = vis
	_position_perf_panel()

func set_cinematic_mode(enabled: bool) -> void:
	_cinematic_mode = enabled
	if _root:
		_root.visible = false if enabled else _root.visible
	if _perf_layer:
		_perf_layer.visible = not enabled
	if enabled:
		sync_shield_camera(null, false)
		sync_p2_outline_camera(null, false)
		sync_mobility_hud([], false)
	else:
		apply_graphics_settings()

func _build_perf_overlay() -> void:
	_perf_layer = CanvasLayer.new()
	_perf_layer.layer = 95
	_perf_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_perf_layer)

	_perf_panel = PanelContainer.new()
	_perf_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_perf_panel.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.02, 0.04, 0.08, 0.80), CyberUIStyle.CYAN_BORDER, 6, 1))
	_perf_layer.add_child(_perf_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 5)
	m.add_theme_constant_override("margin_bottom", 5)
	_perf_panel.add_child(m)

	_perf_label = CyberUIStyle.make_label("-- FPS", 12, Color(0.24, 1.0, 0.80), true, HORIZONTAL_ALIGNMENT_RIGHT)
	m.add_child(_perf_label)

	var ticker := _PerfMonitorTicker.new()
	ticker.label = _perf_label
	_perf_layer.add_child(ticker)
	_position_perf_panel()

func _position_perf_panel() -> void:
	if _perf_panel == null:
		return
	var hud_on := (_root != null and _root.visible)
	if hud_on:
		_perf_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_perf_panel.offset_left = -225.0
		_perf_panel.offset_right = -10.0
		_perf_panel.offset_top = 102.0
		_perf_panel.offset_bottom = 130.0
	else:
		# Dock at bottom-right when modal menus are open so top-right BACK buttons remain unobstructed
		_perf_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_perf_panel.offset_left = -225.0
		_perf_panel.offset_right = -10.0
		_perf_panel.offset_top = -38.0
		_perf_panel.offset_bottom = -8.0

func apply_graphics_settings() -> void:
	var outline_msaa := Viewport.MSAA_DISABLED if GraphicsSettings.is_mobile_profile() else GraphicsSettings.get_msaa_enum()
	if _shield_vp != null and is_instance_valid(_shield_vp):
		_shield_vp.msaa_3d = outline_msaa
	if _p2_outline_vp != null and is_instance_valid(_p2_outline_vp):
		_p2_outline_vp.msaa_3d = outline_msaa
	if _perf_panel != null:
		var vis := (not _cinematic_mode) and GraphicsSettings.perf_hud_mode > 0
		_perf_panel.visible = vis
		if vis and _perf_label != null:
			var fps := maxf(1.0, Engine.get_frames_per_second())
			if GraphicsSettings.perf_hud_mode == 1:
				_perf_label.text = "%d FPS  (%.1f ms)" % [int(fps), 1000.0 / fps]
			else:
				var sc := int(round(float(GraphicsSettings.get_value("render_scale")) * 100.0))
				_perf_label.text = "%d FPS  |  %.1f ms\nSCALE: %d%%" % [int(fps), 1000.0 / fps, sc]
		_position_perf_panel()

func show_banner(text: String, dur: float = 1.9) -> void:
	_banner_lbl.text = text
	_banner_lbl.visible = true
	_banner_timer = dur

func hide_banner() -> void:
	_banner_timer = 0.0
	if _banner_lbl:
		_banner_lbl.visible = false

func show_achievement_toast(title: String, reward: int) -> void:
	if _toast_panel == null or _toast_lbl == null:
		return
	_toast_lbl.text = "MILESTONE: %s (+%d CELLS)" % [title, reward]
	_toast_panel.visible = true
	_toast_timer = 3.2

func sync_shield_camera(main_cam: Camera3D, shield_active: bool = true, outline_spec: Dictionary = {}) -> void:
	_shield_outline_active = _sync_outline_pass(
		main_cam, _shield_vp, _shield_cam, _shield_rect, _shield_mat, _shield_outline_active, shield_active, outline_spec
	)

func sync_p2_outline_camera(main_cam: Camera3D, active: bool, outline_spec: Dictionary = {}) -> void:
	_p2_outline_active = _sync_outline_pass(
		main_cam, _p2_outline_vp, _p2_outline_cam, _p2_outline_rect, _p2_outline_mat, _p2_outline_active, active, outline_spec
	)

func _sync_outline_pass(
	main_cam: Camera3D,
	vp: SubViewport,
	cam: Camera3D,
	rect: TextureRect,
	mat: ShaderMaterial,
	was_active: bool,
	is_active: bool,
	outline_spec: Dictionary
) -> bool:
	var now_active := was_active
	if vp and rect:
		if not is_active:
			if was_active:
				now_active = false
				vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
				rect.visible = false
			return now_active
		if not was_active:
			now_active = true
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			rect.visible = true
	if main_cam and cam:
		# Desktop renders mask at native window resolution for razor-sharp rim edges;
		# Android caps mask vertical resolution cleanly to avoid full-screen 1080p/1440p transparent RT bandwidth bottlenecks.
		var root_px: Vector2i = get_viewport().size
		if root_px.x > 8 and root_px.y > 8 and vp:
			var target_sz := Vector2i(root_px.x, root_px.y)
			var is_mob := GraphicsSettings.is_mobile_profile()
			if is_mob and root_px.y > 400:
				var mh := 400
				var mw := maxi(16, int(round(float(mh) * float(root_px.x) / float(root_px.y))))
				target_sz = Vector2i(mw, mh)
			if vp.size != target_sz:
				vp.size = target_sz
			_apply_outline_shader_spec(mat, target_sz.y, outline_spec, is_mob)
		cam.global_position = main_cam.global_position
		cam.global_rotation = main_cam.global_rotation
		cam.fov = main_cam.fov
	return now_active

func _apply_outline_shader_spec(mat: ShaderMaterial, root_h: int, spec: Dictionary, fast_mobile: bool = false) -> void:
	if mat == null:
		return
	var colors: Array = spec.get("colors", [])
	var has_pu: bool = bool(spec.get("has_powerup", false))
	var has_aegis: bool = bool(spec.get("has_aegis", false))
	var expiring: bool = bool(spec.get("expiring", false))

	var base_rad := 5.0 if has_aegis else (4.6 if has_pu else 4.0)
	mat.set_shader_parameter("outline_radius", clampf(base_rad * float(root_h) / 720.0, 1.8 if fast_mobile else 2.4, 7.5))
	mat.set_shader_parameter("pulse_speed", 11.5 if expiring else (6.5 if has_pu else 5.0))
	mat.set_shader_parameter("fast_mobile_mode", fast_mobile)

	if colors.is_empty():
		mat.set_shader_parameter("color_count", 1)
		mat.set_shader_parameter("outline_color", Color(0.26, 0.90, 1.0, 1.0))
		mat.set_shader_parameter("glow_color", Color(0.04, 0.50, 1.0, 0.34))
		return

	var c0: Color = colors[0]
	var cnt := mini(3, colors.size())
	mat.set_shader_parameter("color_count", cnt)
	mat.set_shader_parameter("outline_color", c0)
	var glow_alpha := 0.42 if has_pu else 0.34
	var glow := Color(0.04, 0.50, 1.0, 0.34) if (not has_pu and cnt == 1) else Color(c0.r * 0.72, c0.g * 0.72, c0.b * 0.72, glow_alpha)
	mat.set_shader_parameter("glow_color", glow)
	if cnt >= 2:
		mat.set_shader_parameter("secondary_color", colors[1])
	if cnt >= 3:
		mat.set_shader_parameter("tertiary_color", colors[2])

func refresh_hud(data: Dictionary) -> void:
	var sec: int = data.get("sector", 1)
	var tier: int = data.get("threat_tier", sec)
	var is_train: bool = data.get("training", false)
	var is_br: bool = data.get("boss_rush", false)
	var is_daily: bool = data.get("daily", false)
	var loop_idx := 1 + maxi(0, tier - 1) / 5
	if is_train:
		_sector_lbl.text = "TRAINING BAY"
	elif is_br:
		_sector_lbl.text = "BOSS RUSH %02d/06" % int(data.get("boss_rush_stage", 1))
	elif is_daily:
		_sector_lbl.text = "DAILY // SEC %02d" % sec
	elif loop_idx <= 1:
		_sector_lbl.text = "SECTOR %02d" % sec
	else:
		_sector_lbl.text = "L%d SEC %02d // T%02d" % [loop_idx, sec, tier]

	var stg: int = clampi(data.get("stage", 1), 1, 6)
	_stage_name_lbl.text = data.get("stage_name", "CYBER CAR")
	_stage_num_lbl.text = "STAGE %02d / 06" % stg
	_stage_icon.texture = CyberUIStyle.get_ui_tex("icon_stage_%d" % stg)
	for i in 6:
		_stage_segs[i].texture = _seg_on_tex if (i < stg) else _seg_off_tex

	var shielded: bool = data.get("shield", false)
	for i in 5:
		_shield_pips[i].texture = _pip_on_tex if shielded else _pip_off_tex

	var can_shoot: bool = data.get("can_shoot", false)
	var overdrive: bool = data.get("overdrive", false)
	var ammo: int = data.get("ammo", 0)
	var max_ammo: int = data.get("max_ammo", 30)
	var combo_mult: int = UpgradeState.combo_multiplier
	if overdrive:
		_ammo_lbl.text = "OVERDRIVE INF"
		_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.20))
	elif not can_shoot:
		_ammo_lbl.text = "AMMO LOCKED"
		_ammo_lbl.add_theme_color_override("font_color", Color(0.65, 0.72, 0.80))
	else:
		_ammo_lbl.text = "AMMO %03d / %03d" % [ammo, max_ammo]
		if ammo <= 0:
			_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.29, 0.38))
		elif combo_mult >= 4:
			_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.81, 0.27))
		else:
			_ammo_lbl.add_theme_color_override("font_color", Color.WHITE)

	if _weapon_pill and _weapon_btn:
		_weapon_pill.visible = can_shoot and not is_train
		if _weapon_pill.visible:
			var wspec := WeaponModules.get_spec(UpgradeState.equipped_weapon)
			var prefix := "[SWAP] " if GraphicsSettings.is_mobile_profile() else "[Q] "
			_weapon_btn.text = prefix + str(wspec["name"])
			_weapon_btn.add_theme_color_override("font_color", wspec["tint"] as Color)

	var dist: int = data.get("distance", 0)
	var next_goal: int = data.get("next_goal", 500)
	var prev_goal: int = data.get("prev_goal", 0)
	var prog: float = clampf(float(dist - prev_goal) / maxf(1.0, float(next_goal - prev_goal)), 0.0, 1.0)
	_dist_val_lbl.text = "DIST %dm" % dist
	_dist_next_lbl.text = data.get("goal_label", "NEXT %dm" % next_goal)
	_dist_fill.size.x = 126.0 * prog

	_score_val_lbl.text = "SCORE %06d" % int(data.get("score", 0))
	_vault_val_lbl.text = "VAULT %d" % UpgradeState.active_vault_cells
	_cargo_val_lbl.text = "+%d" % UpgradeState.unbanked_cells

	_combo_lbl.visible = combo_mult >= 2
	_combo_lbl.text = "x%d COMBO" % combo_mult

	var boss_vis: bool = data.get("boss_visible", false)
	if boss_vis and not _boss_panel.visible:
		hide_banner()
	_boss_panel.visible = boss_vis
	if boss_vis:
		var bhp: int = data.get("boss_hp", 0)
		var bmhp: int = maxi(1, data.get("boss_max_hp", 1))
		var ratio := clampf(float(bhp) / float(bmhp), 0.0, 1.0)
		_boss_title_lbl.text = "BOSS : " + str(data.get("boss_title", "GUARDIAN"))
		_boss_pct_lbl.text = "%d%%" % int(round(ratio * 100.0))
		_boss_fill.size.x = 354.0 * ratio

	var is_coop: bool = CoopSessionConfig.is_coop
	_coop_panel.visible = is_coop
	if is_coop:
		var fus: float = data.get("fusion_charge", 0.0)
		var is_fused: bool = data.get("is_fused", false)
		_fusion_lbl.text = ("FUSED: %.1fs" % data.get("fusion_left", 0.0)) if is_fused else ("FUSION: %d%%" % int(fus))
		_combine_btn.visible = (not is_fused) and fus >= 100.0
	if data.has("powerups"):
		sync_powerups(data["powerups"], is_coop, bool(data.get("powerups_paused", false)))

func sync_powerups(items: Array, is_coop: bool = false, cutscene_paused: bool = false) -> void:
	if _powerup_tray == null:
		return
	_powerup_tray.position = Vector2(14, 202 if is_coop else 152)
	var active_kinds: Dictionary = {}
	for it in items:
		var k := int(it.get("kind", 0))
		var left := float(it.get("left", 0.0))
		var dur := float(it.get("duration", 10.0))
		if left <= 0.0:
			continue
		active_kinds[k] = true
		if _powerup_slots.has(k) and is_instance_valid(_powerup_slots[k]):
			(_powerup_slots[k] as PowerupHudSlot).set_timer_state(left, dur, cutscene_paused)
		else:
			var slot := PowerupHudSlot.new()
			slot.setup(k, left, dur)
			slot.set_timer_state(left, dur, cutscene_paused)
			_powerup_tray.add_child(slot)
			_powerup_slots[k] = slot
	for k in _powerup_slots.keys().duplicate():
		if not active_kinds.has(k):
			var old_slot: Node = _powerup_slots[k]
			_powerup_slots.erase(k)
			if is_instance_valid(old_slot):
				old_slot.queue_free()

func sync_mobility_hud(actors: Array, active: bool) -> void:
	if _mobility_panel != null and is_instance_valid(_mobility_panel):
		_mobility_panel.set_targets(actors, active)

func get_mobility_hud_panel() -> Control:
	return _mobility_panel

func _process(delta: float) -> void:
	if _banner_lbl.visible:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_lbl.visible = false
	if _toast_panel and _toast_panel.visible:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
