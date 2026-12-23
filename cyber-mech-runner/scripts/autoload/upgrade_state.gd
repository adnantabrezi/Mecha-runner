extends Node

enum HangarUpgradeType {
	ARMOR = 0,
	MAGNET = 1,
	CAPACITOR = 2,
	THRUSTER = 3,
}

const SAVE_PATH := "user://cyber_mech_save.cfg"
const UPGRADE_COSTS := [20, 45, 90]
const MAX_UPGRADE_LEVEL := 3

signal vault_changed
signal combo_changed(count: int, multiplier: int)
signal skin_changed
signal weapon_changed
signal achievement_unlocked(ach: Dictionary)

var vault_cells: int = 0
var unbanked_cells: int = 0
var banked_this_run: int = 0
var lost_cells_on_crash: int = 0
var highest_sector: int = 1

var _armor_level: int = 0
var _magnet_level: int = 0
var _capacitor_level: int = 0
var _thruster_level: int = 0

var has_seen_intro: bool = false
var has_completed_tutorial: bool = false

var high_score: int = 0
var best_distance: int = 0

var music_volume: float = 1.0
var sfx_volume: float = 1.0

var hud_layout_mode: int = 0 # 0=Auto, 1=Desktop, 2=Mobile
var touch_stick_mode: int = 0 # 0=Relative, 1=Absolute
var touch_ui_enabled_override: int = -1 # -1=Auto, 0=Off, 1=On

var equipped_skin: String = VehicleSkins.DEFAULT_SKIN_ID
var equipped_glow: String = VehicleSkins.DEFAULT_GLOW_ID
var unlocked_skins: Array[String] = [VehicleSkins.DEFAULT_SKIN_ID]

var equipped_weapon: int = WeaponModules.Kind.PLASMA_PULSE
var unlocked_weapons: Array[String] = ["plasma_pulse"]

var total_kills: int = 0
var total_bosses_defeated: int = 0
var defeated_boss_ids: Array[String] = []
var total_distance: int = 0
var total_cells_banked: int = 0
var max_combo_ever: int = 0
var total_shield_shatters: int = 0
var coop_wins: int = 0
var boss_rush_wins: int = 0
var boss_rush_best_time: float = 0.0
var daily_best_date: String = ""
var daily_best_score: int = 0
var daily_best_distance: int = 0
var unlocked_achievements: Array[String] = []

var training_sandbox: bool = false
var training_vault_cells: int = 0
var active_cell_multiplier: float = 1.0

var combo_count: int = 0
var combo_timer: float = 0.0
var revives_used_this_run: int = 0

var _cfg := ConfigFile.new()

var armor_level: int:
	get: return 0 if training_sandbox else _armor_level

var magnet_level: int:
	get: return 0 if training_sandbox else _magnet_level

var capacitor_level: int:
	get: return 0 if training_sandbox else _capacitor_level

var thruster_level: int:
	get: return 0 if training_sandbox else _thruster_level

var combo_multiplier: int:
	get:
		if combo_count >= 14: return 5
		if combo_count >= 9: return 4
		if combo_count >= 5: return 3
		if combo_count >= 2: return 2
		return 1

var next_revive_cost: int:
	get:
		return 25 * (1 << clampi(revives_used_this_run, 0, 4))

var active_vault_cells: int:
	get: return training_vault_cells if training_sandbox else vault_cells

func _ready() -> void:
	load_all()

func load_all() -> void:
	if _cfg.load(SAVE_PATH) == OK:
		vault_cells = int(_cfg.get_value("progress", "vault_cells", 0))
		highest_sector = int(_cfg.get_value("progress", "highest_sector", 1))
		high_score = int(_cfg.get_value("progress", "high_score", 0))
		best_distance = int(_cfg.get_value("progress", "best_distance", 0))
		has_seen_intro = bool(_cfg.get_value("progress", "seen_intro", false))
		has_completed_tutorial = bool(_cfg.get_value("progress", "done_tutorial", false))
		_armor_level = clampi(int(_cfg.get_value("upgrades", "armor", 0)), 0, MAX_UPGRADE_LEVEL)
		_magnet_level = clampi(int(_cfg.get_value("upgrades", "magnet", 0)), 0, MAX_UPGRADE_LEVEL)
		_capacitor_level = clampi(int(_cfg.get_value("upgrades", "capacitor", 0)), 0, MAX_UPGRADE_LEVEL)
		_thruster_level = clampi(int(_cfg.get_value("upgrades", "thruster", 0)), 0, MAX_UPGRADE_LEVEL)
		music_volume = clampf(float(_cfg.get_value("audio", "music_vol", 1.0)), 0.0, 1.0)
		sfx_volume = clampf(float(_cfg.get_value("audio", "sfx_vol", 1.0)), 0.0, 1.0)
		hud_layout_mode = int(_cfg.get_value("ui", "hud_layout_mode", 0))
		touch_stick_mode = int(_cfg.get_value("ui", "touch_stick_mode", 0))
		touch_ui_enabled_override = int(_cfg.get_value("ui", "touch_ui_enabled", -1))
		_load_store_state()
		_load_weapons_and_career()

