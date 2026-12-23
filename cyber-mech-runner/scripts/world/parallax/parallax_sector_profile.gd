class_name ParallaxSectorProfile
extends Resource

## Reusable biome / sector configuration for MECHA-RUNNER parallax backgrounds.
## Drives sky gradients, celestial lighting, atmospheric haze, neon palette,
## speed multipliers, and sector-specific hero landmarks without duplicating scenes.

@export var sector_id: int = 1
@export var sector_name: String = "NEON OUTSKIRTS"

# Sky & Nebula
@export var sky_zenith: Color = Color(0.025, 0.055, 0.160)
@export var sky_upper: Color = Color(0.060, 0.135, 0.340)
@export var sky_mid: Color = Color(0.135, 0.235, 0.490)
@export var sky_horizon: Color = Color(0.285, 0.235, 0.535)
@export var sky_nadir: Color = Color(0.055, 0.070, 0.160)
@export var nebula_color: Color = Color(0.380, 0.200, 0.640)
@export var star_intensity: float = 1.05
@export var nebula_intensity: float = 0.90
@export var cloud_color: Color = Color(0.32, 0.45, 0.72)
@export var cloud_opacity: float = 0.24

# Celestial Bodies
@export var planet_lit: Color = Color(0.28, 0.58, 0.96)
@export var planet_rim: Color = Color(0.45, 0.88, 1.00)
@export var planet_cloud: Color = Color(0.75, 0.92, 1.00)
@export var moon_lit: Color = Color(0.68, 0.78, 0.92)
@export var orbital_ring_alpha: float = 1.0
@export var space_station_scale: float = 1.0

# Atmospheric Depth & Rim Lighting
@export var horizon_fog: Color = Color(0.175, 0.245, 0.485)
@export var valley_mist: Color = Color(0.235, 0.275, 0.545)
@export var rim_color: Color = Color(0.34, 0.74, 1.00)
@export var steel_dark: Color = Color(0.032, 0.048, 0.088)
@export var steel_mid: Color = Color(0.085, 0.125, 0.215)
@export var steel_light: Color = Color(0.205, 0.275, 0.425)
@export var moss_color: Color = Color(0.11, 0.36, 0.20)

# Neon & Warning Palette
@export var glow_primary: Color = Color(0.08, 0.92, 1.00)
@export var glow_secondary: Color = Color(1.00, 0.24, 0.68)
@export var glow_beacon: Color = Color(1.00, 0.14, 0.14)
@export var window_warm: Color = Color(1.00, 0.76, 0.34)
@export var glow_energy: float = 2.45

# Animation & Speed Multipliers
@export var traffic_speed_mult: float = 1.0
@export var cloud_drift_speed: float = 0.022
@export var orbital_spin_speed: float = 0.04
@export var mist_opacity: float = 0.34
@export var energy_flash_rate: float = 0.0

# Sector Hero Architecture Model Names (from res://assets/models/parallax/)
@export var hero_mid_model: String = "Hero_S1_OvergrownRuin"
@export var hero_ind_model: String = "Ind_FactoryComplex"
@export var secondary_ind_model: String = "Ind_GantryCrane"

