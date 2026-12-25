extends Node
## Original WAVs synthesized by tools/audio/score.py and ambience19.py.

const MIX_BUS := &"CorridorMix"
const VICTORY := {7: "march", 8: "plum"}
const LOOP_IDS := ["theme", "wind", "idle", "motor", "links", "pulse"]
const CLIMATE_BEDS := {4: "desert19", 5: "jungle19", 6: "bocage19", 7: "jungle19", 8: "bocage19", 9: "bocage19"}
const GAIN := {
	"shot": -3.5, "far": -12.0, "boom": -6.5, "hit": -4.5,
	"clang": -8.0, "load": -12.0, "click": -14.0, "radio": -14.0,
	"win": -11.0, "loss": -11.0, "brake": -16.0, "track": -14.0,
	"debris": -13.0, "flyby": -10.0,
	"close_0": -3.5, "close_1": -3.5, "close_2": -3.5, "close_3": -3.8,
	"close_4": -3.5, "close_5": -4.0, "near_mid": -10.0, "near_deep": -10.0,
	"away_mid": -11.5, "away_deep": -12.0, "slide": -14.0, "cookoff": -6.8,
	"inside_0": -6.0, "inside_1": -5.8, "inside_2": -5.0, "inside_3": -4.9,
	"strike_0": -9.0, "strike_1": -9.0, "strike_2": -8.8, "strike_3": -9.0,
	"close_0_b": -3.5, "close_1_b": -3.9, "close_2_b": -3.5,
	"close_3_b": -3.8, "close_4_b": -3.8, "close_5_b": -4.4,
	"close_6": -3.5, "close_6_b": -3.7,
	"snow": -10.5, "dirt": -11., "wall": -11.5, "ice": -10.5, "wreck": -10.,
	"pass_near": -6.9, "pass_far": -7.2, "dry_click": -13.5,
}
const SURFACES := ["snow", "dirt", "wall", "ice", "wreck"]
const VOICES := 20
const PAN_STEPS := 4
# Reserve six player channels and one score channel even during a mass volley.
const FIELD_VOICES := 13
const QUEUE_LIMIT := 32
const TIMBRE := [.94, 1.05, 1.12, 1.02, .98, .92, 1.11]
const DEEP := [3, 5, 6]

class Arrival:
	var id: String
	var wait: float
	var gain_db: float
	var pitch: float
	var pan: float

var _pending: Array[Arrival] = []
var _samples := {}
var _beds := {}
var _voices: Array[AudioStreamPlayer] = []
var _pans: Array[StringName] = []
var _vol := {}
var _cursor := 0
var _local_cursor := FIELD_VOICES
var _alternate := 0
var _dry_left := 0.
var _engine := 0.0
var _duck := 0.0
var _cue_left := 0.0
var _ending: AudioStreamPlayer
var _fade: Tween
var _main_menu := true
var _rng := RandomNumberGenerator.new()
var _weather := "wind"


func _make_bus(label: StringName, target: StringName, effect: AudioEffect) -> void:
	if AudioServer.get_bus_index(label) >= 0:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, label)
	AudioServer.set_bus_send(index, target)
	AudioServer.add_bus_effect(index, effect)


func _new_voice() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = MIX_BUS
	add_child(p)
	return p


func _loop(stream: AudioStreamWAV) -> void:
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)


func set_climate(arena_id: int) -> void:
	# Replace the wind in its existing mixer slot. Only the current region's
	# ambience stays resident alongside the original winter sound bank.
	var id: String = CLIMATE_BEDS.get(arena_id, "wind")
	var bed: AudioStreamPlayer = _beds.get("wind")
	if bed == null or id == _weather:
		return
	var stream: AudioStreamWAV = _samples.wind if id == "wind" else load("res://audio/%s.wav" % id)
	if stream == null:
		stream = _samples.wind
		id = "wind"
	if id != "wind":
		_loop(stream)
	bed.stop()
	bed.stream = stream
	bed.volume_db = -80.0
	_vol.wind = 0.0
	_weather = id
	bed.play(_rng.randf_range(0., stream.get_length() - 1.))


