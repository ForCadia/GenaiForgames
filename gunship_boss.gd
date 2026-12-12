extends Node2D
# RAZORWING: hovering assault gunship Boss (PixelLab flipbooks, nose pointing left).
# Uses the mechanical-Boss actor interface shared with the Gunblade and IRON BASTION.
signal damage_requested(origin: Vector2)
signal projectile_requested(origin: Vector2, direction: Vector2, speed: float, color: Color)
signal bomb_requested(origin: Vector2, velocity: Vector2, target_x: float)
signal reinforcement_requested(kind: String, origin: Vector2)
signal sound_requested(cue: String)
signal feedback(origin: Vector2, color: Color, message: String)
const GD := preload("res://game_data.gd")
const RETRO := preload("res://retro_shooter_assets.gd")
const SHEETS := {
	"hover": [preload("res://assets/boss_gunship/gunship_hover_nogun.png"),8,10.0,true],
	"death": [preload("res://assets/boss_gunship/gunship_death.png"),16,9.0,false],
}
const GUN_TEXTURE := preload("res://assets/boss_gunship/gunship_cannon.png")
const CELL := 256.0
const DISPLAY_SCALE := 1.25
const HEALTH := 40
const ATTACK_WAIT_MULTIPLIER := {"easy":1.5,"normal":1.0,"hard":0.75}
# Hit regions in source pixels measured from the centre of the 256px frame.
const CORE_RECT := Rect2(-42,12,64,54) # red belly reactor
const HULL_RECTS := [Rect2(-98,-68,210,90),Rect2(12,22,75,45)]
const CORE_PENETRATION := 1
const HULL_PENETRATION := 3
# Chin gatling: a turret pod hanging from a gimbal under the nose. It turns on the
# gimbal and rounds leave the muzzle along the barrels. Source pixels.
const GUN_MOUNT := Vector2(-76,22) # gimbal position on the hull, from the frame centre
const GUN_PIVOT := Vector2(99,14) # gimbal inside the 126x102 cannon texture
const GUN_MUZZLE := Vector2(-98,69) # barrel tip from the gimbal, pointing left at rest
const GUN_TURN_SPEED := 2.6
const GUN_MIN_ANGLE := deg_to_rad(-70.0) # barrel down
const GUN_MAX_ANGLE := deg_to_rad(12.0) # barrel up
const GUN_RECOIL := 5.0
const GUN_RECOIL_TIME := 0.08
const GUN_DROP_GRAVITY := 900.0 # the cannon falls away when the gunship dies
const FLASH_TIME := 0.06
const BAY := Vector2(20,48)
const HOME := Vector2(770,270)
const ENTRY_START := Vector2(1190,150)
const ENTRY_SPEED := 360.0
const CRUISE_SPEED := 300.0
# Strafe: the cannon tracks the player behind a visible aim line, holds still for
# the last beat, then fires an evenly spaced stream straight along the barrels.
const STRAFE_AIM_TIME := 0.7
const STRAFE_LOCK_TIME := 0.25 # end of the aim window: no more tracking
const STRAFE_BURSTS := 2
const STRAFE_ROUNDS := 6
const STRAFE_INTERVAL := 0.11
const STRAFE_PAUSE := 0.5
const STRAFE_SPEED := 420.0
# Bomb run: pass over the player dropping marked bombs, then back off.
const BOMB_ALTITUDE := 185.0
const BOMB_RUN_SPEED := 300.0
const BOMB_RUN_END_X := 300.0
const BOMB_RELEASE_X := [610.0,500.0,390.0]
const BOMB_TARGET_X := [300.0,190.0,80.0]
const BOMB_JITTER := 24.0
const BOMB_GRAVITY := 450.0 # must match main.gd
const BOMB_HOLD := 0.35
# Deploy: descend and drop chargers that sprint at the player.
const DEPLOY_POSITION := Vector2(720,400)
const DEPLOY_COUNT := 2
const DEPLOY_INTERVAL := 0.6
const HOVER_WAIT := 1.1
const ATTACK_ORDER := ["strafe","bombs","strafe","deploy"]
const DEATH_FALL_START := 0.7
const DEATH_FALL_GRAVITY := 520.0
const DEATH_REST_Y := 500.0
var sprite := AnimatedSprite2D.new()
var gun := Sprite2D.new()
var flash := Sprite2D.new()
var state := "inactive"
var elapsed := 0.0
var age := 0.0
var combat_enabled := false
var attack_wait_multiplier := 1.0
var attack_index := 0
var emitted := 0
var bursts_done := 0
var hurt_left := 0.0
var fall_speed := 0.0
var recoil_left := 0.0
var flash_left := 0.0
var gun_fall := Vector2.ZERO
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for animation in SHEETS:
		var spec: Array = SHEETS[animation]
		frames.add_animation(animation)
		frames.set_animation_speed(animation,float(spec[2]))
		frames.set_animation_loop(animation,bool(spec[3]))
		for index in range(int(spec[1])):
			var atlas := AtlasTexture.new()
			atlas.atlas = spec[0]
			atlas.region = Rect2((index%8)*CELL,floorf(index/8.0)*CELL,CELL,CELL)
			frames.add_frame(animation,atlas)
	sprite.sprite_frames = frames
	sprite.scale = Vector2.ONE*DISPLAY_SCALE
	add_child(sprite)
	# The cannon hangs from its gimbal under the chin, drawn on top of the hull
	# (user 2026-11-29: top layer; supersedes the earlier behind-the-hull note).
	gun.texture = GUN_TEXTURE
	gun.centered = false
	gun.offset = -GUN_PIVOT
	gun.z_index = 1
	gun.position = GUN_MOUNT
	sprite.add_child(gun)
	flash.position = GUN_MUZZLE+Vector2(-12,0)
	flash.scale = Vector2.ONE*0.6
	flash.visible = false
	gun.add_child(flash)
	sprite.play("hover")
	visible = false
	set_process(false)

