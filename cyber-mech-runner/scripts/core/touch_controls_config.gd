class_name TouchControlsConfig
extends RefCounted

## Persistent mobile/Android touch control configuration, presets, and per-button layout.
## Stores normalized viewport-fraction coordinates so layouts scale cleanly across screen ratios.

const SAVE_PATH := "user://touch_controls.cfg"
const CFG_SECTION := "touch"

enum LayoutPreset {
	CUSTOM = -1,
	STANDARD = 0,
	COMPACT = 1,
	CLAW = 2,
	LEFTY = 3,
}

enum MoveStyle {
	FLOATING = 0,
	FIXED = 1,
	FOLLOW = 2,
	DPAD = 3,
}

enum FireStyle {
	BUTTON = 0,
	FIXED_STICK = 1,
	FOLLOW_STICK = 2,
}

const PRESET_NAMES := ["STANDARD", "COMPACT", "CLAW", "LEFTY"]
const ELEMENT_IDS := ["stick", "jump", "fire", "dash"]
const ELEMENT_LABELS: Dictionary = {
	"stick": "MOVE STICK / D-PAD",
	"jump": "JUMP",
	"fire": "FIRE / AIM",
	"dash": "DASH",
}

const PRESET_LAYOUTS: Dictionary = {
	LayoutPreset.STANDARD: {
		"stick": { "pos": Vector2(0.145, 0.775), "scale": 1.00 },
		"jump":  { "pos": Vector2(0.895, 0.800), "scale": 1.08 },
		"fire":  { "pos": Vector2(0.765, 0.820), "scale": 1.00 },
		"dash":  { "pos": Vector2(0.890, 0.595), "scale": 0.92 },
	},
	LayoutPreset.COMPACT: {
		"stick": { "pos": Vector2(0.130, 0.790), "scale": 0.92 },
		"jump":  { "pos": Vector2(0.910, 0.815), "scale": 1.00 },
		"fire":  { "pos": Vector2(0.805, 0.830), "scale": 0.94 },
		"dash":  { "pos": Vector2(0.910, 0.640), "scale": 0.88 },
	},
	LayoutPreset.CLAW: {
		"stick": { "pos": Vector2(0.140, 0.785), "scale": 1.00 },
		"jump":  { "pos": Vector2(0.895, 0.795), "scale": 1.08 },
		"fire":  { "pos": Vector2(0.785, 0.655), "scale": 1.04 },
		"dash":  { "pos": Vector2(0.885, 0.355), "scale": 0.96 },
	},
	LayoutPreset.LEFTY: {
		"stick": { "pos": Vector2(0.855, 0.775), "scale": 1.00 },
		"jump":  { "pos": Vector2(0.105, 0.800), "scale": 1.08 },
		"fire":  { "pos": Vector2(0.235, 0.820), "scale": 1.00 },
		"dash":  { "pos": Vector2(0.110, 0.595), "scale": 0.92 },
	},
}

static var _loaded: bool = false
static var _callbacks: Array[Callable] = []

static var enabled_mode: int = -1 # -1=Auto, 0=Off, 1=On
static var stick_mode: int = MoveStyle.FLOATING # 0=Floating, 1=Fixed, 2=Follow, 3=D-Pad
static var fire_mode: int = FireStyle.BUTTON    # 0=Button, 1=Fixed Stick, 2=Follow Stick
static var global_scale: float = 1.0
static var button_opacity: float = 0.85
static var stick_deadzone: float = 0.12
static var drag_fire_aim: bool = true
static var haptic_feedback: bool = true
static var _elements: Dictionary = {}

static func ensure_loaded() -> void:
	if _loaded:
		return
	load_settings()

static func _clone_preset_elements(preset_id: int) -> Dictionary:
	var pid := preset_id if PRESET_LAYOUTS.has(preset_id) else LayoutPreset.STANDARD
	var src: Dictionary = PRESET_LAYOUTS[pid]
	var out: Dictionary = {}
	for id in ELEMENT_IDS:
		var item: Dictionary = src[id]
		out[id] = {
			"pos": item["pos"] as Vector2,
			"scale": float(item["scale"]),
		}
	return out

