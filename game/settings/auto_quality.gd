class_name AutoQuality
extends Node
## Keeps the web build at fltTargetFps: draws less when frames are slow, and more when there is room. After The Way's
## WayAutoQuality. Lines with "[Timing] Quality" in the browser's console say what it does.
##
## It goes up and down a list of steps, from the least to the most, and starts at the web build's own settings (the Main
## node). Each step is a sharpness, a cloud quality, and smooth edges or not. What the player picks on the options card
## wins and stays (GameSettings.pick()), and steps that would change nothing are passed over.
##
## A browser never shows more frames than the screen does, so nothing says how much room there is. It tries a step up,
## and takes it back if frames then come late. If even the least does not make frames faster, the drawing is not what
## takes the time (or the browser holds the frame rate down), so it goes back to where it was.
##
## Drop it in: GameSettings.setup() calls set_up(); then Main makes one, sets cbRiding and listens to `changed`.

## GameSettings has other values now.
signal changed

## The names these are saved by, in GameSettings.
const ARR_KEYS: Array[String] = ["render_scale", "clouds", "smooth_edges"]
## The clouds and edges it goes up to: what the game itself starts with.
const INT_MOST_CLOUDS: int = 2
const INT_SMOOTH: int = 1
## The sharpest it draws. Not quite 1: there this renderer needs another program for every material, all of them in the
## middle of the ride (see ShaderWarmup._mixed()).
const FLT_MOST_SHARP: float = 0.99

const FLT_LOOK: float = 1.0 ## Seconds of the ride that are looked at together.
const INT_LEAST_FRAMES: int = 8 ## Fewer than this say too little: then it looks for longer.
const FLT_SPIKES: float = 0.1 ## This share of the frames, the longest, is left out: new land being built, not the drawing.
const FLT_SLOW: float = 0.85 ## Below this share of the target it is slow,
const FLT_GOOD: float = 0.95 ## and from this share there may be room. The gap keeps it from going to and fro.
const FLT_VERY_SLOW: float = 0.4 ## Below this share a look counts twice.
const INT_SLOW_LOOKS: int = 3 ## Slow for this many looks in a row: a step down.
const INT_GOOD_LOOKS: int = 8 ## Good for this many: a step up.
const INT_TRIAL_LOOKS: int = 3 ## A step up is judged after this many.
const FLT_HELPS: float = 0.9 ## Going down helped if frames take less than this share of the time they took.
const FLT_SETTLE: float = 1.0 ## Seconds after a change that do not count.
const FLT_SETTLE_FIRST: float = 3.0 ## The same when a ride starts.
const FLT_WAIT: float = 30.0 ## Seconds until it tries again what did not work. Twice as long each time,
const FLT_MOST_WAIT: float = 480.0 ## up to this.
const FLT_PAUSE_MS: float = 500.0 ## One frame longer than this is a hidden tab or something loading, not slow drawing.

## One list of settings it can use.
class Step:
	extends RefCounted
	var fltSharp: float = 1.0
	var intClouds: int = 0
	var intSmooth: int = 0

	func copy() -> Step:
		var objNew: Step = Step.new()
		objNew.fltSharp = fltSharp
		objNew.intClouds = intClouds
		objNew.intSmooth = intSmooth
		return objNew

## The frame rate to hold.
static var fltTargetFps: float = 60.0
static var _arrSteps: Array[Step] = [] # From the least to the most. Empty: this is not the web build.
static var _intHome: int = 0 # The web build's own settings,
static var _intAt: int = 0 # and where it is now. Loading another island keeps it.

## Whether frames count now: not under a menu or the loading screen.
var cbRiding: Callable = Callable()

var _intLast: int = 0 # When the last frame came, in microseconds. 0: there was none that counts.
var _bolWasLong: bool = false
var _bolWasOn: bool = false
var _arrFrames: PackedFloat32Array = [] # Milliseconds, of this look.
var _fltLooked: float = 0.0 # Seconds of this look.
var _fltSettle: float = FLT_SETTLE_FIRST # Seconds, as are those below.
var _intSlowLooks: int = 0
var _intGoodLooks: int = 0
var _intTriedFrom: int = -1 # The step before the one being tried. -1: not trying.
var _arrTrial: PackedFloat32Array = [] # Milliseconds a frame, of each look at it.
var _fltNoMore: float = 0.0 # No trying more for this long,
var _fltMoreWait: float = FLT_WAIT # and for this long the next time it does not work.
var _intFellFrom: int = -1 # The step it was at when frames got slow. -1: they are not, or going down helped.
var _fltFellMs: float = 0.0 # How long frames took there.
var _fltNoLess: float = 0.0 # Going down did not help: not again for this long,
var _fltLessWait: float = FLT_WAIT # and the next time.


# ---------------------------------------------------------------- the steps, kept when the scene is loaded again

