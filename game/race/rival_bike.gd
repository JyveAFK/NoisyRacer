class_name RivalBike
extends RoadBike
## A computer rider in a race: the same bike as the player's, with a rider of its own skill. The skill gives it racing
## speeds of its own (pace_for()): how hard it brakes and corners, how fast it goes on the straights. It rides the racing line,
## or its own habit beside it (fltHabit), goes round the others (RaceTraffic), and now and then brakes too late for a bend and
## runs wide. A good one with somebody close behind may cover the inside before a bend, once. It neither waits for the
## player nor catches up by magic.
##
## Drop it in: RaceEvent makes them, and has the numbers to change. By hand: new(), nodTerrain and nodSides, set_like() with the
## player's bike, add it to the tree, wear(), get_ready(), then start().

## A bend at least this tight (1 / m) can go wrong, and is looked at so many seconds ahead.
const FLT_BEND: float = 0.006
const FLT_BEND_AHEAD: float = 1.6
## Braking too late: this much too fast for so long, then gathering it up again at this share of its speed (s).
const FLT_LATE: float = 1.07
const FLT_LATE_WALLED: float = 1.02 # The same between walls, where they take more care.
const FLT_LATE_TIME: float = 3.2
const FLT_GATHER: float = 0.75
const FLT_GATHER_TIME: float = 1.3
## Between walls nobody can run wide, so there it corners and brakes this share as hard: a leaning bike brakes less well.
const VC2_WALLED: Vector2 = Vector2(0.96, 0.75)
## Past the finish it eases off.
const FLT_RIDE_IN: float = 0.7

## Its habit and its covering are for bends at least this tight (1 / m), seen so many seconds ahead, and move it across
## the road this fast (m/s).
const FLT_LINE_BEND: float = 0.004
const FLT_LINE_AHEAD: float = 3.4
const FLT_LINE_MOVE: float = 1.2
## Covers the inside this far from its line (m), from somebody at most this far behind (m).
const FLT_COVER: float = 1.6
const FLT_COVER_FROM: float = 22.0

## Who it is.
var strRider: String = ""
## 0 to 1.
var fltSkill: float = 0.5
## How likely it is to get a bend wrong.
var fltMistakes: float = 0.0
## Where it likes to be in bends: metres from the racing line, to the outside, or below 0 to the inside.
var fltHabit: float = 0.0
## How likely it is to cover the inside of a bend from somebody close behind.
var fltCovers: float = 0.0
## Seconds after Go before it opens the throttle.
var fltReacts: float = 0.2
## Has finished.
var bolDone: bool = false
var intMistakes: int = 0
var intCovers: int = 0
var rngLuck: RandomNumberGenerator = RandomNumberGenerator.new()

var _bolInBend: bool = false
var _fltMistake: float = 0.0
var _fltWide: float = 0.0
var _fltWaited: float = 0.0
var _fltNext: float = 0.0                      # the way the next bend goes: 1 right, -1 left, 0 none near
var _bolCover: bool = false
var _fltOwnLine: float = 0.0


func _init() -> void:
	bolPlayerControlled = false
	bolMakeCamera = false


