extends SceneTree
# Real-renderer screenshots of Level 05. Always run muted:
# godot --audio-driver Dummy --path . --resolution 960x720 --script res://tests/capture_level_five.gd -- --lab-test
const OUT := "res://tmp/level5_capture"
var game: Node

func _initialize() -> void:
	call_deferred("run")

func _hold() -> void:
	if not is_instance_valid(game): return
	game.lab_panel.blocked = false
	game.lab_panel.release_pending = false
	game.guard_energy = game.guard_capacity()
	game.guard_lock = 0.0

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
		if is_instance_valid(actor) and actor.get("kind") != null and str(actor.kind) == kind and actor.state != "dead" and actor.global_position.x < max_x and (state.is_empty() or actor.state == state): return true
	return false

func run() -> void:
	assert("--lab-test" in OS.get_cmdline_user_args())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	AudioServer.set_bus_mute(0,true)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	process_frame.connect(_hold)
	game.enter_guest_session()
	game.progression.unlocked_stage = 4
	game.start_level(4)
	Input.action_press("guard")
	Engine.time_scale = 2.0
	await _until(func(): return _has("walker",900.0,"aim"),8.0)
	await _shot("01_walker_aim")
	await _until(func(): return game.threats.any(func(t): return str(t.get("style","")) == "gatling"),4.0)
	await _shot("02_walker_burst")
	game._start_segment(1)
	await _until(func(): return game.threats.any(func(t): return t.has("blast") and t.pos.y < 520.0),12.0)
	await _shot("03_bomber_bomb")
	game._start_segment(3)
	await _until(func(): return game.segment_time > 8.0,12.0)
	await _shot("04_reactor_mix")
	game._start_boss()
	await _until(func(): return game.state == "boss_intro" and game.boss_intro.elapsed > 3.9,12.0)
	await _shot("05_scorpion_intro")
	var boss: Node2D = game.scorpion_actor
	await _until(func(): return game.state == "playing" and boss.state == "volley_aim" and boss.elapsed > 0.4,20.0)
	await _shot("06_scorpion_aim")
	await _until(func(): return boss.state == "volley_fire" and boss.emitted >= 3,6.0)
	await _shot("07_scorpion_volley")
	await _until(func(): return boss.state == "mortar" and boss.emitted >= 2,20.0)
	await create_timer(0.3).timeout
	await _shot("08_scorpion_mortar")
	game.boss.hp = 1
	game._boss_damage()
	await create_timer(0.5).timeout
	await _shot("09_scorpion_death")
	Input.action_release("guard")
	Engine.time_scale = 1.0
	quit()
