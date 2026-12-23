extends Node

enum BgmMode {
	NONE = 0,
	MENU = 1,
	GAMEPLAY = 2,
	TRAINING = 3,
	CINEMATIC = 4,
}

const SAMPLE_RATE := 44100
const BASE_SFX_VOL := 0.54
const BASE_UI_VOL := 0.38
const MENU_BGM_VOL := 0.24
const GAMEPLAY_BGM_VOL := 0.34
const CINEMATIC_BGM_VOL := 0.40

var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _use_a: bool = true
var _bgm_mode: BgmMode = BgmMode.NONE
var _bgm_target_vol: float = 0.0
var _bgm_paused: bool = false
var _bgm_duck_scale: float = 1.0
var _bgm_sector_lift: float = 1.0
var _crossfade_t: float = 1.0
var _crossfade_dur: float = 0.55

const POOL_SIZE := 24

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _ui_player: AudioStreamPlayer

var _clips: Dictionary = {}
var _bgm_streams: Dictionary = {}
var _last_play_ms: Dictionary = {}
var last_sfx_key: String = ""
var sfx_history: Array[String] = []
var track_sfx_history: bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_a = AudioStreamPlayer.new()
	_bgm_b = AudioStreamPlayer.new()
	add_child(_bgm_a)
	add_child(_bgm_b)
	_bgm_a.volume_db = -80.0
	_bgm_b.volume_db = -80.0

	_ui_player = AudioStreamPlayer.new()
	add_child(_ui_player)

	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)

	_preload_bgm()
	_build_sfx_bank()

func _preload_bgm() -> void:
	var paths := {
		"menu": "res://assets/audio/ChromePulse_Menu.ogg",
		"gameplay": "res://assets/audio/ChromePulse_Gameplay.ogg",
		"cin_0": "res://assets/audio/ChromePulse_Cin_Elegy.ogg",
		"cin_1": "res://assets/audio/ChromePulse_Cin_Signal.ogg",
		"cin_2": "res://assets/audio/ChromePulse_Cin_Awakening.ogg",
	}
	for k in paths:
		if ResourceLoader.exists(paths[k]):
			var s := load(paths[k])
			if s is AudioStreamOggVorbis:
				s.loop = true
			_bgm_streams[k] = s

func _process(delta: float) -> void:
	var active := _bgm_a if _use_a else _bgm_b
	var other := _bgm_b if _use_a else _bgm_a
	var pause_mult := 0.34 if _bgm_paused else 1.0
	var target_lin := _bgm_target_vol * UpgradeState.music_volume * pause_mult * _bgm_duck_scale * _bgm_sector_lift
	if _bgm_mode == BgmMode.NONE:
		target_lin = 0.0

	if _crossfade_t < 1.0:
		_crossfade_t = minf(1.0, _crossfade_t + delta / maxf(0.05, _crossfade_dur))
		var lin_a := target_lin * _crossfade_t
		var lin_b := target_lin * (1.0 - _crossfade_t)
		active.volume_db = linear_to_db(maxf(0.0001, lin_a))
		other.volume_db = linear_to_db(maxf(0.0001, lin_b))
		if _crossfade_t >= 1.0 and other.playing:
			other.stop()
	else:
		active.volume_db = linear_to_db(maxf(0.0001, target_lin))
		if target_lin <= 0.0005 and active.playing:
			active.stop()

func set_bgm_mode(mode: BgmMode, cin_mood: int = 0) -> void:
	if mode == _bgm_mode and mode != BgmMode.CINEMATIC:
		return
	_bgm_mode = mode
	var key := ""
	var dur := 0.55
	match mode:
		BgmMode.MENU:
			key = "menu"
			_bgm_target_vol = MENU_BGM_VOL
		BgmMode.GAMEPLAY:
			key = "gameplay"
			_bgm_target_vol = GAMEPLAY_BGM_VOL
		BgmMode.TRAINING:
			key = "menu"
			_bgm_target_vol = MENU_BGM_VOL
			dur = 0.45
		BgmMode.CINEMATIC:
			key = "cin_%d" % clampi(cin_mood, 0, 2)
			_bgm_target_vol = CINEMATIC_BGM_VOL
			dur = 0.50
		_:
			_bgm_target_vol = 0.0
			return

	var stream: AudioStream = _bgm_streams.get(key, null)
	if stream == null:
		return
	var current := _bgm_a if _use_a else _bgm_b
	if current.playing and current.stream == stream:
		return
	_use_a = not _use_a
	var next_p := _bgm_a if _use_a else _bgm_b
	next_p.stream = stream
	next_p.volume_db = -80.0
	next_p.play()
	_crossfade_dur = dur
	_crossfade_t = 0.0

func stop_bgm() -> void:
	_bgm_mode = BgmMode.NONE
	_bgm_target_vol = 0.0

func set_bgm_paused(paused: bool) -> void:
	_bgm_paused = paused

func set_bgm_duck(scale: float) -> void:
	_bgm_duck_scale = clampf(scale, 0.0, 1.0)

func set_sector_lift(phase: int) -> void:
	_bgm_sector_lift = 1.0 + float(clampi(phase - 1, 0, 8)) * 0.03

func clear_sfx_history() -> void:
	sfx_history.clear()
	last_sfx_key = ""
	_last_play_ms.clear()

func get_clip_keys() -> Array:
	return _clips.keys()

func get_sfx_stream(key: String) -> AudioStream:
	return _clips.get(key, null)

func _record_sfx(key: String) -> void:
	last_sfx_key = key
	if track_sfx_history:
		if sfx_history.size() >= 128:
			sfx_history.pop_front()
		sfx_history.append(key)

func _acquire_pool_player() -> AudioStreamPlayer:
	for _offset in _sfx_pool.size():
		var idx := (_sfx_idx + _offset) % _sfx_pool.size()
		var candidate := _sfx_pool[idx]
		if not candidate.playing:
			_sfx_idx = (idx + 1) % _sfx_pool.size()
			return candidate
	var fallback := _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	return fallback

