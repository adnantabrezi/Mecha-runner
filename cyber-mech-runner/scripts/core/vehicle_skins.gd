class_name VehicleSkins
extends RefCounted

const DEFAULT_SKIN_ID := "crimson_zero"
const DEFAULT_GLOW_ID := "auto"

const SKIN_CATALOG: Array[Dictionary] = [
	{
		"id": "crimson_zero",
		"name": "CRIMSON ZERO",
		"subtitle": "FACTORY OVERDRIVE EDITION",
		"cost": 0,
		"primary": Color(0.84, 0.14, 0.17),
		"stage2_paint": Color(0.96, 0.58, 0.08),
		"accent": Color(0.98, 0.80, 0.30),
		"alloy": Color(0.90, 0.92, 0.95),
		"dark": Color(0.24, 0.27, 0.34),
		"glow": Color(0.14, 0.92, 1.00),
		"glass": Color(0.10, 0.26, 0.42),
		"metallic": 0.36,
		"smoothness": 0.80,
	},
	{
		"id": "cobalt_apex",
		"name": "COBALT APEX",
		"subtitle": "ELECTRIC METALLIC BLUE",
		"cost": 40,
		"primary": Color(0.10, 0.42, 0.96),
		"stage2_paint": Color(0.22, 0.72, 1.00),
		"accent": Color(0.62, 0.88, 1.00),
		"alloy": Color(0.88, 0.93, 0.98),
		"dark": Color(0.14, 0.20, 0.32),
		"glow": Color(0.24, 0.96, 1.00),
		"glass": Color(0.08, 0.24, 0.48),
		"metallic": 0.42,
		"smoothness": 0.82,
	},
	{
		"id": "emerald_striker",
		"name": "EMERALD STRIKER",
		"subtitle": "VENOM HYPER-GREEN",
		"cost": 40,
		"primary": Color(0.08, 0.74, 0.38),
		"stage2_paint": Color(0.28, 0.92, 0.44),
		"accent": Color(0.88, 0.98, 0.34),
		"alloy": Color(0.86, 0.92, 0.89),
		"dark": Color(0.12, 0.22, 0.19),
		"glow": Color(0.22, 1.00, 0.54),
		"glass": Color(0.08, 0.34, 0.26),
		"metallic": 0.38,
		"smoothness": 0.80,
	},
	{
		"id": "solar_gold",
		"name": "SOLAR APEX",
		"subtitle": "BURNISHED TITANIUM GOLD",
		"cost": 65,
		"primary": Color(0.96, 0.68, 0.12),
		"stage2_paint": Color(1.00, 0.84, 0.28),
		"accent": Color(1.00, 0.34, 0.14),
		"alloy": Color(0.94, 0.92, 0.86),
		"dark": Color(0.20, 0.18, 0.22),
		"glow": Color(1.00, 0.72, 0.14),
		"glass": Color(0.22, 0.20, 0.12),
		"metallic": 0.52,
		"smoothness": 0.86,
	},
	{
		"id": "neon_violet",
		"name": "NEON VIOLET",
		"subtitle": "ULTRAVIOLET SYNTHWAVE",
		"cost": 80,
		"primary": Color(0.56, 0.18, 0.94),
		"stage2_paint": Color(0.84, 0.24, 0.96),
		"accent": Color(0.22, 0.94, 1.00),
		"alloy": Color(0.88, 0.86, 0.96),
		"dark": Color(0.16, 0.13, 0.26),
		"glow": Color(0.94, 0.34, 1.00),
		"glass": Color(0.22, 0.12, 0.40),
		"metallic": 0.42,
		"smoothness": 0.82,
	},
	{
		"id": "subzero_cyan",
		"name": "SUBZERO CYAN",
		"subtitle": "GLACIAL PULSE ALLOY",
		"cost": 95,
		"primary": Color(0.06, 0.78, 0.92),
		"stage2_paint": Color(0.36, 0.94, 1.00),
		"accent": Color(0.94, 0.98, 1.00),
		"alloy": Color(0.92, 0.96, 1.00),
		"dark": Color(0.14, 0.24, 0.30),
		"glow": Color(0.55, 0.98, 1.00),
		"glass": Color(0.08, 0.30, 0.42),
		"metallic": 0.44,
		"smoothness": 0.84,
	},
	{
		"id": "phantom_stealth",
		"name": "PHANTOM STEALTH",
		"subtitle": "MATTE CARBON OBSIDIAN",
		"cost": 120,
		"primary": Color(0.16, 0.18, 0.22),
		"stage2_paint": Color(0.26, 0.29, 0.35),
		"accent": Color(0.98, 0.20, 0.34),
		"alloy": Color(0.46, 0.50, 0.56),
		"dark": Color(0.08, 0.09, 0.12),
		"glow": Color(1.00, 0.22, 0.36),
		"glass": Color(0.12, 0.08, 0.12),
		"metallic": 0.26,
		"smoothness": 0.58,
	},
	{
		"id": "arctic_prime",
		"name": "ARCTIC PRIME",
		"subtitle": "CERAMIC PEARL WHITE",
		"cost": 140,
		"primary": Color(0.66, 0.70, 0.76),
		"stage2_paint": Color(0.62, 0.69, 0.78),
		"accent": Color(0.92, 0.68, 0.20),
		"alloy": Color(0.68, 0.72, 0.78),
		"dark": Color(0.22, 0.25, 0.32),
		"glow": Color(0.16, 0.86, 1.00),
		"glass": Color(0.10, 0.22, 0.36),
		"metallic": 0.22,
		"smoothness": 0.88,
	},
	{
		"id": "chrono_prism",
		"name": "CHRONO PRISM",
		"subtitle": "ANIMATED IRIDESCENT HOLO-CHASSIS & HEX SCAN",
		"cost": 0,
		"paid": true,
		"price_usd": "$1.99",
		"product_id": "cyber_mech_skin_chrono_prism",
		"badge": "PREMIUM FX",
		"shader_id": "holo_prism",
		"primary": Color(0.16, 0.88, 1.00),
		"stage2_paint": Color(0.84, 0.26, 1.00),
		"accent": Color(0.96, 0.32, 1.00),
		"alloy": Color(0.92, 0.96, 1.00),
		"dark": Color(0.09, 0.13, 0.28),
		"glow": Color(0.24, 0.96, 1.00),
		"glass": Color(0.12, 0.18, 0.42),
		"metallic": 0.62,
		"smoothness": 0.86,
	},
	{
		"id": "inferno_eclipse",
		"name": "INFERNO ECLIPSE",
		"subtitle": "FORGED OBSIDIAN WITH PULSING MOLTEN MAGMA VEINS",
		"cost": 0,
		"paid": true,
		"price_usd": "$2.99",
		"product_id": "cyber_mech_skin_inferno_eclipse",
		"badge": "MYTHIC FX",
		"shader_id": "inferno_eclipse",
		"primary": Color(1.00, 0.32, 0.06),
		"stage2_paint": Color(1.00, 0.68, 0.14),
		"accent": Color(1.00, 0.74, 0.14),
		"alloy": Color(0.54, 0.52, 0.56),
		"dark": Color(0.07, 0.06, 0.08),
		"glow": Color(1.00, 0.46, 0.08),
		"glass": Color(0.24, 0.08, 0.04),
		"metallic": 0.48,
		"smoothness": 0.74,
	},
	{
		"id": "blood_samurai",
		"name": "CRIMSON RONIN",
		"subtitle": "SHOGUN LACQUER & KATANA GOLD",
		"cost": 55,
		"primary": Color(0.68, 0.06, 0.12),
		"stage2_paint": Color(0.86, 0.12, 0.18),
		"accent": Color(0.96, 0.76, 0.22),
		"alloy": Color(0.76, 0.74, 0.78),
		"dark": Color(0.11, 0.09, 0.12),
		"glow": Color(1.00, 0.62, 0.14),
		"glass": Color(0.18, 0.06, 0.08),
		"metallic": 0.40,
		"smoothness": 0.82,
	},
	{
		"id": "toxic_venom",
		"name": "TOXIC VIPER",
		"subtitle": "BIO-HAZARD ACID CHARTREUSE",
		"cost": 65,
		"primary": Color(0.56, 0.90, 0.08),
		"stage2_paint": Color(0.70, 1.00, 0.18),
		"accent": Color(0.18, 0.96, 0.44),
		"alloy": Color(0.62, 0.72, 0.60),
		"dark": Color(0.10, 0.14, 0.12),
		"glow": Color(0.52, 1.00, 0.16),
		"glass": Color(0.10, 0.26, 0.08),
		"metallic": 0.36,
		"smoothness": 0.80,
	},
	{
		"id": "amber_mecha02",
		"name": "AMBER MECHA-02",
		"subtitle": "HEAVY FOUNDRY HAZARD ORANGE",
		"cost": 75,
		"primary": Color(0.92, 0.34, 0.06),
		"stage2_paint": Color(1.00, 0.54, 0.10),
		"accent": Color(1.00, 0.84, 0.18),
		"alloy": Color(0.74, 0.76, 0.80),
		"dark": Color(0.16, 0.16, 0.20),
		"glow": Color(0.14, 0.94, 1.00),
		"glass": Color(0.10, 0.24, 0.32),
		"metallic": 0.42,
		"smoothness": 0.78,
	},
	{
		"id": "cyber_sakura",
		"name": "CYBER SAKURA",
		"subtitle": "NEON BLOSSOM & MIDNIGHT PLUM",
		"cost": 90,
		"primary": Color(0.94, 0.38, 0.64),
		"stage2_paint": Color(1.00, 0.56, 0.78),
		"accent": Color(0.98, 0.88, 0.94),
		"alloy": Color(0.90, 0.84, 0.90),
		"dark": Color(0.18, 0.10, 0.22),
		"glow": Color(1.00, 0.48, 0.82),
		"glass": Color(0.28, 0.12, 0.28),
		"metallic": 0.38,
		"smoothness": 0.84,
	},
	{
		"id": "dune_ghost",
		"name": "DUNE GHOST",
		"subtitle": "TACTICAL DESERT SPEC-OPS TAN",
		"cost": 105,
		"primary": Color(0.68, 0.58, 0.40),
		"stage2_paint": Color(0.80, 0.68, 0.46),
		"accent": Color(0.84, 0.52, 0.16),
		"alloy": Color(0.56, 0.54, 0.48),
		"dark": Color(0.18, 0.19, 0.15),
		"glow": Color(1.00, 0.72, 0.22),
		"glass": Color(0.14, 0.18, 0.12),
		"metallic": 0.24,
		"smoothness": 0.56,
	},
	{
		"id": "laser_shock",
		"name": "LASER SHOCK",
		"subtitle": "80S ARCADE MAGENTA INTERCEPTOR",
		"cost": 115,
		"primary": Color(0.94, 0.10, 0.56),
		"stage2_paint": Color(1.00, 0.22, 0.74),
		"accent": Color(0.12, 0.94, 1.00),
		"alloy": Color(0.86, 0.88, 0.96),
		"dark": Color(0.10, 0.10, 0.26),
		"glow": Color(0.16, 0.96, 1.00),
		"glass": Color(0.12, 0.14, 0.38),
		"metallic": 0.44,
		"smoothness": 0.84,
	},
	{
		"id": "silver_valkyrie",
		"name": "SILVER VALKYRIE",
		"subtitle": "AEROSPACE BRUSHED TITANIUM",
		"cost": 135,
		"primary": Color(0.64, 0.72, 0.82),
		"stage2_paint": Color(0.74, 0.82, 0.92),
		"accent": Color(0.22, 0.78, 1.00),
		"alloy": Color(0.84, 0.88, 0.94),
		"dark": Color(0.18, 0.22, 0.28),
		"glow": Color(0.32, 0.92, 1.00),
		"glass": Color(0.08, 0.22, 0.40),
		"metallic": 0.56,
		"smoothness": 0.86,
	},
	{
		"id": "wyrm_protocol",
		"name": "WYRM PROTOCOL",
		"subtitle": "AEGIS R-03 BOSS TROPHY ARMOR",
		"cost": 155,
		"primary": Color(0.58, 0.08, 0.12),
		"stage2_paint": Color(0.76, 0.14, 0.18),
		"accent": Color(0.82, 0.84, 0.88),
		"alloy": Color(0.78, 0.80, 0.84),
		"dark": Color(0.09, 0.10, 0.13),
		"glow": Color(1.00, 0.36, 0.08),
		"glass": Color(0.22, 0.06, 0.08),
		"metallic": 0.48,
		"smoothness": 0.76,
	},
	{
		"id": "harvester_plate",
		"name": "HARVESTER X-04",
		"subtitle": "VOID BOSS PEARL & BLOOD CHROME",
		"cost": 175,
		"primary": Color(0.76, 0.78, 0.84),
		"stage2_paint": Color(0.68, 0.72, 0.80),
		"accent": Color(0.82, 0.08, 0.16),
		"alloy": Color(0.68, 0.72, 0.78),
		"dark": Color(0.11, 0.12, 0.16),
		"glow": Color(1.00, 0.12, 0.26),
		"glass": Color(0.20, 0.06, 0.10),
		"metallic": 0.52,
		"smoothness": 0.82,
	},
	{
		"id": "tron_matrix",
		"name": "TRON MATRIX",
		"subtitle": "ANIMATED CIRCUIT GRID & NEON EDGE",
		"cost": 200,
		"badge": "SHADER FX",
		"shader_id": "cyber_matrix",
		"primary": Color(0.06, 0.86, 1.00),
		"stage2_paint": Color(0.18, 0.96, 1.00),
		"accent": Color(0.24, 0.96, 1.00),
		"alloy": Color(0.26, 0.34, 0.44),
		"dark": Color(0.05, 0.08, 0.14),
		"glow": Color(0.14, 0.96, 1.00),
		"glass": Color(0.05, 0.18, 0.28),
		"metallic": 0.50,
		"smoothness": 0.84,
	},
	{
		"id": "aurora_nebula",
		"name": "AURORA NEBULA",
		"subtitle": "ANIMATED NORTHERN LIGHTS ARMOR",
		"cost": 235,
		"badge": "SHADER FX",
		"shader_id": "aurora_wave",
		"primary": Color(0.14, 0.92, 0.68),
		"stage2_paint": Color(0.42, 0.44, 1.00),
		"accent": Color(0.32, 1.00, 0.78),
		"alloy": Color(0.66, 0.84, 0.88),
		"dark": Color(0.08, 0.12, 0.22),
		"glow": Color(0.24, 1.00, 0.72),
		"glass": Color(0.08, 0.24, 0.30),
		"metallic": 0.52,
		"smoothness": 0.86,
	},
	{
		"id": "storm_breaker",
		"name": "STORM BREAKER",
		"subtitle": "HIGH-VOLTAGE ARC LIGHTNING FX",
		"cost": 270,
		"badge": "SHADER FX",
		"shader_id": "arc_lightning",
		"primary": Color(0.14, 0.48, 1.00),
		"stage2_paint": Color(0.46, 0.84, 1.00),
		"accent": Color(0.84, 0.96, 1.00),
		"alloy": Color(0.70, 0.78, 0.92),
		"dark": Color(0.08, 0.12, 0.24),
		"glow": Color(0.44, 0.88, 1.00),
		"glass": Color(0.08, 0.18, 0.38),
		"metallic": 0.54,
		"smoothness": 0.86,
	},
	{
		"id": "void_singularity",
		"name": "VOID SINGULARITY",
		"subtitle": "COSMIC STARFIELD & EVENT HORIZON FX",
		"cost": 0,
		"paid": true,
		"price_usd": "$2.49",
		"product_id": "cyber_mech_skin_void_singularity",
		"badge": "GALAXY FX",
		"shader_id": "void_nebula",
		"primary": Color(0.46, 0.14, 0.88),
		"stage2_paint": Color(0.86, 0.18, 0.56),
		"accent": Color(0.96, 0.32, 0.68),
		"alloy": Color(0.48, 0.42, 0.64),
		"dark": Color(0.05, 0.04, 0.10),
		"glow": Color(0.86, 0.28, 1.00),
		"glass": Color(0.14, 0.06, 0.26),
		"metallic": 0.58,
		"smoothness": 0.88,
	},
	{
		"id": "astral_aegis",
		"name": "ASTRAL AEGIS",
		"subtitle": "RADIANT CELESTIAL GOLD FILIGREE FX",
		"cost": 0,
		"paid": true,
		"price_usd": "$2.99",
		"product_id": "cyber_mech_skin_astral_aegis",
		"badge": "DIVINE FX",
		"shader_id": "astral_gold",
		"primary": Color(0.98, 0.76, 0.22),
		"stage2_paint": Color(1.00, 0.90, 0.48),
		"accent": Color(1.00, 0.94, 0.72),
		"alloy": Color(0.86, 0.82, 0.74),
		"dark": Color(0.16, 0.14, 0.18),
		"glow": Color(1.00, 0.86, 0.34),
		"glass": Color(0.22, 0.20, 0.12),
		"metallic": 0.64,
		"smoothness": 0.90,
	},
	{
		"id": "omega_reactor",
		"name": "OMEGA REACTOR",
		"subtitle": "MULTI-SPECTRUM FUSION PULSE CORE FX",
		"cost": 0,
		"paid": true,
		"price_usd": "$3.99",
		"product_id": "cyber_mech_skin_omega_reactor",
		"badge": "OMEGA FX",
		"shader_id": "omega_core",
		"primary": Color(1.00, 0.22, 0.34),
		"stage2_paint": Color(0.18, 0.96, 1.00),
		"accent": Color(1.00, 0.78, 0.18),
		"alloy": Color(0.62, 0.68, 0.78),
		"dark": Color(0.07, 0.08, 0.12),
		"glow": Color(1.00, 0.42, 0.26),
		"glass": Color(0.18, 0.10, 0.16),
		"metallic": 0.60,
		"smoothness": 0.88,
	},
]

