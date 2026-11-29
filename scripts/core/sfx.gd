extends Node
## Placeholder audio (GDD 5): every sound effect and both music loops are
## synthesized at startup, so the slice needs no audio files. Short, distinct
## sounds per verb so the game can be played by ear. Real sounds can replace an
## entry by putting an AudioStream into _sounds under the same name.

const RATE := 22050
const VOICES := 14

enum Wave { SQUARE, SAW, SINE, TRIANGLE, NOISE }

var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_streams := {}
var _music_name := ""
var _music_task := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		_players.append(player)
	_music = AudioStreamPlayer.new()
	_music.bus = &"Music"
	add_child(_music)
	_build_sounds()
	if DisplayServer.get_name() != "headless":
		# Music takes a moment to synthesize, so it is built on a worker thread.
		_music_task = WorkerThreadPool.add_task(_build_music)


func _process(_delta: float) -> void:
	if _music_task != -1 and WorkerThreadPool.is_task_completed(_music_task):
		WorkerThreadPool.wait_for_task_completion(_music_task)
		_music_task = -1
		if _music_name != "":
			var wanted := _music_name
			_music_name = ""
			play_music(wanted)


func play(sound: String, volume_db: float = 0.0, pitch_jitter: float = 0.04) -> void:
	var stream: AudioStream = _sounds.get(sound)
	if stream == null:
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.play()


func play_music(track: String) -> void:
	if _music_name == track and _music.playing:
		return
	_music_name = track
	var stream: AudioStream = _music_streams.get(track)
	if stream == null:
		return  # Still being built; _process starts it when ready.
	_music.stream = stream
	_music.play()


func stop_music() -> void:
	_music_name = ""
	_music.stop()


# --- sound effects -----------------------------------------------------------------

func _build_sounds() -> void:
	_sounds["jump"] = _tone(Wave.SQUARE, 280.0, 560.0, 0.08, 0.22)
	_sounds["wall_jump"] = _tone(Wave.SQUARE, 340.0, 720.0, 0.09, 0.22)
	_sounds["dash"] = _tone(Wave.NOISE, 2400.0, 500.0, 0.14, 0.3)
	_sounds["swing"] = _tone(Wave.NOISE, 5000.0, 2500.0, 0.05, 0.16)
	_sounds["hit"] = _mix([_tone(Wave.SQUARE, 200.0, 90.0, 0.07, 0.3), _tone(Wave.NOISE, 3000.0, 800.0, 0.06, 0.25)])
	_sounds["kill"] = _mix([_tone(Wave.SQUARE, 150.0, 45.0, 0.18, 0.35), _tone(Wave.NOISE, 2000.0, 300.0, 0.16, 0.3)])
	_sounds["lunge"] = _tone(Wave.SAW, 180.0, 900.0, 0.12, 0.25)
	_sounds["feast"] = _mix([_tone(Wave.SINE, 320.0, 110.0, 0.22, 0.45, 18.0), _tone(Wave.NOISE, 900.0, 200.0, 0.15, 0.2)])
	_sounds["frenzy_on"] = _mix([
		_tone(Wave.SQUARE, 220.0, 220.0, 0.5, 0.18), _tone(Wave.SQUARE, 277.0, 277.0, 0.5, 0.15),
		_tone(Wave.SQUARE, 330.0, 440.0, 0.5, 0.15), _tone(Wave.NOISE, 1200.0, 300.0, 0.3, 0.12)])
	_sounds["frenzy_off"] = _tone(Wave.TRIANGLE, 440.0, 150.0, 0.3, 0.3)
	_sounds["mark"] = _tone(Wave.SINE, 1300.0, 1500.0, 0.05, 0.14)
	_sounds["death"] = _tone(Wave.SINE, 520.0, 180.0, 0.18, 0.22)
	_sounds["respawn"] = _tone(Wave.SINE, 380.0, 760.0, 0.08, 0.13)
	_sounds["telegraph"] = _mix([_tone(Wave.SQUARE, 880.0, 880.0, 0.05, 0.14), _delay(_tone(Wave.SQUARE, 880.0, 880.0, 0.05, 0.14), 0.08)])
	_sounds["shoot"] = _tone(Wave.SQUARE, 640.0, 260.0, 0.1, 0.2)
	_sounds["charge"] = _tone(Wave.SAW, 90.0, 140.0, 0.25, 0.25)
	_sounds["slam"] = _mix([_tone(Wave.NOISE, 900.0, 80.0, 0.3, 0.45), _tone(Wave.SINE, 90.0, 40.0, 0.3, 0.45)])
	_sounds["boss_roar"] = _mix([_tone(Wave.SAW, 95.0, 55.0, 0.8, 0.3, 6.0), _tone(Wave.NOISE, 700.0, 200.0, 0.7, 0.2)])
	_sounds["checkpoint"] = _arp([523.0, 659.0, 784.0], 0.07, 0.16)
	_sounds["pickup"] = _arp([660.0, 880.0, 1320.0], 0.06, 0.18)
	_sounds["unlock"] = _arp([392.0, 523.0, 659.0, 784.0, 1046.0], 0.09, 0.2)
	_sounds["door"] = _tone(Wave.NOISE, 400.0, 100.0, 0.3, 0.35)
	_sounds["ui_move"] = _tone(Wave.SQUARE, 700.0, 700.0, 0.03, 0.08)
	_sounds["ui_accept"] = _tone(Wave.SQUARE, 900.0, 1250.0, 0.06, 0.12)
	_sounds["ui_back"] = _tone(Wave.SQUARE, 700.0, 450.0, 0.06, 0.1)
	for key in _sounds.keys():
		if _sounds[key] is PackedFloat32Array:
			_sounds[key] = _to_stream(_sounds[key])