func save_all() -> void:
	if training_sandbox:
		return
	_cfg.set_value("progress", "vault_cells", vault_cells)
	_cfg.set_value("progress", "highest_sector", highest_sector)
	_cfg.set_value("progress", "high_score", high_score)
	_cfg.set_value("progress", "best_distance", best_distance)
	_cfg.set_value("progress", "seen_intro", has_seen_intro)
	_cfg.set_value("progress", "done_tutorial", has_completed_tutorial)
	_cfg.set_value("upgrades", "armor", _armor_level)
	_cfg.set_value("upgrades", "magnet", _magnet_level)
	_cfg.set_value("upgrades", "capacitor", _capacitor_level)
	_cfg.set_value("upgrades", "thruster", _thruster_level)
	_cfg.set_value("audio", "music_vol", music_volume)
	_cfg.set_value("audio", "sfx_vol", sfx_volume)
	_cfg.set_value("ui", "hud_layout_mode", hud_layout_mode)
	_cfg.set_value("ui", "touch_stick_mode", touch_stick_mode)
	_cfg.set_value("ui", "touch_ui_enabled", touch_ui_enabled_override)
	_cfg.set_value("store", "equipped_skin", equipped_skin)
	_cfg.set_value("store", "equipped_glow", equipped_glow)
	_cfg.set_value("store", "unlocked_skins", PackedStringArray(unlocked_skins))
	_cfg.set_value("weapons", "equipped_weapon", equipped_weapon)
	_cfg.set_value("weapons", "unlocked_weapons", PackedStringArray(unlocked_weapons))
	_cfg.set_value("career", "total_kills", total_kills)
	_cfg.set_value("career", "total_bosses_defeated", total_bosses_defeated)
	_cfg.set_value("career", "defeated_boss_ids", PackedStringArray(defeated_boss_ids))
	_cfg.set_value("career", "total_distance", total_distance)
	_cfg.set_value("career", "total_cells_banked", total_cells_banked)
	_cfg.set_value("career", "max_combo_ever", max_combo_ever)
	_cfg.set_value("career", "total_shield_shatters", total_shield_shatters)
	_cfg.set_value("career", "coop_wins", coop_wins)
	_cfg.set_value("career", "boss_rush_wins", boss_rush_wins)
	_cfg.set_value("career", "boss_rush_best_time", boss_rush_best_time)
	_cfg.set_value("career", "daily_best_date", daily_best_date)
	_cfg.set_value("career", "daily_best_score", daily_best_score)
	_cfg.set_value("career", "daily_best_distance", daily_best_distance)
	_cfg.set_value("career", "unlocked_achievements", PackedStringArray(unlocked_achievements))
	_cfg.save(SAVE_PATH)