const GLOW_PRESETS: Array[Dictionary] = [
	{ "id": "auto", "name": "MATCH SKIN", "color": Color(0.0, 0.0, 0.0, 0.0) },
	{ "id": "cyan", "name": "CYBER CYAN", "color": Color(0.14, 0.92, 1.00) },
	{ "id": "crimson", "name": "HYPER RED", "color": Color(1.00, 0.20, 0.30) },
	{ "id": "emerald", "name": "NEON GREEN", "color": Color(0.20, 1.00, 0.50) },
	{ "id": "gold", "name": "SOLAR AMBER", "color": Color(1.00, 0.74, 0.16) },
	{ "id": "violet", "name": "PLASMA PURPLE", "color": Color(0.92, 0.32, 1.00) },
]

const EVOLUTION_STAGES: Array[Dictionary] = [
	{ "stage": 1, "name": "STAGE 1: CYBER CAR", "tag": "HIGH-SPEED RECON CHASSIS" },
	{ "stage": 2, "name": "STAGE 2: SUPER CAR", "tag": "TURBO ARMED ROOF CANNON" },
	{ "stage": 3, "name": "STAGE 3: OVERDRIVE CAR", "tag": "APEX HYPERCAR INTERCEPTOR" },
	{ "stage": 4, "name": "STAGE 4: TRANSFORMER MECH", "tag": "BIPEDAL ASSAULT FORM" },
	{ "stage": 5, "name": "STAGE 5: TITAN MECH", "tag": "V-WING AIRBURST JUGGERNAUT" },
	{ "stage": 6, "name": "STAGE 6: OVERLORD MECH", "tag": "OMEGA REACTOR SUPREME" },
]

