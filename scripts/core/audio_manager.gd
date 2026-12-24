class_name AudioManager
extends Node

## Lightweight zero-download procedural audio synthesizer for Godot 4.8 (Desktop/Web/Mobile).
## Generates gentle engine hum, drift hiss, police siren, impact thud, and pickup chime.
## Gracefully stays silent when muted ([N]) or running without an audio output device.

var muted: bool = false
var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _sample_rate: float = 22050.0
var _engine_phase: float = 0.0
var _siren_phase: float = 0.0
var _siren_lfo: float = 0.0
var _impact_env: float = 0.0
var _chime_env: float = 0.0
var _chime_freq: float = 523.25
var _chime_phase: float = 0.0
var _noise_seed: int = 1337


func _ready() -> void:
	GameManager.audio = self
	# Disable safely if running under dummy audio driver
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = _sample_rate
	stream.buffer_length = 0.08
	_player = AudioStreamPlayer.new()
	_player.stream = stream
	_player.volume_db = -10.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_N:
		muted = not muted
		GameManager.notification_posted.emit("Audio Muted" if muted else "Audio On")


func play_impact(strength: float = 0.6) -> void:
	_impact_env = maxf(_impact_env, clampf(strength, 0.2, 1.0))


func play_pickup() -> void:
	_chime_env = 0.85
	_chime_freq = 660.0


func _process(_delta: float) -> void:
	if not _playback:
		return
	var avail := _playback.get_frames_available()
	if avail <= 0:
		return

	var driving: bool = GameManager.active_car != null and is_instance_valid(GameManager.active_car)
	var spd: float = float(GameManager.active_car.speed_kmh) if driving else 0.0
	var drifting: bool = driving and bool(GameManager.active_car.is_drifting)
	var siren_on := GameManager.wanted_stars > 0

	var eng_freq := 52.0 + clampf(spd, 0.0, 120.0) * 1.45
	var eng_inc := eng_freq / _sample_rate
	var lfo_inc := 1.4 / _sample_rate

	for i in avail:
		if muted:
			_playback.push_frame(Vector2.ZERO)
			continue
		var s := 0.0

		# Soft engine rumble while driving
		if driving:
			_engine_phase = fmod(_engine_phase + eng_inc, 1.0)
			var saw := sin(_engine_phase * TAU) * 0.6 + sin(_engine_phase * TAU * 2.0) * 0.25 + sin(_engine_phase * TAU * 3.0) * 0.1
			s += saw * (0.06 + clampf(spd / 120.0, 0.0, 1.0) * 0.08)

		# Tire drift screech hiss
		if drifting:
			_noise_seed = (_noise_seed * 1103515245 + 12345) & 0x7fffffff
			var n := (float(_noise_seed) / 1073741824.0) - 1.0
			s += n * 0.07

		# Subtle police siren wail when wanted stars >= 1
		if siren_on:
			_siren_lfo = fmod(_siren_lfo + lfo_inc, 1.0)
			var sf := 620.0 + sin(_siren_lfo * TAU) * 210.0
			_siren_phase = fmod(_siren_phase + sf / _sample_rate, 1.0)
			s += sin(_siren_phase * TAU) * 0.045

		# Impact thud
		if _impact_env > 0.005:
			_noise_seed = (_noise_seed * 1103515245 + 12345) & 0x7fffffff
			var rn := (float(_noise_seed) / 1073741824.0) - 1.0
			s += (rn * 0.5 + sin(_engine_phase * TAU) * 0.5) * _impact_env * 0.35
			_impact_env *= 0.996

		# Pickup/mission chime
		if _chime_env > 0.005:
			_chime_phase = fmod(_chime_phase + _chime_freq / _sample_rate, 1.0)
			_chime_freq = lerpf(_chime_freq, 990.0, 0.0005)
			s += sin(_chime_phase * TAU) * _chime_env * 0.18
			_chime_env *= 0.9992

		s = clampf(s, -0.8, 0.8)
		_playback.push_frame(Vector2(s, s))
