class_name EngineGuess
extends RefCounted
## What the engine of a bike is doing that only its speed is known of, as with friends riding live: the revs and gear it must
## have for that speed, and how far the throttle has to be open to gain or lose speed like that.
## It turns the sums of MotorbikeController._drive() round.
##
## Drop it in: new() with the class and any bike to take the superbike's numbers from, follow() every frame, then give fltRevs,
## fltThrottle and intGear to EngineVoice.follow().

## The speed comes in steps, one for each note: it is evened out this quickly (per second). Slower, and the throttle is late.
const FLT_EASE: float = 9.0
## A jump in speed of more than this is somewhere else and not ridden (m/s).
const FLT_JUMPED: float = 25.0
## It must be past a gear's end by this share of the top speed to change, so that it doesn't go up and down at one speed.
const FLT_GEAR_SPARE: float = 0.006

var fltSpeed: float = 0.0
var fltRevs: float = EngineVoice.FLT_IDLE
var fltThrottle: float = 0.0
var intGear: int = 1

var _fltTop: float
var _fltPower: float
var _fltLaunch: float
var _fltCoasting: float
var _fltHalf: float = 0.0                       # evened out once, fltSpeed twice
var _fltGain: float = 0.0                       # m/s²


func _init(enmClass: MotorbikeController.Class, nodLike: MotorbikeController) -> void:
	_fltTop = _number(enmClass, nodLike, "fltTopSpeed")
	_fltPower = _number(enmClass, nodLike, "fltPower")
	_fltLaunch = _number(enmClass, nodLike, "fltLaunch")
	_fltCoasting = _number(enmClass, nodLike, "fltCoasting")


static func _number(enmClass: MotorbikeController.Class, nodLike: MotorbikeController, strNumber: String) -> float:
	return float((MotorbikeController.DIC_CLASSES[enmClass] as Dictionary).get(strNumber, nodLike.own_number(strNumber)))


## It goes this fast now (m/s, with the hills in it).
func follow(vc3Going: Vector3, fltDelta: float) -> void:
	var fltNow: float = vc3Going.length()
	if absf(fltNow - _fltHalf) > FLT_JUMPED:
		_fltHalf = fltNow
		fltSpeed = fltNow
		_fltGain = 0.0
	var fltPart: float = 1.0 - exp(-FLT_EASE * fltDelta)
	var fltBefore: float = fltSpeed
	_fltHalf = lerpf(_fltHalf, fltNow, fltPart)
	fltSpeed = lerpf(fltSpeed, _fltHalf, fltPart)
	_fltGain = lerpf(_fltGain, (fltSpeed - fltBefore) / maxf(fltDelta, 0.0001), fltPart)
	var fltShare: float = clampf(fltSpeed / _fltTop, 0.0, 1.0)
	while intGear < MotorbikeController.ARR_GEARS.size() and fltShare > MotorbikeController.ARR_GEARS[intGear - 1] + FLT_GEAR_SPARE:
		intGear += 1
	while intGear > 1 and fltShare < MotorbikeController.ARR_GEARS[intGear - 2] - FLT_GEAR_SPARE:
		intGear -= 1
	fltRevs = clampf(fltShare / MotorbikeController.ARR_GEARS[intGear - 1], EngineVoice.FLT_IDLE, 1.0)
	if fltSpeed < 1.0:
		fltThrottle = 0.0
		return
	var fltUphill: float = MotorbikeController.FLT_GRAVITY * vc3Going.y / maxf(fltNow, 1.0)
	var fltNeeded: float = _fltGain + _fltPower / pow(_fltTop, 3.0) * fltSpeed * fltSpeed + fltUphill + _fltCoasting
	fltThrottle = clampf(fltNeeded / (minf(_fltLaunch, _fltPower / maxf(fltSpeed, 1.0)) + _fltCoasting), 0.0, 1.0)