func _load_weapons_and_career() -> void:
	unlocked_weapons = ["plasma_pulse"]
	var w_arr := _cfg.get_value("weapons", "unlocked_weapons", PackedStringArray(["plasma_pulse"])) as PackedStringArray
	for wid in w_arr:
		var s := str(wid)
		if WeaponModules.has_weapon_id(s) and not unlocked_weapons.has(s):
			unlocked_weapons.append(s)
	var eq_w := int(_cfg.get_value("weapons", "equipped_weapon", WeaponModules.Kind.PLASMA_PULSE))
	var spec := WeaponModules.get_spec(eq_w)
	equipped_weapon = int(spec["kind"]) if is_weapon_unlocked(int(spec["kind"])) else WeaponModules.Kind.PLASMA_PULSE

	total_kills = maxi(0, int(_cfg.get_value("career", "total_kills", 0)))
	total_bosses_defeated = maxi(0, int(_cfg.get_value("career", "total_bosses_defeated", 0)))
	defeated_boss_ids.clear()
	var db_arr := _cfg.get_value("career", "defeated_boss_ids", PackedStringArray()) as PackedStringArray
	for bid in db_arr:
		var sb := str(bid)
		if sb != "" and not defeated_boss_ids.has(sb):
			defeated_boss_ids.append(sb)
	total_distance = maxi(0, int(_cfg.get_value("career", "total_distance", 0)))
	total_cells_banked = maxi(0, int(_cfg.get_value("career", "total_cells_banked", 0)))
	max_combo_ever = maxi(0, int(_cfg.get_value("career", "max_combo_ever", 0)))
	total_shield_shatters = maxi(0, int(_cfg.get_value("career", "total_shield_shatters", 0)))
	coop_wins = maxi(0, int(_cfg.get_value("career", "coop_wins", 0)))
	boss_rush_wins = maxi(0, int(_cfg.get_value("career", "boss_rush_wins", 0)))
	boss_rush_best_time = maxf(0.0, float(_cfg.get_value("career", "boss_rush_best_time", 0.0)))
	daily_best_date = str(_cfg.get_value("career", "daily_best_date", ""))
	daily_best_score = maxi(0, int(_cfg.get_value("career", "daily_best_score", 0)))
	daily_best_distance = maxi(0, int(_cfg.get_value("career", "daily_best_distance", 0)))
	unlocked_achievements.clear()
	var ach_arr := _cfg.get_value("career", "unlocked_achievements", PackedStringArray()) as PackedStringArray
	for aid in ach_arr:
		var sa := str(aid)
		if sa != "" and not unlocked_achievements.has(sa):
			unlocked_achievements.append(sa)

func _load_store_state() -> void:
	unlocked_skins = [VehicleSkins.DEFAULT_SKIN_ID]
	var saved_arr := _cfg.get_value("store", "unlocked_skins", PackedStringArray([VehicleSkins.DEFAULT_SKIN_ID])) as PackedStringArray
	for sid in saved_arr:
		var s := str(sid)
		if VehicleSkins.has_skin(s) and not unlocked_skins.has(s):
			unlocked_skins.append(s)
	var eq_s := str(_cfg.get_value("store", "equipped_skin", VehicleSkins.DEFAULT_SKIN_ID))
	equipped_skin = eq_s if is_skin_unlocked(eq_s) else VehicleSkins.DEFAULT_SKIN_ID
	var eq_g := str(_cfg.get_value("store", "equipped_glow", VehicleSkins.DEFAULT_GLOW_ID))
	equipped_glow = eq_g if VehicleSkins.has_glow(eq_g) else VehicleSkins.DEFAULT_GLOW_ID

func is_skin_unlocked(skin_id: String) -> bool:
	return skin_id == VehicleSkins.DEFAULT_SKIN_ID or unlocked_skins.has(skin_id)

func try_buy_skin(skin_id: String) -> bool:
	if training_sandbox or not VehicleSkins.has_skin(skin_id):
		return false
	if is_skin_unlocked(skin_id):
		return equip_skin(skin_id)
	if VehicleSkins.is_paid_skin(skin_id):
		return false
	var skin := VehicleSkins.get_skin(skin_id)
	var cost: int = int(skin["cost"])
	if vault_cells < cost:
		return false
	vault_cells -= cost
	unlocked_skins.append(skin_id)
	equipped_skin = skin_id
	save_all()
	vault_changed.emit()
	skin_changed.emit()
	check_achievements()
	return true

func complete_paid_skin_purchase(skin_id: String) -> bool:
	if not VehicleSkins.has_skin(skin_id) or not VehicleSkins.is_paid_skin(skin_id):
		return false
	if not is_skin_unlocked(skin_id):
		unlocked_skins.append(skin_id)
	equipped_skin = skin_id
	save_all()
	vault_changed.emit()
	skin_changed.emit()
	return true

func equip_skin(skin_id: String) -> bool:
	if not is_skin_unlocked(skin_id):
		return false
	if equipped_skin != skin_id:
		equipped_skin = skin_id
		save_all()
		skin_changed.emit()
	return true

func set_equipped_glow(glow_id: String) -> bool:
	if not VehicleSkins.has_glow(glow_id):
		return false
	if equipped_glow != glow_id:
		equipped_glow = glow_id
		save_all()
		skin_changed.emit()
	return true

func get_config() -> ConfigFile:
	return _cfg

func get_upgrade_level(kind: int) -> int:
	match kind:
		HangarUpgradeType.ARMOR: return armor_level
		HangarUpgradeType.MAGNET: return magnet_level
		HangarUpgradeType.CAPACITOR: return capacitor_level
		HangarUpgradeType.THRUSTER: return thruster_level
	return 0

func get_next_cost(kind: int) -> int:
	var lv := get_upgrade_level(kind)
	if lv >= MAX_UPGRADE_LEVEL:
		return -1
	return UPGRADE_COSTS[lv]

