extends Node2D
# Ground infantry. Every kind shares the aerial rifleman's actor interface, so
# main.gd resolves shots, shield, grenade and cleanup the same way for all of them.
#   charger  sprints at the player
#   mortar   kneels on the scrolling track and lobs marked shells
#   shield   walks behind a riot shield that stops anything short of piercer
#   sniper   shows a level line along its own track, then fires one fast round along it, like a turret
#   rocket   launches slow homing missiles that can be shot down
#   crawler  small mine robot that runs in packs and bursts on contact
signal killed(actor: Node2D)
signal shell_requested(origin: Vector2, velocity: Vector2, target_x: float)
signal shot_requested(origin: Vector2, direction: Vector2)
signal missile_requested(origin: Vector2, scroll: float)
signal round_requested(origin: Vector2, direction: Vector2, speed: float)
signal sound_requested(cue: String)
signal feedback(origin: Vector2, color: Color, message: String)
const GD := preload("res://game_data.gd")
const RETRO := preload("res://retro_shooter_assets.gd")
const EXPLOSION := preload("res://explosion_fx.gd")
const ART := "res://assets/enemies/pixellab/"
const PAINT_SHADER := preload("res://assets/vfx/armor_paint.gdshader")
# animation: [sheet, frame count, fps, loop, cell size, draw offset]. The last two are
# optional: a flipbook drawn on a larger cell (so nothing is cut at its border) gives
# its cell size and the offset that keeps the feet on the same point.
# "rect" is the hurtbox from the feet point.
const STATS := {
	"charger": {"health":2,"score":150,"cell":128.0,"foot":114.0,"flip":true,"rect":Rect2(-24,-88,48,88),
		"anims":{"move":[preload(ART+"charger_run.png"),8,14.0,true],"strike":[preload(ART+"charger_strike.png"),6,14.0,false],"die":[preload(ART+"charger_death.png"),8,12.0,false]}},
	"mortar": {"health":3,"score":180,"cell":192.0,"foot":147.0,"flip":false,"rect":Rect2(-34,-78,72,78),
		"anims":{"move":[preload(ART+"mortar_idle.png"),4,6.0,true],"fire":[preload(ART+"mortar_fire.png"),8,12.0,false],"die":[preload(ART+"mortar_death.png"),8,12.0,false]}},
	"shield": {"health":3,"score":220,"cell":128.0,"foot":117.0,"flip":false,"rect":Rect2(-45,-103,86,103),"front_armor":3,
		"anims":{"move":[preload(ART+"shield_walk.png"),8,8.0,true],"die":[preload(ART+"shield_death.png"),8,12.0,false,192.0,Vector2(0,-32)]}},
	"sniper": {"health":2,"score":200,"cell":128.0,"foot":109.0,"flip":false,"rect":Rect2(-8,-84,58,84),"muzzle":Vector2(-62,-63),
		"anims":{"move":[preload(ART+"sniper_idle.png"),4,5.0,true],"die":[preload(ART+"sniper_death.png"),7,12.0,false,192.0,Vector2(0,-32)]}},
	"rocket": {"health":3,"score":200,"cell":192.0,"foot":148.0,"flip":false,"rect":Rect2(-30,-82,72,82),"muzzle":Vector2(-58,-63),
		"anims":{"move":[preload(ART+"rocket_idle.png"),4,5.0,true],"die":[preload(ART+"rocket_death.png"),8,12.0,false]}},
	# Level 05. Walker: armoured all round (piercer), fires level three-round bursts at
	# chest height after a warning line: crouch under them. Bomber: flies over and
	# drops marked bombs where the player stands. Both blow apart in code when killed.
	"walker": {"health":3,"score":260,"cell":192.0,"foot":163.0,"flip":false,"rect":Rect2(-45,-100,95,100),"armor":3,"muzzle":Vector2(-50,-63),"wreck":true,
		"anims":{"move":[preload(ART+"walker_walk.png"),8,8.0,true]}},
	"bomber": {"health":2,"score":200,"cell":192.0,"foot":96.0,"flip":false,"rect":Rect2(-56,-30,112,58),"flying":true,"wreck":true,
		"anims":{"move":[preload(ART+"bomber_fly.png"),8,12.0,true]}},
	"crawler": {"health":1,"score":60,"cell":128.0,"foot":104.0,"flip":false,"scale":0.7,"rect":Rect2(-30,-56,60,56),"burst":true,
		"anims":{"move":[preload(ART+"crawler_run.png"),8,16.0,true]}},
}
const CHARGER_SPEED := 110.0 # added to the track scroll
const SHIELD_SPEED := 40.0
const CRAWLER_SPEED := 200.0
const STRIKE_RANGE := 130.0
const STRIKE_TIME := 6.0/14.0 # strike flipbook length
const DROP_GRAVITY := 1500.0
const MORTAR_MUZZLE := Vector2(-37,-67) # from the feet point
const SHELL_GRAVITY := 450.0 # must match main.gd SHELL_GRAVITY
const SHELL_FLIGHT := 1.6 # longest flight
const SHELL_THROW := 110.0 # forward throw on top of the track speed
const FIRE_TIME := 8.0/12.0 # mortar fire flipbook length
const FIRE_RELEASE := 4.0/12.0 # the muzzle-flash frame
const FIRST_SHELL_DELAY := 0.25
const NEXT_SHELL_DELAY := 0.35
const MIN_FIRE_GAP := 220.0 # ranged kinds stop firing once this close to the player
# Sniper: a level warning line along its track, a brighter final beat, then the round.
const SNIPER_AIM_TIME := 0.9
const SNIPER_LOCK_TIME := 0.35
const SNIPER_FIRST_DELAY := 0.3
# Rocket trooper
const ROCKET_FIRST_DELAY := 0.35
const ROCKET_NEXT_DELAY := 1.3
const ROCKET_SHOTS := 2
const FLASH_TIME := 0.08
const WALKER_SPEED := 25.0
const WALKER_AIM := 0.6
const WALKER_ROUNDS := 2
const WALKER_INTERVAL := 0.35
const WALKER_PAUSE := 3.0
const WALKER_ROUND_SPEED := 520.0 # same as the light turret
const BOMBER_SPEED := 70.0 # ahead of the track scroll: it flies forward through the world
const BOMBER_GAP := 0.7
const BOMB_GRAVITY := 450.0 # must match main.gd SHELL_GRAVITY
const BURST_FRAME_TIME := 0.07
var kind := "charger"
var sprite := AnimatedSprite2D.new()
var state := "advance"
var health := 2
var age := 0.0
var contact_left := 0.0
var hurt_left := 0.0
var fall_speed := 0.0
var fire_left := FIRST_SHELL_DELAY
var shots_left := 2
var shell_released := false
var state_time := 0.0
var flash_left := 0.0
var burst_time := 0.0
var last_shot_from := Vector2.INF
var floor_y := GD.GROUND_Y # the main track, or an upper rail when placed on one

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not STATS.has(kind): kind = "charger"
	var data: Dictionary = STATS[kind]
	health = int(data.health)
	match kind:
		"walker":
			fire_left = 0.4
			shots_left = 99
		"bomber":
			fire_left = 0.0
			shots_left = 2
		"sniper":
			fire_left = SNIPER_FIRST_DELAY
			shots_left = 1
		"rocket":
			fire_left = ROCKET_FIRST_DELAY
			shots_left = ROCKET_SHOTS
	var cell: float = float(data.cell)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for animation in data.anims:
		var spec: Array = data.anims[animation]
		frames.add_animation(animation)
		frames.set_animation_speed(animation,float(spec[2]))
		frames.set_animation_loop(animation,bool(spec[3]))
		var frame_cell: float = float(spec[4]) if spec.size() > 4 else cell
		for column in range(int(spec[1])):
			var atlas := AtlasTexture.new()
			atlas.atlas = spec[0]
			atlas.region = Rect2(column*frame_cell,0,frame_cell,frame_cell)
			frames.add_frame(animation,atlas)
	sprite.sprite_frames = frames
	# The node origin is the feet point on the track.
	var art_scale: float = float(data.get("scale",1.0))
	sprite.scale = Vector2.ONE*art_scale
	sprite.position = Vector2(0,(cell*0.5-float(data.foot))*art_scale)
	# Art that faces right is turned to face the player.
	sprite.flip_h = bool(data.flip)
	if data.has("paint"):
		# Own colour scheme: the pale armour plates are repainted, glows stay.
		var paint := ShaderMaterial.new()
		paint.shader = PAINT_SHADER
		paint.set_shader_parameter("paint",Vector3(data.paint.r,data.paint.g,data.paint.b))
		sprite.material = paint
	add_child(sprite)
	_play("move")

