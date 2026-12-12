extends Node2D
# DEATHSTALKER: mechanical scorpion siege walker, Level 05 Boss.
# One still PixelLab picture; every motion (walk sway, recoil, death) is code, so
# nothing can be cut at a flipbook cell border. Mechanical-Boss actor interface.
signal damage_requested(origin: Vector2)
signal projectile_requested(origin: Vector2, direction: Vector2, speed: float, color: Color)
signal bomb_requested(origin: Vector2, velocity: Vector2, target_x: float)
signal reinforcement_requested(kind: String, origin: Vector2)
signal sound_requested(cue: String)
signal feedback(origin: Vector2, color: Color, message: String)
const GD := preload("res://game_data.gd")
const RETRO := preload("res://retro_shooter_assets.gd")
const WALK := preload("res://assets/boss_scorpion/scorpion_walk.png")
const WALK_FRAMES := 8
const WALK_FPS := 10.0
# The walk frames are the original picture redrawn at 0.745 size on a padded 256
# canvas. This child transform maps them back onto the original picture's pixel
# space, so every landmark below keeps its original coordinates.
const WALK_ART_SCALE := 247.0/184.0
const WALK_ART_OFFSET := Vector2(-1.5,-9.1)
const DISPLAY_SCALE := 1.5
const HEALTH := 44
const ATTACK_WAIT_MULTIPLIER := {"easy":1.5,"normal":1.0,"hard":0.75}
# Source pixels from the centre of the 256px picture.
const FEET := 101.0 # lowest leg tip below the centre
const CORE_RECT := Rect2(4,-6,28,28) # red reactor: any weapon
const HULL_RECTS := [Rect2(-50,-20,150,60),Rect2(-122,5,97,57),Rect2(2,-95,108,87)] # body, claws, tail: piercer
const CORE_PENETRATION := 1
const HULL_PENETRATION := 3
const CLAW_HIGH := Vector2(-124,33) # upper claw gun muzzle
const CLAW_LOW := Vector2(-81,62) # lower claw gun muzzle
const TAIL := Vector2(4,-76) # tail mortar muzzle
const BELLY := Vector2(20,70)
const HOME_X := 760.0
const STALK_X := 700.0
const ENTRY_X := 1220.0
const WALK_SPEED := 120.0
# Claw volley: a red line shows the lane, then five rounds along it. The high lane
# passes over a crouch; the low lane passes under a jump. The lanes alternate.
const LANE_HIGH := 62.0 # height above the track where the high lane meets the player
const LANE_LOW := 20.0
const AIM_TIME := 0.75
const VOLLEY_ROUNDS := 5
const VOLLEY_INTERVAL := 0.13
const VOLLEY_SPEED := 400.0
# Tail mortar: three marked shells around the player.
const MORTAR_OFFSETS := [-90.0,0.0,90.0]
const MORTAR_GAP := 0.3
const MORTAR_FLIGHT := 1.3
const SHELL_GRAVITY := 450.0 # must match main.gd
const DEPLOY_COUNT := 3
const DEPLOY_GAP := 0.35
const HOVER_WAIT := 1.0
const ATTACK_ORDER := ["volley","mortar","volley","deploy"]
const DEATH_TIME := 1.8
var sprite := Node2D.new() # original picture space; all landmarks use it
var art := AnimatedSprite2D.new()
var fx := Node2D.new()
var state := "inactive"
var elapsed := 0.0
var age := 0.0
var combat_enabled := false
var attack_wait_multiplier := 1.0
var attack_index := 0
var emitted := 0
var high_lane := true
var lane_from := Vector2.ZERO
var lane_direction := Vector2.LEFT
var hurt_left := 0.0
var recoil := 0.0
var flash_left := 0.0
var flash_at := Vector2.ZERO
var bursts: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("walk")
	frames.set_animation_speed("walk",WALK_FPS)
	frames.set_animation_loop("walk",true)
	for index in range(WALK_FRAMES):
		var atlas := AtlasTexture.new()
		atlas.atlas = WALK
		atlas.region = Rect2(index*256,0,256,256)
		frames.add_frame("walk",atlas)
	art.sprite_frames = frames
	art.scale = Vector2.ONE*WALK_ART_SCALE
	art.position = WALK_ART_OFFSET
	sprite.add_child(art)
	art.play("walk")
	sprite.scale = Vector2.ONE*DISPLAY_SCALE
	add_child(sprite)
	fx.z_index = 1
	fx.draw.connect(_draw_fx)
	add_child(fx)
	visible = false
	set_process(false)

func set_difficulty(difficulty: String, growth_wait: float = 1.0) -> void:
	attack_wait_multiplier = float(ATTACK_WAIT_MULTIPLIER.get(difficulty,1.0))*growth_wait

func wait_time(duration: float) -> float:
	return maxf(0.4,duration*attack_wait_multiplier)

