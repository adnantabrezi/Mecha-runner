class_name InputBindingsConfig
extends RefCounted

const SAVE_PATH := "user://input_bindings.cfg"
const CFG_SECTION := "bindings"

const ACTION_SPECS: Array[Dictionary] = [
	{
		"id": "p1_left", "group": "SOLO / P1", "label": "MOVE LEFT",
		"keys": [KEY_A, KEY_LEFT], "coop_p1_keys": [KEY_A], "mouse": -1, "joy_btns": [JOY_BUTTON_DPAD_LEFT],
	},
	{
		"id": "p1_right", "group": "SOLO / P1", "label": "MOVE RIGHT",
		"keys": [KEY_D, KEY_RIGHT], "coop_p1_keys": [KEY_D], "mouse": -1, "joy_btns": [JOY_BUTTON_DPAD_RIGHT],
	},
	{
		"id": "p1_jump", "group": "SOLO / P1", "label": "JUMP / AIR JET",
		"keys": [KEY_SPACE, KEY_W, KEY_UP], "coop_p1_keys": [KEY_SPACE, KEY_W], "mouse": -1, "joy_btns": [JOY_BUTTON_A],
	},
	{
		"id": "p1_fire", "group": "SOLO / P1", "label": "PLASMA FIRE",
		"keys": [KEY_F, KEY_K, KEY_ENTER], "coop_p1_keys": [KEY_F, KEY_G], "mouse": MOUSE_BUTTON_LEFT, "joy_btns": [JOY_BUTTON_B],
	},
	{
		"id": "p1_dash", "group": "SOLO / P1", "label": "COMBAT DASH",
		"keys": [KEY_E, KEY_C, KEY_CTRL], "coop_p1_keys": [KEY_E, KEY_C, KEY_CTRL], "mouse": MOUSE_BUTTON_RIGHT, "joy_btns": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_Y],
	},
	{
		"id": "p1_aim_down", "group": "SOLO / P1", "label": "AIM DOWN",
		"keys": [KEY_S, KEY_DOWN], "coop_p1_keys": [KEY_S], "mouse": -1, "joy_btns": [],
	},
	{
		"id": "p1_weapon_next", "group": "SOLO / P1", "label": "CYCLE WEAPON",
		"keys": [KEY_Q], "coop_p1_keys": [KEY_Q], "mouse": -1, "joy_btns": [JOY_BUTTON_X],
	},
	{
		"id": "p1_fusion", "group": "SYSTEM", "label": "GIGA-FUSION (CO-OP)",
		"keys": [KEY_C], "coop_p1_keys": [KEY_C], "mouse": -1, "joy_btns": [JOY_BUTTON_BACK],
	},
	{
		"id": "pause", "group": "SYSTEM", "label": "PAUSE / BACK",
		"keys": [KEY_ESCAPE, KEY_P], "coop_p1_keys": [KEY_ESCAPE, KEY_P], "mouse": -1, "joy_btns": [JOY_BUTTON_START],
	},
	{
		"id": "p2_left", "group": "LOCAL P2", "label": "P2 MOVE LEFT",
		"keys": [KEY_LEFT], "coop_p1_keys": [KEY_LEFT], "mouse": -1, "joy_btns": [JOY_BUTTON_DPAD_LEFT],
	},
	{
		"id": "p2_right", "group": "LOCAL P2", "label": "P2 MOVE RIGHT",
		"keys": [KEY_RIGHT], "coop_p1_keys": [KEY_RIGHT], "mouse": -1, "joy_btns": [JOY_BUTTON_DPAD_RIGHT],
	},
	{
		"id": "p2_jump", "group": "LOCAL P2", "label": "P2 JUMP / AIR JET",
		"keys": [KEY_UP], "coop_p1_keys": [KEY_UP], "mouse": -1, "joy_btns": [JOY_BUTTON_A],
	},
	{
		"id": "p2_fire", "group": "LOCAL P2", "label": "P2 PLASMA FIRE",
		"keys": [KEY_ENTER, KEY_KP_ENTER, KEY_K, KEY_L], "coop_p1_keys": [KEY_ENTER, KEY_KP_ENTER, KEY_K, KEY_L], "mouse": -1, "joy_btns": [JOY_BUTTON_B],
	},
	{
		"id": "p2_dash", "group": "LOCAL P2", "label": "P2 COMBAT DASH",
		"keys": [KEY_PERIOD, KEY_CTRL], "coop_p1_keys": [KEY_PERIOD, KEY_CTRL], "mouse": -1, "joy_btns": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_Y],
	},
	{
		"id": "p2_aim_down", "group": "LOCAL P2", "label": "P2 AIM DOWN",
		"keys": [KEY_DOWN], "coop_p1_keys": [KEY_DOWN], "mouse": -1, "joy_btns": [],
	},
]

static var _loaded: bool = false
static var _custom_keys: Dictionary = {} # action_id -> Array[int]
static var _custom_joy: Dictionary = {} # action_id -> Array[int]
static var _spec_by_id: Dictionary = {}

static func _init_lookup() -> void:
	if not _spec_by_id.is_empty():
		return
	for s in ACTION_SPECS:
		_spec_by_id[str(s["id"])] = s

static func ensure_loaded() -> void:
	if not _loaded:
		load_settings()

