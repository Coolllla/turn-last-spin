extends Node
## TURN: Last Spin 全局音频管理器（Godot 4.7 原生音频架构）
## 使用 AudioStreamRandomizer + AudioStreamPolyphonic + Bus 效果器 + Tween 闪避，零第三方中间件。

const SETTINGS_PATH := "user://audio_settings.cfg"

const BUS_MASTER := &"Master"
const BUS_BGM := &"BGM"
const BUS_STINGER := &"Stinger"
const BUS_SFX := &"SFX"
const BUS_UI := &"UI"

const BGM_PATHS := {
	&"lobby": "res://assets/audio/bgm/bgm_lobby_velvet_ante.ogg",
	&"match": "res://assets/audio/bgm/bgm_match_calculated_risk.ogg",
	&"endgame": "res://assets/audio/bgm/bgm_endgame_last_spin.ogg",
}

const STINGER_PATHS := {
	&"victory": "res://assets/audio/stinger/stinger_victory.ogg",
	&"defeat": "res://assets/audio/stinger/stinger_defeat.ogg",
	&"elimination": "res://assets/audio/stinger/stinger_elimination.ogg",
}

const SFX_SPEC := {
	&"ui_hover": {"paths": ["res://assets/audio/sfx/ui/sfx_ui_hover.wav"], "bus": BUS_UI, "pitch_rand": 1.03, "vol_db": -2.0},
	&"ui_click": {"paths": ["res://assets/audio/sfx/ui/sfx_ui_click_01.wav", "res://assets/audio/sfx/ui/sfx_ui_click_02.wav"], "bus": BUS_UI, "pitch_rand": 1.04, "vol_db": -1.5},
	&"ui_error": {"paths": ["res://assets/audio/sfx/ui/sfx_ui_error.wav"], "bus": BUS_UI, "pitch_rand": 1.0, "vol_db": 0.0},
	&"ui_return_lobby": {"paths": ["res://assets/audio/sfx/ui/sfx_ui_return_lobby.wav"], "bus": BUS_UI, "pitch_rand": 1.02, "vol_db": -1.0},
	&"lobby_room_create": {"paths": ["res://assets/audio/sfx/lobby/sfx_lobby_room_create.wav"], "bus": BUS_UI, "pitch_rand": 1.0, "vol_db": 0.0},
	&"lobby_player_join": {"paths": ["res://assets/audio/sfx/lobby/sfx_lobby_player_join.wav"], "bus": BUS_UI, "pitch_rand": 1.03, "vol_db": -1.0},
	&"lobby_ready": {"paths": ["res://assets/audio/sfx/lobby/sfx_lobby_ready.wav"], "bus": BUS_UI, "pitch_rand": 1.02, "vol_db": 0.0},
	&"lobby_unready": {"paths": ["res://assets/audio/sfx/lobby/sfx_lobby_unready.wav"], "bus": BUS_UI, "pitch_rand": 1.02, "vol_db": -1.5},
	&"lobby_match_start": {"paths": ["res://assets/audio/sfx/lobby/sfx_lobby_match_start.wav"], "bus": BUS_SFX, "pitch_rand": 1.0, "vol_db": 0.5},
	&"card_deal": {"paths": ["res://assets/audio/sfx/card/sfx_card_deal_01.wav", "res://assets/audio/sfx/card/sfx_card_deal_02.wav", "res://assets/audio/sfx/card/sfx_card_deal_03.wav"], "bus": BUS_SFX, "pitch_rand": 1.05, "vol_db": -1.0},
	&"card_select": {"paths": ["res://assets/audio/sfx/card/sfx_card_select_01.wav", "res://assets/audio/sfx/card/sfx_card_select_02.wav"], "bus": BUS_SFX, "pitch_rand": 1.04, "vol_db": -1.0},
	&"card_play_plus": {"paths": ["res://assets/audio/sfx/card/sfx_card_play_plus.wav"], "bus": BUS_SFX, "pitch_rand": 1.03, "vol_db": 0.0},
	&"card_play_minus": {"paths": ["res://assets/audio/sfx/card/sfx_card_play_minus.wav"], "bus": BUS_SFX, "pitch_rand": 1.03, "vol_db": 0.0},
	&"card_dir_plus": {"paths": ["res://assets/audio/sfx/card/sfx_card_dir_plus.wav"], "bus": BUS_SFX, "pitch_rand": 1.02, "vol_db": -0.5},
	&"card_dir_minus": {"paths": ["res://assets/audio/sfx/card/sfx_card_dir_minus.wav"], "bus": BUS_SFX, "pitch_rand": 1.02, "vol_db": -0.5},
	&"action_pass": {"paths": ["res://assets/audio/sfx/card/sfx_action_pass.wav"], "bus": BUS_SFX, "pitch_rand": 1.03, "vol_db": -0.5},
	&"action_lock": {"paths": ["res://assets/audio/sfx/card/sfx_action_lock.wav"], "bus": BUS_SFX, "pitch_rand": 1.02, "vol_db": 0.5},
	&"timer_tick_soft": {"paths": ["res://assets/audio/sfx/card/sfx_timer_tick_soft.wav"], "bus": BUS_SFX, "pitch_rand": 1.01, "vol_db": -3.0},
	&"timer_tick_urgent": {"paths": ["res://assets/audio/sfx/card/sfx_timer_tick_urgent.wav"], "bus": BUS_SFX, "pitch_rand": 1.01, "vol_db": 0.0},
	&"round_all_locked": {"paths": ["res://assets/audio/sfx/card/sfx_round_all_locked.wav"], "bus": BUS_SFX, "pitch_rand": 1.0, "vol_db": 0.5},
	&"reveal_start": {"paths": ["res://assets/audio/sfx/wheel/sfx_reveal_start.wav"], "bus": BUS_SFX, "pitch_rand": 1.0, "vol_db": 0.5},
	&"reveal_card_count": {"paths": ["res://assets/audio/sfx/wheel/sfx_reveal_card_count_01.wav", "res://assets/audio/sfx/wheel/sfx_reveal_card_count_02.wav"], "bus": BUS_SFX, "pitch_rand": 1.02, "vol_db": -0.5},
	&"wheel_peg_tick": {"paths": ["res://assets/audio/sfx/wheel/sfx_wheel_peg_tick_01.wav", "res://assets/audio/sfx/wheel/sfx_wheel_peg_tick_02.wav", "res://assets/audio/sfx/wheel/sfx_wheel_peg_tick_03.wav"], "bus": BUS_SFX, "pitch_rand": 1.03, "vol_db": -1.5},
	&"wheel_stop_lock": {"paths": ["res://assets/audio/sfx/wheel/sfx_wheel_stop_lock.wav"], "bus": BUS_SFX, "pitch_rand": 1.0, "vol_db": 1.0},
	&"impact_hp_loss": {"paths": ["res://assets/audio/sfx/wheel/sfx_impact_hp_loss.wav"], "bus": BUS_SFX, "pitch_rand": 1.02, "vol_db": 1.0},
	&"impact_eliminated": {"paths": ["res://assets/audio/sfx/wheel/sfx_impact_eliminated.wav"], "bus": BUS_SFX, "pitch_rand": 1.0, "vol_db": 1.5},
	&"special_defense_block": {"paths": ["res://assets/audio/sfx/special/sfx_special_defense_block.wav"], "bus": BUS_SFX, "pitch_rand": 1.02, "vol_db": 1.0},
	&"special_card_trigger": {"paths": ["res://assets/audio/sfx/special/sfx_special_card_trigger.wav"], "bus": BUS_SFX, "pitch_rand": 1.02, "vol_db": 0.5},
	&"greed_coin_payout": {"paths": ["res://assets/audio/sfx/special/sfx_greed_coin_payout.wav"], "bus": BUS_SFX, "pitch_rand": 1.04, "vol_db": 0.0},
	&"reel_open": {"paths": ["res://assets/audio/sfx/reward/sfx_reel_open.wav"], "bus": BUS_SFX, "pitch_rand": 1.02, "vol_db": -1.0},
	&"reel_tick": {"paths": ["res://assets/audio/sfx/reward/sfx_reel_tick_01.wav", "res://assets/audio/sfx/reward/sfx_reel_tick_02.wav", "res://assets/audio/sfx/reward/sfx_reel_tick_03.wav"], "bus": BUS_SFX, "pitch_rand": 1.03, "vol_db": -1.5},
	&"reel_stop": {"paths": ["res://assets/audio/sfx/reward/sfx_reel_stop.wav"], "bus": BUS_SFX, "pitch_rand": 1.02, "vol_db": 0.0},
	&"reel_total_lock": {"paths": ["res://assets/audio/sfx/reward/sfx_reel_total_lock.wav"], "bus": BUS_SFX, "pitch_rand": 1.0, "vol_db": 0.5},
	&"chip_fly": {"paths": ["res://assets/audio/sfx/reward/sfx_chip_fly_01.wav", "res://assets/audio/sfx/reward/sfx_chip_fly_02.wav"], "bus": BUS_SFX, "pitch_rand": 1.03, "vol_db": -1.0},
	&"coin_roll_tick": {"paths": ["res://assets/audio/sfx/reward/sfx_coin_roll_tick.wav"], "bus": BUS_SFX, "pitch_rand": 1.03, "vol_db": -2.0},
}