func _ground_y() -> float:
	return GD.GROUND_Y-FEET*DISPLAY_SCALE

func reset_for_battle(enabled: bool) -> void:
	combat_enabled = false
	visible = enabled
	state = "entry" if enabled else "inactive"
	elapsed = 0.0
	attack_index = 0
	hurt_left = 0.0
	recoil = 0.0
	flash_left = 0.0
	bursts.clear()
	sprite.modulate = Color.WHITE
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0
	art.play("walk")
	set_process(false)
	if enabled: position = Vector2(ENTRY_X,_ground_y())
	queue_redraw()
	fx.queue_redraw()

func advance_intro(delta: float, _target: Vector2) -> void:
	age += delta
	if state == "entry": position.x = move_toward(position.x,HOME_X,WALK_SPEED*1.6*delta)
	_sway(true)

func finish_intro() -> void:
	position = Vector2(HOME_X,_ground_y())
	combat_enabled = true
	_enter("stalk")

func set_combat_enabled(enabled: bool) -> void:
	combat_enabled = enabled
	if not enabled: queue_redraw()

func _enter(next: String) -> void:
	state = next
	elapsed = 0.0
	emitted = 0
	queue_redraw()

# Six legs: a walking body rocks and bobs a little. Pure code motion.
func _sway(walking: bool) -> void:
	var step: float = age*(9.0 if walking else 3.0)
	sprite.position = Vector2(recoil,-absf(sin(step))*(3.0 if walking else 1.0))
	sprite.rotation = sin(step*0.5)*(0.012 if walking else 0.004)

func _point(source: Vector2) -> Vector2:
	return sprite.to_global(source)

func advance(delta: float, target: Vector2 = Vector2(GD.PLAYER_X,GD.GROUND_Y-46)) -> void:
	if state in ["inactive","dead"]: return
	age += delta
	elapsed += delta
	hurt_left = maxf(0.0,hurt_left-delta)
	recoil = move_toward(recoil,0.0,40.0*delta)
	flash_left = maxf(0.0,flash_left-delta)
	sprite.modulate = Color(1.5,0.8,0.8) if hurt_left > 0 else Color.WHITE
	var walking := false
	if combat_enabled:
		match state:
			"stalk":
				# Paces between two spots before each attack.
				var goal: float = STALK_X if attack_index%2 == 0 else HOME_X
				walking = not is_equal_approx(position.x,goal)
				position.x = move_toward(position.x,goal,WALK_SPEED*delta)
				if elapsed >= wait_time(HOVER_WAIT) and not walking: _next_attack(target)
			"volley_aim":
				if elapsed >= wait_time(AIM_TIME):
					sound_requested.emit("heavy_turret_charge")
					_enter("volley_fire")
			"volley_fire":
				while emitted < VOLLEY_ROUNDS and elapsed >= float(emitted)*VOLLEY_INTERVAL:
					projectile_requested.emit(lane_from,lane_direction,VOLLEY_SPEED,Color("ffb347"))
					if emitted%2 == 0: sound_requested.emit("plasma_fire")
					recoil = 4.0
					flash_left = 0.06
					flash_at = lane_from
					emitted += 1
				if elapsed >= float(VOLLEY_ROUNDS)*VOLLEY_INTERVAL+0.45: _enter("stalk")
			"mortar":
				while emitted < MORTAR_OFFSETS.size() and elapsed >= 0.35+float(emitted)*MORTAR_GAP:
					_fire_mortar(target.x+float(MORTAR_OFFSETS[emitted]))
					emitted += 1
				if elapsed >= 0.35+float(MORTAR_OFFSETS.size())*MORTAR_GAP+0.6: _enter("stalk")
			"deploy":
				while emitted < DEPLOY_COUNT and elapsed >= 0.3+float(emitted)*DEPLOY_GAP:
					reinforcement_requested.emit("crawler",_point(BELLY))
					emitted += 1
				if elapsed >= 0.3+float(DEPLOY_COUNT)*DEPLOY_GAP+0.4: _enter("stalk")
	_sway(walking)
	queue_redraw()
	fx.queue_redraw()

func _next_attack(target: Vector2) -> void:
	var attack: String = ATTACK_ORDER[attack_index%ATTACK_ORDER.size()]
	attack_index += 1
	match attack:
		"volley":
			# Lane locked now and shown for the whole aim window.
			lane_from = _point(CLAW_HIGH if high_lane else CLAW_LOW)
			var lane_point := Vector2(target.x,GD.GROUND_Y-(LANE_HIGH if high_lane else LANE_LOW))
			lane_direction = (lane_point-lane_from).normalized()
			high_lane = not high_lane
			_enter("volley_aim")
		"mortar": _enter("mortar")
		"deploy": _enter("deploy")

