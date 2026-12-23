class_name GraphicsSettings
extends RefCounted

## Centralized graphics configuration, presets, persistence, and live engine application
## for CYBER-MECH RUNNER (Godot 4.7 Forward+).

const SAVE_PATH := "user://graphics_settings.cfg"
const CFG_SECTION := "graphics"

enum Preset {
	CUSTOM = -1,
	LOW = 0,
	MEDIUM = 1,
	HIGH = 2,
	ULTRA = 3,
}

const PRESET_NAMES := ["LOW", "MEDIUM", "HIGH", "ULTRA"]

const RESOLUTION_PRESETS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

const FPS_VALUES: Array[int] = [0, 30, 60, 90, 120, 144, 240]

const QUALITY_PRESETS: Dictionary = {
	Preset.LOW: {
		"render_scale": 0.70,
		"upscaling_mode": 1,
		"upscale_sharpness": 0.85,
		"msaa_3d": 0,
		"screen_space_aa": 0,
		"taa_enabled": false,
		"debanding": false,
		"shadow_quality": 0,
		"ssao_quality": 0,
		"ssil_enabled": false,
		"ssr_enabled": false,
		"anisotropic_filtering": 1,
		"mesh_lod_detail": 0,
		"glow_quality": 0,
		"parallax_detail": 1,
		"atmosphere_mist": false,
		"particle_density": 0,
	},
	Preset.MEDIUM: {
		"render_scale": 0.85,
		"upscaling_mode": 1,
		"upscale_sharpness": 0.90,
		"msaa_3d": 0,
		"screen_space_aa": 1,
		"taa_enabled": false,
		"debanding": true,
		"shadow_quality": 1,
		"ssao_quality": 0,
		"ssil_enabled": false,
		"ssr_enabled": false,
		"anisotropic_filtering": 2,
		"mesh_lod_detail": 1,
		"glow_quality": 1,
		"parallax_detail": 2,
		"atmosphere_mist": true,
		"particle_density": 1,
	},
	Preset.HIGH: {
		"render_scale": 1.00,
		"upscaling_mode": 0,
		"upscale_sharpness": 0.90,
		"msaa_3d": 1,
		"screen_space_aa": 0,
		"taa_enabled": false,
		"debanding": true,
		"shadow_quality": 3,
		"ssao_quality": 0,
		"ssil_enabled": false,
		"ssr_enabled": false,
		"anisotropic_filtering": 3,
		"mesh_lod_detail": 2,
		"glow_quality": 2,
		"parallax_detail": 3,
		"atmosphere_mist": true,
		"particle_density": 2,
	},
	Preset.ULTRA: {
		"render_scale": 1.00,
		"upscaling_mode": 0,
		"upscale_sharpness": 0.95,
		"msaa_3d": 2,
		"screen_space_aa": 2,
		"taa_enabled": false,
		"debanding": true,
		"shadow_quality": 4,
		"ssao_quality": 3,
		"ssil_enabled": true,
		"ssr_enabled": true,
		"anisotropic_filtering": 4,
		"mesh_lod_detail": 3,
		"glow_quality": 3,
		"parallax_detail": 3,
		"atmosphere_mist": true,
		"particle_density": 2,
	},
}

const PREF_DEFAULTS: Dictionary = {
	"window_mode": 0,
	"window_resolution": 0,
	"vsync_mode": 1,
	"fps_limit": 0,
	"tonemap_mode": 0,
	"exposure": 1.05,
	"brightness": 1.05,
	"contrast": 1.12,
	"saturation": 1.08,
	"camera_shake": 2,
	"perf_hud_mode": 0,
}

## Ordered tab + control specs used by GraphicsMenuPanel and validation.
const TABS: Array[String] = ["DISPLAY", "SCALING & AA", "LIGHTING", "POST & COLOR", "WORLD & VFX"]
const COMPACT_TABS: Array[String] = ["PERFORMANCE", "VISUALS & VFX"]