var _sfx_streams: Dictionary = {}
var _bgm_streams: Dictionary = {}
var _stinger_streams: Dictionary = {}

var _sfx_player: AudioStreamPlayer
var _ui_player: AudioStreamPlayer
var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _stinger_player: AudioStreamPlayer

var _bgm_active: AudioStreamPlayer
var _bgm_idle: AudioStreamPlayer
var _current_bgm: StringName = &""
var _bgm_crossfade: Tween
var _bgm_duck_tween: Tween
var _bgm_lpf_tween: Tween

var _master_level: int = 5
var _music_level: int = 4
var _sfx_level: int = 5
var _bgm_duck_db: float = 0.0
var _bgm_muffled: bool = false
var _last_hover_msec: int = 0
var _last_peg_msec: int = 0
var _last_reel_tick_msec: int = 0
var _last_coin_tick_msec: int = 0
var _headless: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_headless = DisplayServer.get_name() == "headless"
	_setup_players()
	_load_assets()
	_load_settings()
	_apply_bus_volumes()
	if not _headless:
		get_tree().node_added.connect(_on_node_added)
		call_deferred("_bind_existing_buttons")


func _setup_players() -> void:
	_sfx_player = _make_poly_player("SfxPolyPlayer", BUS_SFX, 24)
	_ui_player = _make_poly_player("UiPolyPlayer", BUS_UI, 12)

	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.name = "BgmPlayerA"
	_bgm_a.bus = BUS_BGM
	add_child(_bgm_a)

	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.name = "BgmPlayerB"
	_bgm_b.bus = BUS_BGM
	add_child(_bgm_b)

	_bgm_active = _bgm_a
	_bgm_idle = _bgm_b

	_stinger_player = AudioStreamPlayer.new()
	_stinger_player.name = "StingerPlayer"
	_stinger_player.bus = BUS_STINGER
	add_child(_stinger_player)


