class_name DuelSfx
extends Node
## Original placeholder sounds, synthesised at runtime (no audio files).
const RATE := 22050
# name: [start Hz, end Hz, seconds, noise amount]
const SOUNDS := {"card": [900.0, 500.0, 0.09, 0.6], "summon": [220.0, 660.0, 0.4, 0.1],
	"big": [70.0, 240.0, 0.9, 0.25], "attack": [700.0, 120.0, 0.22, 0.5], "damage": [160.0, 50.0, 0.35, 0.7]}
var muted := false
## A headless run has no output device. A playback nobody can hear only outlives
## its player and shows up as a leak when the process exits, so it is not
## started at all.
var _silent := false
var _streams: Dictionary = {}
var _player := AudioStreamPlayer.new()

func _ready() -> void:
	_silent = AudioServer.get_driver_name() == "Dummy"
	_player.max_polyphony = 4
	_player.volume_db = -8.0
	add_child(_player)
	for key: String in SOUNDS:
		_streams[key] = _make(SOUNDS[key])

func _make(p: Array) -> AudioStreamWAV:
	var n := int(RATE * float(p[2]))
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var phase := 0.0
	for i in n:
		var k := float(i) / n
		phase += TAU * lerpf(p[0], p[1], k) / RATE
		var v: float = sin(phase) * (1.0 - p[3]) + rng.randf_range(-1.0, 1.0) * p[3]
		data.encode_s16(i * 2, int(v * minf(k * 40.0, 1.0) * pow(1.0 - k, 2.0) * 22000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav

func play(key: String) -> void:
	if muted or _silent or not _streams.has(key):
		return
	_player.stream = _streams[key]
	_player.play()

## Stops anything still sounding and drops the stream. The field's effects layer
## calls this when it leaves the tree: a playing stream outlives its player and
## shows up as a leak at exit.
func stop() -> void:
	_player.stop()
	_player.stream = null
