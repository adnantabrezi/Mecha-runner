class_name ParallaxDebugOverlay
extends CanvasLayer

## Developer-only parallax inspection & stress-test overlay.
## Disabled in release/production builds (`not OS.is_debug_build()`).
## Toggle in debug builds with F9 or via `set_debug_active(true)`.

var parallax_root: Node3D = null
var target_camera: Camera3D = null

var _panel: PanelContainer
var _layer_rows: Array[Dictionary] = []
var _stats_lbl: Label
var _scroll_test_chk: CheckButton
var _bounds_chk: CheckButton
var _speed_slider: HSlider
var _speed_lbl: Label
var _manual_scroll_x: float = 4.0
var _manual_scroll_y: float = 1.05
var _manual_zoom: float = 6.5
var _scroll_test_active: bool = false
var _bounds_visible: bool = false
var _is_open: bool = false
var _prev_f9: bool = false

func _ready() -> void:
	layer = 190
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.is_debug_build():
		visible = false
		set_process(false)
		return
	visible = false

func set_debug_active(enabled: bool) -> void:
	if not OS.is_debug_build() and not OS.has_feature("editor"):
		return
	if enabled and _panel == null:
		_build_ui()
		if is_instance_valid(parallax_root) and parallax_root.has_method("get_layers"):
			rebuild_layer_list(parallax_root.call("get_layers"))
	_is_open = enabled
	visible = enabled
	if not enabled and _scroll_test_active:
		_set_scroll_test(false)
	if not enabled and _bounds_visible:
		_set_bounds_visible(false)

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.position = Vector2(14, 102)
	_panel.custom_minimum_size = Vector2(410, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.05, 0.11, 0.90)
	style.border_color = Color(0.15, 0.85, 1.0, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "PARALLAX DEBUGGER [F9]"
	title.add_theme_color_override("font_color", Color(0.25, 0.95, 1.0))
	title.add_theme_font_size_override("font_size", 15)
	vbox.add_child(title)

	_stats_lbl = Label.new()
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	_stats_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	vbox.add_child(_stats_lbl)

	# Sector quick-switch row
	var sec_row := HBoxContainer.new()
	sec_row.add_theme_constant_override("separation", 4)
	vbox.add_child(sec_row)
	var sec_lbl := Label.new()
	sec_lbl.text = "Sector:"
	sec_lbl.add_theme_font_size_override("font_size", 12)
	sec_row.add_child(sec_lbl)
	for s in range(1, 6):
		var b := Button.new()
		b.text = "S%d" % s
		b.pressed.connect(func():
			if is_instance_valid(parallax_root) and parallax_root.has_method("set_sector_biome"):
				parallax_root.call("set_sector_biome", s, false)
		)
		sec_row.add_child(b)

	# Boundary & Camera scroll test controls
	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 8)
	vbox.add_child(opt_row)

	_bounds_chk = CheckButton.new()
	_bounds_chk.text = "Repeat Bounds"
	_bounds_chk.toggled.connect(func(on): _set_bounds_visible(on))
	opt_row.add_child(_bounds_chk)

	_scroll_test_chk = CheckButton.new()
	_scroll_test_chk.text = "Standalone Scroll Test"
	_scroll_test_chk.toggled.connect(func(on): _set_scroll_test(on))
	opt_row.add_child(_scroll_test_chk)

	var spd_row := HBoxContainer.new()
	vbox.add_child(spd_row)
	_speed_lbl = Label.new()
	_speed_lbl.text = "Cam Speed: 12.0 m/s"
	_speed_lbl.custom_minimum_size = Vector2(150, 0)
	_speed_lbl.add_theme_font_size_override("font_size", 12)
	spd_row.add_child(_speed_lbl)
	_speed_slider = HSlider.new()
	_speed_slider.min_value = -40.0
	_speed_slider.max_value = 60.0
	_speed_slider.step = 2.0
	_speed_slider.value = 12.0
	_speed_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speed_slider.value_changed.connect(func(val):
		_speed_lbl.text = "Cam Speed: %.0f u/s" % val
	)
	spd_row.add_child(_speed_slider)

	var hdr := Label.new()
	hdr.text = "Layers (Order | Toggle | Scroll X/Y | Depth | Repeat):"
	hdr.add_theme_font_size_override("font_size", 12)
	hdr.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
	vbox.add_child(hdr)

	var list_box := VBoxContainer.new()
	list_box.name = "LayerList"
	list_box.add_theme_constant_override("separation", 3)
	vbox.add_child(list_box)

func rebuild_layer_list(layers: Array[ParallaxDepthLayer3D]) -> void:
	if _panel == null:
		return
	var list_box := _panel.find_child("LayerList", true, false) as VBoxContainer
	if list_box == null:
		return
	for c in list_box.get_children():
		c.queue_free()
	_layer_rows.clear()

	for l in layers:
		var row := HBoxContainer.new()
		list_box.add_child(row)
		var chk := CheckBox.new()
		chk.button_pressed = l.visible
		chk.text = "L%02d %s" % [l.layer_index, l.name.replace("Layer%02d_" % l.layer_index, "")]
		chk.custom_minimum_size = Vector2(165, 0)
		chk.add_theme_font_size_override("font_size", 12)
		var layer_ref := l
		chk.toggled.connect(func(on):
			if is_instance_valid(layer_ref):
				layer_ref.visible = on
		)
		row.add_child(chk)

		var info := Label.new()
		info.add_theme_font_size_override("font_size", 11)
		info.text = "s=(%.2f,%.2f) z=%.0f rep=%.0f" % [l.scroll_scale.x, l.scroll_scale.y, l.z_depth, l.repeat_size]
		row.add_child(info)
		_layer_rows.append({ "layer": l, "chk": chk, "info": info })

func _set_bounds_visible(on: bool) -> void:
	_bounds_visible = on
	if is_instance_valid(parallax_root) and parallax_root.has_method("set_debug_bounds"):
		parallax_root.call("set_debug_bounds", on)

func _set_scroll_test(on: bool) -> void:
	_scroll_test_active = on
	if is_instance_valid(target_camera):
		target_camera.set("external_disabled", on)
		if on:
			_manual_scroll_x = target_camera.global_position.x
			_manual_scroll_y = 1.05
			_manual_zoom = target_camera.get_current_view_half_height() if target_camera.has_method("get_current_view_half_height") else 6.5

func _process(delta: float) -> void:
	var f9 := Input.is_key_pressed(KEY_F9)
	if f9 and not _prev_f9:
		set_debug_active(not _is_open)
	_prev_f9 = f9

	if not _is_open:
		return

	if _scroll_test_active and is_instance_valid(target_camera) and is_instance_valid(parallax_root):
		_manual_scroll_x += float(_speed_slider.value) * delta
		if Input.is_key_pressed(KEY_UP):
			_manual_scroll_y = minf(8.0, _manual_scroll_y + 4.0 * delta)
		elif Input.is_key_pressed(KEY_DOWN):
			_manual_scroll_y = maxf(1.05, _manual_scroll_y - 4.0 * delta)
		target_camera.call("snap_to_pose", _manual_scroll_x, _manual_scroll_y, _manual_zoom)
		parallax_root.call("sync_parallax", target_camera)

	var fps := Engine.get_frames_per_second()
	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var cam_x := target_camera.global_position.x if is_instance_valid(target_camera) else 0.0
	var sec_id := int(parallax_root.get("_target_sector")) if is_instance_valid(parallax_root) else 1
	_stats_lbl.text = "FPS: %.0f | Draws: %d | CamX: %.1f | Sector: %d" % [fps, dc, cam_x, sec_id]