func _play(animation: String) -> void:
	var spec: Array = STATS[kind].anims[animation]
	sprite.offset = spec[5] if spec.size() > 5 else Vector2.ZERO
	sprite.play(animation)

func advance(delta: float, scroll: float, player_center: Vector2) -> void:
	age += delta
	contact_left = maxf(0.0,contact_left-delta)
	hurt_left = maxf(0.0,hurt_left-delta)
	flash_left = maxf(0.0,flash_left-delta)
	sprite.modulate = Color(1.5,0.7,0.7) if hurt_left > 0 else Color.WHITE
	queue_redraw()
	if state == "dead":
		# The body stays on the track and leaves with it.
		burst_time += delta
		_fall(delta)
		position.x -= scroll*delta
		return
	if bool(STATS[kind].get("flying",false)):
		state_time += delta
		_advance_bomber(delta,scroll,player_center)
		return
	if position.y < floor_y:
		# Dropped from a carrier: land first, then act.
		_fall(delta)
		position.x -= 40.0*delta
		return
	state_time += delta
	match kind:
		"charger": _advance_charger(delta,scroll,player_center)
		"mortar": _advance_mortar(delta,scroll,player_center)
		"sniper": _advance_sniper(delta,scroll,player_center)
		"rocket": _advance_rocket(delta,scroll,player_center)
		"shield": position.x -= (scroll+SHIELD_SPEED)*delta
		"walker": _advance_walker(delta,scroll,player_center)
		"crawler": position.x -= (scroll+CRAWLER_SPEED)*delta

