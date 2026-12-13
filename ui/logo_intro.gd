extends Control
# Creed Workshop logo, played once at every launch before the title. Any key, click,
# tap or gamepad button skips it. The whole 16:9 picture is shown on black.
const GAME := preload("res://main.tscn") # loaded behind the boot screen, so the end cuts straight to the title
const VIDEO := "res://assets/video/creed_intro.ogv"
const WEB_VIDEO := "res://assets/video/creed_intro_web.ogv" # 720p30: browsers decode on one thread
const LONGEST := 12.0 # leave anyway if the player never reports the end
const FADE_OUT := 0.15
var video := VideoStreamPlayer.new()
var prompt := Label.new()
var state := "wait" # wait, prompt, play, leave

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The saved volume, mute, language and fullscreen choices apply from the first frame.
	add_child(preload("res://game_settings.gd").new())
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var frame := AspectRatioContainer.new()
	frame.ratio = 16.0/9.0
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	video.expand = true
	video.bus = "Music"
	video.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # the project default is nearest, for pixel art
	frame.add_child(video)
	prompt.text = "CLICK TO START"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size",24)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt.hide()
	add_child(prompt)
	var path := WEB_VIDEO if OS.has_feature("web") else VIDEO
	if ResourceLoader.exists(path): video.stream = load(path)
	if video.stream == null:
		push_warning("Logo intro is missing: "+path)
		_leave.call_deferred()
		return
	video.finished.connect(_leave)
	if OS.has_feature("web") and not await _sound_allowed():
		# Browsers stay silent until the first click, so wait for it instead of playing mute.
		state = "prompt"
		prompt.show()
		return
	_play()

# Asks the browser whether this page may already make sound (itch's own start button counts).
func _sound_allowed() -> bool:
	JavaScriptBridge.eval("window.__logoProbe = new (window.AudioContext || window.webkitAudioContext)();",true)
	# The context needs a moment to start, and the first frames after loading are long.
	var started := Time.get_ticks_msec()
	var running := false
	while not running and Time.get_ticks_msec()-started < 1000:
		await get_tree().create_timer(0.05).timeout
		running = str(JavaScriptBridge.eval("window.__logoProbe.state",true)) == "running"
	JavaScriptBridge.eval("window.__logoProbe.close(); delete window.__logoProbe;",true)
	return running

func _play() -> void:
	state = "play"
	prompt.hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	video.play()
	get_tree().create_timer(LONGEST).timeout.connect(_leave)

func _input(event: InputEvent) -> void:
	var press: bool = event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton
	if not press or (event is InputEventKey and event.keycode == KEY_F10): return # F10 stays the mute key
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo(): return
	if state == "prompt": _play()
	elif state == "play": _leave()

func _leave() -> void:
	if state == "leave": return
	state = "leave"
	var fade := create_tween()
	fade.tween_property(video,"modulate:a",0.0,FADE_OUT)
	fade.parallel().tween_property(video,"volume_db",-40.0,FADE_OUT)
	await fade.finished
	# Let go of the skip key first, so it cannot also press a title button.
	var waited := 0.0
	while Input.is_anything_pressed() and waited < 0.6:
		await get_tree().process_frame
		waited += get_process_delta_time()
	video.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_packed(GAME)