func _play_sfx(key: String, pitch: float = 1.0, vol_scale: float = 1.0, min_interval_ms: int = 0) -> void:
	var stream: AudioStream = _clips.get(key, null)
	if stream == null or _sfx_pool.is_empty():
		return
	var now_ms := Time.get_ticks_msec()
	if min_interval_ms > 0:
		var last_ms := int(_last_play_ms.get(key, -999999))
		if now_ms - last_ms < min_interval_ms:
			return
	_last_play_ms[key] = now_ms
	_record_sfx(key)
	var p := _acquire_pool_player()
	p.stream = stream
	p.pitch_scale = maxf(0.1, pitch)
	var lin := BASE_SFX_VOL * UpgradeState.sfx_volume * vol_scale
	p.volume_db = linear_to_db(maxf(0.0001, lin))
	p.play()

func _play_sfx_varied(key: String, base_pitch: float = 1.0, pitch_jitter: float = 0.05, vol_scale: float = 1.0, min_interval_ms: int = 0) -> void:
	var p := base_pitch + randf_range(-pitch_jitter, pitch_jitter)
	_play_sfx(key, p, vol_scale, min_interval_ms)

func play_ui_click() -> void:
	var stream: AudioStream = _clips.get("ui_tap", null)
	if stream == null:
		return
	_record_sfx("ui_tap")
	_ui_player.stream = stream
	_ui_player.pitch_scale = 1.0
	var lin := BASE_UI_VOL * UpgradeState.sfx_volume * 0.72
	_ui_player.volume_db = linear_to_db(maxf(0.0001, lin))
	_ui_player.play()

func play_jump() -> void: _play_sfx_varied("jump", 1.0, 0.04)
func play_coin() -> void: _play_sfx_varied("coin", 1.0, 0.03)
func play_stomp() -> void: _play_sfx_varied("stomp", 1.0, 0.05)
func play_bump() -> void: _play_sfx_varied("bump", 1.0, 0.04, 1.0, 45)
func play_powerup() -> void: _play_sfx("powerup")
func play_hurt() -> void: _play_sfx("hurt")
func play_win() -> void: _play_sfx("win")
func play_lose() -> void: _play_sfx("lose")
func play_laser() -> void: _play_sfx_varied("laser", 1.0, 0.05, 0.92, 25)
func play_jet_boost() -> void: _play_sfx_varied("jet_boost", 1.0, 0.04)
func play_transmission() -> void: _play_sfx("comms")
func play_boot_chime() -> void: _play_sfx("boot_chime")
func play_alarm_pulse() -> void: _play_sfx("alarm")
func play_transform() -> void: _play_sfx("mech_transform")

# --- Bespoke Boss Audio API ---
func play_boss_alarm() -> void: _play_sfx("boss_alarm", 1.0, 1.08, 120)
func play_boss_barrier_slam() -> void: _play_sfx("boss_barrier_slam", 1.0, 0.96, 120)

func play_boss_roar(kind: String = "mecha") -> void:
	var k := "boss_roar_" + kind
	if not _clips.has(k):
		k = "boss_roar_mecha"
	_play_sfx(k, 1.0, 1.08, 150)

func play_boss_charge(pitch: float = 1.0) -> void: _play_sfx_varied("boss_charge", pitch, 0.03, 0.94, 160)
func play_boss_beam(pitch: float = 1.0) -> void: _play_sfx_varied("boss_beam", pitch, 0.02, 1.05, 160)
func play_boss_slam(pitch: float = 1.0) -> void: _play_sfx_varied("boss_slam", pitch, 0.03, 1.08, 80)
func play_boss_step(pitch: float = 1.0) -> void: _play_sfx_varied("boss_step", pitch, 0.06, 0.72, 150)
func play_boss_orb(pitch: float = 1.0) -> void: _play_sfx_varied("boss_orb", pitch, 0.06, 0.85, 45)
func play_boss_missile() -> void: _play_sfx_varied("boss_missile", 1.0, 0.07, 0.92, 55)
func play_boss_swoop(pitch: float = 1.0) -> void: _play_sfx_varied("boss_swoop", pitch, 0.04, 1.0, 140)
func play_boss_burrow(emerging: bool = false) -> void:
	_play_sfx("boss_burrow_erupt" if emerging else "boss_burrow_dive", 1.0, 1.05, 120)
func play_boss_warp() -> void: _play_sfx_varied("boss_warp", 1.0, 0.04, 0.98, 110)
func play_boss_hit(crit: bool = false) -> void:
	_play_sfx_varied("boss_crit" if crit else "boss_hit", 1.0, 0.06, 0.96 if crit else 0.86, 40)
func play_boss_breakdown() -> void: _play_sfx("boss_breakdown", 1.0, 1.05, 180)
func play_boss_enrage() -> void: _play_sfx("boss_enrage", 1.0, 1.12, 180)
func play_boss_spark() -> void: _play_sfx_varied("boss_spark", 1.0, 0.14, 0.78, 85)
func play_boss_defeat() -> void: _play_sfx("boss_defeat", 1.0, 1.15)