func _advance_charger(delta: float, scroll: float, player_center: Vector2) -> void:
	position.x -= (scroll+CHARGER_SPEED)*delta
	var gap: float = global_position.x-player_center.x
	if state == "advance" and gap < STRIKE_RANGE and gap > -20.0:
		state = "strike"
		state_time = 0.0
		_play("strike")
	elif state == "strike" and state_time >= STRIKE_TIME:
		state = "advance"
		_play("move")

func _in_firing_zone(player_center: Vector2) -> bool:
	return global_position.x < GD.VIEW_SIZE.x-30.0 and global_position.x > player_center.x+MIN_FIRE_GAP

func _advance_mortar(delta: float, scroll: float, player_center: Vector2) -> void:
	position.x -= scroll*delta
	fire_left -= delta
	if state == "advance":
		if fire_left <= 0 and shots_left > 0 and _in_firing_zone(player_center):
			state = "fire"
			state_time = 0.0
			shell_released = false
			_play("fire")
	elif state == "fire":
		# Timers, not flipbook progress, drive the shot so pauses cannot desync it.
		if not shell_released and state_time >= FIRE_RELEASE:
			shell_released = true
			shots_left -= 1
			_launch_shell(player_center,scroll)
		if state_time >= FIRE_TIME:
			state = "advance"
			fire_left = NEXT_SHELL_DELAY
			_play("move")

func _advance_sniper(delta: float, scroll: float, player_center: Vector2) -> void:
	position.x -= scroll*delta
	fire_left -= delta
	match state:
		"advance":
			if fire_left <= 0 and shots_left > 0 and _in_firing_zone(player_center):
				state = "aim"
				state_time = 0.0
		"aim":
			if state_time >= SNIPER_AIM_TIME:
				state = "lock"
				state_time = 0.0
				sound_requested.emit("sniper_lock")
		"lock":
			# Straight ahead at rifle height: crouch under it, jump it, block it or change track.
			if state_time >= SNIPER_LOCK_TIME:
				shots_left -= 1
				flash_left = FLASH_TIME
				shot_requested.emit(muzzle_position(),Vector2.LEFT)
				sound_requested.emit("sniper_fire")
				state = "advance"