const OPTION_SPECS: Array[Dictionary] = [
	# Tab 0: DISPLAY
	{
		"key": "window_mode", "tab": 0, "kind": "enum",
		"platforms": ["desktop"],
		"label": "WINDOW MODE",
		"options": ["WINDOWED", "BORDERLESS", "FULLSCREEN", "EXCLUSIVE FS"],
		"desc": "Controls window framing. Borderless and Fullscreen fill your monitor without title bars.",
		"impact": "DISPLAY",
	},
	{
		"key": "window_resolution", "tab": 0, "kind": "enum",
		"platforms": ["desktop"],
		"options": ["1280 x 720 (720p)", "1366 x 768", "1600 x 900 (900p)", "1920 x 1080 (1080p)", "2560 x 1440 (1440p)", "3840 x 2160 (4K)"],
		"label": "WINDOW RESOLUTION",
		"desc": "Window size when in Windowed mode (automatically clamped to fit your display).",
		"impact": "GPU FILLRATE",
	},
	{
		"key": "vsync_mode", "tab": 0, "kind": "enum",
		"platforms": ["desktop"],
		"label": "V-SYNC",
		"options": ["OFF", "ON", "ADAPTIVE", "MAILBOX"],
		"desc": "Synchronizes frame presentation to monitor refresh to eliminate screen tearing.",
		"impact": "LATENCY",
	},
	{
		"key": "fps_limit", "tab": 0, "kind": "enum",
		"platforms": ["desktop", "mobile"], "compact_tab": 0, "compact_order": 3,
		"label": "FRAME RATE CAP",
		"options": ["UNLIMITED", "30 FPS", "60 FPS", "90 FPS", "120 FPS", "144 FPS", "240 FPS"],
		"desc": "Caps maximum rendered frames per second to reduce heat, noise, and power draw.",
		"impact": "THERMAL / FPS",
	},
	{
		"key": "perf_hud_mode", "tab": 0, "kind": "enum",
		"platforms": ["desktop", "mobile", "web"], "compact_tab": 0, "compact_order": 4,
		"label": "PERFORMANCE OVERLAY",
		"options": ["OFF", "FPS ONLY", "FPS + TELEMETRY"],
		"desc": "Displays live FPS, frame time, draw calls, and render scale in the corner of the HUD.",
		"impact": "NONE",
	},

	# Tab 1: SCALING & AA
	{
		"key": "render_scale", "tab": 1, "kind": "float",
		"platforms": ["desktop", "mobile", "web"], "compact_tab": 0, "compact_order": 0,
		"label": "3D RENDER SCALE",
		"min": 0.50, "max": 1.50, "step": 0.05, "unit": "%", "scale": 100.0,
		"desc": "Scales 3D world resolution independently while keeping menus and HUD razor-sharp.",
		"impact": "HIGH GPU",
	},
	{
		"key": "upscaling_mode", "tab": 1, "kind": "enum",
		"platforms": ["desktop"],
		"label": "UPSCALING FILTER",
		"options": ["BILINEAR", "FSR 1.0", "FSR 2.2"],
		"desc": "Spatial (FSR 1.0) or temporal (FSR 2.2) upscaling when 3D Render Scale is below 100%.",
		"impact": "LOW GPU",
	},
	{
		"key": "upscale_sharpness", "tab": 1, "kind": "float",
		"platforms": ["desktop"],
		"label": "FSR SHARPNESS",
		"min": 0.00, "max": 1.00, "step": 0.05, "unit": "%", "scale": 100.0,
		"desc": "Edge sharpening strength applied by FSR upscaling (higher = crisper neon edges).",
		"impact": "NEGLIGIBLE",
	},
	{
		"key": "msaa_3d", "tab": 1, "kind": "enum",
		"platforms": ["desktop", "mobile", "web"], "compact_tab": 0, "compact_order": 1,
		"label": "MSAA (3D)",
		"options": ["OFF", "2X", "4X", "8X"],
		"desc": "Hardware multi-sample anti-aliasing for geometry edges and mech silhouettes.",
		"impact": "MEDIUM-HIGH GPU",
	},
	{
		"key": "screen_space_aa", "tab": 1, "kind": "enum",
		"platforms": ["desktop"],
		"label": "POST ANTI-ALIASING",
		"options": ["OFF", "FXAA", "SMAA"],
		"desc": "Screen-space edge smoothing. SMAA cleans diagonal jaggies with minimal blur.",
		"impact": "LOW GPU",
	},
	{
		"key": "taa_enabled", "tab": 1, "kind": "bool",
		"platforms": ["desktop"],
		"label": "TEMPORAL AA (TAA)",
		"desc": "Blends sub-pixel samples across frames to eliminate shimmering on thin structures.",
		"impact": "LOW GPU",
	},
	{
		"key": "debanding", "tab": 1, "kind": "bool",
		"platforms": ["desktop"],
		"label": "COLOR DEBANDING",
		"desc": "Applies subtle dithering to eliminate staircase banding in dark synthwave sky gradients.",
		"impact": "NEGLIGIBLE",
	},

	# Tab 2: LIGHTING
	{
		"key": "shadow_quality", "tab": 2, "kind": "enum",
		"platforms": ["desktop", "mobile", "web"], "compact_tab": 0, "compact_order": 2,
		"label": "SHADOW QUALITY",
		"options": ["OFF", "LOW", "MEDIUM", "HIGH", "ULTRA"],
		"desc": "Controls directional sun shadow cascades, shadow atlas resolution (1K-8K), and softness.",
		"impact": "HIGH GPU",
	},
	{
		"key": "ssao_quality", "tab": 2, "kind": "enum",
		"platforms": ["desktop"],
		"label": "AMBIENT OCCLUSION (SSAO)",
		"options": ["OFF", "LOW", "MEDIUM", "HIGH", "ULTRA"],
		"desc": "Adds soft contact shadowing inside mech joints, platform crevices, and city alcoves.",
		"impact": "MEDIUM GPU",
	},
	{
		"key": "ssil_enabled", "tab": 2, "kind": "bool",
		"platforms": ["desktop"],
		"label": "INDIRECT LIGHTING (SSIL)",
		"desc": "Simulates real-time screen-space bounce light between neon emitters and surfaces.",
		"impact": "HIGH GPU",
	},
	{
		"key": "ssr_enabled", "tab": 2, "kind": "bool",
		"platforms": ["desktop"],
		"label": "SCREEN-SPACE REFLECTIONS",
		"desc": "Enables live glossy reflections on metallic platforms and futuristic armor plates.",
		"impact": "HIGH GPU",
	},
	{
		"key": "anisotropic_filtering", "tab": 2, "kind": "enum",
		"platforms": ["desktop"],
		"label": "ANISOTROPIC FILTERING",
		"options": ["OFF", "2X", "4X", "8X", "16X"],
		"desc": "Keeps angled platform tracks and architectural surface textures crisp at shallow angles.",
		"impact": "LOW GPU",
	},
	{
		"key": "mesh_lod_detail", "tab": 2, "kind": "enum",
		"platforms": ["desktop"],
		"label": "MESH GEOMETRY DETAIL",
		"options": ["LOW", "MEDIUM", "HIGH", "ULTRA"],
		"desc": "Adjusts 3D LOD switching threshold for foreground and parallax city meshes.",
		"impact": "LOW-MED GPU",
	},

	# Tab 3: POST & COLOR
	{
		"key": "glow_quality", "tab": 3, "kind": "enum",
		"platforms": ["desktop", "mobile", "web"], "compact_tab": 1, "compact_order": 2,
		"label": "NEON GLOW / BLOOM",
		"options": ["OFF", "LOW", "MEDIUM", "HIGH"],
		"desc": "Controls HDR bloom halo around plasma shots, thrusters, shield arcs, and city signs.",
		"impact": "LOW GPU",
	},
	{
		"key": "tonemap_mode", "tab": 3, "kind": "enum",
		"platforms": ["desktop"],
		"label": "TONE MAPPING",
		"options": ["LINEAR", "REINHARDT", "FILMIC", "ACES", "AGX"],
		"desc": "Selects HDR highlight compression curve. Linear preserves crisp neon hues; ACES/AgX feel cinematic.",
		"impact": "NEGLIGIBLE",
	},
	{
		"key": "exposure", "tab": 3, "kind": "float",
		"platforms": ["desktop"],
		"label": "EXPOSURE",
		"min": 0.75, "max": 1.35, "step": 0.05, "unit": "x", "scale": 1.0,
		"desc": "Overall scene HDR exposure multiplier before tone mapping.",
		"impact": "NONE",
	},
	{
		"key": "brightness", "tab": 3, "kind": "float",
		"platforms": ["desktop", "mobile", "web"], "compact_tab": 1, "compact_order": 4,
		"label": "BRIGHTNESS",
		"min": 0.75, "max": 1.35, "step": 0.05, "unit": "%", "scale": 100.0,
		"desc": "Post-process image brightness adjustment for varying screen conditions.",
		"impact": "NONE",
	},
	{
		"key": "contrast", "tab": 3, "kind": "float",
		"platforms": ["desktop"],
		"label": "CONTRAST",
		"min": 0.80, "max": 1.40, "step": 0.05, "unit": "%", "scale": 100.0,
		"desc": "Expands or compresses midtone separation between deep shadows and neon highlights.",
		"impact": "NONE",
	},
	{
		"key": "saturation", "tab": 3, "kind": "float",
		"platforms": ["desktop"],
		"label": "SATURATION",
		"min": 0.60, "max": 1.50, "step": 0.05, "unit": "%", "scale": 100.0,
		"desc": "Adjusts neon vibrancy across sky gradients, buildings, and weapon effects.",
		"impact": "NONE",
	},

	# Tab 4: WORLD & VFX
	{
		"key": "parallax_detail", "tab": 4, "kind": "enum",
		"platforms": ["desktop", "mobile", "web"], "compact_tab": 1, "compact_order": 0,
		"label": "PARALLAX CITY DETAIL",
		"options": ["MINIMAL", "LOW", "MEDIUM", "HIGH"],
		"desc": "Toggles foreground silhouettes, mid-city skyscrapers, and flying drone traffic lanes.",
		"impact": "MEDIUM GPU",
	},
	{
		"key": "atmosphere_mist", "tab": 4, "kind": "bool",
		"platforms": ["desktop", "mobile", "web"], "compact_tab": 1, "compact_order": 1,
		"label": "ATMOSPHERIC MIST & HAZE",
		"desc": "Renders drifting valley fog ribbons, sky clouds, and layer aerial haze gradients.",
		"impact": "LOW-MED GPU",
	},
	{
		"key": "particle_density", "tab": 4, "kind": "enum",
		"platforms": ["desktop", "mobile", "web"], "compact_tab": 1, "compact_order": 3,
		"label": "IMPACT SPARKS & VFX",
		"options": ["MINIMAL", "REDUCED", "FULL"],
		"desc": "Scales combat impact bursts, thruster sparks, and boss explosion shard counts.",
		"impact": "LOW CPU/GPU",
	},
	{
		"key": "camera_shake", "tab": 4, "kind": "enum",
		"platforms": ["desktop", "mobile", "web"], "compact_tab": 1, "compact_order": 5,
		"label": "CAMERA SHAKE",
		"options": ["OFF", "REDUCED (50%)", "FULL (100%)"],
		"desc": "Scales impact and boss slam camera shake intensity for visual comfort.",
		"impact": "COMFORT",
	},
]

