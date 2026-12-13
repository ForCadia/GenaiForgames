extends SceneTree
# Creed Workshop logo before the title: plays once, can be skipped, and hands over to the title.
# Run: godot --headless --audio-driver Dummy --path . --script res://tests/logo_intro_smoke.gd -- --lab-test
# With "--shots" after "--lab-test", and without --headless, it also saves frames to tmp/logo_capture/.
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("FAIL: ",message)

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func _intro() -> Node:
	paused = false # the title pauses the tree; a real launch starts unpaused
	change_scene_to_file("res://ui/logo_intro.tscn")
	for index in range(4): await process_frame
	return current_scene

func _until_game(seconds: float) -> float:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec()-started < seconds*1000.0:
		if current_scene != null and current_scene.scene_file_path == "res://main.tscn": return (Time.get_ticks_msec()-started)/1000.0
		await process_frame
	return -1.0

func run() -> void:
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://ui/logo_intro.tscn", "The game must start with the logo")
	var intro: Node = await _intro()
	_check(intro.state == "play" and intro.video.stream != null and intro.video.is_playing(), "The logo must play at once on desktop")
	_check(intro.video.bus == &"Music" and AudioServer.get_bus_index("Music") >= 0, "The fanfare must follow the music volume")
	if "--shots" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tmp/logo_capture"))
		for moment in [0.9,1.6,3.0,4.3]:
			while is_instance_valid(intro) and intro.video.stream_position < moment: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tmp/logo_capture/logo_%.1f.png" % moment)
	var shown: float = await _until_game(9.0)
	_check(shown > 0.0, "The logo must hand over to the title by itself")
	print("handed over, state=",current_scene.state if current_scene else "none")
	for index in range(3): await process_frame
	_check(current_scene.state == "start" and current_scene.start_screen.visible, "The title must be open after the logo")
	if "--shots" in OS.get_cmdline_user_args():
		for index in range(20): await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tmp/logo_capture/title.png")

	# Enter skips the logo and must not press the title's focused button as well.
	intro = await _intro()
	_key(KEY_F10,true)
	_key(KEY_F10,false)
	for index in range(5): await process_frame
	_check(intro.state == "play", "F10 only mutes, it does not skip")
	_key(KEY_F10,true)
	_key(KEY_F10,false)
	await process_frame
	_key(KEY_ENTER,true)
	for index in range(4): await process_frame
	_check(intro.state == "leave", "Any key must skip the logo")
	_key(KEY_ENTER,false)
	var skipped: float = await _until_game(3.0)
	_check(skipped >= 0.0 and skipped < 2.5, "Skipping must reach the title quickly (%.2f s)" % skipped)
	for index in range(10): await process_frame
	_check(current_scene.state == "start" and not current_scene.start_screen.level_select.visible, "The skip key must not also open a title entry")
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "The pointer must be back on the title")
	paused = false
	current_scene.music.stop()
	current_scene.queue_free()
	await process_frame
	if failures.is_empty(): print("LOGO INTRO / PLAY / SKIP / TITLE: PASS")
	else: printerr("LOGO INTRO: %d FAILURE(S)" % failures.size())
	quit(0 if failures.is_empty() else 1)