## Makes the steps round what GameSettings has now, before the player's own choices are loaded. It never draws at less
## than fltLowest.
static func set_up(fltFps: float, fltLowest: float) -> void:
	fltTargetFps = fltFps
	var objHome: Step = Step.new()
	objHome.fltSharp = GameSettings.fltSharp
	objHome.intClouds = GameSettings.intClouds
	objHome.intSmooth = GameSettings.intSmooth
	_arrSteps = [objHome]
	# Less: edges first, then the clouds, then the sharpness.
	var objStep: Step = objHome.copy()
	if objStep.intSmooth > 0:
		objStep.intSmooth = 0
		_arrSteps.push_front(objStep.copy())
	while objStep.intClouds > 0:
		objStep.intClouds -= 1
		_arrSteps.push_front(objStep.copy())
	while objStep.fltSharp > fltLowest + 0.01:
		objStep.fltSharp = maxf(snappedf(objStep.fltSharp - 0.1, 0.01), fltLowest)
		_arrSteps.push_front(objStep.copy())
	_intHome = _arrSteps.size() - 1
	_intAt = _intHome
	# More, the other way round, up to what the game itself starts with.
	objStep = objHome.copy()
	while objStep.fltSharp < FLT_MOST_SHARP - 0.001:
		objStep.fltSharp = minf(snappedf(objStep.fltSharp + 0.1, 0.01), FLT_MOST_SHARP)
		_arrSteps.push_back(objStep.copy())
	while objStep.intClouds < INT_MOST_CLOUDS:
		objStep.intClouds += 1
		_arrSteps.push_back(objStep.copy())
	if objStep.intSmooth < INT_SMOOTH:
		objStep.intSmooth = INT_SMOOTH
		_arrSteps.push_back(objStep.copy())


static func clear() -> void:
	_arrSteps.clear()
	_intHome = 0
	_intAt = 0


## Whether this is the web build.
static func is_offered() -> bool:
	return not _arrSteps.is_empty()


## The player switched it on or off. Both start from the web build's own settings. On also takes back what was picked for
## the options it changes.
static func switch(bolOn: bool) -> void:
	if not is_offered():
		return
	GameSettings.bolAuto = bolOn
	if bolOn:
		for strKey: String in ARR_KEYS:
			GameSettings.dicPicked.erase(strKey)
	_go(_intHome)


static func _go(intTo: int) -> void:
	_intAt = intTo
	var objStep: Step = _arrSteps[intTo]
	if not GameSettings.dicPicked.has("render_scale"):
		GameSettings.fltSharp = objStep.fltSharp
	if not GameSettings.dicPicked.has("clouds"):
		GameSettings.intClouds = objStep.intClouds
	if not GameSettings.dicPicked.has("smooth_edges"):
		GameSettings.intSmooth = objStep.intSmooth


## The nearest step up (1) or down (-1) that changes something the player has not picked. -1: there is none.
static func _find_step(intWay: int) -> int:
	var objNow: Step = _arrSteps[_intAt]
	var intTo: int = _intAt + intWay
	while intTo >= 0 and intTo < _arrSteps.size():
		var objStep: Step = _arrSteps[intTo]
		if (objStep.fltSharp != objNow.fltSharp and not GameSettings.dicPicked.has("render_scale")) \
				or (objStep.intClouds != objNow.intClouds and not GameSettings.dicPicked.has("clouds")) \
				or (objStep.intSmooth != objNow.intSmooth and not GameSettings.dicPicked.has("smooth_edges")):
			return intTo
		intTo += intWay
	return -1


## The frame rate that can be held: the player's frame limit may be lower.
static func target() -> float:
	return fltTargetFps if Engine.max_fps == 0 else minf(fltTargetFps, float(Engine.max_fps))


## What is drawn now, in words.
static func words() -> String:
	return "sharpness %d%%, clouds %s, smooth edges %s" % [roundi(GameSettings.fltSharp * 100.0),
		GameSettings.ARR_CLOUD_NAMES[GameSettings.intClouds].get_slice(":", 0).to_lower(),
		GameSettings.ARR_SMOOTH_NAMES[GameSettings.intSmooth].get_slice(":", 0).to_lower()]


# ---------------------------------------------------------------- watching the frames

func _init() -> void:
	name = "AutoQuality"
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _notification(intWhat: int) -> void:
	if intWhat == NOTIFICATION_PAUSED or intWhat == NOTIFICATION_UNPAUSED:
		_intLast = 0
		_start_look(FLT_SETTLE)


func _process(_fltDelta: float) -> void:
	if cbRiding.is_valid() and not cbRiding.call():
		_intLast = 0
		_start_look(FLT_SETTLE_FIRST)
		return
	var intNow: int = Time.get_ticks_usec() # _fltDelta is cut short for long frames.
	if _intLast > 0:
		count(float(intNow - _intLast) / 1000.0)
	_intLast = intNow