func set_difficulty(difficulty: String, growth_wait: float = 1.0) -> void:
	attack_wait_multiplier = float(ATTACK_WAIT_MULTIPLIER.get(difficulty,1.0))*growth_wait

func wait_time(duration: float) -> float:
	return maxf(0.4,duration*attack_wait_multiplier)

func reset_for_battle(enabled: bool) -> void:
	combat_enabled = false
	visible = enabled
	state = "entry" if enabled else "inactive"
	elapsed = 0.0
	attack_index = 0
	hurt_left = 0.0
	fall_speed = 0.0
	recoil_left = 0.0
	flash_left = 0.0
	sprite.modulate = Color.WHITE
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0
	sprite.play("hover")
	gun.visible = true
	gun.rotation = 0.0
	gun_fall = Vector2.ZERO
	flash.visible = false
	set_process(false)
	if enabled: position = ENTRY_START
	_place_gun()
	queue_redraw()

func advance_intro(delta: float, _target: Vector2) -> void:
	age += delta
	if state == "entry":
		position = position.move_toward(HOME,ENTRY_SPEED*delta)
	_bob()
	_place_gun()

func finish_intro() -> void:
	position = HOME
	combat_enabled = true
	_enter("hover")

func set_combat_enabled(enabled: bool) -> void:
	combat_enabled = enabled
	if not enabled:
		flash.visible = false
		queue_redraw()

func _enter(next: String) -> void:
	state = next
	elapsed = 0.0
	emitted = 0
	queue_redraw()

func _bob() -> void:
	sprite.position = Vector2(0,sin(age*2.4)*5.0)

# Keeps the gun on its chin mount and applies the brief kick back along the barrel
# after each round. The hull art is still inside its cells, so nothing here reads
# an animation frame; the hover bob is the timed offset in _bob().
func _place_gun() -> void:
	var kick: float = GUN_RECOIL*clampf(recoil_left/GUN_RECOIL_TIME,0.0,1.0)
	gun.position = GUN_MOUNT+Vector2.RIGHT.rotated(gun.rotation)*kick