static var _loaded: bool = false
static var _values: Dictionary = {}
static var _spec_by_key: Dictionary = {}
static var _callbacks: Array[Callable] = []

static var _tree_ref: WeakRef = null
static var _sun_ref: WeakRef = null
static var _env_ref: WeakRef = null
static var _parallax_ref: WeakRef = null
static var _hud_ref: WeakRef = null

## Cached fast runtime scalars for hot paths (PlatformerCamera3D, SciFiVisual3D, GameHudUI).
static var camera_shake_scale: float = 1.0
static var vfx_particle_scale: float = 1.0
static var perf_hud_mode: int = 0
static var mobile_profile_override: bool = false
static var web_profile_override: bool = false

static func is_mobile_profile() -> bool:
	return mobile_profile_override or OS.has_feature("mobile")

static func is_web_profile() -> bool:
	return (not is_mobile_profile()) and (web_profile_override or OS.has_feature("web"))

static func get_platform_profile() -> String:
	if is_mobile_profile():
		return "mobile"
	if is_web_profile():
		return "web"
	return "desktop"

static func get_tabs() -> Array[String]:
	return TABS if get_platform_profile() == "desktop" else COMPACT_TABS

static func is_spec_visible_on_platform(spec: Dictionary, profile: String = "") -> bool:
	var prof := get_platform_profile() if profile.is_empty() else profile
	if prof == "desktop":
		return true
	var plats: Array = spec.get("platforms", ["desktop"])
	return plats.has(prof)