## Takes the length of one frame.
func count(fltMs: float) -> void:
	var bolOn: bool = is_offered() and GameSettings.bolAuto
	if bolOn and not _bolWasOn:
		_forget_all()
	_bolWasOn = bolOn
	if not bolOn:
		return
	var bolAlone: bool = fltMs > FLT_PAUSE_MS and not _bolWasLong
	_bolWasLong = fltMs > FLT_PAUSE_MS
	if bolAlone:
		return
	var fltSeconds: float = fltMs / 1000.0
	_fltNoMore = maxf(_fltNoMore - fltSeconds, 0.0)
	_fltNoLess = maxf(_fltNoLess - fltSeconds, 0.0)
	if _fltSettle > 0.0:
		_fltSettle -= fltSeconds
		return
	_arrFrames.append(fltMs)
	_fltLooked += fltSeconds
	if _fltLooked >= FLT_LOOK and _arrFrames.size() >= INT_LEAST_FRAMES:
		var fltUsual: float = _find_usual()
		_start_look()
		_judge(fltUsual)


## Milliseconds a frame, without the longest ones.
func _find_usual() -> float:
	_arrFrames.sort()
	var intCounted: int = _arrFrames.size() - ceili(float(_arrFrames.size()) * FLT_SPIKES)
	var fltSum: float = 0.0
	for intFrame: int in intCounted:
		fltSum += _arrFrames[intFrame]
	return fltSum / float(intCounted)


func _start_look(fltWait: float = 0.0) -> void:
	_arrFrames.clear()
	_fltLooked = 0.0
	_fltSettle = maxf(_fltSettle, fltWait)


func _forget_all() -> void:
	_start_look(FLT_SETTLE)
	_intSlowLooks = 0
	_intGoodLooks = 0
	_intTriedFrom = -1
	_intFellFrom = -1
	_fltNoMore = 0.0
	_fltNoLess = 0.0
	_fltMoreWait = FLT_WAIT
	_fltLessWait = FLT_WAIT


func _judge(fltMs: float) -> void:
	var fltShare: float = 1000.0 / fltMs / target()
	if _intTriedFrom >= 0:
		_judge_trial(fltMs)
		return
	_intSlowLooks = _intSlowLooks + (2 if fltShare < FLT_VERY_SLOW else 1) if fltShare < FLT_SLOW else 0
	_intGoodLooks = _intGoodLooks + 1 if fltShare >= FLT_GOOD else 0
	if _intSlowLooks == 0:
		_intFellFrom = -1
	if _intSlowLooks >= INT_SLOW_LOOKS and _fltNoLess == 0.0:
		_intSlowLooks = 0
		_draw_less(fltMs)
	elif _intGoodLooks >= INT_GOOD_LOOKS and _fltNoMore == 0.0:
		_intGoodLooks = 0
		var intTo: int = _find_step(1)
		if intTo >= 0:
			_intTriedFrom = _intAt
			_arrTrial.clear()
			_change(intTo, fltMs, "trying more")


func _judge_trial(fltMs: float) -> void:
	_arrTrial.append(fltMs)
	if _arrTrial.size() < INT_TRIAL_LOOKS:
		return
	var fltSum: float = 0.0
	for fltEach: float in _arrTrial:
		fltSum += fltEach
	var fltUsual: float = fltSum / float(_arrTrial.size())
	var intBackTo: int = _intTriedFrom
	_intTriedFrom = -1
	if 1000.0 / fltUsual / target() < FLT_GOOD:
		_fltNoMore = _fltMoreWait
		_fltMoreWait = minf(_fltMoreWait * 2.0, FLT_MOST_WAIT)
		_change(intBackTo, fltUsual, "too slow, back")


func _draw_less(fltMs: float) -> void:
	var intTo: int = _find_step(-1)
	if intTo >= 0:
		if _intFellFrom < 0:
			_intFellFrom = _intAt
			_fltFellMs = fltMs
		_fltNoMore = maxf(_fltNoMore, _fltMoreWait)
		_change(intTo, fltMs, "slow, drawing less")
	elif _intFellFrom >= 0: # Nothing left to take away.
		var intBackTo: int = _intFellFrom
		_intFellFrom = -1
		if fltMs > _fltFellMs * FLT_HELPS:
			_fltNoLess = _fltLessWait
			_fltLessWait = minf(_fltLessWait * 2.0, FLT_MOST_WAIT)
			_change(intBackTo, fltMs, "drawing less does not help, back")


func _change(intTo: int, fltMs: float, strWhy: String) -> void:
	_go(intTo)
	changed.emit()
	_start_look(FLT_SETTLE)
	print("[Timing] Quality: %.0f frames a second, %s: %s" % [1000.0 / fltMs, strWhy, words()])
