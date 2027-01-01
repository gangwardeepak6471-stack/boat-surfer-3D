extends Node
## Autoload singleton: AudioManager
## Procedural AudioStreamWAV synthesizer + pooled SFX players + dynamic RPM pitch shifting.
## Automatically loads Vorbis .ogg overrides from res://assets/audio/ if supplied by an audio designer.

const SAMPLE_RATE: int = 22050
const SFX_POOL_SIZE: int = 8

var _music_player: AudioStreamPlayer
var _engine_player: AudioStreamPlayer
var _water_player: AudioStreamPlayer
var _rain_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0

var _streams: Dictionary = {}
var _target_engine_pitch: float = 0.85
var _target_engine_vol_db: float = -18.0
var _target_water_vol_db: float = -22.0
var _target_rain_vol_db: float = -60.0
var _bird_timer: float = 4.5
var _initialized: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_players()
	_synthesize_core_streams()
	_apply_volumes()
	_initialized = true
	if _music_player.stream != null:
		_music_player.play()
	if _water_player.stream != null:
		_water_player.play()
	if _engine_player.stream != null:
		_engine_player.play()

func _setup_players() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	add_child(_music_player)

	_engine_player = AudioStreamPlayer.new()
	_engine_player.name = "EnginePlayer"
	add_child(_engine_player)

	_water_player = AudioStreamPlayer.new()
	_water_player.name = "WaterPlayer"
	add_child(_water_player)

	_rain_player = AudioStreamPlayer.new()
	_rain_player.name = "RainPlayer"
	add_child(_rain_player)

	for i: int in range(SFX_POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_sfx_pool.append(p)

func _load_optional_override(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		var s: Resource = ResourceLoader.load(path)
		if s is AudioStream:
			return s as AudioStream
	return null

func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.mix_rate = SAMPLE_RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = false
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var v: int = clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

func _synthesize_core_streams() -> void:
	# 1) Engine hum loop (harmonic motorboat rumble)
	var eng_override: AudioStream = _load_optional_override("res://assets/audio/engine_loop.ogg")
	if eng_override != null:
		_engine_player.stream = eng_override
	else:
		var n: int = SAMPLE_RATE
		var buf: PackedFloat32Array = PackedFloat32Array()
		buf.resize(n)
		for i: int in range(n):
			var t: float = float(i) / float(SAMPLE_RATE)
			var f: float = 55.0
			var s: float = sin(TAU * f * t) * 0.42 + sin(TAU * f * 2.0 * t) * 0.25 + sin(TAU * f * 3.0 * t) * 0.14
			var sputter: float = 0.8 + 0.2 * sin(TAU * 11.0 * t)
			buf[i] = clampf(s * sputter * 0.72, -1.0, 1.0)
		_engine_player.stream = _make_wav(buf, true)

	# 2) Water rush loop (filtered noise bed)
	var wat_override: AudioStream = _load_optional_override("res://assets/audio/water_loop.ogg")
	if wat_override != null:
		_water_player.stream = wat_override
	else:
		var n: int = SAMPLE_RATE * 2
		var buf: PackedFloat32Array = PackedFloat32Array()
		buf.resize(n)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 4242
		var lp: float = 0.0
		for i: int in range(n):
			var white: float = rng.randf_range(-1.0, 1.0)
			lp = lp * 0.88 + white * 0.12
			var swell: float = 0.78 + 0.22 * sin(TAU * 0.5 * float(i) / float(SAMPLE_RATE))
			buf[i] = clampf(lp * 1.45 * swell, -1.0, 1.0)
		_water_player.stream = _make_wav(buf, true)

	# 3) Rain bed loop
	var rain_n: int = SAMPLE_RATE * 2
	var rain_buf: PackedFloat32Array = PackedFloat32Array()
	rain_buf.resize(rain_n)
	var rng_r: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_r.seed = 777
	var hp_prev: float = 0.0
	for i: int in range(rain_n):
		var w: float = rng_r.randf_range(-0.6, 0.6)
		var hp: float = w - hp_prev * 0.45
		hp_prev = w
		rain_buf[i] = clampf(hp * 0.65, -1.0, 1.0)
	_rain_player.stream = _make_wav(rain_buf, true)

	# 4) Energetic tropical rhythm music loop (4s seamless bar)
	var mus_override: AudioStream = _load_optional_override("res://assets/audio/music_adventure.ogg")
	if mus_override != null:
		_music_player.stream = mus_override
	else:
		var bpm: float = 124.0
		var beat_s: float = 60.0 / bpm
		var loop_len: float = beat_s * 8.0
		var m_n: int = int(SAMPLE_RATE * loop_len)
		var m_buf: PackedFloat32Array = PackedFloat32Array()
		m_buf.resize(m_n)
		var bass_notes: PackedFloat32Array = PackedFloat32Array([110.0, 110.0, 130.81, 146.83, 110.0, 98.0, 130.81, 164.81])
		var rng_m: RandomNumberGenerator = RandomNumberGenerator.new()
		rng_m.seed = 9001
		for i: int in range(m_n):
			var t: float = float(i) / float(SAMPLE_RATE)
			var beat_f: float = t / beat_s
			var beat_idx: int = int(beat_f) % bass_notes.size()
			var beat_phase: float = fmod(beat_f, 1.0)
			# Kick / jungle tom
			var kick_env: float = exp(-beat_phase * 14.0)
			var kick_freq: float = lerpf(135.0, 48.0, clampf(beat_phase * 4.0, 0.0, 1.0))
			var kick: float = sin(TAU * kick_freq * beat_phase * beat_s) * kick_env * 0.36
			# Syncopated bass groove
			var b_freq: float = bass_notes[beat_idx]
			var b_env: float = exp(-beat_phase * 4.5)
			var bass: float = (sin(TAU * b_freq * t) + 0.35 * sin(TAU * b_freq * 2.0 * t)) * b_env * 0.22
			# Marimba-like tropical pluck on offbeats
			var sub_phase: float = fmod(beat_f * 2.0, 1.0)
			var pluck_env: float = exp(-sub_phase * 11.0) * (1.0 if int(beat_f * 2.0) % 2 == 1 else 0.35)
			var pluck: float = sin(TAU * (b_freq * 4.0) * t) * pluck_env * 0.14
			# Shaker
			var shaker_env: float = exp(-sub_phase * 22.0)
			var shaker: float = rng_m.randf_range(-1.0, 1.0) * shaker_env * 0.055
			m_buf[i] = clampf(kick + bass + pluck + shaker, -1.0, 1.0)
		_music_player.stream = _make_wav(m_buf, true)

	# 5) One-shot SFX library
	_streams["coin"] = _gen_tone_sweep(880.0, 1320.0, 0.11, 0.42, false)
	_streams["relic"] = _gen_tone_sweep(523.25, 1046.5, 0.28, 0.50, false)
	_streams["ui"] = _gen_tone_sweep(620.0, 480.0, 0.055, 0.28, false)
	_streams["nitro"] = _gen_noise_burst(0.45, 0.38, 0.90)
	_streams["splash"] = _gen_noise_burst(0.32, 0.50, 0.78)
	_streams["crash"] = _gen_noise_burst(0.36, 0.65, 0.55)
	_streams["thunder"] = _gen_noise_burst(1.1, 0.62, 0.96)
	_streams["powerup"] = _gen_tone_sweep(440.0, 987.77, 0.22, 0.42, false)
	_streams["bird"] = _gen_tone_sweep(1950.0, 2750.0, 0.16, 0.14, true)

func _gen_tone_sweep(f0: float, f1: float, dur: float, amp: float, chirp: bool) -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(maxi(n, 1))
		var freq: float = lerpf(f0, f1, u)
		if chirp:
			freq += sin(u * PI * 4.0) * 320.0
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = sin(u * PI) if chirp else exp(-u * 4.8)
		buf[i] = clampf(sin(phase) * env * amp, -1.0, 1.0)
	return _make_wav(buf, false)

func _gen_noise_burst(dur: float, amp: float, smooth: float) -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(dur * 10000.0)
	var prev: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(maxi(n, 1))
		var w: float = rng.randf_range(-1.0, 1.0)
		prev = prev * smooth + w * (1.0 - smooth)
		var env: float = (1.0 - u) * (1.0 - u)
		buf[i] = clampf(prev * env * amp * 2.2, -1.0, 1.0)
	return _make_wav(buf, false)

func _apply_volumes() -> void:
	var master: float = clampf(float(SaveManager.get_setting("master_volume", 0.85)), 0.0, 1.0)
	var music: float = clampf(float(SaveManager.get_setting("music_volume", 0.65)), 0.0, 1.0)
	var sfx: float = clampf(float(SaveManager.get_setting("sfx_volume", 0.85)), 0.0, 1.0)
	_music_player.volume_db = linear_to_db(maxf(0.0001, master * music * 0.42))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, master)))
	_target_water_vol_db = linear_to_db(maxf(0.0001, sfx * 0.35))