func try_buy_upgrade(kind: int) -> bool:
	if training_sandbox:
		return false
	var lv := get_upgrade_level(kind)
	if lv >= MAX_UPGRADE_LEVEL:
		return false
	var cost: int = UPGRADE_COSTS[lv]
	if vault_cells < cost:
		return false
	vault_cells -= cost
	match kind:
		HangarUpgradeType.ARMOR: _armor_level += 1
		HangarUpgradeType.MAGNET: _magnet_level += 1
		HangarUpgradeType.CAPACITOR: _capacitor_level += 1
		HangarUpgradeType.THRUSTER: _thruster_level += 1
	save_all()
	vault_changed.emit()
	return true

func begin_run_state() -> void:
	unbanked_cells = 0
	banked_this_run = 0
	lost_cells_on_crash = 0
	combo_count = 0
	combo_timer = 0.0
	revives_used_this_run = 0
	vault_changed.emit()
	combo_changed.emit(0, 1)

func begin_training_run() -> void:
	training_sandbox = true
	training_vault_cells = 0
	begin_run_state()

func end_training_run() -> void:
	training_sandbox = false
	training_vault_cells = 0
	vault_changed.emit()

func add_unbanked_cells(amount: int) -> void:
	if amount <= 0:
		return
	unbanked_cells += amount
	vault_changed.emit()

func bank_cargo(sector_phase: int, flat_bonus: int = 0, cell_mult: float = -1.0) -> int:
	var raw := unbanked_cells
	var bonus_pct := 0
	if sector_phase >= 6:
		bonus_pct = 50 + mini(100, (sector_phase - 5) * 15)
	elif sector_phase >= 4:
		bonus_pct = 50
	elif sector_phase >= 2:
		bonus_pct = 25
	var mult_bonus := int(ceil(float(raw) * (float(bonus_pct) / 100.0)))
	var base_total := raw + mult_bonus + flat_bonus
	var eff_mult := active_cell_multiplier if cell_mult < 0.0 else cell_mult
	var total := int(ceil(float(base_total) * maxf(1.0, eff_mult)))
	if training_sandbox:
		training_vault_cells += total
	else:
		vault_cells += total
		total_cells_banked += total
		save_all()
		check_achievements()
	banked_this_run += total
	unbanked_cells = 0
	vault_changed.emit()
	return total

func forfeit_cargo() -> void:
	lost_cells_on_crash = unbanked_cells
	unbanked_cells = 0
	break_combo()
	vault_changed.emit()

func can_afford_revive() -> bool:
	return active_vault_cells >= next_revive_cost

func spend_revive() -> int:
	var cost := next_revive_cost
	if active_vault_cells < cost:
		return -1
	if training_sandbox:
		training_vault_cells -= cost
	else:
		vault_cells -= cost
		save_all()
	revives_used_this_run += 1
	vault_changed.emit()
	return cost

func record_sector_reached(sector: int) -> void:
	if training_sandbox:
		return
	if sector > highest_sector:
		highest_sector = sector
		save_all()
	check_achievements()

func is_weapon_unlocked(kind: int) -> bool:
	var spec := WeaponModules.get_spec(kind)
	var wid := str(spec["id"])
	return wid == "plasma_pulse" or unlocked_weapons.has(wid)

func try_buy_weapon(kind: int) -> bool:
	if training_sandbox:
		return false
	var spec := WeaponModules.get_spec(kind)
	var wid := str(spec["id"])
	if is_weapon_unlocked(kind):
		return equip_weapon(kind)
	var cost := int(spec["cost"])
	if vault_cells < cost:
		return false
	vault_cells -= cost
	unlocked_weapons.append(wid)
	equipped_weapon = int(spec["kind"])
	save_all()
	vault_changed.emit()
	weapon_changed.emit()
	check_achievements()
	return true

func equip_weapon(kind: int) -> bool:
	if not is_weapon_unlocked(kind):
		return false
	if equipped_weapon != kind:
		equipped_weapon = kind
		save_all()
		weapon_changed.emit()
	return true

func cycle_equipped_weapon() -> int:
	var unlocked_kinds: Array[int] = []
	for spec in WeaponModules.CATALOG:
		var k := int(spec["kind"])
		if is_weapon_unlocked(k):
			unlocked_kinds.append(k)
	if unlocked_kinds.size() <= 1:
		return equipped_weapon
	var idx := unlocked_kinds.find(equipped_weapon)
	var next_k := unlocked_kinds[(idx + 1) % unlocked_kinds.size()]
	equip_weapon(next_k)
	return next_k

