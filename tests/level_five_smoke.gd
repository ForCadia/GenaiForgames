extends SceneTree
# Level 05 Toxic Refinery: walker, bomber, toxic backdrop, DEATHSTALKER scorpion Boss.
# Run: godot --headless --audio-driver Dummy --path . --script res://tests/level_five_smoke.gd -- --lab-test
const CAMPAIGNS := preload("res://campaign_data.gd")
const BUDGET := preload("res://threat_budget.gd")
const STEP := 1.0/60.0
var failures: Array[String] = []
var game: Node

func _initialize() -> void:
	call_deferred("run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("FAIL: ", message)

func _step(seconds: float, until: Callable = Callable()) -> bool:
	for index in range(int(seconds/STEP)):
		game.lab_panel.blocked = false
		game.lab_panel.release_pending = false
		if Input.is_action_pressed("guard"):
			game.guard_energy = game.guard_capacity()
			game.guard_lock = 0.0
		game._process(STEP)
		if until.is_valid() and until.call(): return true
	return not until.is_valid()

func _pressure(data: Dictionary) -> float:
	var total := 0
	for event in data.events:
		total += BUDGET.event_cost(event)
		for rider in event.get("riders",[]): total += int(BUDGET.COSTS.get(rider,25))
	return total/float(data.duration)

func run() -> void:
	assert("--lab-test" in OS.get_cmdline_user_args())
	var stages: Array = CAMPAIGNS.segments(CAMPAIGNS.TOXIC_LEVEL)
	_check(stages.size() == 4, "Level 05 must have four stages")
	var pressure: Array = []
	for data in stages: pressure.append(_pressure(data))
	_check(pressure[0] < pressure[1] and pressure[1] < pressure[2] and pressure[2] <= pressure[3]+2.0, "Level 05 threat points must rise: "+str(pressure))
	_check(stages[3].get("boss_kind","") == "scorpion", "Level 05 must end with the scorpion")

	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.enter_guest_session()
	game.progression.unlocked_stage = 3
	game.start_level(4)
	_check(game.state == "start", "Level 05 must stay locked until Level 04 is cleared")
	game.progression.unlocked_stage = 4
	game.start_level(4)
	_check(game.state == "playing" and game.selected_level == 4, "Level 05 must start once Level 04 is cleared")
	_check(game.active_backdrop == "toxic" and game.backdrop_layers.size() == 3, "Level 05 must use the toxic backdrop")
	_check(game.scene_filter.shadow_tint.y > game.scene_filter.shadow_tint.x, "The Level 05 grade must lean green: "+str(game.scene_filter.shadow_tint))
	game._clear_world()
	game.next_event = game.current_segment().events.size()
	Input.action_press("guard")

	# Walker: armoured all round, level burst at chest height a crouch passes under.
	game._spawn_enemy("walker",0.0,false)
	var walker: Node2D = game.aerial_riflemen.back()
	walker.position.x = 950.0
	var body: Vector2 = walker.body_rect().get_center()
	_check(walker.required_penetration(body+Vector2(300,0),body) == 3 and walker.required_penetration(body+Vector2(-300,0),body) == 3, "A walker must need piercer from any side")
	walker.shot_hits(body+Vector2(-300,0),body)
	walker.take_damage(1)
	_check(walker.health == 3, "Rifle rounds must ricochet off a walker")
	game.threats.clear()
	_step(2.0,func(): return not game.threats.is_empty())
	_check(not game.threats.is_empty(), "A walker must fire")
	if not game.threats.is_empty():
		var round: Dictionary = game.threats[0]
		var height: float = GameData.GROUND_Y-float(round.pos.y)
		_check(is_zero_approx(round.velocity.y) and round.velocity.x < 0.0, "Walker rounds must fly level")
		_check(is_equal_approx(round.velocity.length(),520.0), "Walker rounds must fly at light-turret speed")
		_check(height > float(GameData.PLAYER.crouching_height)+6.0 and height < 92.0, "Walker rounds must pass over a crouch and hit a standing player (height %.1f)" % height)
	walker.shot_hits(body+Vector2(-300,0),body)
	walker.take_damage(3)
	walker.take_damage(3)
	_check(walker.state == "dead", "Two piercer rounds must destroy a walker")
	_step(1.6)
	_check(not game.aerial_riflemen.has(walker), "A destroyed walker must clear once its explosion ends")

	# Bomber: flies, drops a marked bomb where the player stands.
	game._clear_world()
	game.next_event = game.current_segment().events.size()
	game._spawn_enemy("bomber",0.0,false)
	var bomber: Node2D = game.aerial_riflemen.back()
	_check(bomber.global_position.y < GameData.GROUND_Y-300.0, "A bomber must fly")
	_step(4.0,func(): return game.threats.any(func(t): return t.has("blast")))
	var bombs: Array = game.threats.filter(func(t): return t.has("blast"))
	_check(not bombs.is_empty(), "A bomber must drop a marked bomb")
	if not bombs.is_empty():
		_check(float(bombs[0].target_x) <= game._player_center().x+31.0 and float(bombs[0].target_x) >= game._player_center().x-121.0, "The bomb must come down at the player")
		_check(bombs[0].velocity.x < 0.0, "A dropped bomb must keep the bomber's forward speed")
	game._clear_world()

	# A blast on the track leaves with it, and stays put once the player is down.
	game._shell_burst({"pos":Vector2(800,600),"blast":46.0,"style":"mortar"})
	var blast: Dictionary = game.shell_bursts.back()
	var blast_x: float = blast.pos.x
	var travelled: float = game.distance
	_step(0.5)
	_check(game.state == "playing" and game.distance > travelled+50.0, "The track must be moving for the blast check")
	_check(absf((blast_x-float(blast.pos.x))-(game.distance-travelled)) < 0.5, "A blast must move exactly with the track")
	var resting_x: float = blast.pos.x
	game.state = "dead"
	game._update_fx(0.1)
	_check(is_equal_approx(float(blast.pos.x),resting_x), "A blast must stay put while the track stands still")
	game.state = "playing"

	# The upgrade texts must show the regeneration the player really gets.
	var rate: float = game.BALANCE.GUARD_REGEN_MULTIPLIER*game.REGEN_BOOST
	var tree: Dictionary = preload("res://build_data.gd").NODES
	for pair in [[tree.regen_one.text,tree.regen_one.effects.regen*rate],[tree.regen_two.text,tree.regen_two.effects.regen*rate],[tree.fast_regen.text,50.0*rate],
			[preload("res://endless_talents.gd").POOL.recovery.text,preload("res://endless_talents.gd").POOL.recovery.effects.regen*rate]]:
		_check(("%.1f" % pair[1]) in str(pair[0]), "Upgrade text '%s' must show %.1f per second" % pair)

	# Full run of the level with a held shield, then the scorpion.
	game.return_to_start()
	game.start_level(4)
	for stage in range(4):
		_check(_step(160.0,func(): return game.boss_mode or game.segment > stage), "Stage %d must finish" % (stage+1))
		_check(game.state != "dead", "A held shield must survive stage %d" % (stage+1))
	_check(game.boss_mode and game.is_scorpion_boss(), "Level 05 must end with the scorpion")
	_check(_step(8.0,func(): return game.state == "playing"), "Scorpion intro must hand over to combat")
	var boss: Node2D = game.scorpion_actor
	_check(int(game.boss.hp) == boss.HEALTH, "Scorpion must use its own health")
	_check(absf(boss.global_position.y+boss.FEET*boss.DISPLAY_SCALE-GameData.GROUND_Y) < 1.0, "Scorpion feet must stand on the track")
	var saw_round := false
	var saw_shell := false
	var saw_crawler := false
	for index in range(int(20.0/STEP)):
		game.lab_panel.blocked = false
		game.guard_energy = game.guard_capacity()
		game.guard_lock = 0.0
		game._process(STEP)
		for threat in game.threats:
			if threat.has("blast"): saw_shell = true
			elif str(threat.get("style","")) == "plasma": saw_round = true
		for actor in game.aerial_riflemen:
			if is_instance_valid(actor) and actor.get_meta("iron_support",false): saw_crawler = true
	_check(game.state == "playing", "A held shield must survive the scorpion loop")
	_check(saw_round and saw_shell and saw_crawler, "Scorpion must use claw volleys, tail mortar and crawlers (%s %s %s)" % [saw_round,saw_shell,saw_crawler])
	var core: Vector2 = boss.core_position()
	var hp: int = int(game.boss.hp)
	var shell_point: Vector2 = boss.sprite.to_global(Vector2(-20,10))
	boss.receive_shot_segment(1,shell_point+Vector2(-200,0),shell_point)
	_check(int(game.boss.hp) == hp, "Rifle must ricochet off the scorpion shell")
	boss.receive_shot_segment(1,core+Vector2(-10,-200),core)
	_check(int(game.boss.hp) == hp-1, "Rifle must damage the scorpion core")
	game.boss.hp = 1
	game._boss_damage()
	_check(game.state == "victory" and boss.state == "dead", "Killing the scorpion must clear Level 05")
	_check(game.record_key() == "level_5_best_score", "Level 05 keeps its own record")
	Input.action_release("guard")
	game.return_to_start()
	game.start_game("checkpoint",0,false,true,0,false,"scorpion")
	_check(game.boss_mode and game.is_scorpion_boss(), "Boss test must start the scorpion")
	game.return_to_start()
	game.music.stop()
	game.world_audio.stop_all()
	game.weapon_audio.stop_all()
	await create_timer(0.2).timeout
	game.queue_free()
	await process_frame
	if failures.is_empty(): print("LEVEL 05 / WALKER / BOMBER / TOXIC / DEATHSTALKER: PASS")
	else: printerr("LEVEL 05 SMOKE: %d FAILURE(S)" % failures.size())
	quit(0 if failures.is_empty() else 1)