func _make_poly_player(node_name: String, bus_name: StringName, voices: int) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.bus = bus_name
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = voices
	player.stream = poly
	add_child(player)
	if not _headless:
		player.play()
	return player


func _load_assets() -> void:
	for key in BGM_PATHS:
		var path: String = BGM_PATHS[key]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStreamOggVorbis:
				stream.loop = true
				stream.loop_offset = 0.0
			_bgm_streams[key] = stream

	for key in STINGER_PATHS:
		var path: String = STINGER_PATHS[key]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStreamOggVorbis:
				stream.loop = false
			_stinger_streams[key] = stream

	for key in SFX_SPEC:
		var spec: Dictionary = SFX_SPEC[key]
		var paths: Array = spec["paths"]
		var loaded: Array[AudioStream] = []
		for p in paths:
			if ResourceLoader.exists(p):
				var s := load(p)
				if s is AudioStream:
					loaded.append(s)
		if loaded.is_empty():
			continue
		if loaded.size() == 1 and is_equal_approx(float(spec.get("pitch_rand", 1.0)), 1.0):
			_sfx_streams[key] = loaded[0]
		else:
			var rand := AudioStreamRandomizer.new()
			rand.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
			rand.random_pitch = float(spec.get("pitch_rand", 1.0))
			rand.random_volume_offset_db = 0.6 if loaded.size() > 1 else 0.0
			for s in loaded:
				rand.add_stream(-1, s)
			_sfx_streams[key] = rand


