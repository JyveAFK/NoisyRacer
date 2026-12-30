class_name TitleCamera
extends Camera3D
## The view behind the title screen: drifts slowly along above the mountain road where it comes over
## the shoulder, looking down to the bay. Over a real place it circles the middle.
##
## Drop it in: a Camera3D with nodTerrain set. Call start() once the island is known, and stop().

@export var nodTerrain: NoiseTerrain
@export var fltReach: float = 260.0                 # this far along the road each way (m)
@export var fltThereAndBack: float = 200.0          # seconds
@export var fltUp: float = 130.0                    # above the road (m)
@export var fltBehind: float = 230.0                # back from the road, away from the bay (m)
@export var fltDownDeg: float = 19.0
@export var fltAsideDeg: float = 9.0                # turned left, so the card doesn't cover the bay
@export var fltCircle: float = 1500.0               # round the middle of a real place (m)
@export var fltCircleUp: float = 420.0              # above the ground (m)

var _objRoad: RoadLine = null
var _fltMiddle: float = 0.0
var _fltTime: float = 0.0
var _vc2ToBay: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_process(false)


func start() -> void:
	var resIsland: IslandSettings = nodTerrain.settings as IslandSettings
	_fltTime = 0.0
	_objRoad = null
	make_current()
	set_process(true)
	if resIsland is PlaceSettings:
		_look()
		return
	_objRoad = RoadNet.whole(resIsland.objRoads.arrRoads, mini(resIsland.view_road(), resIsland.objRoads.arrRoads.size() - 1)) # The road over the mountain.
	_fltMiddle = resIsland.road_nearest_view(_objRoad)
	var vc3Middle: Vector3 = _objRoad.at(_fltMiddle)
	_vc2ToBay = (resIsland.vc2Bay - Vector2(vc3Middle.x, vc3Middle.z)).normalized()
	_look()


func stop() -> void:
	set_process(false)


func _process(fltDelta: float) -> void:
	_fltTime += fltDelta
	_look()


func _look() -> void:
	if _objRoad == null:
		_circle()
		return
	var fltPlace: float = clampf(_fltMiddle + fltReach * sin(TAU * _fltTime / fltThereAndBack), 0.0, _objRoad.length())
	var vc3Road: Vector3 = _objRoad.at(fltPlace)
	var fltX: float = vc3Road.x - _vc2ToBay.x * fltBehind
	var fltZ: float = vc3Road.z - _vc2ToBay.y * fltBehind
	# Never into the hillside: the ground a little way round it counts too, so it rises early.
	var fltGround: float = vc3Road.y + fltUp - 8.0
	for vc2Off: Vector2 in [Vector2.ZERO, Vector2(12.0, 0.0), Vector2(-12.0, 0.0), Vector2(0.0, 12.0), Vector2(0.0, -12.0)]:
		fltGround = maxf(fltGround, nodTerrain.settings.height(fltX + vc2Off.x, fltZ + vc2Off.y))
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	global_position = Vector3(fltX - vc2Origin.x, fltGround + 8.0, fltZ - vc2Origin.y)
	global_basis = Basis(Vector3.UP, atan2(-_vc2ToBay.x, -_vc2ToBay.y) + deg_to_rad(fltAsideDeg)) * Basis(Vector3.RIGHT, -deg_to_rad(fltDownDeg))


func _circle() -> void:
	var fltTurn: float = TAU * _fltTime / (fltThereAndBack * 3.0)
	var vc2At: Vector2 = Vector2(sin(fltTurn), cos(fltTurn)) * fltCircle
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	var fltUpHere: float = maxf(nodTerrain.settings.height(vc2At.x, vc2At.y), nodTerrain.settings.sea_level) + fltCircleUp
	global_position = Vector3(vc2At.x - vc2Origin.x, fltUpHere, vc2At.y - vc2Origin.y)
	global_basis = Basis(Vector3.UP, fltTurn + deg_to_rad(fltAsideDeg)) * Basis(Vector3.RIGHT, -deg_to_rad(fltDownDeg))
