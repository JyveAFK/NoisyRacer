class_name RoadBike
extends MotorbikeController
## The motorbike on the island's roads: tells the controller about the tarmac, the grass and the sea,
## puts it back on the road after a crash, moves the chase camera in before each corner, and keeps
## count of the distance and time round the chosen route.
##
## Drop it in: a Node3D with nodTerrain set. Call start() with a RoadRoute to get on, stop() to get
## off. How the bike rides is set on this node (see MotorbikeController, a copy of the one in
## JyveAFK/VehicleControllers: fix it there and copy it back).

## Tyres hold this much on grass, against 1 on tarmac.
const FLT_GRASS: float = 0.45
## Further from the route than this it is looked for again all round the lap (m).
const FLT_LOST: float = 60.0
## Points of the route skipped over in that search.
const INT_SKIP: int = 8

@export var nodTerrain: NoiseTerrain

var objRoute: RoadRoute = null
## Metres round the lap, metres right of the middle of the road, and seconds into the lap.
var fltAlong: float = 0.0
var fltAcross: float = 0.0
var fltClock: float = 0.0
var intJumps: int = 0

var _fltCorner: float = 0.0
var _fltCornerWait: float = 0.0
var _fltLostWait: float = 0.0


func _ready() -> void:
	super()
	cbGroundHeight = _height
	cbGrip = _grip_at
	cbRespawn = _back_on
	cbCorner = func() -> float: return _fltCorner
	took_off.connect(func() -> void: intJumps += 1)
	nodTerrain.origin_shifted.connect(shift)
	if nodCamera != null:
		nodCamera.clear_current(false)
	stop()


## On the bike, this far round the route and already going this fast.
func start(objOn: RoadRoute, fltFrom: float = 0.0, fltAtSpeed: float = 0.0) -> void:
	objRoute = objOn
	fltAlong = fltFrom
	fltClock = 0.0
	intJumps = 0
	_fltCornerWait = 0.0
	place(_on_route(fltFrom), fltAtSpeed)
	visible = true
	set_process(true)
	set_process_unhandled_input(true)
	if nodCamera != null:
		nodCamera.make_current()


func stop() -> void:
	objRoute = null
	visible = false
	set_process(false)
	set_process_unhandled_input(false)


func step(fltDelta: float) -> void:
	super(fltDelta)
	fltClock += fltDelta
	var vc3At: Vector3 = nodTerrain.to_world(global_position)
	var fltNow: float = _nearest(vc3At, fltAlong)
	_fltLostWait -= fltDelta
	if absf(fltAcross) > FLT_LOST and _fltLostWait <= 0.0:
		_fltLostWait = 1.0
		fltNow = _nearest(vc3At, _search(vc3At))
	if fltNow >= objRoute.length():
		fltNow -= objRoute.length()
		fltClock = 0.0
	fltAlong = fposmod(fltNow, objRoute.length())
	fltAcross = _across(vc3At, fltAlong)
	if vc3At.y < nodTerrain.settings.sea_level - 0.4:
		crash("in the sea")
	_fltCornerWait -= fltDelta
	if _fltCornerWait <= 0.0:
		_fltCornerWait = 0.1
		_look_ahead()


## How much the coming corners need the camera in close: how far a rider at racing speed leans in
## each, counting for less the more seconds away it is.
func _look_ahead() -> void:
	_fltCorner = 0.0
	for intLook: int in 8:
		var fltAway: float = float(intLook) * 0.4 # seconds
		var fltPlace: float = fltAlong + maxf(fltSpeed, 8.0) * fltAway
		var fltRacing: float = objRoute.speed_at(fltPlace)
		var fltLeaning: float = atan(fltRacing * fltRacing * absf(objRoute.bend_at(fltPlace)) / FLT_GRAVITY) / deg_to_rad(45.0)
		_fltCorner = maxf(_fltCorner, clampf(fltLeaning, 0.0, 1.0) * (1.0 - smoothstep(1.2, 3.2, fltAway)))


# ---------------------------------------------------------------- what the controller asks

