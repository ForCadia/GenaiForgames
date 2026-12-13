extends SceneTree
# Store screenshots from real play. The title screen's demo player drives the normal
# game through the normal controls; the busiest frames of every scene are kept.
# Always muted and off screen:
# godot --audio-driver Dummy --path . --windowed --resolution 1920x1440 --position 4000,4000 \
#   --fixed-fps 60 --disable-vsync --script res://tests/capture_store.gd -- --lab-test [scene ...]
const OUT := "res://tmp/store_capture"
const KEEP := 5
const CONTROLS: Array[String] = ["fire","guard","jump","crouch","reload","use_grenade","weapon_slot_1","weapon_slot_2","restart"]
var game: Node
var held: Dictionary = {}
var bot := false
var frame := 0
var next_hop := 0

func _initialize() -> void:
	call_deferred("run")

func _release_all() -> void:
	for action in held: Input.action_release(action)
	held.clear()

func _drive() -> void:
	frame += 1
	if not bot or not is_instance_valid(game): return
	game.lab_panel.blocked = false
	game.lab_panel.release_pending = false
	if game.state == "dead" and game.death_ui_ready:
		if not held.has("restart"): Input.action_press("restart"); held.restart = true
		return
	if game.state != "playing": _release_all(); return
	if game.guard_energy < 12.0 and game.guard_lock <= 0.0: game.guard_energy = 30.0
	game.guard_lock = minf(game.guard_lock,0.4)
	var wanted: Dictionary = game.menu_demo.choose_controls()
	if game.boss_mode and game.is_mechanical_boss(): _aim_at_boss(wanted)
	# Use the upper track now and then, as a player would.
	if frame >= next_hop and game._grounded() and game.floor_y >= 632.0:
		for rail in game.platforms:
			var box: Rect2 = game._rail_rect(rail)
			if box.position.x < game.player.x-20.0 and box.end.x > game.player.x+320.0:
				wanted.jump = true
				next_hop = frame+200
	for action in CONTROLS:
		var on := bool(wanted.get(action,false))
		if on and not held.has(action): Input.action_press(action); held[action] = true
		elif not on and held.has(action): Input.action_release(action); held.erase(action)

func _aim_at_boss(wanted: Dictionary) -> void:
	game.aim = game._mechanical_actor().core_position()
	wanted.fire = true

func _seen(actors: Array) -> int:
	var count := 0
	for actor in actors:
		if is_instance_valid(actor) and str(actor.get("state")) not in ["dead","DEAD"] and actor.global_position.x > 300.0 and actor.global_position.x < 930.0: count += 1
	return count

func _interest() -> float:
	if game.state != "playing": return 0.0
	var value := 3.0*(_seen(game.turrets)+_seen(game.aerial_riflemen)+_seen(game.kamikaze_drones)+_seen(game.laser_gates))
	for threat in game.threats:
		if threat.pos.x > 240.0 and threat.pos.x < 950.0 and threat.pos.y > 60.0: value += 1.2
	value += 1.2*mini(game.boss_particles.size()+game.boss_bombs.size(),8)
	value += 1.0*mini(game.shots.size(),6)+3.0*mini(game.shell_bursts.size(),3)
	value += 2.5 if game.guarding else 0.0
	value += 2.0 if game.floor_y < 632.0 else 0.0
	return value

func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _save(name: String, picture: Image) -> void:
	picture.convert(Image.FORMAT_RGB8)
	picture.save_png("%s/%s.png" % [OUT,name])

func _bucket(prefix: String) -> String:
	if game.endless_mode: return "%s_wave%02d" % [prefix,game.endless_wave]
	return prefix+("_boss" if game.boss_mode else "_stage%d" % (game.segment+1))