func _advance_rocket(delta: float, scroll: float, player_center: Vector2) -> void:
	position.x -= scroll*delta
	fire_left -= delta
	if fire_left <= 0 and shots_left > 0 and _in_firing_zone(player_center):
		shots_left -= 1
		fire_left = ROCKET_NEXT_DELAY
		flash_left = FLASH_TIME
		missile_requested.emit(muzzle_position(),scroll)
		sound_requested.emit("rocket_fire")

func _advance_walker(delta: float, scroll: float, player_center: Vector2) -> void:
	position.x -= (scroll+WALKER_SPEED)*delta
	fire_left -= delta
	match state:
		"advance":
			if fire_left <= 0 and _in_firing_zone(player_center):
				state = "aim"
				state_time = 0.0
		"aim":
			if state_time >= WALKER_AIM:
				state = "fire"
				state_time = 0.0
				shots_left = WALKER_ROUNDS
		"fire":
			while shots_left > 0 and state_time >= float(WALKER_ROUNDS-shots_left)*WALKER_INTERVAL:
				round_requested.emit(muzzle_position(),Vector2.LEFT,WALKER_ROUND_SPEED)
				sound_requested.emit("walker_fire")
				flash_left = FLASH_TIME
				shots_left -= 1
			if shots_left <= 0:
				state = "advance"
				fire_left = WALKER_PAUSE

func _advance_bomber(delta: float, scroll: float, player_center: Vector2) -> void:
	position.x -= (scroll+BOMBER_SPEED)*delta
	position.y = floor_y+sin(age*3.0)*6.0
	fire_left -= delta
	# A released bomb keeps the bomber's forward speed, so it leaves nose-first and
	# tips down as it falls. Release when that arc comes down on the player.
	var speed: float = scroll+BOMBER_SPEED
	var origin: Vector2 = global_position+Vector2(0,30)
	var fall: float = sqrt(2.0*maxf(GD.GROUND_Y-origin.y,10.0)/BOMB_GRAVITY)
	var landing: float = origin.x-speed*fall
	if fire_left <= 0 and shots_left > 0 and global_position.x < GD.VIEW_SIZE.x-40.0 and landing <= player_center.x+30.0 and landing >= player_center.x-120.0:
		shots_left -= 1
		fire_left = BOMBER_GAP
		shell_requested.emit(origin,Vector2(-speed,0.0),landing)

func _fall(delta: float) -> void:
	if position.y >= floor_y: return
	fall_speed += DROP_GRAVITY*delta
	position.y = minf(floor_y,position.y+fall_speed*delta)
	if position.y >= floor_y: fall_speed = 0.0

func _launch_shell(player_center: Vector2, scroll: float = 230.0) -> void:
	var origin: Vector2 = global_position+MORTAR_MUZZLE
	# The shell lands where the player stood when it left the tube; the marker shows it.
	var target_x: float = clampf(player_center.x,90.0,330.0)
	# The screen moves with the player. The tube moves left with the track, so the
	# shell starts with that speed and is thrown forward on top of it: in the world it
	# always flies toward the player, never back. Flight time follows from that.
	var screen_speed: float = scroll+SHELL_THROW
	var flight: float = clampf((origin.x-target_x)/screen_speed,0.5,SHELL_FLIGHT)
	var velocity := Vector2((target_x-origin.x)/flight,(GD.GROUND_Y-origin.y)/flight-0.5*SHELL_GRAVITY*flight)
	shell_requested.emit(origin,velocity,target_x)
	sound_requested.emit("mortar_fire")

func muzzle_position() -> Vector2:
	return global_position+Vector2(STATS[kind].get("muzzle",Vector2.ZERO))