static func load_settings() -> void:
	enabled_mode = clampi(UpgradeState.touch_ui_enabled_override, -1, 1)
	stick_mode = clampi(UpgradeState.touch_stick_mode, 0, 3)
	fire_mode = FireStyle.BUTTON
	global_scale = 1.0
	button_opacity = 0.85
	stick_deadzone = 0.12
	drag_fire_aim = true
	haptic_feedback = true
	_elements = _clone_preset_elements(LayoutPreset.STANDARD)

	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		if cfg.has_section_key(CFG_SECTION, "enabled_mode"):
			enabled_mode = clampi(int(cfg.get_value(CFG_SECTION, "enabled_mode", enabled_mode)), -1, 1)
		if cfg.has_section_key(CFG_SECTION, "stick_mode"):
			stick_mode = clampi(int(cfg.get_value(CFG_SECTION, "stick_mode", stick_mode)), 0, 3)
		if cfg.has_section_key(CFG_SECTION, "fire_mode"):
			fire_mode = clampi(int(cfg.get_value(CFG_SECTION, "fire_mode", fire_mode)), 0, 2)
		global_scale = clampf(float(cfg.get_value(CFG_SECTION, "global_scale", 1.0)), 0.70, 1.40)
		button_opacity = clampf(float(cfg.get_value(CFG_SECTION, "button_opacity", 0.85)), 0.25, 1.00)
		stick_deadzone = clampf(float(cfg.get_value(CFG_SECTION, "stick_deadzone", 0.12)), 0.06, 0.30)
		drag_fire_aim = bool(cfg.get_value(CFG_SECTION, "drag_fire_aim", true))
		haptic_feedback = bool(cfg.get_value(CFG_SECTION, "haptic_feedback", true))

		for id in ELEMENT_IDS:
			var px := float(cfg.get_value(CFG_SECTION, "%s_x" % id, _elements[id]["pos"].x))
			var py := float(cfg.get_value(CFG_SECTION, "%s_y" % id, _elements[id]["pos"].y))
			var sc := float(cfg.get_value(CFG_SECTION, "%s_scale" % id, _elements[id]["scale"]))
			_elements[id] = {
				"pos": Vector2(clampf(px, 0.05, 0.95), clampf(py, 0.14, 0.92)),
				"scale": clampf(sc, 0.65, 1.50),
			}

	_sync_to_upgrade_state(false)
	_loaded = true

static func save_settings() -> void:
	ensure_loaded()
	_sync_to_upgrade_state(true)
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value(CFG_SECTION, "enabled_mode", enabled_mode)
	cfg.set_value(CFG_SECTION, "stick_mode", stick_mode)
	cfg.set_value(CFG_SECTION, "fire_mode", fire_mode)
	cfg.set_value(CFG_SECTION, "global_scale", snappedf(global_scale, 0.05))
	cfg.set_value(CFG_SECTION, "button_opacity", snappedf(button_opacity, 0.05))
	cfg.set_value(CFG_SECTION, "stick_deadzone", snappedf(stick_deadzone, 0.02))
	cfg.set_value(CFG_SECTION, "drag_fire_aim", drag_fire_aim)
	cfg.set_value(CFG_SECTION, "haptic_feedback", haptic_feedback)
	for legacy_key in ["turbo_mode", "turbo_x", "turbo_y", "turbo_scale"]:
		if cfg.has_section_key(CFG_SECTION, legacy_key):
			cfg.erase_section_key(CFG_SECTION, legacy_key)
	for id in ELEMENT_IDS:
		var item: Dictionary = _elements[id]
		var p: Vector2 = item["pos"]
		cfg.set_value(CFG_SECTION, "%s_x" % id, snappedf(p.x, 0.001))
		cfg.set_value(CFG_SECTION, "%s_y" % id, snappedf(p.y, 0.001))
		cfg.set_value(CFG_SECTION, "%s_scale" % id, snappedf(float(item["scale"]), 0.05))
	cfg.save(SAVE_PATH)

static func _sync_to_upgrade_state(persist_upgrade_cfg: bool) -> void:
	UpgradeState.touch_ui_enabled_override = enabled_mode
	UpgradeState.touch_stick_mode = stick_mode
	if persist_upgrade_cfg:
		UpgradeState.save_all()

static func apply_preset(preset_id: int, save_now: bool = true) -> void:
	ensure_loaded()
	if not PRESET_LAYOUTS.has(preset_id):
		return
	_elements = _clone_preset_elements(preset_id)
	if save_now:
		save_settings()
	_notify_changed()

static func reset_defaults(save_now: bool = true) -> void:
	ensure_loaded()
	enabled_mode = -1
	stick_mode = MoveStyle.FLOATING
	fire_mode = FireStyle.BUTTON
	global_scale = 1.0
	button_opacity = 0.85
	stick_deadzone = 0.12
	drag_fire_aim = true
	haptic_feedback = true
	_elements = _clone_preset_elements(LayoutPreset.STANDARD)
	if save_now:
		save_settings()
	_notify_changed()

