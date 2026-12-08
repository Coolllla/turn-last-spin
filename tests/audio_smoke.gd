extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	await process_frame
	var audio := root.get_node_or_null("AudioManager")
	if audio == null:
		push_error("AudioManager autoload missing!")
		quit(1)
		return

	# 1. Verify Bus Layout
	var expected_buses := [&"Master", &"BGM", &"Stinger", &"SFX", &"UI"]
	for b in expected_buses:
		if AudioServer.get_bus_index(b) < 0:
			push_error("Missing audio bus: %s" % b)
			quit(2)
			return
	var bgm_idx := AudioServer.get_bus_index(&"BGM")
	if AudioServer.get_bus_effect_count(bgm_idx) < 1:
		push_error("BGM bus missing LowPassFilter effect!")
		quit(3)
		return

	# 2. Verify all 3 BGM, 3 Stinger, 35 SFX streams loaded
	var bgm_cnt: int = audio._bgm_streams.size()
	var st_cnt: int = audio._stinger_streams.size()
	var sfx_cnt: int = audio._sfx_streams.size()
	print("AUDIO_CHECK buses=%d bgm=%d/3 stingers=%d/3 sfx=%d/35" % [
		AudioServer.bus_count, bgm_cnt, st_cnt, sfx_cnt
	])
	if bgm_cnt != 3 or st_cnt != 3 or sfx_cnt != 35:
		push_error("Audio streams incomplete!")
		quit(4)
		return

	# 3. Verify WheelView peg_crossed signal logic
	var WheelScript = load("res://scripts/ui/wheel_view.gd")
	var wheel = WheelScript.new()
	wheel.seats = [{"id": 1}, {"id": 2}, {"id": 3}, {"id": 4}]
	var pegs: Array[float] = []
	wheel.peg_crossed.connect(func(sr: float) -> void: pegs.append(sr))
	# Reset jump (TAU) should NOT fire peg_crossed
	wheel.needle_angle = PI * 0.5 - TAU
	if not pegs.is_empty():
		push_error("Reset jump should not fire peg_crossed!")
		quit(5)
		return
	# Step smoothly across 4 sectors (TAU radians in 40 small steps)
	var start_a: float = wheel.needle_angle
	for i in range(1, 41):
		wheel.needle_angle = start_a + TAU * (float(i) / 40.0)
	print("WHEEL_PEG_CHECK crossed=%d" % pegs.size())
	if pegs.size() != 4:
		push_error("Expected 4 sector crossings, got %d" % pegs.size())
		quit(6)
		return
	wheel.free()

	# 3b. Verify RewardReel step_ticked signal logic
	var ReelScript = load("res://scripts/ui/reward_reel.gd")
	var reel = ReelScript.new()
	var tracks: Array[PackedStringArray] = [PackedStringArray(["", "1", "2", "3", "4", "5"])]
	reel.prepare(tracks)
	var reel_ticks: Array[float] = []
	reel.step_ticked.connect(func(r: float) -> void: reel_ticks.append(r))
	for i in range(1, 21):
		reel.progress = float(i) / 20.0
	print("REEL_TICK_CHECK ticks=%d" % reel_ticks.size())
	reel.free()
	if reel_ticks.size() < 4:
		push_error("Expected RewardReel to emit ticks, got %d" % reel_ticks.size())
		quit(7)
		return

	# 4. Verify volume persistence API & ducking/muffling don't crash
	audio.set_master_level(5)
	audio.set_music_level(4)
	audio.set_sfx_level(5)
	audio.play_bgm(&"lobby")
	audio.play_sfx(&"action_lock")
	audio.play_stinger(&"victory")
	audio.set_bgm_duck(true, -6.0)
	audio.set_bgm_muffled(true)
	audio.set_bgm_muffled(false)
	audio.set_bgm_duck(false)

	print("AUDIO_SMOKE_PASS")
	quit(0)
