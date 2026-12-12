extends CanvasLayer
# Level 01 coach. The first time each idea appears on screen the game pauses, the
# screen darkens except for a lit box around the thing to deal with, and the keys
# to press are shown as large keycaps. Pressing any of those keys (or Enter) resumes.
# Steps run once per new Level 01 run; tutorials can be turned off in Settings.
const STYLE := preload("res://ui/menu_style.gd")
const GD := preload("res://game_data.gd")
const STEPS := [
	{"id":"move","text":"MOVE WITH A / D · JUMP WITH SPACE","keys":["A","D","SPACE"]},
	{"id":"shoot","text":"AIM WITH THE MOUSE · LEFT CLICK TO FIRE · R RELOADS","keys":["LMB","R"]},
	{"id":"spikes","text":"JUMP OVER THE SPIKES","keys":["SPACE"]},
	{"id":"gate","text":"HOLD S TO SLIDE UNDER THE LASER","keys":["S"]},
	{"id":"guard","text":"HOLD RIGHT CLICK TO BLOCK ROUNDS WITH THE SHIELD","keys":["RMB"]},
	{"id":"armor","text":"ARMOR: PRESS 2 FOR THE PIERCER · 1 FOR THE RIFLE","keys":["2","1"]},
	{"id":"grenade","text":"F THROWS A GRENADE: CLEARS THE SCREEN","keys":["F"]},
	{"id":"rail","text":"JUMP ONTO THE UPPER RAIL · DOUBLE-TAP S TO DROP","keys":["SPACE","S"]},
]
const KEY_CODES := {"A":KEY_A,"D":KEY_D,"S":KEY_S,"R":KEY_R,"F":KEY_F,"1":KEY_1,"2":KEY_2,"SPACE":KEY_SPACE}
const MIN_SHOW := 0.45 # ignore presses this soon after pausing, so held keys do not skip it

var game: Node
var done: Dictionary = {}
var active: Dictionary = {}
var focus := Rect2()
var shown_for := 0.0
var run_time := 0.0
var overlay: Control
var caption: Label
var keys_row: HBoxContainer

func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_top = -170
	box.offset_bottom = -40
	box.offset_left = -360
	box.offset_right = 360
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation",12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(box)
	keys_row = HBoxContainer.new()
	keys_row.alignment = BoxContainer.ALIGNMENT_CENTER
	keys_row.add_theme_constant_override("separation",14)
	box.add_child(keys_row)
	caption = Label.new()
	caption.theme_type_variation = "AmberLabel"
	caption.add_theme_font_size_override("font_size",22)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(caption)
	hide()

func reset() -> void:
	done.clear()
	run_time = 0.0
	if not active.is_empty(): _resume()

func _enabled() -> bool:
	return is_instance_valid(game) and not game.attract_mode and game.state == "playing" and game.selected_level == 0 \
		and not game.endless_mode and not game.boss_test_mode and not game.developer_mode and not game.boss_mode \
		and not game.ui_paused and bool(game.settings.options.tutorials)

func _process(delta: float) -> void:
	if not active.is_empty():
		shown_for += delta
		overlay.queue_redraw()
		return
	if not _enabled() or get_tree().paused:
		_hold_fire(false)
		return
	_hold_fire(done.size() < STEPS.size())
	run_time += delta
	var target := _find_target()
	if target.is_empty(): return
	_pause_on(target.step,target.rect)

# The first step whose subject is on screen, with the box to light up.
func _find_target() -> Dictionary:
	var view: float = GD.VIEW_SIZE.x
	if not done.has("move") and run_time > 0.6:
		return {"step":"move","rect":_around(game._player_center(),Vector2(120,150))}
	if not done.has("shoot"):
		for turret in game.turrets:
			if is_instance_valid(turret) and turret.global_position.x < view-140.0:
				return {"step":"shoot","rect":_around(turret.global_position+Vector2(0,-30),Vector2(130,120))}
	if not done.has("spikes"):
		for spikes in game.ground_spikes:
			if is_instance_valid(spikes) and spikes.global_position.x < view-200.0:
				return {"step":"spikes","rect":_around(spikes.global_position+Vector2(0,-20),Vector2(150,80))}
	if not done.has("gate"):
		for gate in game.laser_gates:
			if is_instance_valid(gate) and gate.global_position.x < view-140.0:
				return {"step":"gate","rect":_around(gate.global_position,Vector2(200,200))}
	if not done.has("guard") and done.has("shoot") and run_time > 3.0:
		return {"step":"guard","rect":_around(game._player_center(),Vector2(200,170))}
	if not done.has("armor"):
		for turret in game.turrets:
			if is_instance_valid(turret) and turret.turret_kind == TurretBase.TurretKind.HEAVY and turret.global_position.x < view-140.0:
				return {"step":"armor","rect":_around(turret.global_position+Vector2(0,-40),Vector2(170,150))}
	if not done.has("grenade") and int(game.grenade_count) > 0:
		return {"step":"grenade","rect":_around(game._player_center(),Vector2(130,150))}
	if not done.has("rail"):
		for platform in game.platforms:
			if float(platform.x) < view-300.0:
				return {"step":"rail","rect":Rect2(float(platform.x)-12.0,float(platform.y)-30.0,float(platform.w)+24.0,110.0)}
	return {}