static func load_settings() -> void:
	_init_lookup()
	_custom_keys.clear()
	_custom_joy.clear()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK and cfg.has_section(CFG_SECTION):
		for s in ACTION_SPECS:
			var aid := str(s["id"])
			var kkey := aid + "_keys"
			if cfg.has_section_key(CFG_SECTION, kkey):
				var arr: PackedInt32Array = cfg.get_value(CFG_SECTION, kkey, PackedInt32Array())
				var list: Array[int] = []
				for v in arr:
					list.append(int(v))
				if not list.is_empty():
					_custom_keys[aid] = list
			var jkey := aid + "_joy"
			if cfg.has_section_key(CFG_SECTION, jkey):
				var jarr: PackedInt32Array = cfg.get_value(CFG_SECTION, jkey, PackedInt32Array())
				var jlist: Array[int] = []
				for v in jarr:
					jlist.append(int(v))
				_custom_joy[aid] = jlist
	_loaded = true

static func save_settings() -> void:
	_init_lookup()
	var cfg := ConfigFile.new()
	for aid in _custom_keys:
		cfg.set_value(CFG_SECTION, str(aid) + "_keys", PackedInt32Array(_custom_keys[aid]))
	for aid in _custom_joy:
		cfg.set_value(CFG_SECTION, str(aid) + "_joy", PackedInt32Array(_custom_joy[aid]))
	cfg.save(SAVE_PATH)

static func reset_defaults() -> void:
	_custom_keys.clear()
	_custom_joy.clear()
	_loaded = true
	save_settings()

static func set_key_binding(action_id: String, keycode: int) -> void:
	ensure_loaded()
	if not _spec_by_id.has(action_id) or keycode <= 0:
		return
	_custom_keys[action_id] = [keycode]
	save_settings()

static func set_joy_binding(action_id: String, joy_btn: int) -> void:
	ensure_loaded()
	if not _spec_by_id.has(action_id) or joy_btn < 0:
		return
	_custom_joy[action_id] = [joy_btn]
	save_settings()

static func clear_action_custom(action_id: String) -> void:
	ensure_loaded()
	_custom_keys.erase(action_id)
	_custom_joy.erase(action_id)
	save_settings()

static func get_keys(action_id: String, use_coop_p1: bool = false) -> Array:
	ensure_loaded()
	if _custom_keys.has(action_id):
		return _custom_keys[action_id]
	var spec: Dictionary = _spec_by_id.get(action_id, {})
	if use_coop_p1 and spec.has("coop_p1_keys"):
		return spec["coop_p1_keys"]
	return spec.get("keys", [])

static func get_joy_buttons(action_id: String) -> Array:
	ensure_loaded()
	if _custom_joy.has(action_id):
		return _custom_joy[action_id]
	var spec: Dictionary = _spec_by_id.get(action_id, {})
	return spec.get("joy_btns", [])

static func is_key_action_held(action_id: String, use_coop_p1: bool = false) -> bool:
	for kc in get_keys(action_id, use_coop_p1):
		if Input.is_key_pressed(int(kc)):
			return true
	return false

static func is_mouse_action_held(action_id: String, ui_blocked: bool) -> bool:
	if ui_blocked:
		return false
	var spec: Dictionary = _spec_by_id.get(action_id, {})
	var mb := int(spec.get("mouse", -1))
	if mb >= 0:
		return Input.is_mouse_button_pressed(mb as MouseButton)
	return false

static func is_joy_action_held(action_id: String, pad_id: int) -> bool:
	if not Input.get_connected_joypads().has(pad_id):
		return false
	for jb in get_joy_buttons(action_id):
		if Input.is_joy_button_pressed(pad_id, int(jb) as JoyButton):
			return true
	return false

static func format_keys(action_id: String) -> String:
	var ks := get_keys(action_id, false)
	if ks.is_empty():
		return "UNBOUND"
	var parts: Array[String] = []
	for kc in ks:
		parts.append(OS.get_keycode_string(int(kc) as Key).to_upper())
	var spec: Dictionary = _spec_by_id.get(action_id, {})
	var mb := int(spec.get("mouse", -1))
	if mb == MOUSE_BUTTON_LEFT:
		parts.append("LMB")
	elif mb == MOUSE_BUTTON_RIGHT:
		parts.append("RMB")
	return " / ".join(parts)

static func format_joy(action_id: String) -> String:
	var jbs := get_joy_buttons(action_id)
	if jbs.is_empty():
		return "—"
	var parts: Array[String] = []
	for jb in jbs:
		parts.append(_joy_btn_name(int(jb)))
	return " / ".join(parts)

static func _joy_btn_name(jb: int) -> String:
	match jb:
		JOY_BUTTON_A: return "A"
		JOY_BUTTON_B: return "B"
		JOY_BUTTON_X: return "X"
		JOY_BUTTON_Y: return "Y"
		JOY_BUTTON_LEFT_SHOULDER: return "LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "RB"
		JOY_BUTTON_START: return "START"
		JOY_BUTTON_BACK: return "SELECT"
		JOY_BUTTON_DPAD_LEFT: return "DPAD-L"
		JOY_BUTTON_DPAD_RIGHT: return "DPAD-R"
		JOY_BUTTON_DPAD_UP: return "DPAD-U"
		JOY_BUTTON_DPAD_DOWN: return "DPAD-D"
	return "BTN %d" % jb