# --- Bespoke World, Combat & Pickups Audio API ---
func play_explosion(scale: float = 1.0) -> void: _play_sfx_varied("explosion", clampf(1.12 - scale * 0.12, 0.75, 1.25), 0.05, clampf(scale, 0.7, 1.15), 45)
func play_brick_break() -> void: _play_sfx_varied("brick_break", 1.0, 0.06, 0.94, 35)
func play_dry_fire() -> void: _play_sfx_varied("dry_fire", 1.0, 0.03, 0.84, 110)
func play_ammo_pickup() -> void: _play_sfx_varied("ammo_pickup", 1.0, 0.03, 0.95)
func play_shield_up() -> void: _play_sfx("shield_up", 1.0, 0.98)
func play_shield_break() -> void: _play_sfx("shield_break", 1.0, 1.06, 80)
func play_dash_hit() -> void: _play_sfx_varied("dash_hit", 1.0, 0.06, 0.98, 35)
func play_enemy_shot(pitch: float = 1.0) -> void: _play_sfx_varied("enemy_shot", pitch, 0.06, 0.80, 45)
func play_enemy_warn(pitch: float = 1.0) -> void: _play_sfx_varied("enemy_warn", pitch, 0.04, 0.76, 180)
func play_elite_warp() -> void: _play_sfx_varied("elite_warp", 1.0, 0.05, 0.90, 90)
func play_boost_ring() -> void: _play_sfx("boost_ring", 1.0, 1.02, 120)
func play_boost_strip() -> void: _play_sfx("boost_strip", 1.0, 0.88, 260)
func play_laser_gate_warn() -> void: _play_sfx("gate_warn", 1.0, 0.62, 220)
func play_laser_gate_fire() -> void: _play_sfx("gate_fire", 1.0, 0.72, 180)
func play_holo_warn() -> void: _play_sfx_varied("holo_warn", 1.0, 0.04, 0.84, 80)
func play_holo_break() -> void: _play_sfx_varied("holo_break", 1.0, 0.05, 0.88, 80)
func play_vault_unlock() -> void: _play_sfx("vault_unlock", 1.0, 1.06)
func play_record_flag() -> void: _play_sfx("record_flag", 1.0, 1.05)
func play_revive() -> void: _play_sfx("revive", 1.0, 1.05)
func play_fusion_online() -> void: _play_sfx("fusion_online", 1.0, 1.08)
func play_fusion_end() -> void: _play_sfx("fusion_end", 1.0, 0.96)
func play_coop_solve() -> void: _play_sfx("coop_solve", 1.0, 1.02)

func play_cin_citadel_pulse() -> void: _play_sfx("cin_citadel_pulse")
func play_cin_signal_eruption() -> void: _play_sfx("cin_signal_eruption")
func play_cin_corrupt_alert() -> void: _play_sfx("alarm")
func play_cin_lab_boot() -> void: _play_sfx("cin_lab_boot")
func play_cin_gantry_release() -> void: _play_sfx("cin_gantry_release")
func play_cin_blast_door_open() -> void: _play_sfx("cin_blast_door")
func play_cin_engine_launch() -> void: _play_sfx("cin_engine_launch")
func play_cin_turret_lock() -> void: _play_sfx("cin_turret_lock")
func play_cin_plasma_explosion() -> void: _play_sfx("cin_plasma_boom")
func play_cin_mission_stinger() -> void: _play_sfx("cin_mission_stinger")

# --- Procedural 44.1kHz PCM Synthesis ---