## The tarmac follows the route's smooth line; beside it is the land.
func _height(fltX: float, fltZ: float) -> float:
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	var vc3At: Vector3 = Vector3(fltX + vc2Origin.x, 0.0, fltZ + vc2Origin.y)
	if objRoute != null and absf(fltAcross) < FLT_LOST:
		var fltHere: float = _nearest(vc3At, fltAlong)
		var fltOff: float = absf(_across(vc3At, fltHere)) - RoadNet.FLT_HALF_WIDTH
		if fltOff < 1.0:
			var fltRoad: float = objRoute.at(fltHere).y
			return fltRoad if fltOff <= 0.0 else lerpf(fltRoad, nodTerrain.settings.height(vc3At.x, vc3At.z), fltOff)
	return nodTerrain.settings.height(vc3At.x, vc3At.z)


func _grip_at(fltX: float, fltZ: float) -> float:
	var fltOff: float = absf(fltAcross)
	if fltOff > RoadNet.FLT_HALF_WIDTH: # Perhaps it is on another road.
		var vc2Origin: Vector2 = nodTerrain.get_origin()
		fltOff = minf(fltOff, (nodTerrain.settings as IslandSettings).objRoads.objGround.distance(fltX + vc2Origin.x, fltZ + vc2Origin.y))
	return lerpf(1.0, FLT_GRASS, clampf(fltOff - RoadNet.FLT_HALF_WIDTH, 0.0, 1.0))


func _back_on(vc3Crashed: Vector3) -> Transform3D:
	var vc3At: Vector3 = nodTerrain.to_world(vc3Crashed)
	if absf(_across(vc3At, _nearest(vc3At, fltAlong))) > FLT_LOST:
		fltAlong = _search(vc3At)
	fltAlong = _nearest(vc3At, fltAlong)
	fltAcross = 0.0
	return _on_route(fltAlong)


# ---------------------------------------------------------------- where it is on the route

func _on_route(fltPlace: float) -> Transform3D:
	var vc3At: Vector3 = objRoute.at(fltPlace)
	var vc3Way: Vector3 = objRoute.at(fltPlace + 2.0) - vc3At
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	return Transform3D(Basis.looking_at(Vector3(vc3Way.x, 0.0, vc3Way.z)), vc3At - Vector3(vc2Origin.x, 0.0, vc2Origin.y))


## The place on the route nearest to this spot, starting from a guess not far from it.
func _nearest(vc3At: Vector3, fltGuess: float) -> float:
	var fltPlace: float = fltGuess
	for intTry: int in 4:
		var vc3Middle: Vector3 = objRoute.at(fltPlace)
		var vc3Way: Vector3 = objRoute.at(fltPlace + 1.0) - vc3Middle
		var fltMore: float = clampf((vc3At.x - vc3Middle.x) * vc3Way.x + (vc3At.z - vc3Middle.z) * vc3Way.z, -20.0, 20.0)
		fltPlace += fltMore
		if absf(fltMore) < 0.05:
			break
	return fltPlace


## Metres to the right of the middle of the route, at this place on it.
func _across(vc3At: Vector3, fltPlace: float) -> float:
	var vc3Middle: Vector3 = objRoute.at(fltPlace)
	var vc3Way: Vector3 = objRoute.at(fltPlace + 1.0) - vc3Middle
	return ((vc3At.z - vc3Middle.z) * vc3Way.x - (vc3At.x - vc3Middle.x) * vc3Way.z) / maxf(Vector2(vc3Way.x, vc3Way.z).length(), 0.01)


func _search(vc3At: Vector3) -> float:
	var fltBest: float = INF
	var intBest: int = 0
	for intPoint: int in range(0, objRoute.vc3Points.size(), INT_SKIP):
		var vc3Point: Vector3 = objRoute.vc3Points[intPoint]
		var fltFar: float = Vector2(vc3Point.x - vc3At.x, vc3Point.z - vc3At.z).length_squared()
		if fltFar < fltBest:
			fltBest = fltFar
			intBest = intPoint
	return float(intBest) * RoadRoute.FLT_STEP