static func _is_forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"

static func _ensure_specs() -> void:
	if not _spec_by_key.is_empty():
		return
	for spec in OPTION_SPECS:
		_spec_by_key[spec["key"]] = spec

static func default_preset() -> int:
	if is_mobile_profile() or is_web_profile():
		return Preset.MEDIUM
	return Preset.HIGH

static func _build_default_dict() -> Dictionary:
	var out: Dictionary = QUALITY_PRESETS[default_preset()].duplicate()
	for k in PREF_DEFAULTS:
		out[k] = PREF_DEFAULTS[k]
	if is_mobile_profile():
		# Cap fresh Android installs at 60 FPS to prevent 120Hz thermal throttling lag.
		out["fps_limit"] = 2
	return out

static func ensure_loaded() -> void:
	if _loaded:
		return
	load_settings()

static func load_settings() -> void:
	_ensure_specs()
	_values = _build_default_dict()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		for k in _values.keys():
			if cfg.has_section_key(CFG_SECTION, k):
				_values[k] = _sanitize_value(k, cfg.get_value(CFG_SECTION, k, _values[k]))
	_loaded = true
	_sync_runtime_scalars()

static func save_settings() -> void:
	ensure_loaded()
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	for k in _values:
		cfg.set_value(CFG_SECTION, k, _values[k])
	cfg.save(SAVE_PATH)

