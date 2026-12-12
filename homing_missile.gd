extends Node2D
# Rocket fired by the RPG trooper: straight to the left, slightly tilted toward the player. It is an actor, not a bullet:
# it can be shot down, shield-bashed or cleared by a grenade, and it bursts on
# the player. Uses the same actor interface as the troopers in main.gd.
signal killed(actor: Node2D)
signal sound_requested(cue: String)
const GD := preload("res://game_data.gd")
const RETRO := preload("res://retro_shooter_assets.gd")
const SPEED := 300.0
const MAX_TILT := deg_to_rad(14.0) # the most it leans toward the player
const LIFETIME := 5.0
# Top attack: it climbs clear of the scrolling shooter, then turns down at the player.
const LAUNCH_DIRECTION := Vector2(-0.25,-0.97)
const BOOST_TIME := 0.0
const SPRITE_SIZE := Vector2(60,18) # nose at the origin, flame trailing
const BURST_FRAME_TIME := 0.07
const SCORE := 25
var kind := "missile"
var state := "fly"
var contact_left := 0.0
var age := 0.0
var burst_time := 0.0
var velocity := LAUNCH_DIRECTION.normalized()*SPEED
var launch_scroll := 0.0 # the launcher's track speed at launch, carried by the missile

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

# Fired straight ahead to the left, tilted a little toward the player; it does not steer.
func aim_at(target: Vector2) -> void:
	var tilt: float = clampf(angle_difference(PI,(target-global_position).angle()),-MAX_TILT,MAX_TILT)
	velocity = Vector2.from_angle(PI+tilt)*SPEED

func advance(delta: float, scroll: float, player_center: Vector2) -> void:
	age += delta
	queue_redraw()
	if state == "dead":
		burst_time += delta
		position.x -= scroll*delta
		return
	# The missile leaves a launcher that moves left with the track and keeps that
	# speed for its whole flight, so it never slows down; its own flight is straight.
	var carried: float = launch_scroll
	position += (velocity+Vector2(-carried,0.0))*delta
	# Out of fuel or into the track: it bursts harmlessly.
	if age >= LIFETIME or global_position.y >= GD.GROUND_Y-4.0: on_contact()

func _draw() -> void:
	if state == "dead":
		var frame: int = int(burst_time/BURST_FRAME_TIME)
		if frame < RETRO.EXPLOSION_FRAMES:
			draw_texture_rect(RETRO.explosion(frame),Rect2(Vector2(-32,-32),Vector2(64,64)),false)
		return
	draw_set_transform(Vector2.ZERO,velocity.angle()-PI)
	draw_texture_rect(RETRO.missile(),Rect2(Vector2(0,-SPRITE_SIZE.y*0.5),SPRITE_SIZE),false)
	draw_set_transform(Vector2.ZERO)

func body_rect() -> Rect2:
	return Rect2(global_position-Vector2(16,12),Vector2(32,24))

func shot_hits(from: Vector2, to: Vector2) -> bool:
	if state == "dead": return false
	var rect := body_rect()
	if rect.has_point(from) or rect.has_point(to): return true
	var corners := [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
	for index in range(4):
		if Geometry2D.segment_intersects_segment(from,to,corners[index],corners[(index+1)%4]) != null: return true
	return false

func take_damage(_penetration: int) -> void:
	force_kill()

# Shot down or shield-bashed by the player.
func force_kill() -> void:
	if state == "dead": return
	_burst()
	killed.emit(self)

# Hit the player, the track or ran out of fuel: no reward.
func on_contact() -> void:
	if state != "dead": _burst()

func _burst() -> void:
	state = "dead"
	burst_time = 0.0
	sound_requested.emit("enemy_explode")

func is_finished() -> bool:
	if state == "dead": return burst_time >= BURST_FRAME_TIME*RETRO.EXPLOSION_FRAMES
	return global_position.x < -120.0 or global_position.y < -200.0
