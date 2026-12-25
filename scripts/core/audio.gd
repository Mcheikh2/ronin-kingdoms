extends Node
## Sound (autoload "Sfx"): the looping tune on the Music bus and a small pool of players for effects on the
## SFX bus. Everything is synthesised by KSynth on a worker thread at start-up, so the first frame is not
## held up; effects asked for before they exist are skipped.

var music_ready := false
var _music: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []
var _streams := {}
var _next := 0
var _task := -1
var _wanted_music := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	for k in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	if DisplayServer.get_name() != "headless":
		_task = WorkerThreadPool.add_task(_synthesise, false, "ronin-kingdoms audio")


func _synthesise() -> void:
	var fx := {}
	for name in KSynth.EFFECTS:
		fx[name] = KSynth.to_stream(KSynth.effect(name), false)
	var tune := KSynth.to_stream(KSynth.music(), true)
	_done.call_deferred(fx, tune)


func _done(fx: Dictionary, tune: AudioStreamWAV) -> void:
	_streams = fx
	_music.stream = tune
	music_ready = true
	if _wanted_music:
		_music.play()


func start_music() -> void:
	_wanted_music = true
	if music_ready and not _music.playing:
		_music.play()


func stop_music() -> void:
	_wanted_music = false
	_music.stop()


func play(name: String, pitch: float = 1.0) -> void:
	if not _streams.has(name):
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[name]
	p.pitch_scale = pitch
	p.play()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