# Enemies do not shoot while the tutorial is still teaching.
func _hold_fire(value: bool) -> void:
	for turret in game.turrets:
		if is_instance_valid(turret): turret.hold_fire = value

func _around(center: Vector2, size: Vector2) -> Rect2:
	return Rect2(center-size*0.5,size)

func _pause_on(step_id: String, world_rect: Rect2) -> void:
	for step in STEPS:
		if step.id == step_id: active = step
	done[step_id] = true
	var canvas: Transform2D = game.get_viewport().get_canvas_transform()
	focus = Rect2(canvas*world_rect.position,canvas.basis_xform(world_rect.size)).abs()
	shown_for = 0.0
	caption.text = tr(str(active.text))
	for child in keys_row.get_children(): child.queue_free()
	for key in active.keys: _keycap(str(key))
	get_tree().paused = true
	if game.has_method("stop_weapon_audio"): game.stop_weapon_audio()
	show()
	overlay.queue_redraw()

func _keycap(key: String) -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1,0.11,0.13,0.95)
	style.border_color = STYLE.AMBER
	style.set_border_width_all(3)
	style.border_width_bottom = 7
	style.set_corner_radius_all(6)
	for side in [SIDE_LEFT,SIDE_RIGHT]: style.set_content_margin(side,16)
	for side in [SIDE_TOP,SIDE_BOTTOM]: style.set_content_margin(side,6)
	panel.add_theme_stylebox_override("panel",style)
	var label := Label.new()
	label.text = {"LMB":tr("LEFT CLICK"),"RMB":tr("RIGHT CLICK")}.get(key,key)
	label.add_theme_font_size_override("font_size",30)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	keys_row.add_child(panel)

func _draw_overlay() -> void:
	if active.is_empty(): return
	var screen: Vector2 = overlay.get_viewport_rect().size
	var shade := Color(0,0,0,0.72)
	var box := focus.grow(6.0).intersection(Rect2(Vector2.ZERO,screen))
	overlay.draw_rect(Rect2(0,0,screen.x,box.position.y),shade)
	overlay.draw_rect(Rect2(0,box.end.y,screen.x,screen.y-box.end.y),shade)
	overlay.draw_rect(Rect2(0,box.position.y,box.position.x,box.size.y),shade)
	overlay.draw_rect(Rect2(box.end.x,box.position.y,screen.x-box.end.x,box.size.y),shade)
	var pulse: float = 0.6+0.4*sin(shown_for*6.0)
	overlay.draw_rect(box,Color(STYLE.AMBER,pulse),false,3.0)

func _input(event: InputEvent) -> void:
	if active.is_empty() or shown_for < MIN_SHOW or not event.is_pressed() or event.is_echo(): return
	var matched := false
	if event is InputEventKey:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code in [KEY_ENTER,KEY_KP_ENTER,KEY_W,KEY_UP] and "SPACE" in active.keys: matched = true
		if code in [KEY_ENTER,KEY_KP_ENTER]: matched = true
		for key in active.keys:
			if KEY_CODES.get(key,-1) == code: matched = true
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and "LMB" in active.keys: matched = true
		if event.button_index == MOUSE_BUTTON_RIGHT and "RMB" in active.keys: matched = true
	elif event is InputEventJoypadButton:
		matched = true
	if matched:
		get_viewport().set_input_as_handled()
		_resume()

func _resume() -> void:
	active = {}
	hide()
	if is_instance_valid(game) and not game.ui_paused: get_tree().paused = false
