class_name RideSound
extends Node
## Everything there is to hear on the ride: the player's engine and those of the rivals, the wind, what is under the
## tyres, rain, and landings, scrapes and crashes. Nothing is heard on the title screen, behind the loading screen or, as the
## tree is paused then, while the game is paused.
##
## Drop it in: a Node with nodMain set, and an EngineSound for each class of bike in arrEngines, in the order of
## MotorbikeController.Class. How loud each thing is are the numbers below; the player has sliders for the buses (GameSettings).
##
## Buses: "Engine" for all engines, with the player's going through "Own engine" first, where it gets its grunt and bass; "Wind"; and
## "Sound" for the rest. A limiter on Master keeps it all from distorting.

const STR_EFFECTS: String = "res://game/sound/effects/"
const STR_OWN: String = "Own engine"
const ARR_LOOPS: Array[String] = ["wind_low", "wind_high", "tyre_road", "tyre_wet", "tyre_gravel", "tyre_grass", "tyre_slide", "scrape", "rain"]
const ARR_POPS: Array[String] = ["pop_1", "pop_2", "pop_3"]
## Quieter than this share stops.
const FLT_SILENT: float = 0.003
## How quickly loops change (per second).
const FLT_EASE: float = 9.0
## Rivals further from the camera than this are not heard (m).
const FLT_HEARD: float = 400.0
const FLT_SOUND_SPEED: float = 343.0
## The wind is about as loud as it gets at this speed (m/s).
const FLT_FULL_WIND: float = 88.0
## On the grass below this grip.
const FLT_GRASS: float = 0.75
## Tyres begin to be heard letting go when they use this share of their grip, and are at their loudest at the second.
const VC2_SLIDE: Vector2 = Vector2(0.96, 1.15)
## Landing slower than this makes no sound, and this fast the most (m/s).
const VC2_LANDING: Vector2 = Vector2(1.2, 10.0)

@export var nodMain: Main
## One for each class: superbike, superstock, supersport, sportbike, sidecar.
@export var arrEngines: Array[EngineSound] = []
@export_group("How loud (dB)")
@export_range(-40.0, 12.0, 0.5) var fltOwnEngine: float = -4.0
@export_range(-40.0, 24.0, 0.5) var fltRivals: float = 4.0
@export_range(-40.0, 12.0, 0.5) var fltWind: float = -3.0
@export_range(-40.0, 12.0, 0.5) var fltTyres: float = -14.0
@export_range(-40.0, 12.0, 0.5) var fltWetTyres: float = -13.0
@export_range(-40.0, 12.0, 0.5) var fltGravel: float = -5.0
@export_range(-40.0, 12.0, 0.5) var fltGrass: float = -6.0
@export_range(-40.0, 12.0, 0.5) var fltSliding: float = -11.0
@export_range(-40.0, 12.0, 0.5) var fltRain: float = -13.0
@export_range(-40.0, 12.0, 0.5) var fltScrapes: float = -4.0
@export_range(-40.0, 12.0, 0.5) var fltCrashes: float = -2.0
@export_range(-40.0, 12.0, 0.5) var fltPops: float = -9.0

## By name, how loud each loop is now (0 to 1), before the dB above.
var dicNow: Dictionary[String, float] = {}
var objOwn: EngineVoice = EngineVoice.new()
## The rivals' engines, by the bikes' instance ids, as a bike may be gone before its sound is.
var dicRivals: Dictionary[int, EngineVoice] = {}

var _dicLoops: Dictionary[String, AudioStreamPlayer] = {}
var _dicOnce: Dictionary[String, AudioStream] = {}
var _nodOwn: AudioStreamPlayer
var _nodOnce: AudioStreamPlayer                 # knocks, crashes
var _nodPops: AudioStreamPlayer
var _fltBrush: float = 0.0                      # still scraping along a wall (0 to 1)
var _bolHeard: bool = false
var _fxBass: AudioEffectLowShelfFilter
var _fxGrunt: AudioEffectDistortion
var _fxHelmet: AudioEffectLowPassFilter
var _intOwnBus: int = -1