static func create_profile(sector: int) -> Resource:
	var p := new()
	p.sector_id = clampi(sector, 1, 5)
	match p.sector_id:
		1:
			# Sector 1: Neon Outskirts — ruined city, overgrown structures, cyan/magenta dusk
			p.sector_name = "NEON OUTSKIRTS"
			p.sky_zenith = Color(0.024, 0.052, 0.165)
			p.sky_upper = Color(0.058, 0.135, 0.355)
			p.sky_mid = Color(0.130, 0.245, 0.515)
			p.sky_horizon = Color(0.310, 0.225, 0.545)
			p.sky_nadir = Color(0.055, 0.075, 0.175)
			p.nebula_color = Color(0.42, 0.20, 0.66)
			p.star_intensity = 1.00
			p.nebula_intensity = 0.88
			p.cloud_color = Color(0.34, 0.48, 0.76)
			p.cloud_opacity = 0.26
			p.planet_lit = Color(0.26, 0.58, 0.96)
			p.planet_rim = Color(0.42, 0.90, 1.00)
			p.planet_cloud = Color(0.78, 0.94, 1.00)
			p.moon_lit = Color(0.72, 0.80, 0.94)
			p.horizon_fog = Color(0.185, 0.235, 0.485)
			p.valley_mist = Color(0.245, 0.260, 0.545)
			p.rim_color = Color(0.32, 0.78, 1.00)
			p.steel_dark = Color(0.032, 0.050, 0.092)
			p.steel_mid = Color(0.088, 0.132, 0.220)
			p.steel_light = Color(0.205, 0.285, 0.430)
			p.moss_color = Color(0.08, 0.28, 0.16)
			p.glow_primary = Color(0.06, 0.92, 1.00)
			p.glow_secondary = Color(1.00, 0.22, 0.66)
			p.glow_beacon = Color(1.00, 0.15, 0.14)
			p.window_warm = Color(1.00, 0.78, 0.36)
			p.glow_energy = 2.45
			p.traffic_speed_mult = 1.0
			p.cloud_drift_speed = 0.022
			p.orbital_spin_speed = 0.035
			p.mist_opacity = 0.34
			p.energy_flash_rate = 0.15
			p.hero_mid_model = "Hero_S1_OvergrownRuin"
			p.hero_ind_model = "Ind_FactoryComplex"
			p.secondary_ind_model = "Ind_GantryCrane"
		2:
			# Sector 2: Shield Foundry — industrial amber/rust sky, red warning strobes, manufacturing cranes
			p.sector_name = "SHIELD FOUNDRY"
			p.sky_zenith = Color(0.065, 0.035, 0.095)
			p.sky_upper = Color(0.165, 0.078, 0.145)
			p.sky_mid = Color(0.315, 0.135, 0.175)
			p.sky_horizon = Color(0.560, 0.225, 0.165)
			p.sky_nadir = Color(0.115, 0.050, 0.065)
			p.nebula_color = Color(0.62, 0.22, 0.14)
			p.star_intensity = 0.65
			p.nebula_intensity = 0.78
			p.cloud_color = Color(0.46, 0.26, 0.22)
			p.cloud_opacity = 0.34
			p.planet_lit = Color(0.72, 0.40, 0.34)
			p.planet_rim = Color(1.00, 0.56, 0.26)
			p.planet_cloud = Color(0.95, 0.70, 0.54)
			p.moon_lit = Color(0.84, 0.68, 0.60)
			p.horizon_fog = Color(0.320, 0.155, 0.165)
			p.valley_mist = Color(0.420, 0.175, 0.150)
			p.rim_color = Color(1.00, 0.52, 0.22)
			p.steel_dark = Color(0.055, 0.042, 0.058)
			p.steel_mid = Color(0.135, 0.098, 0.115)
			p.steel_light = Color(0.295, 0.215, 0.225)
			p.moss_color = Color(0.24, 0.16, 0.12)
			p.glow_primary = Color(1.00, 0.58, 0.12)
			p.glow_secondary = Color(1.00, 0.22, 0.08)
			p.glow_beacon = Color(1.00, 0.10, 0.08)
			p.window_warm = Color(1.00, 0.72, 0.24)
			p.glow_energy = 2.65
			p.traffic_speed_mult = 1.15
			p.cloud_drift_speed = 0.032
			p.orbital_spin_speed = 0.045
			p.mist_opacity = 0.42
			p.energy_flash_rate = 0.25
			p.hero_mid_model = "Hero_S2_ShieldFoundry"
			p.hero_ind_model = "Ind_FactoryComplex"
			p.secondary_ind_model = "Ind_GantryCrane"
		3:
			# Sector 3: Plasma Reactor — glowing cyan/electric-blue energy conduits & plasma chambers
			p.sector_name = "PLASMA REACTOR"
			p.sky_zenith = Color(0.015, 0.068, 0.155)
			p.sky_upper = Color(0.035, 0.175, 0.345)
			p.sky_mid = Color(0.065, 0.295, 0.485)
			p.sky_horizon = Color(0.135, 0.515, 0.645)
			p.sky_nadir = Color(0.032, 0.115, 0.195)
			p.nebula_color = Color(0.10, 0.68, 0.84)
			p.star_intensity = 0.90
			p.nebula_intensity = 1.15
			p.cloud_color = Color(0.20, 0.58, 0.74)
			p.cloud_opacity = 0.28
			p.planet_lit = Color(0.18, 0.68, 0.88)
			p.planet_rim = Color(0.32, 1.00, 0.96)
			p.planet_cloud = Color(0.70, 0.98, 1.00)
			p.moon_lit = Color(0.64, 0.88, 0.96)
			p.horizon_fog = Color(0.095, 0.305, 0.455)
			p.valley_mist = Color(0.125, 0.435, 0.565)
			p.rim_color = Color(0.22, 0.96, 1.00)
			p.steel_dark = Color(0.025, 0.055, 0.095)
			p.steel_mid = Color(0.068, 0.145, 0.225)
			p.steel_light = Color(0.175, 0.315, 0.435)
			p.moss_color = Color(0.08, 0.32, 0.28)
			p.glow_primary = Color(0.14, 0.98, 1.00)
			p.glow_secondary = Color(0.46, 0.44, 1.00)
			p.glow_beacon = Color(1.00, 0.28, 0.22)
			p.window_warm = Color(0.45, 0.96, 1.00)
			p.glow_energy = 2.75
			p.traffic_speed_mult = 1.25
			p.cloud_drift_speed = 0.028
			p.orbital_spin_speed = 0.06
			p.mist_opacity = 0.38
			p.energy_flash_rate = 0.65
			p.hero_mid_model = "Hero_S3_PlasmaReactor"
			p.hero_ind_model = "Ind_ConduitTower"
			p.secondary_ind_model = "Ind_GantryCrane"
		4:
			# Sector 4: Orbital Gauntlet — deep space indigo, colossal orbital rings, stations & floating platforms
			p.sector_name = "ORBITAL GAUNTLET"
			p.sky_zenith = Color(0.012, 0.020, 0.075)
			p.sky_upper = Color(0.042, 0.075, 0.245)
			p.sky_mid = Color(0.105, 0.145, 0.415)
			p.sky_horizon = Color(0.245, 0.195, 0.565)
			p.sky_nadir = Color(0.035, 0.045, 0.145)
			p.nebula_color = Color(0.46, 0.24, 0.86)
			p.star_intensity = 1.65
			p.nebula_intensity = 1.30
			p.cloud_color = Color(0.32, 0.38, 0.78)
			p.cloud_opacity = 0.18
			p.planet_lit = Color(0.24, 0.52, 1.00)
			p.planet_rim = Color(0.46, 0.92, 1.00)
			p.planet_cloud = Color(0.80, 0.92, 1.00)
			p.moon_lit = Color(0.76, 0.82, 1.00)
			p.space_station_scale = 1.32
			p.horizon_fog = Color(0.145, 0.165, 0.425)
			p.valley_mist = Color(0.215, 0.205, 0.505)
			p.rim_color = Color(0.42, 0.82, 1.00)
			p.steel_dark = Color(0.026, 0.038, 0.088)
			p.steel_mid = Color(0.078, 0.112, 0.225)
			p.steel_light = Color(0.215, 0.275, 0.465)
			p.moss_color = Color(0.12, 0.26, 0.42)
			p.glow_primary = Color(0.14, 0.90, 1.00)
			p.glow_secondary = Color(0.88, 0.28, 1.00)
			p.glow_beacon = Color(1.00, 0.20, 0.24)
			p.window_warm = Color(0.76, 0.88, 1.00)
			p.glow_energy = 2.80
			p.traffic_speed_mult = 1.45
			p.cloud_drift_speed = 0.018
			p.orbital_spin_speed = 0.085
			p.mist_opacity = 0.24
			p.energy_flash_rate = 0.45
			p.hero_mid_model = "Hero_S4_OrbitalTower"
			p.hero_ind_model = "Hero_S4_FloatingPlatform"
			p.secondary_ind_model = "Ind_ConduitTower"
		_:
			# Sector 5: Titan Citadel — dark crimson storm, colossal fortress bastions & red defense arrays
			p.sector_name = "TITAN CITADEL"
			p.sky_zenith = Color(0.045, 0.014, 0.042)
			p.sky_upper = Color(0.135, 0.032, 0.075)
			p.sky_mid = Color(0.255, 0.055, 0.105)
			p.sky_horizon = Color(0.465, 0.095, 0.135)
			p.sky_nadir = Color(0.085, 0.020, 0.045)
			p.nebula_color = Color(0.62, 0.10, 0.18)
			p.star_intensity = 0.78
			p.nebula_intensity = 1.05
			p.cloud_color = Color(0.36, 0.12, 0.16)
			p.cloud_opacity = 0.34
			p.planet_lit = Color(0.66, 0.22, 0.26)
			p.planet_rim = Color(1.00, 0.32, 0.24)
			p.planet_cloud = Color(0.90, 0.48, 0.46)
			p.moon_lit = Color(0.78, 0.56, 0.60)
			p.horizon_fog = Color(0.255, 0.075, 0.115)
			p.valley_mist = Color(0.365, 0.085, 0.125)
			p.rim_color = Color(1.00, 0.24, 0.22)
			p.steel_dark = Color(0.035, 0.022, 0.038)
			p.steel_mid = Color(0.105, 0.062, 0.088)
			p.steel_light = Color(0.245, 0.145, 0.175)
			p.moss_color = Color(0.22, 0.08, 0.10)
			p.glow_primary = Color(1.00, 0.16, 0.18)
			p.glow_secondary = Color(1.00, 0.52, 0.12)
			p.glow_beacon = Color(1.00, 0.08, 0.10)
			p.window_warm = Color(1.00, 0.42, 0.22)
			p.glow_energy = 2.90
			p.traffic_speed_mult = 1.35
			p.cloud_drift_speed = 0.035
			p.orbital_spin_speed = 0.05
			p.mist_opacity = 0.40
			p.energy_flash_rate = 0.80
			p.hero_mid_model = "Hero_S5_TitanCitadel"
			p.hero_ind_model = "Ind_FactoryComplex"
			p.secondary_ind_model = "Ind_GantryCrane"
	return p

static func create_all_profiles() -> Array[ParallaxSectorProfile]:
	var arr: Array[ParallaxSectorProfile] = []
	for s in range(1, 6):
		arr.append(create_profile(s))
	return arr