# Keep the busiest frames of each stage, at least a second apart.
func _film(prefix: String, seconds: float, last_wave := 0) -> void:
	bot = true
	var kept: Dictionary = {}
	var last := -100
	var intro_done := false
	for step in range(int(seconds*60.0)):
		await process_frame
		if game.state == "victory": break
		if last_wave > 0 and game.endless_wave > last_wave: break
		if game.state == "boss_intro" and not intro_done and game.boss_intro.elapsed >= 4.0:
			intro_done = true
			_save(_bucket(prefix)+"_intro",await _grab())
		if game.state == "talent" and is_instance_valid(game.endless_reward_ui) and game.endless_reward_ui.ready_to_choose:
			for unused in range(20): await process_frame
			_save("%s_talent%02d" % [prefix,game.endless_wave],await _grab())
			var pick: String = game.endless_talent_choices[0]
			for favourite in ["split","third_fan","homing","pierce"]:
				if favourite in game.endless_talent_choices: pick = favourite
			game.choose_endless_talent(pick)
		var value := _interest()
		if value <= 0.0: continue
		var name := _bucket(prefix)
		if not kept.has(name): kept[name] = []
		var list: Array = kept[name]
		var near: bool = step-last < 60 and not list.is_empty()
		if near and value <= list.back().value+1.0: continue
		var worst := -1
		if not near and list.size() >= KEEP:
			worst = 0
			for index in range(list.size()):
				if list[index].value < list[worst].value: worst = index
			if value <= list[worst].value: continue
		var picture := await _grab()
		if near: list.pop_back()
		elif worst >= 0: list.remove_at(worst)
		list.append({"value":value,"picture":picture})
		last = step
	for name in kept:
		for index in range(kept[name].size()): _save("%s_%d" % [name,index],kept[name][index].picture)
		print("  ",name," ",kept[name].map(func(e): return snappedf(e.value,0.1)))
	print(prefix," ended in ",game.state," score ",game.score," deaths ",game.run_deaths)

func _begin(level: int, endless := false) -> void:
	_release_all()
	bot = false
	if game.state != "start": game.return_to_start()
	game.enter_development_session()
	if endless: game.start_endless("normal")
	else: game.start_level(level)
	game.menu_demo.session = game # only choose_controls() is used; the demo itself stays off
	for unused in range(10): await process_frame

func _end() -> void:
	bot = false
	_release_all()
	game.menu_demo.session = null
	game.return_to_start()
	for unused in range(5): await process_frame

func _play(prefix: String, level: int) -> void:
	await _begin(level)
	await _film(prefix,330.0)
	await _end()

func _endless() -> void:
	await _begin(0,true)
	await _film("endless",330.0,9)
	await _end()

func _pages() -> void:
	game.enter_guest_session()
	game.progression.unlocked_stage = 4
	game.progression.coins = 185
	for id in ["cell","recharge_delay","regen_one","sensor","magnet","loader","magazine","fire_rate","projectile"]: game.progression.owned[id] = true
	game.start_screen.show_levels(true)
	for unused in range(90): await process_frame
	_save("page_missions",await _grab())
	game.start_screen.show_build(true)
	for unused in range(90): await process_frame
	_save("page_build",await _grab())
	game.start_screen.show_build(false)
	game.return_to_start()

func _tutorial() -> void:
	game.settings.options.tutorials = true
	await _begin(0)
	bot = true
	for count in range(8):
		for step in range(3600):
			await process_frame
			if game.tutorial_coach.visible: break
		if not game.tutorial_coach.visible: break
		for unused in range(40): await process_frame
		_save("tutorial_%d_%s" % [count,str(game.tutorial_coach.active.id)],await _grab())
		for pressed in [true,false]:
			var key := InputEventKey.new()
			key.keycode = KEY_ENTER
			key.physical_keycode = KEY_ENTER
			key.pressed = pressed
			Input.parse_input_event(key)
			await process_frame
	game.settings.options.tutorials = false
	await _end()

func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	assert("--lab-test" in arguments)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	AudioServer.set_bus_mute(0,true)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	process_frame.connect(_drive)
	for unused in range(10): await process_frame
	game.settings.options.tutorials = false
	var wanted: Array = Array(arguments).filter(func(a): return a != "--lab-test")
	var scenes := {
		"level1": _play.bind("level1",0), "level2": _play.bind("level2",1), "level3": _play.bind("level3",2),
		"level4": _play.bind("level4",3), "level5": _play.bind("level5",4),
		"endless": _endless, "tutorial": _tutorial, "pages": _pages,
	}
	for name in scenes:
		if wanted.is_empty() or name in wanted: await scenes[name].call()
	quit()