func _turn_gun(desired: float, delta: float) -> void:
	gun.rotation = rotate_toward(gun.rotation,clampf(desired,GUN_MIN_ANGLE,GUN_MAX_ANGLE),GUN_TURN_SPEED*delta)

func barrel_direction() -> Vector2:
	return Vector2.LEFT.rotated(gun.global_rotation)

func _next_attack() -> void:
	var attack: String = ATTACK_ORDER[attack_index%ATTACK_ORDER.size()]
	attack_index += 1
	match attack:
		"strafe":
			bursts_done = 0
			_enter("strafe_aim")
		"bombs": _enter("bomb_rise")
		"deploy": _enter("deploy_descend")

func advance(delta: float, target: Vector2 = Vector2(GD.PLAYER_X,GD.GROUND_Y-46)) -> void:
	if state in ["inactive","dead"]: return
	age += delta
	elapsed += delta
	hurt_left = maxf(0.0,hurt_left-delta)
	recoil_left = maxf(0.0,recoil_left-delta)
	flash_left = maxf(0.0,flash_left-delta)
	flash.visible = flash_left > 0.0
	if flash.visible: flash.texture = RETRO.muzzle_flash(0 if flash_left > FLASH_TIME*0.5 else 1)
	sprite.modulate = Color(1.5,0.8,0.8) if hurt_left > 0 else Color.WHITE
	_bob()
	if not combat_enabled:
		_place_gun()
		return
	# Outside a strafe the gun rests pointing forward.
	var gun_goal := 0.0
	match state:
		"hover":
			position = position.move_toward(HOME,CRUISE_SPEED*delta)
			if elapsed >= wait_time(HOVER_WAIT) and position.is_equal_approx(HOME): _next_attack()
		"strafe_aim":
			# Solve for the barrel line, which sits below the gimbal, to pass through the target.
			gun_goal = gun.rotation
			if elapsed < wait_time(STRAFE_AIM_TIME)-STRAFE_LOCK_TIME:
				var to_target: Vector2 = target-gun.global_position
				var drop: float = GUN_MUZZLE.y*sprite.scale.y
				gun_goal = wrapf(to_target.angle()-PI+asin(clampf(drop/maxf(to_target.length(),1.0),-1.0,1.0)),-PI,PI)
			queue_redraw()
			if elapsed >= wait_time(STRAFE_AIM_TIME):
				sound_requested.emit("heavy_turret_charge")
				_enter("strafe_fire")
		"strafe_fire":
			# The barrel stays where the aim window left it; every round follows it.
			gun_goal = gun.rotation
			while emitted < STRAFE_ROUNDS and elapsed >= float(emitted)*STRAFE_INTERVAL:
				projectile_requested.emit(muzzle_position(),barrel_direction(),STRAFE_SPEED,Color("ffb347"))
				if emitted%2 == 0: sound_requested.emit("gatling_fire")
				recoil_left = GUN_RECOIL_TIME
				flash_left = FLASH_TIME
				emitted += 1
			if elapsed >= float(STRAFE_ROUNDS)*STRAFE_INTERVAL+STRAFE_PAUSE:
				bursts_done += 1
				_enter("hover" if bursts_done >= STRAFE_BURSTS else "strafe_aim")
		"bomb_rise":
			var start := Vector2(HOME.x,BOMB_ALTITUDE)
			position = position.move_toward(start,CRUISE_SPEED*delta)
			if position.is_equal_approx(start) and elapsed >= wait_time(0.5): _enter("bomb_run")
		"bomb_run":
			position.x = maxf(BOMB_RUN_END_X,position.x-BOMB_RUN_SPEED*delta)
			while emitted < BOMB_RELEASE_X.size() and position.x <= float(BOMB_RELEASE_X[emitted]):
				_drop_bomb(float(BOMB_TARGET_X[emitted])+rng.randf_range(-BOMB_JITTER,BOMB_JITTER))
				emitted += 1
			if position.x <= BOMB_RUN_END_X: _enter("bomb_hold")
		"bomb_hold":
			if elapsed >= BOMB_HOLD: _enter("hover")
		"deploy_descend":
			position = position.move_toward(DEPLOY_POSITION,CRUISE_SPEED*delta)
			if position.is_equal_approx(DEPLOY_POSITION): _enter("deploy_drop")
		"deploy_drop":
			while emitted < DEPLOY_COUNT and elapsed >= 0.25+float(emitted)*DEPLOY_INTERVAL:
				reinforcement_requested.emit("charger",sprite.to_global(BAY))
				sound_requested.emit("item_pickup")
				emitted += 1
			if elapsed >= 0.25+float(DEPLOY_COUNT)*DEPLOY_INTERVAL: _enter("hover")
	_turn_gun(gun_goal,delta)
	_place_gun()

