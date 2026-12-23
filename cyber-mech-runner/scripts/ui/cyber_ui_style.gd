class_name CyberUIStyle
extends RefCounted

const PANEL_NAVY_DARK := Color(0.04, 0.08, 0.16, 0.56)
const HUD_CARD_GLASS := Color(0.04, 0.08, 0.17, 0.42)
const BACKDROP_SCRIM := Color(0.02, 0.04, 0.10, 0.44)
const CYAN_BRIGHT := Color(0.18, 0.92, 1.00, 1.00)
const CYAN_BORDER := Color(0.14, 0.74, 0.94, 0.88)
const EMERALD_FILL := Color(0.05, 0.48, 0.44, 0.97)
const EMERALD_RIM := Color(0.24, 0.98, 0.80, 1.00)
const GOLD_FILL := Color(0.36, 0.22, 0.04, 0.96)
const GOLD_RIM := Color(1.00, 0.78, 0.20, 1.00)
const STEEL_FILL := Color(0.08, 0.20, 0.38, 0.96)
const STEEL_RIM := Color(0.34, 0.74, 1.00, 0.96)
const CRIMSON_FILL := Color(0.38, 0.08, 0.13, 0.96)
const CRIMSON_RIM := Color(1.00, 0.34, 0.40, 0.98)
const TEAL_CARD_FILL := Color(0.06, 0.24, 0.34, 0.52)
const TEAL_CARD_DISABLED := Color(0.09, 0.13, 0.20, 0.88)

static var _tex_cache: Dictionary = {}
static var _font_semi: Font = null
static var _font_bold: Font = null

static func get_hud_font() -> Font:
	if _font_semi == null and ResourceLoader.exists("res://assets/fonts/CyberHudSemiBold.ttf"):
		_font_semi = load("res://assets/fonts/CyberHudSemiBold.ttf")
	return _font_semi

static func get_hud_bold_font() -> Font:
	if _font_bold == null and ResourceLoader.exists("res://assets/fonts/CyberHudBold.ttf"):
		_font_bold = load("res://assets/fonts/CyberHudBold.ttf")
	return _font_bold if _font_bold else get_hud_font()

static func get_ui_tex(tex_name: String) -> Texture2D:
	if _tex_cache.has(tex_name):
		return _tex_cache[tex_name]
	var path := "res://assets/ui/" + tex_name
	if not path.ends_with(".png"):
		path += ".png"
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path)
		_tex_cache[tex_name] = t
		return t
	return null

static func make_panel_box(bg: Color = PANEL_NAVY_DARK, border: Color = CYAN_BORDER, radius: int = 8, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb

static func style_button(btn: Button, fill: Color = STEEL_FILL, rim: Color = STEEL_RIM, font_size: int = 16) -> void:
	var n_sb := make_panel_box(fill, rim, 6, 2)
	n_sb.content_margin_left = 12; n_sb.content_margin_right = 12; n_sb.content_margin_top = 8; n_sb.content_margin_bottom = 8
	var h_sb := n_sb.duplicate() as StyleBoxFlat
	h_sb.bg_color = fill.lightened(0.16)
	h_sb.border_color = rim.lightened(0.15)
	var p_sb := n_sb.duplicate() as StyleBoxFlat
	p_sb.bg_color = fill.darkened(0.2)
	var d_sb := n_sb.duplicate() as StyleBoxFlat
	d_sb.bg_color = TEAL_CARD_DISABLED
	d_sb.border_color = Color(0.25, 0.30, 0.38, 0.6)

	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", p_sb)
	btn.add_theme_stylebox_override("disabled", d_sb)
	btn.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.52, 0.60))
	btn.add_theme_font_size_override("font_size", font_size)
	var f := get_hud_bold_font()
	if f:
		btn.add_theme_font_override("font", f)
	btn.pressed.connect(func(): RetroAudio.play_ui_click())

static func make_label(text: String, size: int = 16, col: Color = Color.WHITE, bold: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_font_size_override("font_size", size)
	var f := get_hud_bold_font() if bold else get_hud_font()
	if f:
		lbl.add_theme_font_override("font", f)
	return lbl