static func get_value(key: String) -> Variant:
	ensure_loaded()
	return _values.get(key, null)

static func get_all_values() -> Dictionary:
	ensure_loaded()
	return _values.duplicate()

static func get_spec(key: String) -> Dictionary:
	_ensure_specs()
	return _spec_by_key.get(key, {})

static func get_specs_for_tab(tab_idx: int, profile: String = "") -> Array[Dictionary]:
	var prof := get_platform_profile() if profile.is_empty() else profile
	var out: Array[Dictionary] = []
	for s in OPTION_SPECS:
		if not is_spec_visible_on_platform(s, prof):
			continue
		var target_tab := int(s["tab"]) if prof == "desktop" else int(s.get("compact_tab", -1))
		if target_tab == tab_idx:
			out.append(s)
	if prof != "desktop":
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("compact_order", 99)) < int(b.get("compact_order", 99))
		)
	return out

static func get_visible_specs(profile: String = "") -> Array[Dictionary]:
	var prof := get_platform_profile() if profile.is_empty() else profile
	var out: Array[Dictionary] = []
	for s in OPTION_SPECS:
		if is_spec_visible_on_platform(s, prof):
			out.append(s)
	return out

static func _sanitize_value(key: String, raw: Variant) -> Variant:
	_ensure_specs()
	if not _spec_by_key.has(key):
		return raw
	var spec: Dictionary = _spec_by_key[key]
	match spec["kind"]:
		"bool":
			return bool(raw)
		"enum":
			var opts: Array = spec["options"]
			return clampi(int(raw), 0, maxi(0, opts.size() - 1))
		"float":
			var lo := float(spec["min"])
			var hi := float(spec["max"])
			var step := float(spec["step"])
			var v := clampf(float(raw), lo, hi)
			if step > 0.0:
				v = snappedf(v, step)
			return clampf(v, lo, hi)
	return raw

static func set_setting(key: String, val: Variant, save_now: bool = true) -> void:
	ensure_loaded()
	if not _values.has(key):
		return
	var sanitized: Variant = _sanitize_value(key, val)
	if typeof(_values[key]) == typeof(sanitized) and _values[key] == sanitized:
		return
	_values[key] = sanitized
	_sync_runtime_scalars()
	apply_all()
	if save_now:
		save_settings()
	_notify_changed()

static func apply_preset(preset_id: int, save_now: bool = true) -> void:
	ensure_loaded()
	if not QUALITY_PRESETS.has(preset_id):
		return
	var preset_vals: Dictionary = QUALITY_PRESETS[preset_id]
	for k in preset_vals:
		_values[k] = preset_vals[k]
	_sync_runtime_scalars()
	apply_all()
	if save_now:
		save_settings()
	_notify_changed()

static func reset_defaults(save_now: bool = true) -> void:
	ensure_loaded()
	_values = _build_default_dict()
	_sync_runtime_scalars()
	apply_all()
	if save_now:
		save_settings()
	_notify_changed()

static func detect_preset() -> int:
	ensure_loaded()
	for pid in [Preset.LOW, Preset.MEDIUM, Preset.HIGH, Preset.ULTRA]:
		var pdict: Dictionary = QUALITY_PRESETS[pid]
		var exact := true
		for k in pdict:
			var cur = _values.get(k)
			var target = pdict[k]
			if cur is float or target is float:
				if absf(float(cur) - float(target)) > 0.015:
					exact = false
					break
			elif cur != target:
				exact = false
				break
		if exact:
			return pid
	return Preset.CUSTOM

static func get_preset_label() -> String:
	var pid := detect_preset()
	if pid == Preset.CUSTOM:
		return "CUSTOM"
	return PRESET_NAMES[pid]