func _drop_bomb(target_x: float) -> void:
	var origin: Vector2 = sprite.to_global(BAY)
	var fall_time: float = sqrt(maxf(0.1,2.0*(GD.GROUND_Y-origin.y)/BOMB_GRAVITY))
	bomb_requested.emit(origin,Vector2((target_x-origin.x)/fall_time,0.0),target_x)
	sound_requested.emit("iron_missile_fire")

func _draw() -> void:
	if state != "strafe_aim" or not combat_enabled: return
	# Aim line along the barrel: where the next burst will go.
	var from: Vector2 = to_local(muzzle_position())
	var locked: bool = elapsed >= wait_time(STRAFE_AIM_TIME)-STRAFE_LOCK_TIME
	draw_line(from,from+barrel_direction()*900.0,Color(1.0,0.9,0.75,0.95) if locked else Color(1.0,0.2,0.15,0.55),3.0 if locked else 1.5)

func muzzle_position() -> Vector2:
	return gun.to_global(GUN_MUZZLE)

func core_position() -> Vector2:
	return sprite.to_global(CORE_RECT.get_center())

func intro_focus_position() -> Vector2:
	return global_position

func shot_contact(from: Vector2, to: Vector2) -> Dictionary:
	if not combat_enabled or state in ["entry","dead","inactive"]: return {}
	var a: Vector2 = sprite.to_local(from)
	var b: Vector2 = sprite.to_local(to)
	# The belly core is checked first so a round crossing both counts as a core hit.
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
	var required: int = CORE_PENETRATION if bool(contact.core) else HULL_PENETRATION
	if penetration < required:
		sound_requested.emit("armor_ricochet")
		feedback.emit(contact.position,Color.WHITE,"RICOCHET // PIERCER OR BELLY CORE")
		return
	hurt_left = 0.1
	damage_requested.emit(contact.position)

# The gunship never touches the player; its rounds and bombs are world threats.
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
	fall_speed = 0.0
	sprite.modulate = Color.WHITE
	sprite.position = Vector2.ZERO
	# The cannon breaks off its gimbal and drops as its own piece.
	gun_fall = Vector2(-60.0,-120.0)
	flash.visible = false
	sprite.play("death")
	queue_redraw()
	set_process(true)

func _process(delta: float) -> void:
	if state != "dead":
		set_process(false)
		return
	# Burn in place, then sink to the track as a wreck.
	elapsed += delta
	if gun.visible:
		gun_fall.y += GUN_DROP_GRAVITY*delta
		gun.global_position += gun_fall*delta
		gun.rotation -= 2.4*delta
		if gun.global_position.y > GD.GROUND_Y+40.0: gun.visible = false
	if elapsed < DEATH_FALL_START or position.y >= DEATH_REST_Y: return
	fall_speed += DEATH_FALL_GRAVITY*delta
	position.y = minf(DEATH_REST_Y,position.y+fall_speed*delta)
