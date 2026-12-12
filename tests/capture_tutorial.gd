extends SceneTree
# Screenshots of the Level 01 coach. Always muted:
# godot --audio-driver Dummy --path . --resolution 960x720 --script res://tests/capture_tutorial.gd -- --lab-test
const OUT := "res://tmp/tutorial_capture"
var game: Node

func _initialize() -> void:
	call_deferred("run")

func _until(condition: Callable, timeout: float) -> bool:
	var left := timeout
	while left > 0.0:
		if condition.call(): return true
		if is_instance_valid(game):
			game.lab_panel.blocked = false
			game.lab_panel.release_pending = false
			game.guard_energy = game.guard_capacity()
		await process_frame
		left -= 1.0/60.0
	return false

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	AudioServer.set_bus_mute(0,true)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.enter_guest_session()
	game.start_level(0)
	Input.action_press("guard")
	for index in range(8):
		if not await _until(func(): return game.tutorial_coach.visible,60.0):
			print("timeout turrets=",game.turrets.size()," x=",(game.turrets[0].global_position.x if game.turrets.size() > 0 else -1.0)," seg=",game.segment," t=",game.segment_time," enabled=",game.tutorial_coach._enabled()," state=",game.state," blocked=",game.lab_panel.blocked," ui=",game.ui_paused," run=",game.run_elapsed)
			break
		for unused in range(40): await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%02d_%s.png" % [OUT,index,str(game.tutorial_coach.active.id)])
		print("captured ",game.tutorial_coach.active.id)
		var press := InputEventKey.new()
		press.keycode = KEY_ENTER
		press.physical_keycode = KEY_ENTER
		press.pressed = true
		Input.parse_input_event(press)
		await process_frame
		var release := press.duplicate()
		release.pressed = false
		Input.parse_input_event(release)
		await process_frame
		print("after press active=",game.tutorial_coach.active.size()," paused=",paused," state=",game.state," blocked=",game.lab_panel.blocked," ui=",game.ui_paused," run=",game.run_elapsed)
	quit()