static func format_value(key: String) -> String:
	ensure_loaded()
	_ensure_specs()
	var spec: Dictionary = _spec_by_key.get(key, {})
	if spec.is_empty():
		return str(_values.get(key, ""))
	var v = _values.get(key)
	match spec["kind"]:
		"bool":
			return "ON" if bool(v) else "OFF"
		"enum":
			var opts: Array = spec["options"]
			return str(opts[clampi(int(v), 0, opts.size() - 1)])
		"float":
			var sc := float(spec.get("scale", 1.0))
			var unit := str(spec.get("unit", ""))
			if sc >= 99.0:
				return "%d%s" % [int(round(float(v) * sc)), unit]
			return "%.2f%s" % [float(v) * sc, unit]
	return str(v)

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

static func _notify_changed() -> void:
	for i in range(_callbacks.size() - 1, -1, -1):
		var cb := _callbacks[i]
		if cb.is_valid():
			cb.call()
		else:
			_callbacks.remove_at(i)

static func _sync_runtime_scalars() -> void:
	var shake_idx := int(_values.get("camera_shake", 2))
	camera_shake_scale = 0.0 if shake_idx == 0 else (0.5 if shake_idx == 1 else 1.0)
	var vfx_idx := int(_values.get("particle_density", 2))
	if is_mobile_profile():
		vfx_particle_scale = 0.25 if vfx_idx == 0 else (0.45 if vfx_idx == 1 else 0.75)
	else:
		vfx_particle_scale = 0.25 if vfx_idx == 0 else (0.60 if vfx_idx == 1 else 1.0)
	perf_hud_mode = int(_values.get("perf_hud_mode", 0))

static func register_scene_targets(
	tree: SceneTree,
	sun: DirectionalLight3D = null,
	world_env: WorldEnvironment = null,
	parallax: Node = null,
	hud: CanvasLayer = null
) -> void:
	_tree_ref = weakref(tree) if tree else null
	_sun_ref = weakref(sun) if sun else null
	_env_ref = weakref(world_env) if world_env else null
	_parallax_ref = weakref(parallax) if parallax else null
	_hud_ref = weakref(hud) if hud else null

static func apply_all(tree_override: SceneTree = null) -> void:
	ensure_loaded()
	_sync_runtime_scalars()

	var tree: SceneTree = tree_override
	if tree == null and _tree_ref != null:
		tree = _tree_ref.get_ref() as SceneTree
	if tree == null:
		var ml := Engine.get_main_loop()
		if ml is SceneTree:
			tree = ml as SceneTree

	_apply_display_and_fps()

	var root_vp: Viewport = tree.root if tree != null else null
	if root_vp != null:
		_apply_viewport(root_vp)

	var sun: DirectionalLight3D = _sun_ref.get_ref() as DirectionalLight3D if _sun_ref else null
	_apply_shadows(sun)

	var world_env: WorldEnvironment = _env_ref.get_ref() as WorldEnvironment if _env_ref else null
	_apply_environment(world_env)

	var parallax: Node = _parallax_ref.get_ref() as Node if _parallax_ref else null
	if parallax != null and parallax.has_method("set_graphics_detail"):
		parallax.call("set_graphics_detail", int(_values["parallax_detail"]), bool(_values["atmosphere_mist"]))

	var hud: Node = _hud_ref.get_ref() as Node if _hud_ref else null
	if hud != null and hud.has_method("apply_graphics_settings"):
		hud.call("apply_graphics_settings")

static func _apply_display_and_fps() -> void:
	var fps_idx := clampi(int(_values["fps_limit"]), 0, FPS_VALUES.size() - 1)
	Engine.max_fps = FPS_VALUES[fps_idx]

	var ds_name := DisplayServer.get_name()
	if ds_name == "headless" or is_web_profile() or is_mobile_profile():
		return

	var vsync_idx := clampi(int(_values["vsync_mode"]), 0, 3)
	var vsync_enum := DisplayServer.VSYNC_ENABLED
	match vsync_idx:
		0: vsync_enum = DisplayServer.VSYNC_DISABLED
		1: vsync_enum = DisplayServer.VSYNC_ENABLED
		2: vsync_enum = DisplayServer.VSYNC_ADAPTIVE
		3: vsync_enum = DisplayServer.VSYNC_MAILBOX
	DisplayServer.window_set_vsync_mode(vsync_enum)

	var win_mode_idx := clampi(int(_values["window_mode"]), 0, 3)
	var screen := DisplayServer.window_get_current_screen()
	var usable_rect := DisplayServer.screen_get_usable_rect(screen)
	var full_size := DisplayServer.screen_get_size(screen)
	var screen_pos := DisplayServer.screen_get_position(screen)
	var can_move := not ("wayland" in ds_name.to_lower())

	match win_mode_idx:
		0: # Windowed
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var res_idx := clampi(int(_values["window_resolution"]), 0, RESOLUTION_PRESETS.size() - 1)
			var target := RESOLUTION_PRESETS[res_idx]
			if usable_rect.size.x > 320 and usable_rect.size.y > 240:
				target.x = mini(target.x, usable_rect.size.x)
				target.y = mini(target.y, usable_rect.size.y)
			if DisplayServer.window_get_size() != target:
				DisplayServer.window_set_size(target)
			if can_move and (usable_rect.size.x > target.x or usable_rect.size.y > target.y):
				var cx := usable_rect.position.x + maxi(0, (usable_rect.size.x - target.x) / 2)
				var cy := usable_rect.position.y + maxi(0, (usable_rect.size.y - target.y) / 2)
				DisplayServer.window_set_position(Vector2i(cx, cy))
		1: # Borderless
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			if full_size.x > 320 and full_size.y > 240:
				if can_move:
					DisplayServer.window_set_position(screen_pos)
				if DisplayServer.window_get_size() != full_size:
					DisplayServer.window_set_size(full_size)
		2: # Fullscreen
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		3: # Exclusive Fullscreen
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