func _draw() -> void:
	if state == "dead":
		if bool(STATS[kind].get("burst",false)) or bool(STATS[kind].get("wreck",false)):
			var style: String = death_fx()
			if style != "":
				EXPLOSION.draw(self,style,Vector2(0,-28),burst_time)
			else:
				var frame: int = int(burst_time/BURST_FRAME_TIME)
				if frame < RETRO.EXPLOSION_FRAMES:
					draw_texture_rect(RETRO.explosion(frame),Rect2(Vector2(-36,-64),Vector2(72,72)),false)
		return
	if kind == "walker" and state == "aim":
		var from_walker: Vector2 = to_local(muzzle_position())
		draw_line(from_walker,from_walker+Vector2.LEFT*1200.0,Color(1.0,0.2,0.15,0.55),1.5)
	if kind == "sniper" and state in ["aim","lock"]:
		# Level line along the track: thin red first, bright and wide just before the shot.
		var from: Vector2 = to_local(muzzle_position())
		var locked: bool = state == "lock"
		draw_line(from,from+Vector2.LEFT*1200.0,Color(1.0,0.9,0.75,0.95) if locked else Color(1.0,0.2,0.15,0.55),3.0 if locked else 1.5)
	if flash_left > 0.0 and STATS[kind].has("muzzle"):
		var flash: Texture2D = RETRO.muzzle_flash(0 if flash_left > FLASH_TIME*0.5 else 1)
		var size: Vector2 = flash.get_size()*0.5
		draw_texture_rect(flash,Rect2(to_local(muzzle_position())+Vector2(-8,0)-size*0.5,size),false)

func body_rect() -> Rect2:
	var rect: Rect2 = STATS[kind].rect
	return Rect2(global_position+rect.position,rect.size)

func shot_hits(from: Vector2, to: Vector2) -> bool:
	if state == "dead": return false
	var rect := body_rect()
	var hit: bool = rect.has_point(from) or rect.has_point(to)
	if not hit:
		var corners := [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
		for index in range(4):
			if Geometry2D.segment_intersects_segment(from,to,corners[index],corners[(index+1)%4]) != null:
				hit = true
				break
	# take_damage follows immediately for the same round and needs its direction.
	if hit: last_shot_from = from
	return hit

# The riot shield faces the player: it stops rounds that arrive from his side.
func _shielded_from(from: Vector2) -> bool:
	return STATS[kind].has("front_armor") and from.is_finite() and from.x < global_position.x

func required_penetration(from: Vector2, _to: Vector2) -> int:
	if STATS[kind].has("armor"): return int(STATS[kind].armor)
	return int(STATS[kind].front_armor) if _shielded_from(from) else 0

func take_damage(penetration: int) -> void:
	if state == "dead": return
	if penetration < required_penetration(last_shot_from,Vector2.ZERO):
		var rect := body_rect()
		sound_requested.emit("shield_clang" if kind == "shield" else "armor_ricochet")
		feedback.emit(Vector2(rect.position.x,clampf(last_shot_from.y,rect.position.y,rect.end.y)),Color.WHITE,"RICOCHET // USE PIERCER")
		return
	health -= 2 if penetration >= 3 else 1
	hurt_left = 0.15
	if health <= 0: force_kill()

func force_kill() -> void:
	if state == "dead": return
	_die()
	if bool(STATS[kind].get("burst",false)) or bool(STATS[kind].get("wreck",false)): sound_requested.emit(death_cue())
	killed.emit(self)

# Touching the player sets a burster off; it gives no reward that way.
func on_contact() -> void:
	if state != "dead" and bool(STATS[kind].get("burst",false)):
		_die()
		sound_requested.emit(death_cue())

# Each machine bursts with its own flipbook; others keep the retro sheet blast.
func death_fx() -> String:
	match kind:
		"crawler": return "crawler"
		"walker", "bomber": return "machine"
	return ""

# Each machine bursts with its own sound.
func death_cue() -> String:
	match kind:
		"crawler": return "crawler_pop"
		"walker", "bomber": return "machine_explode"
	return "enemy_explode"

func _die() -> void:
	state = "dead"
	burst_time = 0.0
	if bool(STATS[kind].get("burst",false)) or bool(STATS[kind].get("wreck",false)):
		sprite.visible = false
		return
	# Absolute canvas depth: track(-10) < corpse(-9) < live world actors.
	z_as_relative = false
	z_index = -9
	_play("die")

func is_finished() -> bool:
	if state == "dead" and (bool(STATS[kind].get("burst",false)) or bool(STATS[kind].get("wreck",false))):
		if death_fx() != "": return burst_time >= EXPLOSION.duration(death_fx())
		return burst_time >= BURST_FRAME_TIME*RETRO.EXPLOSION_FRAMES
	return global_position.x < -140.0 or age > 24.0
