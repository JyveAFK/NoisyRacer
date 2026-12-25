class_name RideCamera
extends Camera3D
## Rides along a route at racing speed by itself, to see the road without a bike: it slows for corners,
## leans into them, and leaves the ground where a crest is taken fast enough.
##
## Drop it in: add it to the scene beside the other camera, point nodTerrain at the NoiseTerrain, and
## call start() with a RoadRoute. The mouse wheel changes the pace.

const FLT_GRAVITY: float = 9.8

@export var nodTerrain: NoiseTerrain
@export var fltEyeHeight: float = 1.35              # above the road (m)
@export var fltPace: float = 1.0                    # 1 is racing speed
@export_range(0.0, 1.0) var fltLeanShare: float = 0.4 # of the bike's lean that the view shows

var objRoute: RoadRoute = null
## Metres round the lap, seconds into it, m/s, and how high the wheels are off the road (m).
var fltAlong: float = 0.0
var fltClock: float = 0.0
var fltSpeed: float = 0.0
var fltAir: float = 0.0
var intJumps: int = 0

var _fltHeight: float = 0.0
var _fltRise: float = 0.0 # m/s upwards
var _fltLean: float = 0.0
var _bolFlying: bool = false


func _ready() -> void:
	set_process(false)


func start(objOn: RoadRoute, fltFrom: float = 0.0) -> void:
	objRoute = objOn
	fltAlong = fltFrom
	fltClock = 0.0
	fltAir = 0.0
	intJumps = 0
	_fltHeight = objRoute.at(fltAlong).y
	_fltRise = 0.0
	_fltLean = 0.0
	_bolFlying = false
	make_current()
	set_process(true)
	step(0.0)


func stop() -> void:
	set_process(false)
	objRoute = null


func _unhandled_input(evInput: InputEvent) -> void:
	var evButton: InputEventMouseButton = evInput as InputEventMouseButton
	if objRoute == null or evButton == null or not evButton.pressed:
		return
	if evButton.button_index == MOUSE_BUTTON_WHEEL_UP:
		fltPace = minf(fltPace + 0.1, 1.5)
	elif evButton.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		fltPace = maxf(fltPace - 0.1, 0.0)


func _process(fltDelta: float) -> void:
	step(minf(fltDelta, 0.1))


## Moves on by this many seconds.
func step(fltDelta: float) -> void:
	fltSpeed = objRoute.speed_at(fltAlong) * fltPace
	fltAlong += fltSpeed * fltDelta
	fltClock += fltDelta
	if fltAlong >= objRoute.length():
		fltAlong -= objRoute.length()
		fltClock = 0.0
	var vc3Road: Vector3 = objRoute.beside(fltAlong)
	# Up and down: the road pushes the wheels up, and only gravity brings them down.
	var fltRoadRise: float = (objRoute.at(fltAlong + 1.0).y - objRoute.at(fltAlong - 1.0).y) * 0.5 * fltSpeed
	_fltRise -= FLT_GRAVITY * fltDelta
	_fltHeight += _fltRise * fltDelta
	if _fltHeight <= vc3Road.y:
		_fltHeight = vc3Road.y
		_fltRise = fltRoadRise
	fltAir = _fltHeight - vc3Road.y
	if fltAir > 0.15 and not _bolFlying:
		_bolFlying = true
		intJumps += 1
	elif fltAir <= 0.0:
		_bolFlying = false
	var fltLean: float = atan(fltSpeed * fltSpeed * objRoute.bend_at(fltAlong) / FLT_GRAVITY)
	_fltLean = lerpf(_fltLean, fltLean, 1.0 - exp(-6.0 * fltDelta)) if fltDelta > 0.0 else fltLean
	# Look where the road goes a moment from now.
	var vc3Ahead: Vector3 = objRoute.beside(fltAlong + 8.0 + fltSpeed * 0.35)
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	var vc3Way: Vector3 = vc3Ahead - vc3Road
	vc3Way.y = vc3Way.y * 0.8 - 0.02 * vc3Way.length()
	global_position = Vector3(vc3Road.x - vc2Origin.x, _fltHeight + fltEyeHeight, vc3Road.z - vc2Origin.y)
	global_basis = Basis.looking_at(vc3Way) * Basis(Vector3.FORWARD, _fltLean * fltLeanShare)