func play_sfx(id: StringName, volume_offset_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if _headless or not _sfx_streams.has(id):
		return
	var spec: Dictionary = SFX_SPEC.get(id, {})
	var bus_name: StringName = spec.get("bus", BUS_SFX)
	var player := _ui_player if bus_name == BUS_UI else _sfx_player
	if not player.playing:
		player.play()
	var playback := player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback == null:
		return
	var stream: AudioStream = _sfx_streams[id]
	var gain: float = float(spec.get("vol_db", 0.0)) + volume_offset_db
	playback.play_stream(stream, 0.0, gain, clampf(pitch_scale, 0.5, 2.0))


func play_wheel_peg(speed_ratio: float = 0.5) -> void:
	if _headless:
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_peg_msec < 28:
		return
	_last_peg_msec = now
	var clamped: float = clampf(speed_ratio, 0.0, 1.0)
	var pitch: float = lerpf(0.93, 1.09, clamped)
	var vol: float = lerpf(-2.5, 0.5, clamped)
	play_sfx(&"wheel_peg_tick", vol, pitch)


func play_reveal_card_count(step_index: int) -> void:
	var pitch: float = clampf(1.0 + float(step_index) * 0.032, 0.96, 1.32)
	play_sfx(&"reveal_card_count", 0.0, pitch)


func play_card_deal_burst(count: int = 3) -> void:
	if _headless:
		return
	var capped: int = clampi(count, 1, 4)
	for i in range(capped):
		if i == 0:
			play_sfx(&"card_deal", 0.0, 1.0)
		else:
			var delay: float = float(i) * 0.085
			var pitch: float = 1.0 + float(i) * 0.025
			get_tree().create_timer(delay).timeout.connect(func() -> void:
				play_sfx(&"card_deal", -1.0, pitch))


func play_card_play(is_plus: bool, land_delay: float = 0.19) -> void:
	if _headless:
		return
	play_sfx(&"card_play_plus" if is_plus else &"card_play_minus", 0.0, 1.0)
	if land_delay > 0.0:
		get_tree().create_timer(land_delay).timeout.connect(func() -> void:
			play_sfx(&"action_lock", -1.0, 1.02 if is_plus else 0.97))


func play_special_card_play(land_delay: float = 0.20) -> void:
	if _headless:
		return
	play_sfx(&"special_card_trigger", 0.0, 1.0)
	if land_delay > 0.0:
		get_tree().create_timer(land_delay).timeout.connect(func() -> void:
			play_sfx(&"action_lock", -1.0, 1.0))


func play_reel_tick(progress_ratio: float = 0.5) -> void:
	if _headless:
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_reel_tick_msec < 34:
		return
	_last_reel_tick_msec = now
	var pitch: float = lerpf(0.95, 1.12, clampf(progress_ratio, 0.0, 1.0))
	play_sfx(&"reel_tick", 0.0, pitch)


func play_chip_flight_burst(count: int = 5) -> void:
	if _headless:
		return
	var capped: int = clampi(count, 1, 6)
	for i in range(capped):
		var delay: float = float(i) * 0.055
		var pitch: float = 0.98 + float(i) * 0.045
		if i == 0:
			play_sfx(&"chip_fly", 0.0, pitch)
		else:
			get_tree().create_timer(delay).timeout.connect(func() -> void:
				play_sfx(&"chip_fly", -0.8, pitch))


func play_coin_roll_tick(progress_ratio: float = 0.5) -> void:
	if _headless:
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_coin_tick_msec < 40:
		return
	_last_coin_tick_msec = now
	var pitch: float = lerpf(0.96, 1.16, clampf(progress_ratio, 0.0, 1.0))
	play_sfx(&"coin_roll_tick", 0.0, pitch)


func play_bgm(track_id: StringName, fade_seconds: float = 1.2) -> void:
	if _headless:
		_current_bgm = track_id
		return
	if track_id == _current_bgm and _bgm_active.playing:
		return
	if not _bgm_streams.has(track_id):
		return
	_current_bgm = track_id
	var next_stream: AudioStream = _bgm_streams[track_id]

	if is_instance_valid(_bgm_crossfade):
		_bgm_crossfade.kill()

	var outgoing := _bgm_active
	var incoming := _bgm_idle
	_bgm_active = incoming
	_bgm_idle = outgoing

	incoming.stream = next_stream
	incoming.volume_db = -36.0
	incoming.play()

	_bgm_crossfade = create_tween().set_parallel(true)
	_bgm_crossfade.tween_property(incoming, "volume_db", 0.0, maxf(0.15, fade_seconds)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if outgoing.playing:
		_bgm_crossfade.tween_property(outgoing, "volume_db", -40.0, maxf(0.15, fade_seconds)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_bgm_crossfade.chain().tween_callback(outgoing.stop)


func stop_bgm(fade_seconds: float = 0.8) -> void:
	_current_bgm = &""
	if _headless:
		return
	if is_instance_valid(_bgm_crossfade):
		_bgm_crossfade.kill()
	_bgm_crossfade = create_tween().set_parallel(true)
	for p: AudioStreamPlayer in [_bgm_a, _bgm_b]:
		if p.playing:
			_bgm_crossfade.tween_property(p, "volume_db", -40.0, maxf(0.1, fade_seconds))
	_bgm_crossfade.chain().tween_callback(func() -> void:
		_bgm_a.stop()
		_bgm_b.stop())


func play_stinger(stinger_id: StringName, duck_db: float = -7.0) -> void:
	if _headless or not _stinger_streams.has(stinger_id):
		return
	var stream: AudioStream = _stinger_streams[stinger_id]
	set_bgm_duck(true, duck_db, 0.14)
	_stinger_player.stop()
	_stinger_player.stream = stream
	_stinger_player.play()
	var dur: float = maxf(1.2, stream.get_length())
	get_tree().create_timer(dur * 0.85).timeout.connect(func() -> void:
		if not _stinger_player.playing:
			set_bgm_duck(false, 0.0, 0.9))


func set_bgm_duck(ducked: bool, target_db: float = -6.0, duration: float = 0.2) -> void:
	if _headless:
		return
	var desired: float = target_db if ducked else 0.0
	if is_equal_approx(_bgm_duck_db, desired):
		return
	if is_instance_valid(_bgm_duck_tween):
		_bgm_duck_tween.kill()
	_bgm_duck_tween = create_tween()
	_bgm_duck_tween.tween_method(func(val: float) -> void:
		_bgm_duck_db = val
		_apply_bgm_bus_volume(), _bgm_duck_db, desired, maxf(0.05, duration))


func set_bgm_muffled(muffled: bool, duration: float = 0.45) -> void:
	if _headless or _bgm_muffled == muffled:
		return
	_bgm_muffled = muffled
	var bus_idx: int = AudioServer.get_bus_index(BUS_BGM)
	if bus_idx < 0 or AudioServer.get_bus_effect_count(bus_idx) == 0:
		return
	var lpf := AudioServer.get_bus_effect(bus_idx, 0) as AudioEffectLowPassFilter
	if lpf == null:
		return
	if is_instance_valid(_bgm_lpf_tween):
		_bgm_lpf_tween.kill()
	AudioServer.set_bus_effect_enabled(bus_idx, 0, true)
	var target_hz: float = 1650.0 if muffled else 20500.0
	_bgm_lpf_tween = create_tween()
	_bgm_lpf_tween.tween_property(lpf, "cutoff_hz", target_hz, maxf(0.08, duration)).set_trans(Tween.TRANS_SINE)
	if not muffled:
		_bgm_lpf_tween.tween_callback(func() -> void:
			AudioServer.set_bus_effect_enabled(bus_idx, 0, false))


func get_master_level() -> int:
	return _master_level


func get_music_level() -> int:
	return _music_level


func get_sfx_level() -> int:
	return _sfx_level


func set_master_level(level: int) -> void:
	_master_level = clampi(level, 0, 5)
	_apply_bus_volumes()
	_save_settings()


func set_music_level(level: int) -> void:
	_music_level = clampi(level, 0, 5)
	_apply_bus_volumes()
	_save_settings()


func set_sfx_level(level: int) -> void:
	_sfx_level = clampi(level, 0, 5)
	_apply_bus_volumes()
	_save_settings()


func _level_to_db(level: int, base_db: float = 0.0) -> float:
	if level <= 0:
		return -80.0
	var linear: float = clampf(float(level) / 5.0, 0.05, 1.0)
	return base_db + linear_to_db(linear)


func _apply_bus_volumes() -> void:
	var m_idx: int = AudioServer.get_bus_index(BUS_MASTER)
	if m_idx >= 0:
		AudioServer.set_bus_mute(m_idx, _master_level <= 0)
		AudioServer.set_bus_volume_db(m_idx, _level_to_db(_master_level, 0.0))
	_apply_bgm_bus_volume()
	var st_idx: int = AudioServer.get_bus_index(BUS_STINGER)
	if st_idx >= 0:
		AudioServer.set_bus_mute(st_idx, _music_level <= 0)
		AudioServer.set_bus_volume_db(st_idx, _level_to_db(_music_level, -1.5))
	var sfx_idx: int = AudioServer.get_bus_index(BUS_SFX)
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, _sfx_level <= 0)
		AudioServer.set_bus_volume_db(sfx_idx, _level_to_db(_sfx_level, 0.0))
	var ui_idx: int = AudioServer.get_bus_index(BUS_UI)
	if ui_idx >= 0:
		AudioServer.set_bus_mute(ui_idx, _sfx_level <= 0)
		AudioServer.set_bus_volume_db(ui_idx, _level_to_db(_sfx_level, -1.0))


func _apply_bgm_bus_volume() -> void:
	var b_idx: int = AudioServer.get_bus_index(BUS_BGM)
	if b_idx >= 0:
		AudioServer.set_bus_mute(b_idx, _music_level <= 0)
		AudioServer.set_bus_volume_db(b_idx, _level_to_db(_music_level, -4.0) + _bgm_duck_db)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	_master_level = clampi(int(cfg.get_value("audio", "master", 5)), 0, 5)
	_music_level = clampi(int(cfg.get_value("audio", "music", 4)), 0, 5)
	_sfx_level = clampi(int(cfg.get_value("audio", "sfx", 5)), 0, 5)


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", _master_level)
	cfg.set_value("audio", "music", _music_level)
	cfg.set_value("audio", "sfx", _sfx_level)
	cfg.save(SETTINGS_PATH)


func _bind_existing_buttons() -> void:
	var root := get_tree().root
	if root == null:
		return
	_walk_and_bind(root)


func _walk_and_bind(node: Node) -> void:
	if node is BaseButton:
		_bind_button(node as BaseButton)
	for child in node.get_children():
		_walk_and_bind(child)


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_bind_button(node as BaseButton)


func _bind_button(btn: BaseButton) -> void:
	if btn.has_meta(&"audio_bound"):
		return
	btn.set_meta(&"audio_bound", true)
	btn.mouse_entered.connect(func() -> void:
		if btn.disabled or btn.has_meta(&"audio_silent"):
			return
		var now: int = Time.get_ticks_msec()
		if now - _last_hover_msec < 55:
			return
		_last_hover_msec = now
		play_sfx(&"ui_hover"))
	btn.pressed.connect(func() -> void:
		if btn.has_meta(&"audio_custom") or btn.has_meta(&"audio_silent"):
			return
		play_sfx(&"ui_click"))
