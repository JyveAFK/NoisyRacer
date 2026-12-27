class_name LoadTimings
extends Node
## Prints how long each step of loading takes. Every line starts with "[Timing]" and the seconds since loading began;
## in a browser they are in the developer tools' console (F12; type Timing in its filter box). On the web and
## phones it then prints every long frame of the ride, and a summary of its first minute. After BubbleCity's.
##
## Drop it in: Main makes one, says what begins and ends, and calls watch() when a ride starts.

## A frame longer than this, and than twice the usual one, is printed (ms).
const FLT_LONG_MS: float = 100.0
## From here it may also have been a hidden browser tab, which gets no frames (ms).
const FLT_HIDDEN_MS: float = 2000.0
## The summary comes after this much of the ride (s).
const FLT_SUMMARY: float = 60.0

## When this loading began (Time.get_ticks_usec()), and its last step.
static var intBegan: int = 0
static var intStep: int = 0

var _intPlay: int = 0
var _intLast: int = 0
var _fltUsual: float = 0.0
var _fltLongest: float = 0.0
var _intFrames: int = 0
var _intLong: int = 0
var _bolSummed: bool = false


func _init() -> void:
	name = "LoadTimings"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	set_process(false)


static func begin(strText: String) -> void:
	intBegan = Time.get_ticks_usec()
	intStep = intBegan
	note("%s, %.2f s after the game opened" % [strText, float(Time.get_ticks_msec()) / 1000.0])


## A step is done: says how long it is since the one before.
static func step_done(strText: String) -> void:
	note("%s: took %.2f s" % [strText, seconds_since(intStep)])
	intStep = Time.get_ticks_usec()


static func note(strText: String) -> void:
	print("[Timing] %6.2f s  %s" % [seconds_since(intBegan), strText])


static func seconds_since(intFrom: int) -> float:
	return float(Time.get_ticks_usec() - intFrom) / 1000000.0


## The ride has begun.
func watch() -> void:
	if not ShaderWarmup.is_needed():
		return
	_intPlay = Time.get_ticks_usec()
	_intLast = 0
	_fltUsual = 0.0
	_fltLongest = 0.0
	_intFrames = 0
	_intLong = 0
	_bolSummed = false
	set_process(true)


func stop() -> void:
	set_process(false)


func _process(_fltDelta: float) -> void:
	var intNow: int = Time.get_ticks_usec()
	if _intLast > 0:
		_count(float(intNow - _intLast) / 1000.0)
	_intLast = intNow
	var fltPlayed: float = seconds_since(_intPlay)
	if not _bolSummed and fltPlayed >= FLT_SUMMARY:
		_bolSummed = true
		print("[Timing] First %.0f s of the ride: %.1f frames a second, long frames: %d, longest %.0f ms" % [fltPlayed, float(_intFrames) / fltPlayed, _intLong, _fltLongest])


func _count(fltMs: float) -> void:
	_intFrames += 1
	_fltLongest = maxf(_fltLongest, fltMs)
	if _fltUsual <= 0.0:
		_fltUsual = fltMs
	if fltMs > FLT_LONG_MS and fltMs > _fltUsual * 2.0:
		_intLong += 1
		print("[Timing] Long frame: %.0f ms, %.2f s into the ride (usual frame %.0f ms)%s" % [fltMs, seconds_since(_intPlay), _fltUsual,
			", or the tab was hidden" if fltMs > FLT_HIDDEN_MS else ""])
	_fltUsual = lerpf(_fltUsual, minf(fltMs, _fltUsual * 2.0), 0.05)