func _make_wav(samples: PackedFloat32Array, stereo: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = stereo
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	wav.data = data
	return wav

func _soft_sat(x: float) -> float:
	return tanh(x)

func _build_sfx_bank() -> void:
	# 1. ui_tap (0.048s stereo)
	var n_ui := int(SAMPLE_RATE * 0.048)
	var b_ui := PackedFloat32Array()
	b_ui.resize(n_ui * 2)
	var ph := 0.0
	var ph2 := 0.0
	for i in n_ui:
		var t := float(i) / SAMPLE_RATE
		var u := float(i) / n_ui
		var f := lerpf(1320.0, 880.0, u)
		ph += TAU * f / SAMPLE_RATE
		ph2 += TAU * 2640.0 / SAMPLE_RATE
		var env := exp(-9.5 * t) * (1.0 - u * 0.35)
		var s := (sin(ph) * 0.7 + sin(ph2) * 0.25) * env * 0.65
		b_ui[i * 2] = s
		b_ui[i * 2 + 1] = s
	_clips["ui_tap"] = _make_wav(b_ui, true)

	# 2. jump (0.19s)
	var n_jmp := int(SAMPLE_RATE * 0.19)
	var b_jmp := PackedFloat32Array()
	b_jmp.resize(n_jmp)
	ph = 0.0
	ph2 = 0.0
	var lp := 0.0
	for i in n_jmp:
		var u := float(i) / n_jmp
		var f := lerpf(210.0, 760.0, u * u * 0.7 + u * 0.3)
		ph += f / SAMPLE_RATE
		ph2 += TAU * (f * 0.5) / SAMPLE_RATE
		var saw := (fmod(ph, 1.0) * 2.0 - 1.0) * 0.55
		var noise := randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.18)
		var env := sin(minf(1.0, u * 10.0) * PI * 0.5) * pow(1.0 - u, 1.35)
		b_jmp[i] = _soft_sat((saw + sin(ph2) * 0.45 + lp * 0.25) * env) * 0.72
	_clips["jump"] = _make_wav(b_jmp, false)

	# 3. coin (0.30s stereo: 880 -> 1174.66 -> 1760)
	var n_coin := int(SAMPLE_RATE * 0.30)
	var b_coin := PackedFloat32Array()
	b_coin.resize(n_coin * 2)
	var notes := [880.0, 1174.66, 1760.0]
	ph = 0.0
	ph2 = 0.0
	var ph3 := 0.0
	for i in n_coin:
		var u := float(i) / n_coin
		var step := mini(2, int(u * 3.0))
		var freq: float = notes[step]
		ph += TAU * freq / SAMPLE_RATE
		ph2 += TAU * (freq * 1.498) / SAMPLE_RATE
		ph3 += TAU * (freq * 2.003) / SAMPLE_RATE
		var env := pow(1.0 - u, 1.2)
		var l := (sin(ph) * 0.6 + sin(ph2) * 0.24 + sin(ph3) * 0.18) * env * 0.7
		var r := (sin(ph * 1.001) * 0.6 + sin(ph2) * 0.26 + sin(ph3) * 0.2) * env * 0.7
		b_coin[i * 2] = l
		b_coin[i * 2 + 1] = r
	_clips["coin"] = _make_wav(b_coin, true)

	# 4. stomp (0.20s)
	var n_st := int(SAMPLE_RATE * 0.20)
	var b_st := PackedFloat32Array()
	b_st.resize(n_st)
	ph = 0.0
	ph2 = 0.0
	lp = 0.0
	for i in n_st:
		var u := float(i) / n_st
		ph += TAU * lerpf(175.0, 44.0, u) / SAMPLE_RATE
		ph2 += TAU * lerpf(480.0, 140.0, u) / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.35, 0.05, u))
		var env := pow(1.0 - u, 1.6)
		b_st[i] = _soft_sat((sin(ph) * 0.75 + sin(ph2) * 0.35 + lp * 0.45) * env) * 0.8
	_clips["stomp"] = _make_wav(b_st, false)

	# 5. bump (0.11s)
	var n_bm := int(SAMPLE_RATE * 0.11)
	var b_bm := PackedFloat32Array()
	b_bm.resize(n_bm)
	ph = 0.0
	lp = 0.0
	for i in n_bm:
		var u := float(i) / n_bm
		ph += TAU * lerpf(130.0, 52.0, u) / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.12)
		var env := pow(1.0 - u, 1.8)
		b_bm[i] = _soft_sat((sin(ph) * 0.7 + lp * 0.35) * env) * 0.7
	_clips["bump"] = _make_wav(b_bm, false)

	# 6. powerup (0.52s)
	var n_pw := int(SAMPLE_RATE * 0.52)
	var b_pw := PackedFloat32Array()
	b_pw.resize(n_pw)
	var pw_notes := [293.66, 440.0, 587.33, 739.99, 880.0]
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in n_pw:
		var u := float(i) / n_pw
		var idx := mini(4, int(u * 5.0))
		var f: float = pw_notes[idx]
		p1 += f / SAMPLE_RATE
		p2 += (f * 1.005) / SAMPLE_RATE
		p3 += (f * 0.995) / SAMPLE_RATE
		var saw := ((fmod(p1, 1.0) + fmod(p2, 1.0) + fmod(p3, 1.0)) / 1.5 - 1.0) * 0.5
		var bell := sin(p1 * TAU * 2.0) * 0.3
		var env := sin(minf(1.0, u * 12.0) * PI * 0.5) * pow(1.0 - u * 0.8, 1.1)
		b_pw[i] = _soft_sat((saw + bell) * env) * 0.72
	_clips["powerup"] = _make_wav(b_pw, false)

	# 7. hurt (0.34s)
	var n_hu := int(SAMPLE_RATE * 0.34)
	var b_hu := PackedFloat32Array()
	b_hu.resize(n_hu)
	ph = 0.0
	ph2 = 0.0
	lp = 0.0
	for i in n_hu:
		var t := float(i) / SAMPLE_RATE
		var u := float(i) / n_hu
		ph += TAU * lerpf(160.0, 38.0, u) / SAMPLE_RATE
		var fm := sin(TAU * 46.0 * t) * 2.2
		ph2 += TAU * lerpf(320.0, 85.0, u) / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.32, 0.06, u))
		var env := pow(1.0 - u, 1.35)
		b_hu[i] = _soft_sat((sin(ph) * 0.65 + sin(ph2 + fm) * 0.45 + lp * 0.5) * env) * 0.78
	_clips["hurt"] = _make_wav(b_hu, false)

	# 8. win (1.255s fanfare)
	var n_win := int(SAMPLE_RATE * 1.255)
	var b_win := PackedFloat32Array()
	b_win.resize(n_win)
	var win_notes := [293.66, 349.23, 440.0, 587.33, 587.33, 739.99, 880.0]
	p1 = 0.0; p2 = 0.0
	for i in n_win:
		var t := float(i) / SAMPLE_RATE
		var idx := mini(6, int(t / 0.115))
		var f: float = win_notes[idx]
		p1 += f / SAMPLE_RATE
		p2 += (f * 1.004) / SAMPLE_RATE
		var saw := ((fmod(p1, 1.0) + fmod(p2, 1.0)) - 1.0) * 0.45
		var sub := sin(p1 * TAU * 0.5) * 0.35
		var env := 1.0 if t < 0.8 else pow(maxf(0.0, 1.0 - (t - 0.8) / 0.455), 1.3)
		b_win[i] = _soft_sat((saw + sub) * env) * 0.7
	_clips["win"] = _make_wav(b_win, false)

	# 9. lose (0.78s)
	var n_lo := int(SAMPLE_RATE * 0.78)
	var b_lo := PackedFloat32Array()
	b_lo.resize(n_lo)
	p1 = 0.0; p2 = 0.0
	for i in n_lo:
		var u := float(i) / n_lo
		p1 += lerpf(440.0, 110.0, u) / SAMPLE_RATE
		p2 += lerpf(523.25, 146.83, u) / SAMPLE_RATE
		var saw := ((fmod(p1, 1.0) + fmod(p2, 1.0)) - 1.0) * 0.45
		var sub := sin(p1 * TAU * 0.5) * 0.35
		var env := pow(1.0 - u, 1.15)
		b_lo[i] = _soft_sat((saw + sub) * env) * 0.7
	_clips["lose"] = _make_wav(b_lo, false)

	# 10. laser (0.145s)
	var n_la := int(SAMPLE_RATE * 0.145)
	var b_la := PackedFloat32Array()
	b_la.resize(n_la)
	p1 = 0.0; p2 = 0.0; lp = 0.0
	for i in n_la:
		var u := float(i) / n_la
		var f := lerpf(1480.0, 165.0, pow(u, 0.65))
		p1 += f / SAMPLE_RATE
		p2 += TAU * (f * 2.02) / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.5, 0.1, u))
		var env := pow(1.0 - u, 1.35)
		b_la[i] = _soft_sat(((fmod(p1, 1.0) * 2.0 - 1.0) * 0.55 + sin(p2) * 0.3 + lp * 0.25) * env) * 0.75
	_clips["laser"] = _make_wav(b_la, false)

	# 11. jet_boost (0.28s)
	var n_jb := int(SAMPLE_RATE * 0.28)
	var b_jb := PackedFloat32Array()
	b_jb.resize(n_jb)
	p1 = 0.0; p2 = 0.0; lp = 0.0
	for i in n_jb:
		var u := float(i) / n_jb
		var f := lerpf(150.0, 620.0, u)
		p1 += f / SAMPLE_RATE
		p2 += (f * 1.045) / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.15, 0.55, u))
		var saw := ((fmod(p1, 1.0) + fmod(p2, 1.0)) - 1.0) * 0.42
		var env := sin(minf(1.0, u * 8.0) * PI * 0.5) * pow(1.0 - u, 1.1)
		b_jb[i] = _soft_sat((saw + lp * 0.55) * env) * 0.72
	_clips["jet_boost"] = _make_wav(b_jb, false)

	# 12. comms (0.165s)
	_clips["comms"] = _build_chime([880.0, 1318.51, 1760.0], 0.055)
	# 13. boot_chime (0.38s)
	_clips["boot_chime"] = _build_chime([293.66, 440.0, 587.33, 880.0], 0.095)

	# 14. alarm (0.42s)
	var n_al := int(SAMPLE_RATE * 0.42)
	var b_al := PackedFloat32Array()
	b_al.resize(n_al)
	p1 = 0.0
	for i in n_al:
		var u := float(i) / n_al
		var f := 622.25 if u < 0.5 else 440.0
		p1 += f / SAMPLE_RATE
		var saw := (fmod(p1, 1.0) * 2.0 - 1.0) * 0.4 + sin(p1 * TAU) * 0.45
		var env := sin(fmod(u * 2.0, 1.0) * PI)
		b_al[i] = _soft_sat(saw * env) * 0.68
	_clips["alarm"] = _make_wav(b_al, false)

	# 15. mech_transform (load authored WAV or fallback)
	if ResourceLoader.exists("res://assets/audio/mech_transform.wav"):
		_clips["mech_transform"] = load("res://assets/audio/mech_transform.wav")
	else:
		_clips["mech_transform"] = _build_chime([293.66, 440.0, 659.25, 880.0], 0.16)

	# 16. Cinematic SFX
	_clips["cin_citadel_pulse"] = _build_horn(62.0, 44.0, 1.65)
	_clips["cin_signal_eruption"] = _build_horn(110.0, 260.0, 1.50)
	_clips["cin_lab_boot"] = _build_chime([220.0, 330.0, 440.0, 660.0], 0.25)
	_clips["cin_gantry_release"] = _build_horn(180.0, 90.0, 0.72)
	_clips["cin_blast_door"] = _build_horn(85.0, 48.0, 1.60)
	_clips["cin_engine_launch"] = _build_horn(130.0, 420.0, 1.35)
	_clips["cin_turret_lock"] = _build_chime([1244.5, 1661.2], 0.30)
	_clips["cin_plasma_boom"] = _build_horn(160.0, 32.0, 0.95)
	_clips["cin_mission_stinger"] = _build_chime([146.83, 220.0, 293.66, 440.0], 0.50)

	# 17. Bespoke Boss SFX Bank
	_clips["boss_alarm"] = _build_boss_alarm()
	_clips["boss_barrier_slam"] = _build_metallic_hit(108.0, 680.0, 0.34, 0.42)
	_clips["boss_roar_mecha"] = _build_boss_roar(96.0, 52.0, 34.0, 2.6, 0.36, 0.62)
	_clips["boss_roar_lancer"] = _build_boss_roar(280.0, 540.0, 62.0, 3.4, 0.28, 0.54)
	_clips["boss_roar_wyrm"] = _build_boss_roar(220.0, 64.0, 48.0, 4.2, 0.44, 0.68)
	_clips["boss_roar_harvester"] = _build_boss_roar(148.0, 44.0, 74.0, 3.8, 0.32, 0.64)
	_clips["boss_roar_warden"] = _build_boss_roar(72.0, 36.0, 26.0, 2.9, 0.46, 0.72)
	_clips["boss_charge"] = _build_charge_windup(190.0, 1180.0, 0.50)
	_clips["boss_beam"] = _build_beam_sweep(340.0, 145.0, 42.0, 0.82)
	_clips["boss_slam"] = _build_sweep_blast(125.0, 30.0, 290.0, 55.0, 2.4, 0.48, 0.55, true)
	_clips["boss_step"] = _build_sweep_blast(112.0, 42.0, 220.0, 78.0, 1.1, 0.14, 0.28, false)
	_clips["boss_orb"] = _build_horn(560.0, 175.0, 0.155)
	_clips["boss_missile"] = _build_noise_whoosh(0.18, 0.62, 680.0, 260.0, 0.26)
	_clips["boss_swoop"] = _build_noise_whoosh(0.14, 0.58, 170.0, 520.0, 0.40)
	_clips["boss_burrow_dive"] = _build_sweep_blast(150.0, 34.0, 210.0, 48.0, 1.8, 0.44, 0.52, false)
	_clips["boss_burrow_erupt"] = _build_sweep_blast(85.0, 240.0, 140.0, 480.0, 2.8, 0.54, 0.60, true)
	_clips["boss_warp"] = _build_warp_shimmer(920.0, 210.0, 0.34)
	_clips["boss_hit"] = _build_metallic_hit(195.0, 840.0, 0.145, 0.32)
	_clips["boss_crit"] = _build_metallic_hit(290.0, 1520.0, 0.19, 0.40)
	_clips["boss_breakdown"] = _build_boss_breakdown()
	_clips["boss_enrage"] = _build_boss_enrage()
	_clips["boss_spark"] = _build_metallic_hit(420.0, 1980.0, 0.115, 0.58)
	_clips["boss_defeat"] = _build_boss_defeat()

	# 18. Bespoke World, Combat & Pickups SFX Bank
	_clips["explosion"] = _build_sweep_blast(155.0, 34.0, 340.0, 58.0, 3.0, 0.42, 0.64, true)
	_clips["brick_break"] = _build_metallic_hit(240.0, 620.0, 0.18, 0.68)
	_clips["dry_fire"] = _build_dry_fire()
	_clips["ammo_pickup"] = _build_ammo_pickup()
	_clips["shield_up"] = _build_chime_stereo([523.25, 659.25, 1046.5], 0.105, true)
	_clips["shield_break"] = _build_shield_break()
	_clips["dash_hit"] = _build_sweep_blast(240.0, 68.0, 520.0, 160.0, 2.1, 0.16, 0.38, false)
	_clips["enemy_shot"] = _build_horn(960.0, 230.0, 0.125)
	_clips["enemy_warn"] = _build_chime([1174.66, 1567.98], 0.045)
	_clips["elite_warp"] = _build_warp_shimmer(660.0, 1180.0, 0.22)
	_clips["boost_ring"] = _build_boost_ring()
	_clips["boost_strip"] = _build_noise_whoosh(0.16, 0.54, 240.0, 740.0, 0.21)
	_clips["gate_warn"] = _build_chime([1480.0], 0.065)
	_clips["gate_fire"] = _build_horn(1260.0, 290.0, 0.15)
	_clips["holo_warn"] = _build_chime([987.77, 659.25], 0.075)
	_clips["holo_break"] = _build_shield_break()
	_clips["vault_unlock"] = _build_chime_stereo([440.0, 554.37, 659.25, 880.0, 1108.73], 0.115, true)
	_clips["record_flag"] = _build_chime_stereo([587.33, 739.99, 880.0, 1174.66], 0.11, true)
	_clips["revive"] = _build_chime_stereo([329.63, 440.0, 659.25, 880.0], 0.11, true)
	_clips["fusion_online"] = _build_chime_stereo([220.0, 329.63, 440.0, 659.25, 880.0], 0.135, true)
	_clips["fusion_end"] = _build_noise_whoosh(0.45, 0.10, 620.0, 180.0, 0.38)
	_clips["coop_solve"] = _build_chime_stereo([440.0, 659.25, 880.0, 1318.51], 0.105, true)