## The same bike as this one, with whatever was changed on it in the editor.
func set_like(nodOther: RoadBike) -> void:
	for dicWhat: Dictionary in nodOther.get_property_list():
		if int(dicWhat.type) == TYPE_FLOAT and int(dicWhat.usage) & PROPERTY_USAGE_EDITOR and int(dicWhat.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			set(str(dicWhat.name), nodOther.own_number(str(dicWhat.name)))
	enmClass = nodOther.enmClass
	fltHelp = 0.0


## Its own colours. Once it is in the tree.
func wear(colPaint: Color) -> void:
	nodModel.colBike = colPaint
	nodModel.colStripe = Color(0.93, 0.93, 0.9)
	nodModel.colSuit = colPaint.darkened(0.55)
	nodModel.colHelmet = colPaint.lightened(0.35)
	if nodModel is SidecarModel:
		(nodModel as SidecarModel).colPassenger = colPaint.lightened(0.35)
	nodModel.show_class(enmClass, true)


## Racing speeds for a rider of this skill (0 to 1) on this bike. vc4Slow and vc4Fast are what a rider of 0 and one of 1 does with
## top speed, cornering, braking and acceleration, against the bike's usual pace; more fltCurve makes the middle slower.
static func pace_for(nodBike: RoadBike, fltAs: float, vc4Slow: Vector4, vc4Fast: Vector4, fltCurve: float) -> RoadRoute.Pace:
	var vc4Now: Vector4 = vc4Slow.lerp(vc4Fast, pow(clampf(fltAs, 0.0, 1.0), fltCurve))
	var objPace: RoadRoute.Pace = nodBike.pace()
	objPace.fltTop *= vc4Now.x
	objPace.fltCornering *= vc4Now.y
	objPace.fltDownforce *= vc4Now.y
	objPace.fltBraking *= vc4Now.z
	objPace.fltAcceleration *= vc4Now.w
	objPace.fltSkating *= vc4Now.w
	objPace.bolLine = true
	return objPace


## Before each race.
func get_ready(fltReaction: float) -> void:
	bolDone = false
	fltReacts = fltReaction
	intMistakes = 0
	_fltWaited = 0.0
	_fltMistake = 0.0
	_bolInBend = false
	intCovers = 0
	_fltNext = 0.0
	_bolCover = false
	_fltOwnLine = 0.0


func _read_controls(fltDelta: float) -> void:
	bolUseOverride = true
	if not bolCrashed and objRoute != null:
		_decide(fltDelta)
	super(fltDelta)


func _decide(fltDelta: float) -> void:
	if not bolHeld:
		_fltWaited += fltDelta
	if bolHeld or _fltWaited < fltReacts:
		fltSteerOverride = 0.0
		fltBrakeOverride = 0.0
		fltThrottleOverride = 0.4 if bolHeld else 0.0
		return
	_choose_line(fltDelta)
	_get_it_wrong(fltDelta)
	if _fltMistake > FLT_GATHER_TIME:
		ride_among(FLT_LATE if not objRoute.bolWalled else FLT_LATE_WALLED, _fltWide * objRoute.fltMost * (1.5 if not objRoute.bolWalled else 0.8), fltDelta)
	elif _fltMistake > 0.0:
		ride_among(FLT_GATHER, _fltWide * objRoute.fltMost, fltDelta)
	else:
		ride_among(FLT_RIDE_IN if bolDone else 1.0, _fltOwnLine, fltDelta)


## Its habit in bends and the racing line between them. Whether to cover the inside is decided once, when a bend comes into
## sight, and then it stays there: no weaving.
func _choose_line(fltDelta: float) -> void:
	var fltWay: float = 0.0
	for intLook: int in 7:
		var fltBend: float = objRoute.bend_at(fltAlong + fltSpeed * FLT_LINE_AHEAD * float(intLook) / 6.0)
		if absf(fltBend) > FLT_LINE_BEND:
			fltWay = signf(fltBend)
			break
	if fltWay != _fltNext:
		_fltNext = fltWay
		_bolCover = fltWay != 0.0 and not bolDone and _is_chased() and rngLuck.randf() < fltCovers
		intCovers += int(_bolCover)
	var fltWanted: float = FLT_COVER * fltWay if _bolCover else -fltHabit * fltWay
	_fltOwnLine = move_toward(_fltOwnLine, 0.0 if bolDone else fltWanted, FLT_LINE_MOVE * fltDelta)


## Somebody close behind who is no slower, and nobody alongside already.
func _is_chased() -> bool:
	var bolChased: bool = false
	for nodOther: RoadBike in arrOthers:
		var fltAhead: float = ahead(nodOther)
		if absf(fltAhead) <= RaceTraffic.FLT_WHEEL:
			return false
		if fltAhead < 0.0 and fltAhead > -FLT_COVER_FROM and not nodOther.bolCrashed and nodOther.fltSpeed > fltSpeed - 1.0:
			bolChased = true
	return bolChased


## Luck decides once for each bend.
func _get_it_wrong(fltDelta: float) -> void:
	_fltMistake = maxf(_fltMistake - fltDelta, 0.0)
	var fltBend: float = objRoute.bend_at(fltAlong + fltSpeed * FLT_BEND_AHEAD)
	var bolBend: bool = absf(fltBend) > FLT_BEND
	if bolBend and not _bolInBend and _fltMistake <= 0.0 and not bolDone and rngLuck.randf() < fltMistakes:
		_fltMistake = FLT_LATE_TIME + FLT_GATHER_TIME
		_fltWide = -signf(fltBend) # To the outside.
		intMistakes += 1
	_bolInBend = bolBend