func _ready() -> void:
	_make_buses()
	for strLoop: String in ARR_LOOPS:
		var nodLoop: AudioStreamPlayer = _player(strLoop.to_pascal_case(), "Wind" if strLoop.begins_with("wind") else "Sound")
		nodLoop.stream = EngineSound.endless(load(STR_EFFECTS + strLoop + ".ogg") as AudioStream)
		_dicLoops[strLoop] = nodLoop
		dicNow[strLoop] = 0.0
	for strOnce: String in ["crash", "thud", "knock", "splash"] + ARR_POPS:
		_dicOnce[strOnce] = load(STR_EFFECTS + strOnce + ".ogg") as AudioStream
	_nodOwn = _player("OwnEngine", STR_OWN)
	_nodOwn.stream = _many(8)
	_nodOnce = _player("Once", "Sound")
	_nodOnce.stream = _many(12)
	_nodPops = _player("Pops", STR_OWN)
	_nodPops.stream = _many(8)
	objOwn.popped.connect(func() -> void: _once(ARR_POPS.pick_random() as String, fltPops, _nodPops))
	var nodBike: RoadBike = nodMain.nodBike
	nodBike.landed.connect(_on_landed)
	nodBike.wall_brushed.connect(func(fltHit: float) -> void: _fltBrush = maxf(_fltBrush, clampf(0.35 + fltHit * 0.15, 0.0, 1.0)))
	nodBike.crashed.connect(_on_crashed)
	nodBike.clipped.connect(func() -> void: _once("knock", fltCrashes - 3.0))
	nodMain.nodRace.touched.connect(func() -> void: _once("knock", fltCrashes))


func _exit_tree() -> void:
	objOwn.silence()


static func _many(intMost: int) -> AudioStreamPolyphonic:
	var sndMany: AudioStreamPolyphonic = AudioStreamPolyphonic.new()
	sndMany.polyphony = intMost
	return sndMany


func _player(strName: String, strBus: String) -> AudioStreamPlayer:
	var nodNew: AudioStreamPlayer = AudioStreamPlayer.new()
	nodNew.name = strName
	nodNew.bus = strBus
	# A browser would otherwise unpack each sound whole, and leave out the filters.
	nodNew.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(nodNew)
	return nodNew


func _make_buses() -> void:
	GameSettings.make_buses()
	_intOwnBus = GameSettings.make_bus(STR_OWN, "Engine")
	if AudioServer.get_bus_effect_count(_intOwnBus) == 0: # (They outlive the scene.)
		var fxBass: AudioEffectLowShelfFilter = AudioEffectLowShelfFilter.new()
		fxBass.cutoff_hz = 220.0
		AudioServer.add_bus_effect(_intOwnBus, fxBass)
		var fxGrunt: AudioEffectDistortion = AudioEffectDistortion.new()
		fxGrunt.mode = AudioEffectDistortion.MODE_OVERDRIVE
		AudioServer.add_bus_effect(_intOwnBus, fxGrunt)
		AudioServer.add_bus_effect(_intOwnBus, AudioEffectLowPassFilter.new())
	_fxBass = AudioServer.get_bus_effect(_intOwnBus, 0) as AudioEffectLowShelfFilter
	_fxGrunt = AudioServer.get_bus_effect(_intOwnBus, 1) as AudioEffectDistortion
	_fxHelmet = AudioServer.get_bus_effect(_intOwnBus, 2) as AudioEffectLowPassFilter
	if AudioServer.get_bus_effect_count(0) == 0:
		var fxLimit: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
		fxLimit.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, fxLimit)


func is_heard() -> bool:
	return nodMain.bolPlaying and not nodMain.nodLoading.is_covering()


func engine_of(enmClass: MotorbikeController.Class) -> EngineSound:
	return arrEngines[enmClass] if enmClass < arrEngines.size() else null


func _process(fltDelta: float) -> void:
	if not is_heard():
		if _bolHeard:
			_stop_all()
		return
	_bolHeard = true
	_hear_own(fltDelta)
	_hear_rivals(fltDelta)
	_hear_loops(fltDelta)


func _stop_all() -> void:
	_bolHeard = false
	_fltBrush = 0.0
	objOwn.silence()
	for nodPlayer: AudioStreamPlayer in [_nodOwn, _nodOnce, _nodPops]:
		nodPlayer.stop()
	for strLoop: String in _dicLoops:
		_dicLoops[strLoop].stop()
		dicNow[strLoop] = 0.0
	for intRival: int in dicRivals.keys():
		_forget(intRival)


# ---------------------------------------------------------------- engines

func _hear_own(fltDelta: float) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	if nodBike.objRoute == null:
		if _nodOwn.playing:
			objOwn.silence()
			_nodOwn.stop()
		return
	objOwn.use(engine_of(nodBike.enmClass))
	if objOwn.resEngine == null:
		return
	if not _nodOwn.playing:
		_nodOwn.play()
		objOwn.start(_nodOwn.get_stream_playback() as AudioStreamPlaybackPolyphonic)
	var bolHelmet: bool = nodBike.bolRiderView and not nodBike.bolCrashed
	_nodOwn.volume_db = fltOwnEngine
	_fxBass.gain = db_to_linear(objOwn.resEngine.fltBass)
	AudioServer.set_bus_effect_enabled(_intOwnBus, 0, objOwn.resEngine.fltBass != 0.0)
	_fxGrunt.drive = objOwn.resEngine.fltGrunt * 0.8
	_fxGrunt.post_gain = objOwn.resEngine.fltGrunt * -6.0
	AudioServer.set_bus_effect_enabled(_intOwnBus, 1, objOwn.resEngine.fltGrunt > 0.0)
	# Duller through a helmet, from on top of the engine; and with no "off" sounds, with the throttle shut.
	_fxHelmet.cutoff_hz = 3800.0 if bolHelmet else 16000.0
	if not objOwn.has_off():
		_fxHelmet.cutoff_hz *= lerpf(0.25, 1.0, objOwn.fltLoad)
	objOwn.listen_to(nodBike, fltDelta)


