class_name EngineVoice
extends RefCounted
## Plays an EngineSound: at any moment the two loops nearest to the revs, for the throttle open and for it shut, bent to
## the same pitch and mixed. It also gives the engine the habits that no single loop has: the ignition cut of a gear
## change, a blip on the way down, revs that take a moment, a slipping clutch when pulling away.
##
## Drop it in: new(), use() with an EngineSound, start() with a playing AudioStreamPlayer or AudioStreamPlayer3D whose stream is
## an AudioStreamPolyphonic, then every frame listen_to() with the bike, or follow() with what its engine does.

## Quieter than this share is not played.
const FLT_SILENT: float = 0.004
## How quickly the revs and the throttle follow (per second).
const FLT_REV_RATE: float = 15.0
const FLT_LOAD_RATE: float = 18.0
## A gear up takes the throttle off for so long, a gear down opens it a little for the second (s). Not again within the third.
const FLT_CUT: float = 0.07
const FLT_BLIP: float = 0.13
const FLT_SHIFT_AGAIN: float = 0.35
## Pulling away the clutch slips: revs up to this with full throttle, until the bike goes this fast (m/s).
const FLT_SLIPPING: float = 0.45
const FLT_CLUTCH_OUT: float = 15.0
## Revs of an engine that idles (MotorbikeController.fltRevs has the same).
const FLT_IDLE: float = 0.12
## Softer with the throttle shut, and at idle, than flat out (dB).
const FLT_SHUT_DB: float = -5.0
const FLT_IDLE_DB: float = -8.0

## The exhaust pops: the throttle was shut at high revs.
signal popped

var resEngine: EngineSound = null
## What it plays now: revs as a share of the top ones, and the throttle, both 0 to 1.
var fltRevs: float = FLT_IDLE
var fltLoad: float = 0.0

var _objPlaying: AudioStreamPlaybackPolyphonic = null
var _arrOn: Array[EngineSound.Loop] = []
var _arrOff: Array[EngineSound.Loop] = []
var _dicIds: Dictionary[EngineSound.Loop, int] = {}
var _intGear: int = 1
var _fltShift: float = 0.0                      # above 0: this long into a gear up; below: a gear down (s left)
var _fltSinceShift: float = 1.0
var _fltPeak: float = 0.0                       # the throttle a moment ago
var _arrPops: Array[float] = []                 # seconds until each
var _fltGain: float = 1.0


func use(resNew: EngineSound) -> void:
	if resNew == resEngine:
		return
	silence()
	resEngine = resNew
	_arrOn = resNew.loops(true) if resNew != null else ([] as Array[EngineSound.Loop])
	_arrOff = resNew.loops(false) if resNew != null else ([] as Array[EngineSound.Loop])
	if resNew != null and _arrOn.is_empty():
		push_warning("EngineVoice: no on_<revs> sound files in %s" % resNew.strFolder)


## Without, the throttle shut is played with the "on" sounds.
func has_off() -> bool:
	return not _arrOff.is_empty()


func start(objPlayback: AudioStreamPlaybackPolyphonic) -> void:
	_dicIds.clear()
	_objPlaying = objPlayback
	fltRevs = FLT_IDLE
	fltLoad = 0.0
	_fltGain = 0.0


## Stops every loop.
func silence() -> void:
	if _objPlaying != null:
		for objLoop: EngineSound.Loop in _dicIds:
			_objPlaying.stop_stream(_dicIds[objLoop])
	_dicIds.clear()


## Follows the bike for this frame. fltTimes: pitch for coming nearer or going away.
func listen_to(nodBike: MotorbikeController, fltDelta: float, fltTimes: float = 1.0) -> void:
	follow(wanted_revs(nodBike), nodBike.fltThrottle, nodBike.intGear, nodBike.bolCrashed, fltDelta, fltTimes)


## The same without a bike: the revs it should have, the throttle, the gear and whether it lies on its side.
func follow(fltWanted: float, fltThrottle: float, intGear: int, bolCrashed: bool, fltDelta: float, fltTimes: float = 1.0) -> void:
	if resEngine == null or _objPlaying == null:
		return
	if bolCrashed:
		fltWanted = FLT_IDLE
		fltThrottle = 0.0
	_shift(intGear, bolCrashed, fltThrottle, fltDelta)
	var fltPull: float = fltThrottle
	if _fltShift > 0.0:
		fltPull = 0.0
	elif _fltShift < 0.0:
		fltPull = maxf(fltPull, 0.6)
		fltWanted = minf(fltWanted * 1.06, 1.0)
	fltRevs = lerpf(fltRevs, fltWanted, 1.0 - exp(-FLT_REV_RATE * fltDelta))
	fltLoad = lerpf(fltLoad, fltPull, 1.0 - exp(-FLT_LOAD_RATE * fltDelta))
	_fltGain = move_toward(_fltGain, 0.2 if bolCrashed else 1.0, fltDelta * 4.0)
	_pop(fltThrottle, fltDelta)
	play(fltRevs, fltLoad, _fltGain, fltTimes)