## One sweep from `f0` to `f1` Hz over `length` seconds, with a fast attack and
## an exponential fade. `vibrato` adds a wobble in Hz.
func _tone(wave: Wave, f0: float, f1: float, length: float, volume: float, vibrato: float = 0.0) -> PackedFloat32Array:
	var count := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	var noise_hold := 0.0
	var lowpass := 0.0
	for i in count:
		var t := float(i) / count
		var freq := lerpf(f0, f1, t)
		if vibrato > 0.0:
			freq *= 1.0 + 0.08 * sin(TAU * vibrato * i / RATE)
		phase = fmod(phase + freq / RATE, 1.0)
		var s := 0.0
		match wave:
			Wave.SQUARE:
				s = 1.0 if phase < 0.5 else -1.0
			Wave.SAW:
				s = phase * 2.0 - 1.0
			Wave.SINE:
				s = sin(TAU * phase)
			Wave.TRIANGLE:
				s = 1.0 - 4.0 * absf(phase - 0.5)
			Wave.NOISE:
				# Noise with a sweeping low-pass: f0/f1 act as the cutoff.
				noise_hold = randf_range(-1.0, 1.0)
				var k := clampf(freq / RATE * 2.0, 0.01, 1.0)
				lowpass += (noise_hold - lowpass) * k
				s = lowpass * 1.6
		var attack := minf(float(i) / (RATE * 0.004), 1.0)
		var fade := pow(1.0 - t, 2.0)
		out[i] = s * volume * attack * fade
	return out


func _arp(notes: Array, step: float, volume: float) -> AudioStreamWAV:
	var parts: Array = []
	for i in notes.size():
		parts.append(_delay(_tone(Wave.SQUARE, notes[i], notes[i], step * 2.0, volume), step * i))
	return _mix(parts)


func _delay(samples: PackedFloat32Array, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	out.append_array(samples)
	return out


## Sums several sample buffers into one stream (or wraps one buffer).
func _mix(parts: Array) -> AudioStreamWAV:
	var length := 0
	for part in parts:
		length = maxi(length, (part as PackedFloat32Array).size())
	var sum := PackedFloat32Array()
	sum.resize(length)
	for part in parts:
		var buffer := part as PackedFloat32Array
		for i in buffer.size():
			sum[i] += buffer[i]
	return _to_stream(sum)


func _to_stream(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream


# --- music -------------------------------------------------------------------------

## Two short arcade loops (GDD 5: energetic, sits under the action). Placeholder.
func _build_music() -> void:
	var zone := _song(132.0, [45, 45, 48, 43], [0, 7, 12, 7, 3, 7, 12, 15], 0.11)
	var boss := _song(156.0, [40, 40, 41, 43], [0, 12, 7, 12, 3, 12, 10, 12], 0.13)
	_music_streams["zone"] = zone
	_music_streams["boss"] = boss


## Four bars per chord root (MIDI notes), a bass on 8ths, an arpeggio on 16ths
## and a noise hat, looped twice through the progression.
func _song(bpm: float, roots: Array, arp: Array, lead_volume: float) -> AudioStreamWAV:
	var sixteenth := 60.0 / bpm / 4.0
	var steps_per_chord := 16
	var total_steps := steps_per_chord * roots.size() * 2
	var step_len := int(sixteenth * RATE)
	var samples := PackedFloat32Array()
	samples.resize(step_len * total_steps)
	var bass_phase := 0.0
	var lead_phase := 0.0
	var lp := 0.0
	for step in total_steps:
		var root: int = roots[(step / steps_per_chord) % roots.size()]
		var bass_freq := _midi(root - 12)
		var lead_freq := _midi(root + 12 + int(arp[step % arp.size()]))
		var kick := step % 4 == 0
		var hat := step % 2 == 1
		for i in step_len:
			var t := float(i) / step_len
			var index := step * step_len + i
			bass_phase = fmod(bass_phase + bass_freq / RATE, 1.0)
			lead_phase = fmod(lead_phase + lead_freq / RATE, 1.0)
			var bass := (1.0 - 4.0 * absf(bass_phase - 0.5)) * 0.22
			var lead := (1.0 if lead_phase < 0.5 else -1.0) * lead_volume * pow(1.0 - t, 1.5)
			var s := bass + lead
			if kick and t < 0.5:
				s += sin(TAU * (60.0 + 90.0 * (1.0 - t * 2.0)) * i / RATE) * 0.35 * (1.0 - t * 2.0)
			if hat and t < 0.25:
				lp += (randf_range(-1.0, 1.0) - lp) * 0.7
				s += lp * 0.06 * (1.0 - t * 4.0)
			samples[index] = s
	return _to_stream(samples, true)


func _midi(note: int) -> float:
	return 440.0 * pow(2.0, (note - 69) / 12.0)
