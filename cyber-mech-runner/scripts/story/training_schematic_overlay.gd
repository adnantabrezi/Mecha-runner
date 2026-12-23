class_name TrainingSchematicOverlay
extends CanvasLayer

## Compact top-center Training Protocol HUD card.
## Positioned clear of both desktop/mobile HUD corners and Android touch controls.

var _panel: PanelContainer
var _step_lbl: Label
var _title_lbl: Label
var _desc_lbl: Label
var _toggle_btn: Button
var _body_box: VBoxContainer
var _prog_fill: ColorRect
var _collapsed: bool = false
var _cutscene_hidden: bool = false
var _expanded_height: float = 108.0

const PANEL_WIDTH := 376.0
const EXPANDED_HEIGHT := 108.0
const COLLAPSED_HEIGHT := 42.0

func _ready() -> void:
	layer = 55
	_build_ui()

func _build_ui() -> void:
	_panel = PanelContainer.new()
	var sb := CyberUIStyle.make_panel_box(Color(0.03, 0.07, 0.15, 0.88), CyberUIStyle.CYAN_BORDER, 8, 2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_left = -206.0
	_panel.offset_right = 170.0
	_panel.offset_top = 8
	_panel.offset_bottom = 8 + EXPANDED_HEIGHT
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 5)
	_panel.add_child(root_v)

	# Thin neon progress track across top of card
	var prog_bg := ColorRect.new()
	prog_bg.custom_minimum_size = Vector2(0, 3)
	prog_bg.color = Color(0.08, 0.16, 0.28, 0.9)
	prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_v.add_child(prog_bg)

	_prog_fill = ColorRect.new()
	_prog_fill.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_prog_fill.offset_left = 0.0
	_prog_fill.offset_top = 0.0
	_prog_fill.offset_bottom = 3.0
	_prog_fill.offset_right = 54.0
	_prog_fill.color = CyberUIStyle.CYAN_BRIGHT
	_prog_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_bg.add_child(_prog_fill)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	root_v.add_child(hdr)

	_step_lbl = CyberUIStyle.make_label("01/08", 11, CyberUIStyle.GOLD_RIM, true)
	hdr.add_child(_step_lbl)

	_title_lbl = CyberUIStyle.make_label("DRIVE & DASH", 14, CyberUIStyle.CYAN_BRIGHT, true)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_title_lbl)

	_toggle_btn = Button.new()
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.text = "[-]"
	_toggle_btn.custom_minimum_size = Vector2(32, 22)
	CyberUIStyle.style_button(_toggle_btn, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 11)
	_toggle_btn.pressed.connect(_on_toggle)
	hdr.add_child(_toggle_btn)

	_body_box = VBoxContainer.new()
	_body_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_v.add_child(_body_box)
	_desc_lbl = CyberUIStyle.make_label("", 13, Color(0.92, 0.96, 1.0), false)
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_box.add_child(_desc_lbl)

func _on_toggle() -> void:
	RetroAudio.play_ui_click()
	_collapsed = not _collapsed
	_body_box.visible = not _collapsed
	_toggle_btn.text = "[+]" if _collapsed else "[-]"
	_panel.offset_bottom = 8.0 + (COLLAPSED_HEIGHT if _collapsed else _expanded_height)

func set_cutscene_hidden(hidden: bool) -> void:
	_cutscene_hidden = hidden
	if _panel:
		_panel.visible = not hidden

func set_stage(stage_idx: int, title: String, checklist: String, progress_override: float = -1.0) -> void:
	if _step_lbl:
		_step_lbl.text = "%02d/08" % clampi(stage_idx + 1, 1, 8)
	if _title_lbl:
		_title_lbl.text = title
	if _desc_lbl:
		_desc_lbl.text = checklist
	if _prog_fill:
		var frac := clampf(float(stage_idx + 1) / 8.0, 0.08, 1.0) if progress_override < 0.0 else clampf(progress_override, 0.0, 1.0)
		_prog_fill.offset_right = (PANEL_WIDTH - 28.0) * frac
	var line_cnt := checklist.split("\n").size()
	_expanded_height = clampf(68.0 + float(maxi(2, line_cnt)) * 18.0, 96.0, 128.0)
	if not _collapsed and _panel:
		_panel.offset_bottom = 8.0 + _expanded_height