## The rivals, where they are, higher as they come and lower as they go.
func _hear_rivals(fltDelta: float) -> void:
	var camNow: Camera3D = get_viewport().get_camera_3d()
	var arrOthers: Array[RoadBike] = nodMain.nodBike.arrOthers if nodMain.nodBike.objRoute != null else ([] as Array[RoadBike])
	for intRival: int in dicRivals.keys():
		var nodKnown: RoadBike = instance_from_id(intRival) as RoadBike
		if nodKnown == null or not arrOthers.has(nodKnown):
			_forget(intRival)
	if camNow == null:
		return
	for nodRival: RoadBike in arrOthers:
		var vc3Away: Vector3 = camNow.global_position - nodRival.global_position
		if vc3Away.length() > FLT_HEARD:
			_forget(nodRival.get_instance_id())
			continue
		if not dicRivals.has(nodRival.get_instance_id()):
			_add_rival(nodRival)
		var vc3Way: Vector3 = vc3Away.normalized()
		var fltTimes: float = (FLT_SOUND_SPEED - nodMain.nodWeather.vc3Moving.dot(vc3Way)) / (FLT_SOUND_SPEED - (nodRival.forward() * nodRival.fltSpeed).dot(vc3Way))
		dicRivals[nodRival.get_instance_id()].listen_to(nodRival, fltDelta, clampf(fltTimes, 0.5, 2.0))


func _add_rival(nodRival: RoadBike) -> void:
	var nodPlayer: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	nodPlayer.name = "EngineSound"
	nodPlayer.bus = "Engine"
	nodPlayer.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	nodPlayer.stream = _many(6)
	nodPlayer.unit_size = 5.0
	nodPlayer.max_db = 6.0
	nodPlayer.volume_db = fltRivals
	nodPlayer.max_distance = FLT_HEARD
	nodPlayer.position = Vector3(0.0, 0.5, 0.0)
	nodRival.add_child(nodPlayer)
	nodPlayer.play()
	var objVoice: EngineVoice = EngineVoice.new()
	objVoice.use(engine_of(nodRival.enmClass))
	objVoice.start(nodPlayer.get_stream_playback() as AudioStreamPlaybackPolyphonic)
	dicRivals[nodRival.get_instance_id()] = objVoice


## (The bike may be gone already, and its player with it.)
func _forget(intRival: int) -> void:
	if not dicRivals.erase(intRival):
		return
	var nodRival: RoadBike = instance_from_id(intRival) as RoadBike
	if nodRival != null and nodRival.has_node("EngineSound"):
		var nodPlayer: Node = nodRival.get_node("EngineSound")
		nodRival.remove_child(nodPlayer)
		nodPlayer.queue_free()


# ---------------------------------------------------------------- wind, road and rain