static func _compute_effective_render_scale(vp: Viewport, user_scale: float) -> float:
	if not is_mobile_profile():
		return user_scale
	var vp_h := float(vp.get_visible_rect().size.y)
	if vp_h <= 1.0:
		vp_h = float(DisplayServer.window_get_size().y)
	if vp_h <= 720.0:
		return user_scale
	var max_h := 720.0 if user_scale <= 0.88 else 900.0
	if user_scale <= 0.72:
		max_h = 540.0
	return clampf(minf(user_scale, max_h / vp_h), 0.50, 1.50)

static func _apply_viewport(vp: Viewport) -> void:
	var user_scale := float(_values["render_scale"])
	var scale := _compute_effective_render_scale(vp, user_scale)
	var up_idx := clampi(int(_values["upscaling_mode"]), 0, 2)
	var up_mode := Viewport.SCALING_3D_MODE_BILINEAR
	if scale < 0.999 and _is_forward_plus():
		match up_idx:
			0: up_mode = Viewport.SCALING_3D_MODE_BILINEAR
			1: up_mode = Viewport.SCALING_3D_MODE_FSR
			2: up_mode = Viewport.SCALING_3D_MODE_FSR2
	# Reset to bilinear before changing scaling_3d_scale so crossing >=1.0 never triggers FSR downsampling warnings.
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = scale
	if up_mode != Viewport.SCALING_3D_MODE_BILINEAR:
		vp.scaling_3d_mode = up_mode
	vp.fsr_sharpness = clampf((1.0 - float(_values["upscale_sharpness"])) * 2.0, 0.0, 2.0)

	var msaa_idx := clampi(int(_values["msaa_3d"]), 0, 3)
	vp.msaa_3d = get_msaa_enum(msaa_idx)

	var ssaa_idx := clampi(int(_values["screen_space_aa"]), 0, 2)
	match ssaa_idx:
		0: vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		1: vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		2: vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA

	vp.use_taa = bool(_values["taa_enabled"])
	vp.use_debanding = bool(_values["debanding"])

	var aniso_idx := clampi(int(_values["anisotropic_filtering"]), 0, 4)
	match aniso_idx:
		0: vp.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED
		1: vp.anisotropic_filtering_level = Viewport.ANISOTROPY_2X
		2: vp.anisotropic_filtering_level = Viewport.ANISOTROPY_4X
		3: vp.anisotropic_filtering_level = Viewport.ANISOTROPY_8X
		4: vp.anisotropic_filtering_level = Viewport.ANISOTROPY_16X

	var lod_idx := clampi(int(_values["mesh_lod_detail"]), 0, 3)
	match lod_idx:
		0: vp.mesh_lod_threshold = 4.0
		1: vp.mesh_lod_threshold = 2.0
		2: vp.mesh_lod_threshold = 1.0
		3: vp.mesh_lod_threshold = 0.25

static func get_msaa_enum(msaa_idx: int = -1) -> Viewport.MSAA:
	var idx := int(_values.get("msaa_3d", 1)) if msaa_idx < 0 else clampi(msaa_idx, 0, 3)
	match idx:
		0: return Viewport.MSAA_DISABLED
		1: return Viewport.MSAA_2X
		2: return Viewport.MSAA_4X
		3: return Viewport.MSAA_8X
	return Viewport.MSAA_2X