func setup() -> void:
	if not _voices.is_empty():
		return
	_rng.randomize()
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.4
	limiter.release = 0.12
	_make_bus(MIX_BUS, &"Master", limiter)
	for i in range(-PAN_STEPS, PAN_STEPS + 1):
		if i == 0:
			_pans.append(MIX_BUS)
			continue
		var effect := AudioEffectPanner.new()
		effect.pan = float(i) / PAN_STEPS * 0.84
		var label := StringName("CorridorPan%d" % i)
		_make_bus(label, MIX_BUS, effect)
		_pans.append(label)
	for id in GAIN.keys() + LOOP_IDS:
		var stream := load("res://audio/%s.wav" % id) as AudioStreamWAV
		if stream == null:
			continue
		_samples[id] = stream
		if id in LOOP_IDS:
			_loop(stream)
			var p := _new_voice()
			p.stream = stream
			p.volume_db = -80.0
			_beds[id] = p
			_vol[id] = 0.0
			p.play()
	for track in VICTORY.values():
		var path := "res://audio/victory/%s.mp3" % track
		if FileAccess.file_exists(path):
			var clip := AudioStreamMP3.load_from_file(path)
			if clip:
				clip.loop = false
				_samples[track] = clip
	for _n in VOICES:
		_voices.append(_new_voice())


func _mix(id: String, amp: float, pitch: float, smoothing: float) -> void:
	var p: AudioStreamPlayer = _beds.get(id)
	if p == null:
		return
	var v := lerpf(_vol[id], amp, smoothing)
	_vol[id] = v
	p.volume_db = linear_to_db(maxf(0.0001, v))
	p.pitch_scale = pitch


func _clear_ending() -> void:
	if _ending == null:
		return
	if _ending.playing:
		_fade = _ending.create_tween()
		_fade.tween_property(_ending, "volume_db", -72.0, .42)
		_fade.tween_callback(_ending.stop)
	_ending = null
	_cue_left = 0.0


func update(dt: float, speed_ratio: float, menu: bool, danger: float) -> void:
	if _voices.is_empty():
		return
	if menu and not _main_menu:
		_clear_ending()
		var title: AudioStreamPlayer = _beds.get("theme")
		if title != null:
			title.play()
	_main_menu = menu
	var speed := clampf(absf(speed_ratio), 0.0, 1.0)
	var threat := clampf(danger, 0.0, 1.0)
	_engine = lerpf(_engine, speed, 1.0 - exp(-dt * 4.1))
	_duck = move_toward(_duck, 0.0, dt * 1.15)
	_cue_left = maxf(0.0, _cue_left - dt)
	var underlay := (1.0 - 0.67 * _duck) * (0.4 if _cue_left > 0.0 else 1.0)
	var run := 0.0 if menu or _ending != null else underlay
	var fade := 1.0 - exp(-dt * 4.0)
	var fast := 1.0 - exp(-dt * 10.0)
	var motion := smoothstep(0.0, 0.32, _engine)
	_mix("theme", 0.29 * underlay if menu else 0.0, 1.0, 1.0 - exp(-dt * 1.65))
	_mix("wind", 0.075 * underlay, 1.0, fade)
	_mix("idle", run * (0.087 - motion * 0.063), 0.97 + _engine * 0.64, fast)
	_mix("motor", run * motion * (0.074 + _engine * 0.056), 0.81 + _engine * 0.83, fast)
	_mix("links", run * sqrt(_engine) * 0.124, 0.45 + _engine * 1.09, fast)
	_mix("pulse", run * threat * 0.146, 0.88 + threat * 0.27, fade)


func clear_pending() -> void:
	_pending.clear()
	_dry_left = 0.
	_duck = 0.0
	_clear_ending()
	for p in _voices:
		if p.playing and p.stream != _samples.get("click") and p != _voices.back():
			p.stop()


# All waits run on the game's clock. Map pause, replay and scene changes do not
# leave behind timer nodes or callbacks pointing into an old battle.
func advance(dt: float) -> void:
	_dry_left = maxf(0., _dry_left - dt)
	var kept := 0
	for cue in _pending:
		cue.wait -= dt
		if cue.wait <= 0.0:
			play(cue.id, cue.gain_db, cue.pitch, cue.pan)
		else:
			_pending[kept] = cue
			kept += 1
	if kept != _pending.size():
		_pending.resize(kept)


func spatial(id: String, distance_m: float, side: float, pitch: float = 1.) -> void:
	var d := maxf(0., distance_m)
	if d > 680.0 or not GAIN.has(id):
		return
	var gain_db := -.043 * d - .025 * maxf(0., d - 220.)
	if id == "debris":
		gain_db -= .055 * d
	var wait := minf(.93, d * .0028)
	if wait < .022:
		play(id, gain_db, pitch, side)
		return
	if _pending.size() >= QUEUE_LIMIT:
		# Keep the loudest cues under stress.
		var quietest := 0
		for i in range(1, QUEUE_LIMIT):
			if _priority(_pending[i]) < _priority(_pending[quietest]):
				quietest = i
		if GAIN[id] + gain_db <= _priority(_pending[quietest]):
			return
		_pending.remove_at(quietest)
	var cue := Arrival.new()
	cue.id = id
	cue.wait = wait
	cue.pitch = pitch
	cue.gain_db = gain_db
	cue.pan = side
	_pending.append(cue)


