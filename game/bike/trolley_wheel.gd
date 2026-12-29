class_name TrolleyWheel
extends RefCounted
## The front wheel of a shopping trolley that has a mind of its own: it pulls gently to one side and then the other, and now
## and then it starts to flutter and snatches the trolley sideways for a moment. Only numbers: TrolleyModel shows it.
##
## Drop it in: new(), then step() many times a second. It answers with the sideways pull it adds (m/s2, positive to the right), and keeps
## fltTurn and fltFlutter for the picture and the sound. Give objDice a seed of its own to have the same whims every time.

## It behaves at the first of these speeds and is at its worst from the second (m/s).
const VC2_SPEED: Vector2 = Vector2(3.0, 11.0)
## Seconds between two snatches, how long it flutters before one, and how long one lasts.
const VC2_WAIT: Vector2 = Vector2(5.0, 13.0)
const FLT_WARNING: float = 0.8
const VC2_SNATCH: Vector2 = Vector2(0.45, 0.8)

var fltStray: float = 0.9                       # m/s2 it pulls to a side at the most, all the time
var fltSnatch: float = 2.4                      # and on top of that in a snatch; 0: it never does
var objDice: RandomNumberGenerator = RandomNumberGenerator.new()

var fltPull: float = 0.0                        # m/s2 now
var fltFlutter: float = 0.0                     # 0 rolling quietly .. 1 fluttering
var fltTurn: float = 0.0                        # how far it is turned out of line (radians, positive to the right)

var _fltClock: float = 0.0
var _fltNext: float = 0.0                       # until the next snatch (s); below 0 it is in one
var _fltLasts: float = 0.0
var _fltSide: float = 1.0


func _init() -> void:
	objDice.randomize()
	reset()


## Off again, with a while of peace first.
func reset() -> void:
	fltPull = 0.0
	fltFlutter = 0.0
	fltTurn = 0.0
	_fltClock = objDice.randf_range(0.0, 60.0)
	_plan()


func _plan() -> void:
	_fltNext = objDice.randf_range(VC2_WAIT.x, VC2_WAIT.y)
	_fltLasts = objDice.randf_range(VC2_SNATCH.x, VC2_SNATCH.y)
	_fltSide = 1.0 if objDice.randf() < 0.5 else -1.0


## One moment at this speed (m/s). In the air (bolGround false) it only flutters.
func step(fltDelta: float, fltSpeed: float, bolGround: bool = true) -> float:
	_fltClock += fltDelta
	var fltBad: float = smoothstep(VC2_SPEED.x, VC2_SPEED.y, absf(fltSpeed))
	var fltGrab: float = 0.0
	var fltShakes: float = 0.0
	if fltSnatch > 0.0 and fltBad > 0.3:
		_fltNext -= fltDelta
		fltShakes = smoothstep(FLT_WARNING, FLT_WARNING * 0.3, _fltNext)
		if _fltNext < 0.0:
			fltGrab = sin(PI * clampf(-_fltNext / _fltLasts, 0.0, 1.0)) * _fltSide
		if _fltNext < -_fltLasts:
			_plan()
	fltFlutter = move_toward(fltFlutter, fltShakes * fltBad, fltDelta * 5.0)
	var fltWander: float = sin(_fltClock * 0.9) * 0.6 + sin(_fltClock * 2.07 + 1.3) * 0.4
	fltPull = (fltWander * fltStray + fltGrab * fltSnatch) * fltBad if bolGround else 0.0
	fltTurn = fltWander * 0.12 + fltGrab * 0.45 + sin(_fltClock * 52.0) * 0.4 * fltFlutter
	return fltPull
