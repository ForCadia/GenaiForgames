extends SceneTree
# Real-renderer screenshots of Level 04 and the mission backdrops for visual review.
# Always run muted:
# godot --audio-driver Dummy --path . --resolution 960x720 --script res://tests/capture_level_four.gd -- --lab-test
# Output: tmp/level4_capture/*.png (ignored by Git).

const OUT := "res://tmp/level4_capture"
var game: Node
var jumping := false
var ride_rails := true
var tap_step := 0

func _initialize() -> void:
	call_deferred("run")

func _hold() -> void:
	# Keep the shield up and the input gate open so the run reaches every beat.
	if not is_instance_valid(game): return
	game.lab_panel.blocked = false
	game.lab_panel.release_pending = false
	game.guard_energy = game.guard_capacity()
	game.guard_lock = 0.0
	# Jump when a sniper line locks, and hop onto an upper rail passing overhead.
	var wanted := false
	for actor in game.aerial_riflemen:
		if is_instance_valid(actor) and actor.get("kind") != null and str(actor.kind) == "sniper" and actor.state == "lock" and actor.state_time > 0.12: wanted = true
	if wanted and not jumping: Input.action_press("jump")
	elif not wanted and jumping: Input.action_release("jump")
	jumping = wanted
	# Board an upper rail the way a player does: two quick presses of jump.
	if ride_rails and game.state == "playing" and tap_step == 0 and game._grounded() and is_equal_approx(game.floor_y,game.GD.GROUND_Y) and not game.platforms.is_empty() and float(game.platforms[0].x) < game.player.x-40.0: tap_step = 1
	if tap_step > 0:
		if tap_step == 1: Input.action_press("jump")
		elif tap_step == 3: Input.action_release("jump")
		tap_step = 0 if tap_step >= 4 else tap_step+1

func _until(condition: Callable, timeout: float) -> bool:
	var left := timeout
	while left > 0.0:
		if condition.call(): return true
		await process_frame
		left -= root.get_process_delta_time()
	return false

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OUT,name])
	print("captured ",name)

func _has(kind: String, max_x: float, state := "") -> bool:
	for actor in game.aerial_riflemen:
		if not is_instance_valid(actor) or actor.get("kind") == null or str(actor.kind) != kind: continue
		if actor.state == "dead" or actor.global_position.x > max_x: continue
		if state.is_empty() or actor.state == state: return true
	return false

func run() -> void:
	assert("--lab-test" in OS.get_cmdline_user_args())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	AudioServer.set_bus_mute(0,true)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	process_frame.connect(_hold)
	game.enter_guest_session()
	game.progression.unlocked_stage = 3
	game.start_level(3)
	Input.action_press("guard")
	Engine.time_scale = 2.0

	await _until(func(): return _has("charger",620.0),6.0)
	await _shot("01_charger")
	await _until(func(): return game._grounded() and game.floor_y < game.GD.GROUND_Y,12.0)
	await _until(func(): return _has("crawler",700.0),3.0)
	await _shot("02_on_upper_rail")
	ride_rails = false
	await _until(func(): return _has("shield",720.0),10.0)
	await _shot("03_shield_trooper")
	await _until(func(): return _has("sniper",960.0,"lock"),12.0)
	await _shot("04_sniper_lock")
	await _until(func(): return _has("missile",900.0),12.0)
	await create_timer(1.1).timeout
	await _shot("05_rocket_missile")
	await _until(func(): return game.state == "boss_intro" and game.boss_intro.elapsed > 3.9,80.0)
	await _shot("06_gunship_intro")
	var gunship: Node2D = game.gunship_actor
	await _until(func(): return game.state == "playing" and gunship.state == "strafe_fire" and gunship.emitted >= 5 and gunship.flash_left > 0.02,30.0)
	await _shot("07_strafe_fire")
	await _until(func(): return gunship.state == "bomb_run" and gunship.emitted >= 2,20.0)
	await _shot("08_bomb_run")
	game.boss.hp = 1
	game._boss_damage()
	await _until(func(): return game.state == "playing" and not game.boss_mode and game.threats.any(func(t): return t.has("blast") and t.pos.y < 500.0),20.0)
	await _shot("09_mortar_shell")
	await _until(func(): return game.segment_time > 9.0,20.0)
	await _shot("10_stage_two_mix")
	game._start_segment(3)
	await _until(func(): return not game.platforms.is_empty() and float(game.platforms[0].x) < 60.0,15.0)
	await _shot("11_under_rail")
	for pair in [[1,"12_level_two"],[2,"13_level_three"]]:
		game.return_to_start()
		game.start_level(pair[0])
		await _until(func(): return game.state == "playing" and game.segment_time > 4.0,10.0)
		await _shot(pair[1])
	Input.action_release("guard")
	Input.action_release("jump")
	Engine.time_scale = 1.0
	quit()