func _hear_loops(fltDelta: float) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var nodWeather: Weather = nodMain.nodWeather
	var bolRiding: bool = nodBike.objRoute != null
	var fltGoing: float = absf(nodBike.fltSpeed) if bolRiding else nodWeather.vc3Moving.length()
	var fltShare: float = clampf(fltGoing / FLT_FULL_WIND, 0.0, 1.1)
	var bolHelmet: bool = bolRiding and nodBike.bolRiderView and not nodBike.bolCrashed
	var fltHidden: float = clampf(nodBike.fltTow / maxf(nodBike.fltTowMost, 0.001), 0.0, 1.0) if bolRiding else 0.0 # Behind somebody.
	var fltHead: float = db_to_linear(fltWind) * (1.25 if bolHelmet else 0.9)
	_loop("wind_low", (0.03 + pow(fltShare, 1.4)) * fltHead * (1.0 + 0.3 * fltHidden), 0.7 + 0.55 * fltShare, fltDelta)
	_loop("wind_high", pow(fltShare, 2.0) * 0.8 * fltHead * (1.0 - 0.5 * fltHidden), 0.65 + 0.6 * fltShare, fltDelta)

	var dicWant: Dictionary[String, float] = {"tyre_road": 0.0, "tyre_wet": 0.0, "tyre_gravel": 0.0, "tyre_grass": 0.0, "tyre_slide": 0.0, "scrape": 0.0}
	_fltBrush = move_toward(_fltBrush, 0.0, fltDelta * 5.0)
	if bolRiding and nodBike.bolCrashed:
		dicWant["scrape"] = smoothstep(1.0, 25.0, fltGoing) * db_to_linear(fltScrapes)
	elif bolRiding:
		dicWant["scrape"] = _fltBrush * smoothstep(1.0, 15.0, fltGoing) * db_to_linear(fltScrapes - 4.0)
	if bolRiding and nodBike.bolGrounded and not nodBike.bolCrashed:
		var fltRolling: float = clampf(fltGoing / 55.0, 0.0, 1.2)
		if nodBike.bolOnGravel:
			dicWant["tyre_gravel"] = sqrt(fltRolling) * db_to_linear(fltGravel)
		elif nodBike.fltGrip < FLT_GRASS:
			dicWant["tyre_grass"] = sqrt(fltRolling) * db_to_linear(fltGrass)
		else:
			dicWant["tyre_road"] = fltRolling * db_to_linear(fltTyres)
			dicWant["tyre_wet"] = fltRolling * nodWeather.fltRoadWet * db_to_linear(fltWetTyres)
			dicWant["tyre_slide"] = sliding(nodBike) * db_to_linear(fltSliding)
	for strLoop: String in dicWant:
		_loop(strLoop, dicWant[strLoop], _pitch(strLoop, fltShare), fltDelta)

	var camNow: Camera3D = get_viewport().get_camera_3d()
	var fltHigh: float = camNow.global_position.y - nodMain.nodTerrain.settings.sea_level if camNow != null else 0.0
	_loop("rain", nodWeather.falling_at(fltHigh).get(Seasons.Falling.RAIN, 0.0) * (0.75 + 0.5 * fltShare) * db_to_linear(fltRain), 1.0, fltDelta)


static func _pitch(strLoop: String, fltShare: float) -> float:
	match strLoop:
		"tyre_slide":
			return 0.85 + 0.25 * fltShare
		"scrape":
			return 0.75 + 0.5 * fltShare
	return 0.7 + 0.7 * fltShare


## How much the tyres are letting go, 0 to 1. Hard braking on its own does not squeal; braking and leaning together may.
static func sliding(nodBike: MotorbikeController) -> float:
	if nodBike.fltSpeed < 6.0:
		return 0.0
	if nodBike.bolSidecar:
		return clampf(absf(nodBike.fltSlide) / maxf(deg_to_rad(nodBike.fltSlideDeg), 0.01), 0.0, 1.0) * 0.6
	var fltHolds: float = maxf(nodBike.fltTyreGrip * nodBike.hold() * nodBike.fltGrip, 0.1)
	var fltAside: float = MotorbikeController.FLT_GRAVITY * tan(absf(nodBike.fltLean)) / fltHolds
	var fltBraking: float = nodBike.fltBrake * minf(nodBike.fltBraking / fltHolds, 1.0) * 0.8
	return smoothstep(VC2_SLIDE.x, VC2_SLIDE.y, Vector2(fltAside, fltBraking).length())


func _loop(strLoop: String, fltWanted: float, fltPitch: float, fltDelta: float) -> void:
	var fltNow: float = lerpf(dicNow[strLoop], fltWanted, 1.0 - exp(-FLT_EASE * fltDelta))
	var nodPlayer: AudioStreamPlayer = _dicLoops[strLoop]
	if fltNow < FLT_SILENT and fltWanted < FLT_SILENT:
		dicNow[strLoop] = 0.0
		if nodPlayer.playing:
			nodPlayer.stop()
		return
	dicNow[strLoop] = fltNow
	nodPlayer.volume_db = linear_to_db(maxf(fltNow, 0.0001))
	nodPlayer.pitch_scale = fltPitch
	if not nodPlayer.playing:
		nodPlayer.play(randf() * nodPlayer.stream.get_length())


# ---------------------------------------------------------------- once

func _once(strOnce: String, fltDb: float, nodPlayer: AudioStreamPlayer = _nodOnce) -> void:
	if not is_heard():
		return
	if not nodPlayer.playing:
		nodPlayer.play()
	(nodPlayer.get_stream_playback() as AudioStreamPlaybackPolyphonic).play_stream(_dicOnce[strOnce], 0.0, fltDb, randf_range(0.9, 1.1), AudioServer.PLAYBACK_TYPE_STREAM)


func _on_landed(fltFall: float) -> void:
	if fltFall > VC2_LANDING.x:
		_once("thud", fltCrashes + lerpf(-16.0, 0.0, clampf(inverse_lerp(VC2_LANDING.x, VC2_LANDING.y, fltFall), 0.0, 1.0)))


func _on_crashed(strWhy: String) -> void:
	_once("splash" if strWhy.begins_with("in the") else "crash", fltCrashes)