static var _shader_cache: Dictionary = {}
static var _shader_mat_cache: Dictionary = {}

static func is_paid_skin(skin_id: String) -> bool:
	var s := get_skin(skin_id)
	return bool(s.get("paid", false))

static func get_price_usd(skin_id: String) -> String:
	var s := get_skin(skin_id)
	return str(s.get("price_usd", ""))

static func get_badge(skin_id: String) -> String:
	var s := get_skin(skin_id)
	return str(s.get("badge", ""))

static func has_shader_fx(skin_id: String) -> bool:
	var s := get_skin(skin_id)
	return str(s.get("shader_id", "")) != ""

## Caps overly bright neutral albedo channels so lit armor/trim doesn't clip to white.
static func soft_albedo(col: Color, max_channel: float = 0.76) -> Color:
	var mx := maxf(col.r, maxf(col.g, col.b))
	if mx <= max_channel or mx <= 0.0001:
		return col
	var s := max_channel / mx
	return Color(col.r * s, col.g * s, col.b * s, col.a)

static func get_primary_material(skin_id: String, glow_id: String, stage_variant: int = 1) -> Material:
	var sk := get_skin(skin_id)
	var shader_id := str(sk.get("shader_id", ""))
	var glow := get_effective_glow(skin_id, glow_id)
	if shader_id != "":
		var key := "sh_%s_%s_%d" % [shader_id, glow_id, stage_variant]
		if _shader_mat_cache.has(key):
			return _shader_mat_cache[key] as Material
		var mat := ShaderMaterial.new()
		mat.shader = _get_compiled_shader(shader_id)
		mat.set_shader_parameter("variant_boost", 1.0 if stage_variant == 2 else 0.0)
		mat.set_shader_parameter("glow_tint", Vector3(glow.r, glow.g, glow.b))
		_shader_mat_cache[key] = mat
		return mat

	var col: Color = (sk["stage2_paint"] as Color) if stage_variant == 2 else (sk["primary"] as Color)
	var met := clampf(float(sk["metallic"]) + (0.06 if stage_variant >= 2 else 0.0), 0.20, 0.68)
	var sm := clampf(float(sk["smoothness"]), 0.42, 0.56)
	var em := Color(col.r * 0.14, col.g * 0.14, col.b * 0.14) if stage_variant >= 2 else Color.BLACK
	return SciFiVisual3D.get_mat("skin_pri_%s_%d" % [skin_id, stage_variant], col, met, sm, em)