func refresh_volumes() -> void:
	_apply_volumes()

func update_boat_audio(speed_ratio: float, throttle: float, nitro: bool, rain_amount: float) -> void:
	if not _initialized:
		return
	var sfx: float = clampf(float(SaveManager.get_setting("sfx_volume", 0.85)), 0.0, 1.0)
	var active: bool = (GameState.phase == GameConstants.RunPhase.PLAYING)
	var boost_pitch: float = 0.42 if nitro else 0.0
	_target_engine_pitch = clampf(0.78 + speed_ratio * 0.95 + throttle * 0.28 + boost_pitch, 0.72, 2.35)
	_target_engine_vol_db = linear_to_db(maxf(0.0001, sfx * (0.28 + throttle * 0.22 if active else 0.06)))
	_target_water_vol_db = linear_to_db(maxf(0.0001, sfx * (0.16 + speed_ratio * 0.34 if active else 0.14)))
	_target_rain_vol_db = linear_to_db(maxf(0.0001, sfx * rain_amount * 0.35))

func _process(delta: float) -> void:
	if not _initialized:
		return
	var lerp_t: float = clampf(delta * 8.0, 0.0, 1.0)
	_engine_player.pitch_scale = lerpf(_engine_player.pitch_scale, _target_engine_pitch, lerp_t)
	_engine_player.volume_db = lerpf(_engine_player.volume_db, _target_engine_vol_db, lerp_t)
	_water_player.volume_db = lerpf(_water_player.volume_db, _target_water_vol_db, lerp_t)
	if _target_rain_vol_db > -50.0:
		if not _rain_player.playing:
			_rain_player.play()
		_rain_player.volume_db = lerpf(_rain_player.volume_db, _target_rain_vol_db, lerp_t)
	elif _rain_player.playing:
		_rain_player.stop()

	# Ambient rainforest birds when not in heavy storm
	if GameState.current_weather != GameConstants.TimeOfDay.RAINFOREST_STORM:
		_bird_timer -= delta
		if _bird_timer <= 0.0:
			_bird_timer = 5.5 + fmod(float(Time.get_ticks_msec()) * 0.001, 6.0)
			play_sfx("bird", -10.0, 0.9 + fmod(float(Time.get_ticks_msec()) * 0.003, 0.35))

func play_sfx(key: String, vol_offset_db: float = 0.0, pitch: float = 1.0) -> void:
	if not _initialized or not _streams.has(key):
		return
	var sfx: float = clampf(float(SaveManager.get_setting("sfx_volume", 0.85)), 0.0, 1.0)
	if sfx <= 0.01:
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	p.stream = _streams[key] as AudioStream
	p.volume_db = linear_to_db(maxf(0.0001, sfx * 0.65)) + vol_offset_db
	p.pitch_scale = pitch
	p.play()

func get_loaded_stream_count() -> int:
	return _streams.size()