static func _apply_shadows(sun: DirectionalLight3D) -> void:
	var sq := clampi(int(_values["shadow_quality"]), 0, 4)
	var mobile := is_mobile_profile()
	if mobile and sq <= 1:
		# Default Android preset avoids expensive full-scene shadow passes while preserving directional key lighting.
		sq = 0
	elif mobile and sq >= 2:
		sq = 1
	match sq:
		0: # OFF
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
		1: # LOW
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD if mobile else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
		2: # MEDIUM
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
		3: # HIGH
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
		4: # ULTRA
			RenderingServer.directional_shadow_atlas_set_size(8192, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)

	if sun == null or not is_instance_valid(sun):
		return

	if sq == 0:
		sun.shadow_enabled = false
	else:
		sun.shadow_enabled = true
		match sq:
			1:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				sun.directional_shadow_max_distance = 24.0
				sun.shadow_blur = 0.75
			2:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				sun.directional_shadow_split_1 = 0.35
				sun.directional_shadow_max_distance = 30.0
				sun.shadow_blur = 0.90
			3:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				sun.directional_shadow_split_1 = 0.35
				sun.directional_shadow_max_distance = 36.0
				sun.shadow_blur = 1.00
			4:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				sun.directional_shadow_split_1 = 0.22
				sun.directional_shadow_split_2 = 0.48
				sun.directional_shadow_split_3 = 0.76
				sun.directional_shadow_max_distance = 54.0
				sun.shadow_blur = 1.05

static func _apply_environment(world_env: WorldEnvironment) -> void:
	var fwd_plus := _is_forward_plus()
	var ssao_q := clampi(int(_values["ssao_quality"]), 0, 4) if fwd_plus else 0
	if fwd_plus:
		match ssao_q:
			1: RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
			2: RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
			3: RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, false, 0.5, 2, 50.0, 300.0)
			4: RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_ULTRA, false, 0.4, 3, 50.0, 300.0)

	var ssil_on := bool(_values["ssil_enabled"]) and fwd_plus
	if ssil_on:
		var ssil_q := RenderingServer.ENV_SSIL_QUALITY_HIGH if detect_preset() == Preset.ULTRA else RenderingServer.ENV_SSIL_QUALITY_MEDIUM
		RenderingServer.environment_set_ssil_quality(ssil_q, true, 0.5, 2, 50.0, 300.0)

	if world_env == null or not is_instance_valid(world_env) or world_env.environment == null:
		return

	var env := world_env.environment
	if fwd_plus:
		env.ssao_enabled = ssao_q > 0
		if ssao_q > 0:
			env.ssao_intensity = 1.6 if ssao_q <= 2 else 1.85
			env.ssao_radius = 1.0 if ssao_q <= 2 else 1.15
		env.ssil_enabled = ssil_on
		env.ssr_enabled = bool(_values["ssr_enabled"])
		if env.ssr_enabled:
			env.ssr_max_steps = 48 if detect_preset() == Preset.ULTRA else 32

	var gq := clampi(int(_values["glow_quality"]), 0, 3)
	env.glow_hdr_scale = 1.45
	env.glow_hdr_luminance_cap = 3.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var use_two_mips := (gq <= 1) or (is_mobile_profile() and gq <= 2)
	env.set_glow_level(0, true)
	env.set_glow_level(1, true)
	env.set_glow_level(2, not use_two_mips)
	match gq:
		0:
			env.glow_enabled = false
		1:
			env.glow_enabled = true
			env.glow_hdr_threshold = 1.90
			env.glow_intensity = 0.16
			env.glow_bloom = 0.0
		2:
			env.glow_enabled = true
			env.glow_hdr_threshold = 1.75
			env.glow_intensity = 0.24
			env.glow_bloom = 0.0
		3:
			env.glow_enabled = true
			env.glow_hdr_threshold = 1.60
			env.glow_intensity = 0.30
			env.glow_bloom = 0.0

	var tm := clampi(int(_values["tonemap_mode"]), 0, 4)
	match tm:
		0: env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		1: env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
		2: env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		3: env.tonemap_mode = Environment.TONE_MAPPER_ACES
		4: env.tonemap_mode = Environment.TONE_MAPPER_AGX

	env.tonemap_exposure = float(_values["exposure"])
	env.adjustment_enabled = true
	env.adjustment_brightness = float(_values["brightness"])
	env.adjustment_contrast = float(_values["contrast"])
	env.adjustment_saturation = float(_values["saturation"])