## The revs this bike's engine should have.
static func wanted_revs(nodBike: MotorbikeController) -> float:
	if nodBike.bolCrashed:
		return FLT_IDLE
	var fltOut: float = nodBike.fltRevs
	if nodBike.fltSpeed < FLT_CLUTCH_OUT:
		fltOut = maxf(fltOut, FLT_SLIPPING * nodBike.fltThrottle)
	if not nodBike.bolGrounded: # Nothing to push against.
		fltOut *= 1.0 + 0.08 * nodBike.fltThrottle
	return clampf(fltOut, FLT_IDLE, 1.04)


## These revs and this much throttle, as loud as the gain says (0 to 1).
func play(fltShare: float, fltThrottle: float, fltGain: float = 1.0, fltTimes: float = 1.0) -> void:
	var fltRpm: float = fltShare * resEngine.fltTopRpm
	var fltDb: float = resEngine.fltLoud + lerpf(FLT_IDLE_DB, 0.0, smoothstep(FLT_IDLE, 0.6, fltShare)) + lerpf(FLT_SHUT_DB, 0.0, fltThrottle)
	var fltLoudness: float = db_to_linear(fltDb) * fltGain
	var bolHasOff: bool = has_off()
	# (Two sounds that have nothing to do with each other are as loud as one at the square roots of their shares.)
	_play_set(_arrOn, fltRpm, fltLoudness * (sqrt(fltThrottle) if bolHasOff else 1.0), fltTimes)
	_play_set(_arrOff, fltRpm, fltLoudness * sqrt(1.0 - fltThrottle), fltTimes)


func _play_set(arrLoops: Array[EngineSound.Loop], fltRpm: float, fltLoudness: float, fltTimes: float) -> void:
	var intLast: int = arrLoops.size() - 1
	for intLoop: int in arrLoops.size():
		var objLoop: EngineSound.Loop = arrLoops[intLoop]
		var fltShare: float = 1.0
		if intLoop > 0:
			fltShare = _between(arrLoops[intLoop - 1].fltRpm, objLoop.fltRpm, fltRpm)
		if intLoop < intLast:
			fltShare *= 1.0 - _between(objLoop.fltRpm, arrLoops[intLoop + 1].fltRpm, fltRpm)
		_play_loop(objLoop, sqrt(fltShare) * fltLoudness, clampf(fltRpm / objLoop.fltRpm * fltTimes, 0.05, 8.0))


## 0 near the lower of two loops to 1 near the upper: mostly one of them, as two together sound hollow.
static func _between(fltLow: float, fltHigh: float, fltRpm: float) -> float:
	return smoothstep(0.3, 0.7, log(maxf(fltRpm, 1.0) / fltLow) / log(maxf(fltHigh / fltLow, 1.001)))


func _play_loop(objLoop: EngineSound.Loop, fltLoudness: float, fltPitch: float) -> void:
	if fltLoudness < FLT_SILENT:
		if _dicIds.has(objLoop):
			_objPlaying.stop_stream(_dicIds[objLoop])
			_dicIds.erase(objLoop)
		return
	if _dicIds.has(objLoop) and _objPlaying.is_stream_playing(_dicIds[objLoop]):
		_objPlaying.set_stream_volume(_dicIds[objLoop], linear_to_db(fltLoudness))
		_objPlaying.set_stream_pitch_scale(_dicIds[objLoop], fltPitch)
		return
	var intId: int = _objPlaying.play_stream(objLoop.sndLoop, randf() * objLoop.sndLoop.get_length(), linear_to_db(fltLoudness), fltPitch, AudioServer.PLAYBACK_TYPE_STREAM)
	if intId != AudioStreamPlaybackPolyphonic.INVALID_ID:
		_dicIds[objLoop] = intId


func _shift(intGear: int, bolCrashed: bool, fltThrottle: float, fltDelta: float) -> void:
	_fltSinceShift += fltDelta
	_fltShift = move_toward(_fltShift, 0.0, fltDelta)
	if intGear == _intGear:
		return
	if _fltSinceShift > FLT_SHIFT_AGAIN and not bolCrashed:
		if intGear > _intGear and fltThrottle > 0.3:
			_fltShift = FLT_CUT
			_fltSinceShift = 0.0
			if fltThrottle > 0.8 and randf() < resEngine.fltPops * 0.5:
				popped.emit()
		elif intGear < _intGear and fltThrottle < 0.3:
			_fltShift = -FLT_BLIP
			_fltSinceShift = 0.0
	_intGear = intGear


func _pop(fltThrottle: float, fltDelta: float) -> void:
	_fltPeak = maxf(_fltPeak - fltDelta * 4.0, fltThrottle)
	if fltThrottle < 0.1 and _fltPeak > 0.6:
		_fltPeak = 0.0
		if fltRevs > 0.5 and randf() < resEngine.fltPops:
			for intPop: int in randi_range(1, 4):
				_arrPops.append(randf_range(0.04, 0.55))
	for intPop: int in range(_arrPops.size() - 1, -1, -1):
		_arrPops[intPop] -= fltDelta
		if _arrPops[intPop] <= 0.0:
			_arrPops.remove_at(intPop)
			if fltThrottle < 0.3:
				popped.emit()
