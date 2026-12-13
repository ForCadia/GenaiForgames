extends AudioStreamPlayer

const MIX := preload("res://audio_mix.gd")
const BLEND_TIME := 1.5 # seconds of crossfade whenever the track changes
const SILENT_DB := -40.0

# The original track loops without a break through the title menu, every stage and
# every Endless wave. Only a Boss has its own track. Both loop, and the change
# between them crossfades: the old track fades out on a second player while the new
# one fades in.
var original_music: AudioStreamOggVorbis = preload("res://assets/music/untitled_loop60.ogg").duplicate()
var boss_music: AudioStreamOggVorbis = preload("res://assets/music/chase_mode_loop60.ogg").duplicate()
var menu_music: AudioStreamOggVorbis = original_music
var silent := false
var started := false
var outgoing := AudioStreamPlayer.new()
var blend: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = "Music"
	volume_db = MIX.gain("untitled_loop60.ogg")
	original_music.loop = true
	boss_music.loop = true
	outgoing.bus = "Music"
	outgoing.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(outgoing)

func play_track(is_boss: bool) -> void:
	if silent: return
	started = true
	var next_track: AudioStream = boss_music if is_boss else original_music
	var target: float = MIX.gain("chase_mode_loop60.ogg" if is_boss else "untitled_loop60.ogg")
	# No restart when the same track carries on (menu, checkpoints, next stage or wave).
	if stream == next_track and playing: return
	if blend and blend.is_valid(): blend.kill()
	if playing and stream != null:
		# Hand the current track to the second player and fade it out.
		outgoing.stream = stream
		outgoing.volume_db = volume_db
		outgoing.play(get_playback_position())
		stream = next_track
		volume_db = SILENT_DB
		play()
		blend = create_tween().set_parallel(true)
		blend.tween_property(self,"volume_db",target,BLEND_TIME).set_trans(Tween.TRANS_SINE)
		blend.tween_property(outgoing,"volume_db",SILENT_DB,BLEND_TIME).set_trans(Tween.TRANS_SINE)
		blend.chain().tween_callback(outgoing.stop)
	else:
		stream = next_track
		volume_db = target
		play()

func return_to_menu() -> void:
	# Desktop plays immediately; browsers resume their audio context on user input.
	play_track(false)