func _build_chime(freqs: Array, step_dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * step_dur * freqs.size())
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / n
		var idx := mini(freqs.size() - 1, int(u * freqs.size()))
		var f: float = freqs[idx]
		ph += TAU * f / SAMPLE_RATE
		var local_u := fmod(u * freqs.size(), 1.0)
		var env := sin(minf(1.0, local_u * 6.0) * PI * 0.5) * pow(1.0 - local_u, 1.2)
		buf[i] = (sin(ph) * 0.65 + sin(ph * 2.0) * 0.2) * env * 0.7
	return _make_wav(buf, false)

func _build_chime_stereo(freqs: Array, step_dur: float, sparkle: bool = false) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * step_dur * freqs.size())
	var buf := PackedFloat32Array()
	buf.resize(n * 2)
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in n:
		var u := float(i) / n
		var idx := mini(freqs.size() - 1, int(u * freqs.size()))
		var f: float = freqs[idx]
		p1 += TAU * f / SAMPLE_RATE
		p2 += TAU * (f * 1.498) / SAMPLE_RATE
		p3 += TAU * (f * 2.004) / SAMPLE_RATE
		var local_u := fmod(u * freqs.size(), 1.0)
		var env := sin(minf(1.0, local_u * 7.0) * PI * 0.5) * pow(1.0 - u * 0.75, 1.15)
		var shim := (sin(p3) * 0.22 if sparkle else 0.0)
		var l := _soft_sat((sin(p1) * 0.62 + sin(p2) * 0.24 + shim) * env) * 0.72
		var r := _soft_sat((sin(p1 * 1.001) * 0.62 + sin(p2 * 0.998) * 0.26 + shim * 1.1) * env) * 0.72
		buf[i * 2] = l
		buf[i * 2 + 1] = r
	return _make_wav(buf, true)