func record_enemy_kill() -> void:
	if training_sandbox:
		return
	total_kills += 1
	check_achievements()

func record_shield_shatter() -> void:
	if training_sandbox:
		return
	total_shield_shatters += 1
	check_achievements()

func record_boss_defeated(boss_id: String) -> void:
	if training_sandbox:
		return
	total_bosses_defeated += 1
	if boss_id != "" and not defeated_boss_ids.has(boss_id):
		defeated_boss_ids.append(boss_id)
	save_all()
	check_achievements()

func record_run_distance(dist_m: int) -> void:
	if training_sandbox or dist_m <= 0:
		return
	total_distance += dist_m
	if dist_m > best_distance:
		best_distance = dist_m
	save_all()
	check_achievements()

func record_coop_win() -> void:
	if training_sandbox:
		return
	coop_wins += 1
	save_all()
	check_achievements()

func record_boss_rush_win(elapsed_sec: float) -> void:
	if training_sandbox:
		return
	boss_rush_wins += 1
	if boss_rush_best_time <= 0.0 or elapsed_sec < boss_rush_best_time:
		boss_rush_best_time = elapsed_sec
	save_all()
	check_achievements()

func record_daily_run(date_str: String, sc: int, dist_m: int) -> void:
	if training_sandbox:
		return
	if daily_best_date != date_str:
		daily_best_date = date_str
		daily_best_score = sc
		daily_best_distance = dist_m
	else:
		daily_best_score = maxi(daily_best_score, sc)
		daily_best_distance = maxi(daily_best_distance, dist_m)
	save_all()
	check_achievements()

func is_achievement_unlocked(ach_id: String) -> bool:
	return unlocked_achievements.has(ach_id)

func get_career_stats_snapshot() -> Dictionary:
	return {
		"total_kills": total_kills,
		"total_bosses_defeated": total_bosses_defeated,
		"defeated_boss_ids": defeated_boss_ids,
		"highest_sector": highest_sector,
		"best_distance": best_distance,
		"max_combo_ever": max_combo_ever,
		"total_shield_shatters": total_shield_shatters,
		"boss_rush_wins": boss_rush_wins,
		"unlocked_weapons_count": unlocked_weapons.size(),
		"unlocked_skins_count": unlocked_skins.size(),
		"coop_wins": coop_wins,
		"daily_best_date": daily_best_date,
	}

func check_achievements() -> void:
	if training_sandbox:
		return
	var snap := get_career_stats_snapshot()
	var changed := false
	for ach in AchievementsCatalog.CATALOG:
		var aid := str(ach["id"])
		if unlocked_achievements.has(aid):
			continue
		if AchievementsCatalog.is_satisfied(aid, snap):
			unlocked_achievements.append(aid)
			var rw := int(ach["reward"])
			vault_cells += rw
			total_cells_banked += rw
			changed = true
			vault_changed.emit()
			achievement_unlocked.emit(ach)
	if changed:
		save_all()

func mark_intro_seen() -> void:
	if not has_seen_intro:
		has_seen_intro = true
		save_all()

func mark_tutorial_completed() -> void:
	if not has_completed_tutorial:
		has_completed_tutorial = true
		save_all()

func register_combo_hit() -> void:
	combo_count += 1
	combo_timer = 4.2 + float(thruster_level) * 0.4
	if not training_sandbox and combo_count > max_combo_ever:
		max_combo_ever = combo_count
		check_achievements()
	combo_changed.emit(combo_count, combo_multiplier)

func break_combo() -> void:
	if combo_count != 0 or combo_timer != 0.0:
		combo_count = 0
		combo_timer = 0.0
		combo_changed.emit(0, 1)

func tick_combo(dt: float) -> void:
	if combo_count <= 0:
		return
	combo_timer -= dt
	if combo_timer <= 0.0:
		break_combo()

func get_upgrade_title(kind: int) -> String:
	match kind:
		HangarUpgradeType.ARMOR: return "ARMOR CORE"
		HangarUpgradeType.MAGNET: return "CELL MAGNET"
		HangarUpgradeType.CAPACITOR: return "AMMO CAP"
		HangarUpgradeType.THRUSTER: return "AFTERBURNER"
	return "UPGRADE"

func get_upgrade_subtitle(kind: int) -> String:
	match kind:
		HangarUpgradeType.ARMOR: return "SHIELD REGEN"
		HangarUpgradeType.MAGNET: return "WIDE PICKUPS"
		HangarUpgradeType.CAPACITOR: return "ENERGY MAG+"
		HangarUpgradeType.THRUSTER: return "JET + BOOST+"
	return ""