func _priority(cue: Arrival) -> float:
	return GAIN[cue.id] + cue.gain_db


func cannon(profile: int, distance_m: float, side: float, own: bool) -> void:
	profile=preload("res://fleet.gd").SOUND[profile]
	if own:
		# Alternation is per vehicle. This RNG never affects battle outcomes.
		var bit := 1 << profile
		var take := "_b" if _alternate & bit else ""
		_alternate ^= bit
		play("close_%d%s" % [profile, take], _rng.randf_range(-.48, .48), 1., 0., true)
		return
	var key := "near_" if distance_m < 88.0 else "away_"
	key += "deep" if profile in DEEP else "mid"
	spatial(key, distance_m, side, TIMBRE[profile])


func contact(grade: int, distance_m: float, side: float, own: bool) -> void:
	if own:
		play("inside_%d" % grade, 0., 1., side * .48, true)
	else:
		spatial("strike_%d" % grade, distance_m, side, 1. - minf(.16, distance_m * .00066))


func reload_stage(profile: int) -> void:
	profile=preload("res://fleet.gd").SOUND[profile]
	play("slide", 0., TIMBRE[profile] * (.87 if profile in DEEP else 1.), 0., true)


func cookoff(distance_m: float, side: float) -> void:
	spatial("cookoff", distance_m, side)


func scenery(material: String, distance_m: float, side: float) -> void:
	var key := material if material in SURFACES else "dirt"
	spatial(key, distance_m, side, 1. - .17 * smoothstep(24., 260., distance_m))


func pass_by(side: float, closeness: float) -> void:
	var weight := clampf(closeness, 0., 1.)
	var key := "pass_near" if weight >= .51 else "pass_far"
	var spread := lerpf(.67, 1.14, weight)
	play(key, lerpf(-14., 0., weight), lerpf(.89, 1.08, weight), side * spread, true)
	_duck = maxf(_duck, weight * .61)


func dry_click() -> void:
	if _dry_left > 0.:
		return
	_dry_left = .35
	play("dry_click", 0., 1., 0., true)


# The victory pieces are optional files. Without them the usual cue plays.
func has_anthem(side: int) -> bool:
	return _samples.has(VICTORY.get(side, ""))


func result(mode: String, winner: int) -> void:
	if mode == "draw":
		play("radio")
		return
	var track: String = VICTORY.get(winner, "")
	play(track if _samples.has(track) else mode)


func play(id: String, gain_db: float = 0.0, pitch: float = 1.0, pan: float = 0.0, local: bool = false) -> void:
	if _voices.is_empty() or not _samples.has(id):
		return
	var p: AudioStreamPlayer
	var finale := id in ["win", "loss"] or id in VICTORY.values()
	if finale:
		p = _voices.back()
		if _fade != null and _fade.is_valid():
			_fade.kill()
	elif local or id == "load":
		p = _voices[_local_cursor]
		_local_cursor += 1
		if _local_cursor == VOICES - 1:
			_local_cursor = FIELD_VOICES
	else:
		p = _voices[_cursor]
		_cursor = (_cursor + 1) % FIELD_VOICES
	p.stop()
	p.stream = _samples[id]
	p.bus = _pans[roundi(clampf(pan, -1.0, 1.0) * PAN_STEPS) + PAN_STEPS]
	var variation := _rng.randf_range(.972, 1.028) if local else _rng.randf_range(.945, 1.06)
	if finale:
		variation = 1.0
		_cue_left = p.stream.get_length()
		_ending = p
	elif id == "radio":
		_clear_ending()
	elif id in ["shot", "hit"] or id.begins_with("close_") or id.begins_with("inside_"):
		_duck = 1.0
	elif id == "cookoff":
		_duck = maxf(_duck, .92 * db_to_linear(gain_db))
	elif id in ["boom", "clang"]:
		_duck = maxf(_duck, .59 * db_to_linear(gain_db))
	p.pitch_scale = clampf(pitch * variation, 0.32, 2.8)
	p.volume_db = clampf(GAIN.get(id, -7.0) + gain_db, -80.0, 4.0)
	p.play()
