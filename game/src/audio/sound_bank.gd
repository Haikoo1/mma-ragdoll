## Sons gerados em codigo (nada baixado): golpes, gongo, queda e publico.
class_name SoundBank
extends Node

const RATE := 22050

var streams := {}

var _voices: Array = []
var _next := 0
var _crowd: AudioStreamPlayer
var _excite := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 7
	streams["punch"] = _make(0.16, func(t): return _noise() * exp(-t * 45.0) * 0.6 + sin(TAU * 130.0 * t * (1.0 - t * 2.0)) * exp(-t * 28.0))
	streams["kick"] = _make(0.24, func(t): return _noise() * exp(-t * 28.0) * 0.5 + sin(TAU * 82.0 * t) * exp(-t * 16.0))
	streams["block"] = _make(0.1, func(t): return _noise() * exp(-t * 70.0) * 0.8)
	streams["fall"] = _make(0.45, func(t): return sin(TAU * 55.0 * t) * exp(-t * 9.0) + _noise() * exp(-t * 16.0) * 0.4)
	streams["bell"] = _make(1.4, func(t): return (sin(TAU * 880.0 * t) * 0.6 + sin(TAU * 1318.0 * t) * 0.3 + sin(TAU * 2217.0 * t) * 0.15) * exp(-t * 2.6))
	streams["cheer"] = _make(2.2, func(t): return _noise_soft() * minf(t * 4.0, 1.0) * exp(-t * 1.1) * 1.6)
	streams["crowd"] = _make(3.0, func(t): return _noise_soft() * (0.75 + 0.25 * sin(TAU * t / 1.5)), true)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	_crowd = AudioStreamPlayer.new()
	_crowd.stream = streams["crowd"]
	_crowd.volume_db = -24.0
	add_child(_crowd)
	_crowd.play()

var _soft := 0.0

func _noise() -> float:
	return _rng.randf_range(-1.0, 1.0)

## Ruido com os agudos cortados: murmurio de gente.
func _noise_soft() -> float:
	_soft = lerpf(_soft, _noise(), 0.12)
	return _soft * 1.7

func _make(seconds: float, wave: Callable, loop := false) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(wave.call(float(i) / RATE), -1.0, 1.0) * 26000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = n
	return s

func play(name: String, db := 0.0, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % _voices.size()
	p.stream = streams[name]
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()

## Golpe: mais forte, mais alto e mais grave; o publico reage ao dano.
func hit(name: String, damage: float) -> void:
	play(name, linear_to_db(clampf(0.35 + damage / 50.0, 0.35, 1.2)), _rng.randf_range(0.9, 1.1) - clampf(damage / 300.0, 0.0, 0.15))
	_excite = minf(_excite + damage / 60.0, 1.0)

func _process(dt: float) -> void:
	_excite = maxf(_excite - dt * 0.4, 0.0)
	if _crowd:
		_crowd.volume_db = -24.0 + _excite * 12.0