func _fire_mortar(target_x: float) -> void:
	var origin: Vector2 = _point(TAIL)
	target_x = clampf(target_x,60.0,520.0)
	var velocity := Vector2((target_x-origin.x)/MORTAR_FLIGHT,(GD.GROUND_Y-origin.y)/MORTAR_FLIGHT-0.5*SHELL_GRAVITY*MORTAR_FLIGHT)
	bomb_requested.emit(origin,velocity,target_x)
	sound_requested.emit("acid_fire")
	flash_left = 0.08
	flash_at = origin

func _draw() -> void:
	if state != "volley_aim" or not combat_enabled: return
	var from: Vector2 = to_local(lane_from)
	var locked: bool = elapsed >= wait_time(AIM_TIME)-0.25
	draw_line(from,from+lane_direction*1100.0,Color(1.0,0.9,0.75,0.95) if locked else Color(1.0,0.2,0.15,0.55),3.0 if locked else 1.5)

func _draw_fx() -> void:
	if flash_left > 0.0:
		var flash: Texture2D = RETRO.muzzle_flash(0)
		var size: Vector2 = flash.get_size()*0.5
		fx.draw_texture_rect(flash,Rect2(fx.to_local(flash_at)-size*0.5,size),false)
	for burst in bursts:
		var frame: int = int(float(burst.t)/0.07)
		if float(burst.t) < 0.0 or frame >= RETRO.EXPLOSION_FRAMES: continue
		var size := Vector2.ONE*float(burst.size)
		fx.draw_texture_rect(RETRO.explosion(frame),Rect2(fx.to_local(burst.pos)-size*0.5,size),false)

func core_position() -> Vector2:
	return _point(CORE_RECT.get_center())

func intro_focus_position() -> Vector2:
	return global_position

func shot_contact(from: Vector2, to: Vector2) -> Dictionary:
	if not combat_enabled or state in ["entry","dead","inactive"]: return {}
	var a: Vector2 = sprite.to_local(from)
	var b: Vector2 = sprite.to_local(to)
	if _segment_rect(a,b,CORE_RECT):
		return {"position":sprite.to_global(Geometry2D.get_closest_point_to_segment(CORE_RECT.get_center(),a,b)),"core":true}
	for rect: Rect2 in HULL_RECTS:
		if _segment_rect(a,b,rect):
			return {"position":sprite.to_global(Geometry2D.get_closest_point_to_segment(rect.get_center(),a,b)),"core":false}
	return {}

func shot_hits(from: Vector2, to: Vector2) -> bool:
	return not shot_contact(from,to).is_empty()

func required_penetration(from: Vector2, to: Vector2) -> int:
	return CORE_PENETRATION if bool(shot_contact(from,to).get("core",false)) else HULL_PENETRATION

func receive_shot_segment(penetration: int, from: Vector2, to: Vector2) -> void:
	var contact: Dictionary = shot_contact(from,to)
	if contact.is_empty(): return
	if penetration < (CORE_PENETRATION if bool(contact.core) else HULL_PENETRATION):
		sound_requested.emit("armor_ricochet")
		feedback.emit(contact.position,Color.WHITE,"RICOCHET // PIERCER OR CORE")
		return
	hurt_left = 0.1
	damage_requested.emit(contact.position)

# The scorpion stays back; its rounds, shells and crawlers do the damage.
func try_melee(_player_rect: Rect2, _guard_rect: Rect2) -> bool:
	return false

func _segment_rect(from: Vector2, to: Vector2, rect: Rect2) -> bool:
	if rect.has_point(from) or rect.has_point(to): return true
	var corners := [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
	for index in range(4):
		if Geometry2D.segment_intersects_segment(from,to,corners[index],corners[(index+1)%4]) != null: return true
	return false

func start_death() -> void:
	combat_enabled = false
	state = "dead"
	elapsed = 0.0
	flash_left = 0.0
	art.stop()
	sprite.modulate = Color.WHITE
	# Chain of explosions over the body, then it sinks and fades.
	bursts.clear()
	for index in range(12):
		var spot := Vector2(rng.randf_range(-110,110),rng.randf_range(-60,70))
		bursts.append({"pos":_point(spot),"t":-float(index)*0.11,"size":rng.randf_range(70,120)})
	queue_redraw()
	set_process(true)

func _process(delta: float) -> void:
	if state != "dead":
		set_process(false)
		return
	elapsed += delta
	for burst in bursts: burst.t = float(burst.t)+delta
	var weight: float = clampf((elapsed-0.6)/(DEATH_TIME-0.6),0.0,1.0)
	sprite.position = Vector2(sin(elapsed*40.0)*2.0*(1.0-weight),weight*30.0)
	sprite.modulate = Color(1.0-0.5*weight,1.0-0.6*weight,1.0-0.6*weight,1.0-weight)
	fx.queue_redraw()
	if elapsed >= DEATH_TIME+0.5:
		visible = false
		set_process(false)