func _build_horn(f_start: float, f_end: float, dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		var f := lerpf(f_start, f_end, u)
		ph += f / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.14)
		var saw := (fmod(ph, 1.0) * 2.0 - 1.0) * 0.45 + sin(ph * TAU) * 0.45
		var env := sin(minf(1.0, u * 6.0) * PI * 0.5) * pow(1.0 - u, 1.1)
		buf[i] = _soft_sat((saw + lp * 0.28) * env) * 0.72
	return _make_wav(buf, false)

func _build_sweep_blast(f_sub_start: float, f_sub_end: float, f_fm_start: float, f_fm_end: float, fm_depth: float, dur: float, noise_amt: float, stereo: bool) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n * 2 if stereo else n)
	var ps := 0.0
	var pf := 0.0
	var pm := 0.0
	var lp_l := 0.0
	var lp_r := 0.0
	for i in n:
		var u := float(i) / n
		var p_u := pow(u, 0.55)
		ps += TAU * lerpf(f_sub_start, f_sub_end, p_u) / SAMPLE_RATE
		pf += TAU * lerpf(f_fm_start, f_fm_end, p_u) / SAMPLE_RATE
		pm += TAU * lerpf(85.0, 18.0, u) / SAMPLE_RATE
		var mod := sin(pm) * fm_depth * (1.0 - u)
		var nl := randf_range(-1.0, 1.0)
		var nr := randf_range(-1.0, 1.0) if stereo else nl
		var cutoff := lerpf(0.42, 0.04, u)
		lp_l = lerpf(lp_l, nl, cutoff)
		lp_r = lerpf(lp_r, nr, cutoff)
		var atk := sin(minf(1.0, u * 24.0) * PI * 0.5)
		var env := atk * pow(1.0 - u, 1.35)
		var tone := sin(ps) * 0.65 + sin(pf + mod) * 0.35
		var s_l := _soft_sat((tone + lp_l * noise_amt) * env) * 0.82
		if stereo:
			var s_r := _soft_sat((tone * 0.96 + sin(ps * 1.01) * 0.06 + lp_r * noise_amt) * env) * 0.82
			buf[i * 2] = s_l
			buf[i * 2 + 1] = s_r
		else:
			buf[i] = s_l
	return _make_wav(buf, stereo)