static func _get_compiled_shader(shader_id: String) -> Shader:
	if _shader_cache.has(shader_id):
		return _shader_cache[shader_id] as Shader
	var sh := Shader.new()
	if shader_id == "holo_prism":
		sh.code = """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float variant_boost = 0.0;
uniform vec3 glow_tint = vec3(0.24, 0.96, 1.0);
varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.1);
	float wave = 0.5 + 0.5 * sin(v_obj_pos.x * 3.2 + v_obj_pos.y * 2.5 - v_obj_pos.z * 2.9 + TIME * 2.6);
	float scan_grid = abs(sin((v_obj_pos.x + v_obj_pos.y) * 11.5 - TIME * 2.2) * cos((v_obj_pos.z - v_obj_pos.y) * 11.5 + TIME * 1.5));
	float scan = smoothstep(0.83, 0.98, scan_grid);
	vec3 c_cyan = vec3(0.04, 0.58, 0.74);
	vec3 c_cobalt = vec3(0.08, 0.16, 0.64);
	vec3 c_magenta = vec3(0.66, 0.10, 0.74);
	vec3 shift = mix(c_cobalt, mix(c_cyan, c_magenta, wave), clamp(fresnel * 1.15 + 0.25 + variant_boost * 0.25, 0.0, 1.0));
	ALBEDO = shift * 0.72;
	METALLIC = 0.35;
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	EMISSION = shift * (0.10 + scan * 0.34) + mix(glow_tint, c_magenta, 0.35) * fresnel * 0.42;
}
"""
	elif shader_id == "inferno_eclipse":
		sh.code = """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float variant_boost = 0.0;
uniform vec3 glow_tint = vec3(1.0, 0.46, 0.08);
varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.4);
	float field = sin(v_obj_pos.x * 4.5 + sin(v_obj_pos.y * 3.8 + TIME * 1.8)) + cos(v_obj_pos.z * 5.0 - sin(v_obj_pos.x * 3.4 - TIME * 1.4));
	float vein = 1.0 - smoothstep(0.0, 0.35, abs(field));
	float core = 1.0 - smoothstep(0.0, 0.13, abs(field));
	float pulse = 0.72 + 0.28 * sin(TIME * 3.6 + v_obj_pos.y * 2.8 + v_obj_pos.x * 1.5);
	vec3 armor_col = mix(vec3(0.07, 0.06, 0.09), vec3(0.24, 0.12, 0.06), variant_boost * 0.55);
	vec3 magma_col = mix(vec3(1.0, 0.16, 0.03), vec3(1.0, 0.82, 0.14), core);
	ALBEDO = mix(armor_col, magma_col, vein * 0.88);
	METALLIC = 0.40;
	ROUGHNESS = mix(0.58, 0.38, vein);
	SPECULAR = 0.30;
	EMISSION = magma_col * (vein * 1.35 * pulse) + glow_tint * fresnel * 0.48;
}
"""
	elif shader_id == "cyber_matrix":
		sh.code = """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float variant_boost = 0.0;
uniform vec3 glow_tint = vec3(0.14, 0.96, 1.0);
varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.2);
	float gx = abs(fract(v_obj_pos.x * 3.6 + TIME * 0.45) - 0.5);
	float gy = abs(fract(v_obj_pos.y * 3.6 - TIME * 0.35) - 0.5);
	float gz = abs(fract(v_obj_pos.z * 3.6 + TIME * 0.25) - 0.5);
	float line_mask = smoothstep(0.43, 0.49, max(max(gx, gy), gz));
	float sweep = 0.65 + 0.35 * sin(v_obj_pos.y * 4.0 - TIME * 4.2);
	vec3 base_col = mix(vec3(0.03, 0.05, 0.10), vec3(0.06, 0.12, 0.20), variant_boost * 0.5);
	ALBEDO = mix(base_col, glow_tint * 0.65, line_mask * 0.55);
	METALLIC = 0.48;
	ROUGHNESS = mix(0.46, 0.24, line_mask);
	SPECULAR = 0.32;
	EMISSION = glow_tint * (line_mask * 1.35 * sweep + fresnel * 0.55);
}
"""
	elif shader_id == "aurora_wave":
		sh.code = """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float variant_boost = 0.0;
uniform vec3 glow_tint = vec3(0.24, 1.0, 0.72);
varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.0);
	float w1 = 0.5 + 0.5 * sin(v_obj_pos.x * 2.8 + v_obj_pos.z * 2.2 + TIME * 2.0);
	float w2 = 0.5 + 0.5 * cos(v_obj_pos.y * 3.5 - v_obj_pos.x * 1.9 + TIME * 1.6);
	float ribbon = smoothstep(0.45, 0.92, w1 * 0.6 + w2 * 0.4);
	vec3 c_em = vec3(0.06, 0.78, 0.56);
	vec3 c_cy = vec3(0.12, 0.74, 0.96);
	vec3 c_vi = vec3(0.56, 0.22, 0.94);
	vec3 aur = mix(c_em, mix(c_cy, c_vi, w2), w1);
	ALBEDO = mix(vec3(0.05, 0.10, 0.16), aur * 0.72, 0.55 + ribbon * 0.35 + variant_boost * 0.1);
	METALLIC = 0.44;
	ROUGHNESS = 0.44;
	SPECULAR = 0.30;
	EMISSION = aur * (ribbon * 0.75 + 0.14) + glow_tint * fresnel * 0.46;
}
"""
	elif shader_id == "arc_lightning":
		sh.code = """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float variant_boost = 0.0;
uniform vec3 glow_tint = vec3(0.44, 0.88, 1.0);
varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.3);
	float bolt_a = sin(v_obj_pos.y * 9.5 + sin(v_obj_pos.x * 14.0 + TIME * 11.0));
	float bolt_b = cos(v_obj_pos.z * 11.0 - sin(v_obj_pos.y * 12.0 - TIME * 9.5));
	float arc = 1.0 - smoothstep(0.0, 0.18, abs(bolt_a + bolt_b * 0.6));
	float flicker = 0.55 + 0.45 * sin(TIME * 22.0 + v_obj_pos.x * 5.0);
	vec3 armor = mix(vec3(0.08, 0.16, 0.38), vec3(0.14, 0.28, 0.58), variant_boost * 0.5);
	vec3 spark = mix(vec3(0.18, 0.72, 1.0), vec3(0.92, 0.98, 1.0), arc);
	ALBEDO = mix(armor, spark, arc * 0.75);
	METALLIC = 0.50;
	ROUGHNESS = mix(0.42, 0.20, arc);
	SPECULAR = 0.34;
	EMISSION = spark * (arc * 1.55 * flicker) + glow_tint * fresnel * 0.50;
}
"""
	elif shader_id == "void_nebula":
		sh.code = """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float variant_boost = 0.0;
uniform vec3 glow_tint = vec3(0.86, 0.28, 1.0);
varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 1.9);
	float swirl = sin(v_obj_pos.x * 3.4 - v_obj_pos.y * 2.8 + TIME * 1.5) * cos(v_obj_pos.z * 3.8 + TIME * 1.2);
	float neb = smoothstep(0.10, 0.75, swirl * 0.5 + 0.5);
	float star_h = fract(sin(dot(floor(v_obj_pos.xy * 18.0 + v_obj_pos.z * 11.0), vec2(12.9898, 78.233))) * 43758.5453);
	float star = step(0.965, star_h);
	vec3 c_deep = vec3(0.04, 0.03, 0.09);
	vec3 c_neb = mix(vec3(0.46, 0.10, 0.78), vec3(0.92, 0.14, 0.44), neb);
	ALBEDO = mix(c_deep, c_neb * 0.72, neb * 0.75 + variant_boost * 0.15);
	METALLIC = 0.52;
	ROUGHNESS = 0.36;
	SPECULAR = 0.36;
	EMISSION = c_neb * (neb * 0.55) + vec3(0.95, 0.90, 1.0) * (star * 1.35) + glow_tint * fresnel * 0.65;
}
"""
	elif shader_id == "astral_gold":
		sh.code = """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float variant_boost = 0.0;
uniform vec3 glow_tint = vec3(1.0, 0.86, 0.34);
varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.1);
	float band = abs(sin((v_obj_pos.x * 2.6 + v_obj_pos.y * 3.2 - v_obj_pos.z * 2.2) - TIME * 1.9));
	float gleam = smoothstep(0.84, 0.99, band);
	vec3 c_gold = mix(vec3(0.76, 0.54, 0.12), vec3(0.96, 0.82, 0.34), gleam * 0.7 + variant_boost * 0.25);
	ALBEDO = c_gold * 0.82;
	METALLIC = 0.62;
	ROUGHNESS = mix(0.36, 0.16, gleam);
	SPECULAR = 0.44;
	EMISSION = vec3(1.0, 0.84, 0.30) * (gleam * 0.68) + glow_tint * fresnel * 0.52;
}
"""
	else: # omega_core
		sh.code = """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float variant_boost = 0.0;
uniform vec3 glow_tint = vec3(1.0, 0.42, 0.26);
varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.1);
	float phase = fract(v_obj_pos.y * 0.65 - v_obj_pos.x * 0.45 + TIME * 0.55);
	float rib = smoothstep(0.76, 0.96, abs(sin(v_obj_pos.y * 6.5 - TIME * 3.4)));
	vec3 spec_col = mix(vec3(1.0, 0.16, 0.28), vec3(0.14, 0.94, 1.0), smoothstep(0.15, 0.55, phase));
	spec_col = mix(spec_col, vec3(1.0, 0.80, 0.16), smoothstep(0.60, 0.95, phase));
	vec3 hull = mix(vec3(0.07, 0.08, 0.12), vec3(0.16, 0.18, 0.26), variant_boost * 0.5);
	ALBEDO = mix(hull, spec_col * 0.72, rib * 0.65);
	METALLIC = 0.56;
	ROUGHNESS = mix(0.46, 0.22, rib);
	SPECULAR = 0.38;
	EMISSION = spec_col * (rib * 1.15 + 0.10) + mix(glow_tint, spec_col, 0.5) * fresnel * 0.52;
}
"""
	_shader_cache[shader_id] = sh
	return sh

static func has_skin(skin_id: String) -> bool:
	for s in SKIN_CATALOG:
		if str(s["id"]) == skin_id:
			return true
	return false

static func get_skin(skin_id: String) -> Dictionary:
	for s in SKIN_CATALOG:
		if str(s["id"]) == skin_id:
			return s
	return SKIN_CATALOG[0]

static func has_glow(glow_id: String) -> bool:
	for g in GLOW_PRESETS:
		if str(g["id"]) == glow_id:
			return true
	return false

static func get_effective_glow(skin_id: String, glow_id: String = DEFAULT_GLOW_ID) -> Color:
	if glow_id != DEFAULT_GLOW_ID:
		for g in GLOW_PRESETS:
			if str(g["id"]) == glow_id:
				return g["color"] as Color
	var s := get_skin(skin_id)
	return s["glow"] as Color

static func get_glow_hdr(skin_id: String, glow_id: String = DEFAULT_GLOW_ID, intensity: float = 3.2) -> Color:
	var c := get_effective_glow(skin_id, glow_id)
	return Color(c.r * intensity, c.g * intensity, c.b * intensity, 1.0)
