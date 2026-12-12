extends SceneTree
# Level 04 Boss Rush: ground troopers (charger, mortar, shield, sniper, rocket, crawler),
# marked shells, homing missiles, four stages, the RAZORWING gunship and mission backdrops.
# Run: godot --headless --audio-driver Dummy --path . --script res://tests/level_four_smoke.gd -- --lab-test

const CAMPAIGNS := preload("res://campaign_data.gd")
const ENDLESS := preload("res://endless_data.gd")
const TROOPER := preload("res://ground_trooper.gd")
const BUDGET := preload("res://threat_budget.gd")
const STEP := 1.0/60.0
const TOKENS := {"C":"charger","M":"mortar","B":"shield","N":"sniper","K":"rocket","W":"crawler"}
const RIDERS := ["light","heavy","sniper","mortar","rocket"]
var failures: Array[String] = []
var game: Node
var seen: Dictionary = {}
var saw_shell := false
var saw_burst := false
var saw_round := false
var saw_support := false
var saw_tracer := false
var saw_lock := false
var saw_missile := false
var shell_rounds := 0
var worst_barrel_error := 0.0
var steepest_barrel := 0.0

func _initialize() -> void:
	call_deferred("run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("FAIL: ", message)

func _observe() -> void:
	for actor in game.aerial_riflemen:
		if not is_instance_valid(actor) or actor.get("kind") == null: continue
		if actor.get_meta("iron_support",false): saw_support = true
		else: seen[actor.get_instance_id()] = str(actor.kind)
		if str(actor.kind) == "missile": saw_missile = true
		if str(actor.kind) == "sniper" and actor.state == "lock": saw_lock = true
	for threat in game.threats:
		if threat.has("blast"): saw_shell = true
		else: saw_round = true
		if str(threat.get("style","")) == "gatling" and not threat.has("checked"):
			# A gatling round must leave along the barrel, wherever the gun points.
			threat.checked = true
			shell_rounds += 1
			var barrel: Vector2 = game.gunship_actor.barrel_direction()
			worst_barrel_error = maxf(worst_barrel_error,absf(barrel.angle_to(threat.velocity)))
			steepest_barrel = maxf(steepest_barrel,absf(game.gunship_actor.gun.rotation))
	if not game.shell_bursts.is_empty(): saw_burst = true

func _count(kind: String) -> int:
	var total := 0
	for id in seen:
		if seen[id] == kind: total += 1
	return total

# Steps the real simulation. With the shield held and refilled the player survives
# everything, since every hostile round can be blocked.
func _step(seconds: float, until: Callable = Callable()) -> bool:
	for index in range(int(seconds/STEP)):
		game.lab_panel.blocked = false
		game.lab_panel.release_pending = false
		if Input.is_action_pressed("guard"):
			game.guard_energy = game.guard_capacity()
			game.guard_lock = 0.0
			for threat in game.threats:
				if str(threat.get("style","")) != "tracer": continue
				saw_tracer = true
				_check(not bool(threat.unblockable) and float(threat.get("guard_cost",1.0)) > 1.5, "Sniper rounds must be blockable at a higher shield cost")
				_check(is_zero_approx(threat.velocity.y) and threat.velocity.x < 0.0, "Sniper rounds must fly level along the track, like turret fire")
		game._process(STEP)
		_observe()
		if until.is_valid() and until.call(): return true
	return not until.is_valid()

func _stage(label: String, index: int) -> void:
	# Expected trooper counts come from the authored stage itself.
	var expected: Dictionary = {}
	for beat in CAMPAIGNS.BOSS_RUSH_ROUNDS[index].beats:
		var token: String = beat[1]
		# Letters after P/Q are enemies standing on that upper rail.
		var letters: Array = [token] if token[0] not in ["P","Q"] else Array(token.substr(1).split(""))
		for letter in letters:
			if not TOKENS.has(letter): continue
			var kind: String = TOKENS[letter]
			expected[kind] = int(expected.get(kind,0))+int(BUDGET.PACK.get(kind,1))
	seen.clear()
	saw_shell = false
	_check(_step(150.0,func(): return game.boss_mode or game.segment > index), "%s must finish" % label)
	for kind in expected:
		_check(_count(kind) == expected[kind], "%s must field %d %s, saw %d" % [label,expected[kind],kind,_count(kind)])
	_check(game.state != "dead", "%s: the harness must survive the stage" % label)

func _finish_boss(expected_kind: String, label: String) -> void:
	_check(game.boss_mode and game.active_boss_kind == expected_kind, "%s must start the %s Boss, got %s" % [label,expected_kind,game.active_boss_kind])
	_check(_step(8.0,func(): return game.state == "playing"), "%s Boss intro must hand over to combat" % label)
	game.boss.hp = 1
	game._boss_damage()

func _next_round(index: int) -> void:
	_check(game.state == "intermission", "A non-final Boss must lead to the next stage, not victory")
	_step(1.2)
	_check(game.state == "playing" and game.segment == index and not game.boss_mode, "Stage %d must follow the previous Boss" % (index+1))

# Threat points per authored second for one stage, from the point system alone.
func _pressure(data: Dictionary) -> float:
	var total := 0
	for event in data.events:
		total += BUDGET.event_cost(event)
		for rider in event.get("riders",[]): total += int(BUDGET.COSTS.get(rider,25))
	return total/float(data.duration)

# Empties the field and stops the stage timeline, so a single rule can be checked alone.
func _quiet() -> void:
	game._clear_world()
	game.next_event = game.current_segment().events.size()
	game.segment_time = 0.0

# One press of an action through the scripted-input path, then one frame.
func _tap(action: String) -> void:
	game.attract_input = {action:true}
	game.attract_taps = {action:true}
	game._process(STEP)
	game.attract_taps.clear()
	game.attract_input.clear()

func _trooper(kind: String) -> Node2D:
	game._spawn_enemy(kind,0.0,false)
	return game.aerial_riflemen.back()

func run() -> void:
	assert("--lab-test" in OS.get_cmdline_user_args())
	var rounds: Array = CAMPAIGNS.segments(CAMPAIGNS.BOSS_RUSH_LEVEL)
	_check(rounds.size() == 4, "Level 04 must have four stages")
	var kinds: Array = []
	for data in rounds:
		kinds.append(data.get("boss_kind",""))
		_check(data.events.size() >= 15 and data.duration >= 20.0, "Stages must follow the Level 02/03 format (15+ events, 20s+)")
		var previous := -1.0
		for event in data.events:
			_check(event.at >= previous and event.at < data.duration, "Stage events must be ordered inside the stage")
			_check(event.kind in ["enemy","grenade","high_barrage","low_obstacle","platform"], "Unexpected stage event "+str(event.kind))
			for rider in event.get("riders",[]): _check(rider in RIDERS, "Only standing kinds may ride a rail, got "+str(rider))
			if event.kind == "enemy": _check(event.type in ["light","heavy","kamikaze","aerial"] or TROOPER.STATS.has(event.type), "Unexpected stage enemy "+str(event.type))
			previous = event.at
	_check(kinds == ["","","","gunship"], "Level 04 must have one Boss, the gunship, after its last stage: "+str(kinds))
	# Each mission has its own enemy identity: shield troopers and snipers belong to
	# Level 03, walkers and bombers to Level 05, the infantry storm to Level 04.
	var level_kinds := func(level: int) -> Dictionary:
		var found := {}
		for data in CAMPAIGNS.segments(level):
			for event in data.events:
				if event.kind == "enemy": found[event.type] = true
				for rider in event.get("riders",[]): found[rider] = true
		return found
	var l3: Dictionary = level_kinds.call(2)
	var l4: Dictionary = level_kinds.call(3)
	var l5: Dictionary = level_kinds.call(4)
	_check(l3.has("shield") and l3.has("sniper") and not l3.has("walker"), "Level 03 must field shield troopers and snipers")
	_check(not l4.has("shield") and not l4.has("sniper") and l4.has("charger") and l4.has("crawler") and l4.has("rocket"), "Level 04 must be the infantry storm")
	_check(l5.has("walker") and l5.has("bomber") and not l5.has("charger") and not l5.has("shield"), "Level 05 must be the machine front")
	var l3_rails := 0
	for data in CAMPAIGNS.segments(2):
		for event in data.events:
			if event.kind == "platform": l3_rails += 1
	_check(l3_rails >= 4, "Level 03 must have upper rails, saw %d" % l3_rails)
	# The point system sets the curve: stage 1 no heavier than Level 03 opens, then rising.
	var pressure: Array = []
	for data in rounds: pressure.append(_pressure(data))
	_check(pressure[0] < pressure[1] and pressure[1] < pressure[2] and pressure[2] < pressure[3], "Level 04 threat points must rise stage by stage: "+str(pressure))
	_check(pressure[0] <= _pressure(CAMPAIGNS.segments(2)[0]), "Level 04 stage 1 must not open heavier than Level 03 stage 1")
	_check(int(rounds[0].get("cap",100)) < BUDGET.LIMIT and float(rounds[0].get("gap",0.6)) > BUDGET.SPAWN_GAP, "Stage 1 must use a gentler cap and gap while new kinds are introduced")
	# The first stage must show every new trooper kind early.
	var early: Array = []
	for beat in CAMPAIGNS.BOSS_RUSH_ROUNDS[0].beats:
		if beat[0] <= 8.0 and TOKENS.has(beat[1]): early.append(TOKENS[beat[1]])
	for kind in ["charger","crawler","rocket"]:
		_check(kind in early, "Stage 1 must introduce the %s within its first 8 seconds" % kind)

	# Endless draws on every type in every profile.
	var endless_types: Dictionary = {}
	for wave in range(1,41):
		for event in ENDLESS.generate_wave(wave,"normal").events:
			if event.kind == "enemy": endless_types[event.type] = true
	for kind in TROOPER.STATS: _check(endless_types.has(kind), "Endless waves must include the %s" % kind)
	for profile in ENDLESS.PROFILES: _check(profile.weights.size() == ENDLESS.TYPES.size(), "Endless profile %s must weight every type" % profile.name)

	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.enter_guest_session()
	_check(not game.mission_unlocked(3), "A fresh guest must not have Level 04")
	game.progression.unlocked_stage = 2
	game.start_level(3)
	_check(game.state == "start", "Level 04 must not start while only Level 03 is unlocked")
	game.progression.unlocked_stage = 3
	_check(game.mission_unlocked(3) and game.endless_unlocked(), "Clearing Level 03 must open Level 04 and Endless")

	# Every mission has its own background; Level 01 keeps the original layers.
	game.start_level(0)
	_check(game.active_backdrop == "" and game.background_layer.visible and game.middle_layer.visible and game.backdrop_layers.is_empty(), "Level 01 must keep the default background")
	game.return_to_start()
	for pair in [[1,"signal"],[2,"ashfall"]]:
		game.start_level(pair[0])
		_check(game.active_backdrop == pair[1] and game.backdrop_layers.size() == 3 and not game.background_layer.visible, "Level %02d must use the %s backdrop" % [pair[0]+1,pair[1]])
		game.return_to_start()
	game.start_endless("normal")
	var expected_backdrops := {1:"",5:"",6:"signal",11:"ashfall",16:"stormfront",21:"toxic",26:""}
	for wave in expected_backdrops:
		game.endless_wave = wave
		_check(game._backdrop_name() == expected_backdrops[wave], "Endless wave %d must use backdrop '%s'" % [wave,expected_backdrops[wave]])
	game.endless_wave = 1
	game.return_to_start()

	game.start_level(3)
	_check(game.state == "playing" and game.selected_level == 3, "Level 04 must start")
	_check(game.active_backdrop == "stormfront" and game.backdrop_layers.size() == 3, "Level 04 must use its three-layer backdrop")
	_check(not game.background_layer.visible and not game.middle_layer.visible and game.track_layer.visible, "Level 04 must hide the default sky and keep the track")
	_check(game._threat_limit() == 85 and is_equal_approx(game._threat_gap(),0.7), "Stage 1 must apply its own threat cap and gap")
	Input.action_press("guard")

	# Four stages with no Boss in between, like Levels 01-03.
	var score_before: int = game.score
	_stage("Stage 1",0)
	_check(game.score > score_before, "Shield-bashed troopers must award score")
	_check(saw_missile, "Rocket troopers must launch missiles")
	_check(not game.boss_mode and game.segment == 1, "Stage 1 must lead straight to stage 2")
	_stage("Stage 2",1)
	_check(saw_shell, "Mortar troopers must launch marked shells")
	_check(not game.boss_mode and game.segment == 2, "Stage 2 must lead straight to stage 3")
	_stage("Stage 3",2)
	_check(not game.boss_mode and game.segment == 3, "Stage 3 must lead straight to stage 4")
	_stage("Stage 4",3)
	_check(game.active_boss_kind == "gunship" and game.is_gunship_boss() and game.is_mechanical_boss(), "Level 04 must end with the gunship")
	_check(_step(8.0,func(): return game.state == "playing"), "Gunship intro must hand over to combat")
	var gunship: Node2D = game.gunship_actor
	_check(gunship.visible and gunship.combat_enabled, "Gunship must be active after its intro")
	_check(int(game.boss.hp) == gunship.HEALTH and int(game.boss.maximum) == gunship.HEALTH, "Gunship must use its own health pool")
	var offsets: Array = []
	for layer in game.backdrop_layers: offsets.append(layer.scroll_offset.x)
	saw_shell = false
	saw_round = false
	saw_support = false
	saw_burst = false
	_step(24.0)
	_check(game.state == "playing", "A held shield must survive the gunship attack loop, state "+str(game.state))
	_check(saw_round, "Gunship must fire gatling rounds")
	_check(saw_shell and saw_burst, "Gunship must drop bombs that burst on the track")
	_check(saw_support, "Gunship must deploy chargers")
	_check(shell_rounds >= 12, "Gunship must fire full gatling bursts, saw %d rounds" % shell_rounds)
	_check(worst_barrel_error <= deg_to_rad(0.1), "Gatling rounds must leave exactly along the barrel (worst %.2f deg)" % rad_to_deg(worst_barrel_error))
	_check(steepest_barrel >= deg_to_rad(15.0), "The gun must turn toward the player before firing (steepest %.1f deg)" % rad_to_deg(steepest_barrel))
	var far_move: float = offsets[0]-game.backdrop_layers[0].scroll_offset.x
	var near_move: float = offsets[2]-game.backdrop_layers[2].scroll_offset.x
	_check(far_move > 0.0 and near_move > far_move*5.0, "Backdrop layers must scroll at different parallax speeds")

	# Hit rules: belly core takes any weapon, hull takes piercer only.
	var core: Vector2 = gunship.core_position()
	var hull: Vector2 = gunship.sprite.to_global(Vector2(0,-30))
	_check(gunship.required_penetration(core+Vector2(-20,70),core) == 1, "Belly core must accept penetration 1")
	_check(gunship.required_penetration(hull+Vector2(-10,-70),hull) == 3, "Hull must require penetration 3")
	var hp: int = int(game.boss.hp)
	gunship.receive_shot_segment(1,hull+Vector2(-10,-70),hull)
	_check(int(game.boss.hp) == hp, "Rifle rounds must ricochet off the hull")
	gunship.receive_shot_segment(1,core+Vector2(-20,70),core)
	_check(int(game.boss.hp) == hp-1, "Rifle rounds must damage the belly core")
	gunship.receive_shot_segment(3,hull+Vector2(-10,-70),hull)
	_check(int(game.boss.hp) == hp-2, "Piercer rounds must damage the hull")
	game.boss.hp = 1
	game._boss_damage()
	_check(gunship.state == "dead", "The gunship must play its death")
	_check(game.state == "victory", "The gunship must clear the mission")

	_check(game.record_key() == "level_4_best_score", "Level 04 must keep its own record key")

	# Unit rules, on a quiet stage.
	Input.action_release("guard")
	game.return_to_start()
	game.start_level(3)
	game._start_segment(1)
	_quiet()
	var player_center: Vector2 = game._player_center()

	var shield: Node2D = _trooper("shield")
	shield.position.x = 700.0
	var front: Vector2 = shield.global_position+Vector2(-300,-50)
	var body: Vector2 = shield.global_position+Vector2(0,-50)
	_check(shield.shot_hits(front,body) and shield.required_penetration(front,body) == 3, "A riot shield must ask for piercer from the front")
	shield.take_damage(1)
	_check(shield.health == 3, "Rifle rounds must ricochet off the riot shield")
	shield.take_damage(3)
	_check(shield.health == 1, "Piercer rounds must go through the riot shield")
	_check(shield.shot_hits(shield.global_position+Vector2(300,-50),body), "A round from behind must still hit")
	shield.take_damage(1)
	_check(shield.state == "dead", "A round from behind must damage the shield trooper")

	var pack_before: int = game.aerial_riflemen.size()
	game._spawn_enemy("crawler",0.0,false)
	_check(game.aerial_riflemen.size() == pack_before+3, "Crawlers must arrive as a pack of three")
	for index in range(3): game.aerial_riflemen[pack_before+index].force_kill()

	var missile_score: int = game.score
	game._on_missile_requested(Vector2(700,400))
	var missile: Node2D = game.aerial_riflemen.back()
	var kills_before: int = game.run_total_kills
	missile.take_damage(1)
	_check(missile.state == "dead" and game.score == missile_score+missile.SCORE, "A missile must be shot down by one round for a small score")
	_check(game.run_total_kills == kills_before, "Shooting down a missile must not count as a kill")

	# A sniper round can be blocked, at several times the normal shield cost.
	_quiet()
	Input.action_press("guard")
	game.guard_energy = game.guard_capacity()
	var full: float = game.guard_energy
	game._on_sniper_shot(player_center+Vector2(300,0),Vector2.LEFT)
	for index in range(30):
		game.lab_panel.blocked = false
		game.lab_panel.release_pending = false
		game._process(STEP)
		if game.threats.is_empty(): break
	var spent: float = full-game.guard_energy
	_check(game.state == "playing", "A blocked sniper round must not defeat the player")
	_check(spent >= game._guard_hit_cost()*game.SNIPER_GUARD_COST-0.01, "Blocking a sniper round must cost %.1f blocks, spent %.1f energy" % [game.SNIPER_GUARD_COST,spent])
	Input.action_release("guard")
	game.guard_energy = 0.0
	game._on_sniper_shot(player_center+Vector2(300,0),Vector2.LEFT)
	_step(0.5,func(): return game.state == "dead")
	_check(game.state == "dead", "An unblocked sniper round must defeat the player")
	game._retry()

	# Upper rail: switched to by double taps, never by a single jump or crouch.
	game._start_segment(1)
	_quiet()
	game._spawn_platform({"long":false,"riders":["light","sniper"]})
	var rail: Dictionary = game.platforms[0]
	var box: Rect2 = game._rail_rect(rail)
	_check(is_equal_approx(box.size.x,game.PLATFORM_TEXTURE.get_width()-game.PLATFORM_INSET*2.0), "The rail deck must be as long as the rail picture")
	_check(is_equal_approx(game.turrets.back().global_position.y,float(rail.y)), "A rail turret must stand on the rail deck")
	var rider: Node2D = game.aerial_riflemen.back()
	_check(rider.kind == "sniper" and is_equal_approx(rider.global_position.y,float(rail.y)) and is_equal_approx(rider.floor_y,float(rail.y)), "A rail sniper must stand on the rail deck")
	game.turrets.back().queue_free()
	game.turrets.clear()
	rider.queue_free()
	game.aerial_riflemen.clear()
	game._spawn_platform({"long":true,"riders":[]})
	_check(is_equal_approx(game._rail_rect(game.platforms[1]).size.x,(game.PLATFORM_TEXTURE.get_width()-game.PLATFORM_INSET*2.0)*2.0), "A long rail deck must be exactly two pictures long")
	game.platforms.remove_at(1)
	game.attract_mode = true

	# One ordinary jump from under a rail lands on its deck.
	rail.x = game.player.x-300.0
	_tap("jump")
	for index in range(120):
		rail.x = game.player.x-300.0
		game._process(STEP)
		if game._grounded(): break
	_check(is_equal_approx(game.player.y,float(rail.y)), "A single jump under a rail must land on its deck, y %.1f" % game.player.y)

	# On the rail a jump lands back on it, and a single crouch only crouches.
	for index in range(30):
		rail.x = game.player.x-300.0
		game._process(STEP)
	_tap("jump")
	for index in range(120):
		rail.x = game.player.x-300.0
		game._process(STEP)
		if game._grounded(): break
	_check(is_equal_approx(game.player.y,float(rail.y)), "A jump from the rail must land back on it, y %.1f" % game.player.y)
	for index in range(30):
		rail.x = game.player.x-300.0
		game._process(STEP)
	game.attract_input = {"crouch":true}
	game.attract_taps = {"crouch":true}
	for index in range(24):
		rail.x = game.player.x-300.0
		game._process(STEP)
		game.attract_taps.clear()
	_check(is_equal_approx(game.player.y,float(rail.y)) and game.crouching, "A single crouch on the rail must crouch, not drop (y %.1f)" % game.player.y)
	game.attract_input.clear()
	for index in range(40):
		rail.x = game.player.x-300.0
		game._process(STEP)

	# Double-tap crouch: down to the main track.
	_tap("crouch")
	for index in range(8):
		rail.x = game.player.x-300.0
		game._process(STEP)
	_tap("crouch")
	for index in range(90):
		rail.x = game.player.x-300.0
		game._process(STEP)
	_check(is_equal_approx(game.player.y,GameData.GROUND_Y), "A double-tap crouch must drop to the main track, y %.1f" % game.player.y)

	# No round is stopped by a rail, and a shell does not burst on it.
	rail.x = game.player.x-300.0
	box = game._rail_rect(rail)
	var middle: float = box.get_center().x
	game.shell_bursts.clear()
	game.threats.clear()
	game.threats.append({"pos":Vector2(middle+200.0,box.get_center().y),"velocity":Vector2.ZERO,"unblockable":false,"radius":7.0,"color":Color.RED})
	game.threats.append({"pos":Vector2(middle+260.0,box.position.y+4.0),"velocity":Vector2(0,30),"unblockable":false,"radius":9.0,"color":Color.RED,"gravity":0.0,"blast":46.0,"target_x":middle+260.0,"style":"mortar"})
	game.shots.clear()
	game.shots.append({"pos":Vector2(middle+120.0,box.end.y+30.0),"previous":Vector2(middle+120.0,box.end.y+30.0),"velocity":Vector2(0,-900),"penetration":1,"color":Color.WHITE})
	for index in range(10):
		rail.x = game.player.x-300.0
		game._process(STEP)
	_check(game.threats.size() == 2 and game.shell_bursts.is_empty(), "Hostile rounds and shells must pass through a rail")
	_check(game.shots.size() == 1 and game.shots[0].pos.y < box.position.y, "The player's rounds must pass through a rail")
	game.threats.clear()
	game.shots.clear()

	# The rail passes while the player rides it: down to the main track at its end.
	_tap("jump")
	for index in range(120):
		rail.x = game.player.x-300.0
		game._process(STEP)
		if game._grounded(): break
	_check(is_equal_approx(game.player.y,float(rail.y)), "The player must be able to board again, y %.1f" % game.player.y)
	rail.x = -3000.0
	for index in range(90): game._process(STEP)
	_check(is_equal_approx(game.player.y,GameData.GROUND_Y), "The player must come down when the rail has passed")
	game.attract_input.clear()
	game.attract_taps.clear()
	game.attract_mode = false
	_quiet()
	_check(game.platforms.is_empty() and is_equal_approx(game.floor_y,GameData.GROUND_Y), "Clearing the world must remove rails")

	# The scene filter takes its colour from each mission's background.
	var neutral: Vector3 = game.scene_filter.shadow_tint
	_check(game.scene_filter.layer > 0 and game.scene_filter.layer < 8, "The scene filter must sit above the world and below the HUD")
	_check(game.scene_filter.shadow_tint.z > game.scene_filter.shadow_tint.x, "Level 04 shadows must lean toward its violet-blue storm sky: "+str(neutral))

	# Without a shield a charger is lethal, and retry returns to the same stage.
	game._start_segment(1)
	_quiet()
	game.guard_energy = 0.0
	var charger: Node2D = _trooper("charger")
	_check(charger.sprite.flip_h, "The charger must face the way it runs")
	charger.position.x = game.player.x+40.0
	_step(1.0,func(): return game.state == "dead")
	_check(game.state == "dead", "An unblocked charger must defeat the player")
	game._retry()
	_check(game.state == "playing" and game.segment == 1 and game.selected_level == 3, "Retry must restart the same Level 04 stage")

	# Boss test entry keeps the default background.
	game.return_to_start()
	game.start_game("checkpoint",0,false,true,0,false,"gunship")
	_check(game.boss_mode and game.is_gunship_boss(), "Boss test must be able to start the gunship")
	_check(game.active_backdrop == "" and game.background_layer.visible, "Boss test must use the default background")
	game.return_to_start()
	game.music.stop()
	game.world_audio.stop_all()
	game.weapon_audio.stop_all()
	await create_timer(0.2).timeout
	game.queue_free()
	await process_frame
	if failures.is_empty(): print("LEVEL 04 / SIX TROOPER KINDS / MISSILES / UPPER RAIL / THREAT CURVE / FOUR BOSSES / GUNSHIP GUN / BACKDROPS / ENDLESS MIX: PASS")
	else: printerr("LEVEL 04 SMOKE: %d FAILURE(S)" % failures.size())
	quit(0 if failures.is_empty() else 1)