func _build_boss_roar(f_base: float, f_peak: float, f_mod: float, mod_depth: float, grit: float, dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n * 2)
	var p1 := 0.0
	var p2 := 0.0
	var pm := 0.0
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		var arch := sin(minf(1.0, u * 1.25) * PI)
		var freq := lerpf(f_base, f_peak, arch * 0.7 + u * 0.3)
		p1 += freq / SAMPLE_RATE
		p2 += (freq * 0.503) / SAMPLE_RATE
		pm += TAU * (f_mod * (1.0 + 0.35 * sin(u * PI * 3.0))) / SAMPLE_RATE
		var fm := sin(pm) * mod_depth
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.28, 0.09, u))
		var carrier := sin(p1 * TAU + fm) * 0.58 + (fmod(p1, 1.0) * 2.0 - 1.0) * 0.32 + sin(p2 * TAU) * 0.42
		var env := sin(minf(1.0, u * 10.0) * PI * 0.5) * pow(maxf(0.0, 1.0 - u), 0.72)
		var l := _soft_sat((carrier + lp * grit) * env) * 0.82
		var r := _soft_sat((carrier * 0.94 + sin(p1 * TAU * 1.008 - fm * 0.8) * 0.32 + lp * grit) * env) * 0.82
		buf[i * 2] = l
		buf[i * 2 + 1] = r
	return _make_wav(buf, true)

func _build_charge_windup(f_start: float, f_end: float, dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var u := float(i) / n
		var f := lerpf(f_start, f_end, u * u)
		p1 += TAU * f / SAMPLE_RATE
		p2 += TAU * (f * 1.5) / SAMPLE_RATE
		var pulse := 0.65 + 0.35 * sin(u * TAU * lerpf(6.0, 22.0, u))
		var env := sin(minf(1.0, u * 4.0) * PI * 0.5) * pow(1.0 - maxf(0.0, u - 0.88) / 0.12, 1.2)
		buf[i] = _soft_sat((sin(p1) * 0.58 + sin(p2) * 0.32) * pulse * env) * 0.74
	return _make_wav(buf, false)

func _build_beam_sweep(f_start: float, f_end: float, pulse_hz: float, dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n * 2)
	var p1 := 0.0
	var p2 := 0.0
	var pm := 0.0
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		var f := lerpf(f_start, f_end, u * 0.65)
		p1 += f / SAMPLE_RATE
		p2 += (f * 2.01) / SAMPLE_RATE
		pm += TAU * pulse_hz / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.36)
		var mod := sin(pm) * 1.4
		var saw := (fmod(p1, 1.0) * 2.0 - 1.0) * 0.45 + sin(p1 * TAU + mod) * 0.42 + sin(p2 * TAU) * 0.25
		var env := sin(minf(1.0, u * 18.0) * PI * 0.5) * pow(1.0 - maxf(0.0, u - 0.15) / 0.85, 0.85)
		var l := _soft_sat((saw + lp * 0.34) * env) * 0.82
		var r := _soft_sat((saw * 0.96 + sin(p2 * TAU + 0.5) * 0.22 + lp * 0.34) * env) * 0.82
		buf[i * 2] = l
		buf[i * 2 + 1] = r
	return _make_wav(buf, true)

func _build_metallic_hit(f_low: float, f_ring: float, dur: float, grit: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		p1 += TAU * lerpf(f_low * 1.4, f_low * 0.55, u) / SAMPLE_RATE
		p2 += TAU * lerpf(f_ring, f_ring * 0.72, u) / SAMPLE_RATE
		p3 += TAU * (f_ring * 1.414) / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.42)
		var env := sin(minf(1.0, u * 26.0) * PI * 0.5) * pow(1.0 - u, 1.65)
		buf[i] = _soft_sat((sin(p1) * 0.55 + sin(p2) * 0.34 + sin(p3) * 0.20 + lp * grit) * env) * 0.78
	return _make_wav(buf, false)

func _build_noise_whoosh(cut_start: float, cut_end: float, f_start: float, f_end: float, dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var p1 := 0.0
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		var arch := sin(u * PI)
		var cutoff := lerpf(cut_start, cut_end, arch)
		lp = lerpf(lp, randf_range(-1.0, 1.0), cutoff)
		p1 += TAU * lerpf(f_start, f_end, u) / SAMPLE_RATE
		var env := arch * (1.0 - u * 0.25)
		buf[i] = _soft_sat((lp * 0.65 + sin(p1) * 0.35) * env) * 0.76
	return _make_wav(buf, false)

func _build_warp_shimmer(f_start: float, f_end: float, dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var u := float(i) / n
		var f := lerpf(f_start, f_end, u)
		p1 += TAU * f / SAMPLE_RATE
		p2 += TAU * (f * 1.333 + sin(u * TAU * 9.0) * 65.0) / SAMPLE_RATE
		var env := sin(minf(1.0, u * 10.0) * PI * 0.5) * pow(1.0 - u, 1.15)
		buf[i] = _soft_sat((sin(p1) * 0.52 + sin(p2) * 0.45) * env) * 0.74
	return _make_wav(buf, false)

func _build_boss_alarm() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.56)
	var buf := PackedFloat32Array()
	buf.resize(n * 2)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var u := float(i) / n
		var pulse_u := fmod(u * 2.0, 1.0)
		var f := lerpf(740.0, 520.0, pulse_u)
		p1 += f / SAMPLE_RATE
		p2 += (f * 0.5) / SAMPLE_RATE
		var tone := (fmod(p1, 1.0) * 2.0 - 1.0) * 0.38 + sin(p1 * TAU) * 0.42 + sin(p2 * TAU) * 0.28
		var env := sin(pulse_u * PI)
		var l := _soft_sat(tone * env) * 0.76
		var r := _soft_sat(tone * env * 0.96) * 0.76
		buf[i * 2] = l
		buf[i * 2 + 1] = r
	return _make_wav(buf, true)

func _build_boss_breakdown() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.62)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var p1 := 0.0
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		var f := lerpf(420.0, 38.0, pow(u, 0.72))
		p1 += f / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.32, 0.06, u))
		var stutter := 0.55 + 0.45 * sin(u * TAU * lerpf(16.0, 4.0, u))
		var saw := (fmod(p1, 1.0) * 2.0 - 1.0) * 0.44 + sin(p1 * TAU) * 0.40
		var env := sin(minf(1.0, u * 12.0) * PI * 0.5) * pow(1.0 - u, 0.9)
		buf[i] = _soft_sat((saw * stutter + lp * 0.38) * env) * 0.78
	return _make_wav(buf, false)

