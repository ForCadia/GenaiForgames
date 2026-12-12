extends AudioStreamPlayer

const MIX := preload("res://audio_mix.gd")
const BLEND_TIME := 1.5 # seconds of crossfade whenever the track changes
const SILENT_DB := -40.0

# Combat music is chosen per stage by main.gd: the original track for stages 1-3,
# the new track for stage 4, alternating per wave in Endless. The Boss has its own
# track and the title menu keeps the original one. Every track loops, and every
# change crossfades: the old track fades out on a second player while the new one
# fades in.
var original_music: AudioStreamOggVorbis = preload("res://assets/music/untitled_loop60.ogg").duplicate()
var new_music: AudioStreamMP3 = preload("res://assets/music/factory_loops.mp3").duplicate()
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
	new_music.loop = true
	boss_music.loop = true
	outgoing.bus = "Music"
	outgoing.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(outgoing)

func play_track(is_boss: bool, use_new := false) -> void:
	if silent: return
	started = true
	var next_track: AudioStream = boss_music if is_boss else (new_music if use_new else original_music)
	var target: float = MIX.gain("chase_mode_loop60.ogg" if is_boss else ("factory_loops.mp3" if use_new else "untitled_loop60.ogg"))
	# No restart when the same track carries on (checkpoints, next stage).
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