static func reset_element(id: String, save_now: bool = false) -> void:
	ensure_loaded()
	var std: Dictionary = PRESET_LAYOUTS[LayoutPreset.STANDARD]
	if not std.has(id):
		return
	var src: Dictionary = std[id]
	_elements[id] = { "pos": src["pos"] as Vector2, "scale": float(src["scale"]) }
	if save_now:
		save_settings()
	_notify_changed()

static func detect_preset() -> int:
	ensure_loaded()
	for pid in [LayoutPreset.STANDARD, LayoutPreset.COMPACT, LayoutPreset.CLAW, LayoutPreset.LEFTY]:
		var src: Dictionary = PRESET_LAYOUTS[pid]
		var ok := true
		for id in ELEMENT_IDS:
			var cur: Dictionary = _elements.get(id, {})
			var ref: Dictionary = src[id]
			var cp: Vector2 = cur.get("pos", Vector2.ZERO)
			var rp: Vector2 = ref["pos"]
			if cp.distance_to(rp) > 0.015 or absf(float(cur.get("scale", 1.0)) - float(ref["scale"])) > 0.03:
				ok = false
				break
		if ok:
			return pid
	return LayoutPreset.CUSTOM

static func get_preset_label() -> String:
	var pid := detect_preset()
	if pid == LayoutPreset.CUSTOM:
		return "CUSTOM"
	return PRESET_NAMES[pid]

static func get_element_pos(id: String) -> Vector2:
	ensure_loaded()
	var item: Dictionary = _elements.get(id, {})
	return item.get("pos", Vector2(0.5, 0.5)) as Vector2

static func get_element_scale(id: String) -> float:
	ensure_loaded()
	var item: Dictionary = _elements.get(id, {})
	return float(item.get("scale", 1.0))

static func set_element_layout(id: String, norm_pos: Vector2, elem_scale: float = -1.0, save_now: bool = false) -> void:
	ensure_loaded()
	if not _elements.has(id):
		return
	var cur: Dictionary = _elements[id]
	cur["pos"] = Vector2(clampf(norm_pos.x, 0.05, 0.95), clampf(norm_pos.y, 0.14, 0.92))
	if elem_scale > 0.0:
		cur["scale"] = clampf(snappedf(elem_scale, 0.05), 0.65, 1.50)
	if save_now:
		save_settings()
	_notify_changed()

static func export_elements_snapshot() -> Dictionary:
	ensure_loaded()
	var copy: Dictionary = {}
	for id in ELEMENT_IDS:
		var item: Dictionary = _elements[id]
		copy[id] = { "pos": item["pos"] as Vector2, "scale": float(item["scale"]) }
	return copy

static func restore_elements_snapshot(snap: Dictionary, save_now: bool = false) -> void:
	ensure_loaded()
	for id in ELEMENT_IDS:
		if snap.has(id):
			var item: Dictionary = snap[id]
			_elements[id] = { "pos": item["pos"] as Vector2, "scale": float(item["scale"]) }
	if save_now:
		save_settings()
	_notify_changed()

static func set_option(key: String, val: Variant, save_now: bool = true) -> void:
	ensure_loaded()
	match key:
		"enabled_mode": enabled_mode = clampi(int(val), -1, 1)
		"stick_mode": stick_mode = clampi(int(val), 0, 3)
		"fire_mode": fire_mode = clampi(int(val), 0, 2)
		"global_scale": global_scale = clampf(snappedf(float(val), 0.05), 0.70, 1.40)
		"button_opacity": button_opacity = clampf(snappedf(float(val), 0.05), 0.25, 1.00)
		"stick_deadzone": stick_deadzone = clampf(snappedf(float(val), 0.02), 0.06, 0.30)
		"drag_fire_aim": drag_fire_aim = bool(val)
		"haptic_feedback": haptic_feedback = bool(val)
	if save_now:
		save_settings()
	_notify_changed()

static func get_enabled_label() -> String:
	ensure_loaded()
	if enabled_mode == 1:
		return "ON"
	if enabled_mode == 0:
		return "OFF"
	return "AUTO"

static func add_changed_callback(cb: Callable) -> void:
	if not cb.is_valid():
		return
	for existing in _callbacks:
		if existing == cb:
			return
	_callbacks.append(cb)

static func remove_changed_callback(cb: Callable) -> void:
	for i in range(_callbacks.size() - 1, -1, -1):
		if _callbacks[i] == cb or not _callbacks[i].is_valid():
			_callbacks.remove_at(i)

static func notify_changed() -> void:
	_notify_changed()

static func _notify_changed() -> void:
	for i in range(_callbacks.size() - 1, -1, -1):
		var cb := _callbacks[i]
		if cb.is_valid():
			cb.call()
		else:
			_callbacks.remove_at(i)