func _build_boss_enrage() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.74)
	var buf := PackedFloat32Array()
	buf.resize(n * 2)
	var p1 := 0.0
	var p2 := 0.0
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		var f := lerpf(120.0, 680.0, sin(minf(1.0, u * 1.4) * PI * 0.5)) * (1.0 + 0.06 * sin(u * TAU * 14.0))
		p1 += f / SAMPLE_RATE
		p2 += (f * 0.502) / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.24)
		var saw := (fmod(p1, 1.0) * 2.0 - 1.0) * 0.42 + sin(p1 * TAU) * 0.40 + sin(p2 * TAU) * 0.36
		var env := sin(minf(1.0, u * 10.0) * PI * 0.5) * pow(1.0 - maxf(0.0, u - 0.15) / 0.85, 0.9)
		var s := _soft_sat((saw + lp * 0.32) * env) * 0.84
		buf[i * 2] = s
		buf[i * 2 + 1] = s
	return _make_wav(buf, true)

func _build_boss_defeat() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 1.25)
	var buf := PackedFloat32Array()
	buf.resize(n * 2)
	var p_sub := 0.0
	var p_boom := 0.0
	var p_chime := 0.0
	var lp_l := 0.0
	var lp_r := 0.0
	var chord := [293.66, 440.0, 587.33, 880.0]
	for i in n:
		var u := float(i) / n
		p_sub += TAU * lerpf(135.0, 26.0, pow(u, 0.55)) / SAMPLE_RATE
		p_boom += lerpf(240.0, 46.0, u) / SAMPLE_RATE
		lp_l = lerpf(lp_l, randf_range(-1.0, 1.0), lerpf(0.45, 0.05, u))
		lp_r = lerpf(lp_r, randf_range(-1.0, 1.0), lerpf(0.45, 0.05, u))
		var boom_env := sin(minf(1.0, u * 24.0) * PI * 0.5) * pow(1.0 - u, 1.15)
		var boom := (sin(p_sub) * 0.65 + sin(p_boom * TAU) * 0.30) * boom_env
		var chime_env := maxf(0.0, u - 0.25) / 0.75 * pow(1.0 - maxf(0.0, u - 0.30) / 0.70, 0.9)
		var idx := mini(3, int(u * 4.0))
		p_chime += TAU * float(chord[idx]) / SAMPLE_RATE
		var c_sig := (sin(p_chime) * 0.35 + sin(p_chime * 1.5) * 0.16) * chime_env
		buf[i * 2] = _soft_sat(boom + lp_l * 0.58 * boom_env + c_sig) * 0.86
		buf[i * 2 + 1] = _soft_sat(boom * 0.96 + lp_r * 0.58 * boom_env + c_sig * 1.05) * 0.86
	return _make_wav(buf, true)

func _build_dry_fire() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.075)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var p1 := 0.0
	for i in n:
		var u := float(i) / n
		p1 += TAU * (1950.0 if u < 0.42 else 1420.0) / SAMPLE_RATE
		var pulse_u := fmod(u * 2.0, 1.0)
		var env := exp(-14.0 * pulse_u) * (1.0 - u * 0.3)
		buf[i] = _soft_sat((sin(p1) * 0.55 + randf_range(-0.35, 0.35)) * env) * 0.68
	return _make_wav(buf, false)

func _build_ammo_pickup() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.20)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var p1 := 0.0
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.35)
		var f := 380.0 if u < 0.35 else (1174.66 if u < 0.68 else 1567.98)
		p1 += TAU * f / SAMPLE_RATE
		var noise := lp * 0.45 if u < 0.32 else 0.0
		var env := sin(minf(1.0, u * 16.0) * PI * 0.5) * pow(1.0 - u, 0.95)
		buf[i] = _soft_sat((sin(p1) * 0.62 + sin(p1 * 2.0) * 0.22 + noise) * env) * 0.76
	return _make_wav(buf, false)

func _build_shield_break() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.36)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		p1 += TAU * lerpf(1680.0, 210.0, pow(u, 0.7)) / SAMPLE_RATE
		p2 += TAU * lerpf(2420.0, 310.0, pow(u, 0.85)) / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.65, 0.12, u))
		var env := sin(minf(1.0, u * 22.0) * PI * 0.5) * pow(1.0 - u, 1.25)
		buf[i] = _soft_sat((sin(p1) * 0.42 + sin(p2) * 0.36 + lp * 0.56) * env) * 0.80
	return _make_wav(buf, false)

func _build_boost_ring() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.34)
	var buf := PackedFloat32Array()
	buf.resize(n * 2)
	var p1 := 0.0
	var p2 := 0.0
	var lp := 0.0
	for i in n:
		var u := float(i) / n
		var f := lerpf(320.0, 1320.0, pow(u, 0.72))
		p1 += TAU * f / SAMPLE_RATE
		p2 += TAU * (f * 1.498) / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), sin(u * PI) * 0.55)
		var env := sin(minf(1.0, u * 12.0) * PI * 0.5) * pow(1.0 - u * 0.8, 1.05)
		var sig := _soft_sat((sin(p1) * 0.46 + sin(p2) * 0.30 + lp * 0.45) * env) * 0.78
		buf[i * 2] = sig
		buf[i * 2 + 1] = sig * (0.95 + 0.05 * sin(u * PI * 6.0))
	return _make_wav(buf, true)
