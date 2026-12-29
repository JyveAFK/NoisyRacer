class_name GhostBike
extends Node3D
## A see-through bike that rides a recorded lap again, by the clock of the player's bike. What it rides is up to
## the scripts that extend it: GhostRider (the player's own best lap) and FriendGhost (a friend's).
## It rides slower when the player has less riding help than that lap had, and faster when they have more, by the
## difference: a lap with 0.3 raced at 0.2 is ridden 10% slower (pace()).
##
## Drop it in: extend it, and give the notes of the lap to ride in _to_race(). Set nodTerrain, nodBike, objRoute and bolOn.

## A place is noted this often (s): x, y, z, heading, lean and the distance ridden so far.
const FLT_EVERY: float = 0.1
const INT_EACH: int = 6

@export var nodTerrain: NoiseTerrain
## The player's bike, whose clock the ghost keeps to.
@export var nodBike: RoadBike
@export var bolOn: bool = false

var objRoute: RoadRoute = null
var colGhost: Color = Color.WHITE

## The notes of the lap being raced.
var _fltNotes: PackedFloat32Array = PackedFloat32Array()
## A bike, a sidecar, a go-kart, a skater, a trolley or a car, whichever the lap was ridden on, and which class that is.
var _nodModel: MotorbikeModel = null
var _enmModel: MotorbikeController.Class = MotorbikeController.Class.SUPERBIKE
var _arrMeshes: Array[MeshInstance3D] = []
var _fltFaint: float = -1.0
## How fast it rides the lap (pace()), the help that lap had, and since when: what the player's clock said, and how far into
## the recording that was. So help changed on the way changes its speed from there on, and it never jumps.
var _fltPace: float = 1.0
var _fltPaceHelp: float = RideStats.FLT_UNKNOWN
var _fltSinceClock: float = 0.0
var _fltSinceMoment: float = 0.0


func _process(_fltDelta: float) -> void:
	_show()


## The lap to race now, or an empty one for none.
func _to_race() -> PackedFloat32Array:
	return PackedFloat32Array()


## The class it was ridden in.
func _class_raced() -> MotorbikeController.Class:
	return nodBike.enmClass


## The most riding help that lap had, or RideStats.FLT_UNKNOWN.
func _help_raced() -> float:
	return RideStats.FLT_UNKNOWN


## How fast the ghost rides against how the lap was ridden: 1 is the same. It goes by the most help the player has had in this
## lap, as the score does. Auto has no score, so nothing to even out.
func pace() -> float:
	var fltRaced: float = _help_raced()
	var fltPlayer: float = maxf(nodBike.fltLapHelp, nodBike.fltHelp)
	if fltRaced < 0.0 or fltPlayer > RoadBike.FLT_AUTO - 0.001:
		return 1.0
	return 1.0 + fltPlayer - fltRaced


## Notes when the pace changes. Another lap to race, or a new one for the player, starts from the line.
func _keep_pace() -> void:
	var fltRaced: float = _help_raced()
	var fltNow: float = pace()
	if nodBike.fltClock < _fltSinceClock or fltRaced != _fltPaceHelp:
		_fltSinceClock = 0.0
		_fltSinceMoment = 0.0
		_fltPace = fltNow
		_fltPaceHelp = fltRaced
	elif fltNow != _fltPace:
		_fltSinceMoment += (nodBike.fltClock - _fltSinceClock) * _fltPace
		_fltSinceClock = nodBike.fltClock
		_fltPace = fltNow


## The moment in the recording that the player's clock stands at, or -1 when there is no lap to compare.
func _moment() -> float:
	_keep_pace()
	if not bolOn or nodBike.objRoute == null or nodBike.objRoute != objRoute or nodBike.intLap < 1 or _fltNotes.is_empty():
		return -1.0
	return _fltSinceMoment + (nodBike.fltClock - _fltSinceClock) * _fltPace


func _show() -> void:
	_fltNotes = _to_race()
	var fltAt: float = _moment() / FLT_EVERY
	var intNote: int = floori(fltAt)
	if fltAt < 0.0 or (intNote + 2) * INT_EACH > _fltNotes.size():
		visible = false
		return
	if _nodModel == null or _enmModel != _class_raced():
		_make_model()
	visible = true
	var fltPart: float = fltAt - float(intNote)
	var vc3From: Vector3 = _place(intNote)
	var vc3To: Vector3 = _place(intNote + 1)
	var vc3At: Vector3 = vc3From.cubic_interpolate(vc3To, _place(maxi(intNote - 1, 0)), _place(mini(intNote + 2, floori(float(_fltNotes.size()) / INT_EACH) - 1)), fltPart)
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	var fltHeading: float = lerp_angle(_note(intNote, 3), _note(intNote + 1, 3), fltPart)
	_nodModel.global_transform = Transform3D(Basis(Vector3.UP, fltHeading), vc3At - Vector3(vc2Origin.x, 0.0, vc2Origin.y))
	var vc3Went: Vector3 = vc3To - vc3From
	var fltFlat: float = Vector2(vc3Went.x, vc3Went.z).length()
	var fltSpeed: float = fltFlat / FLT_EVERY * _fltPace
	_nodModel.pose({
		"lean": lerpf(_note(intNote, 4), _note(intNote + 1, 4), fltPart), "slope": atan2(vc3Went.y, fltFlat) if fltFlat > 0.5 else 0.0, "wheelie": 0.0, "dip": 0.0, "dive": 0.0, "steer": 0.0,
		"tuck": smoothstep(0.35, 0.75, fltSpeed / nodBike.fltTopSpeed), "speed": fltSpeed, "air": false, "standing": false,
	}, get_process_delta_time())
	# Fainter close to the camera, so it never hides the road.
	var camNow: Camera3D = get_viewport().get_camera_3d()
	var fltFaint: float = 0.55
	if camNow != null:
		fltFaint = lerpf(0.95, 0.55, smoothstep(2.0, 9.0, camNow.global_position.distance_to(_nodModel.global_position)))
	if absf(fltFaint - _fltFaint) > 0.01:
		_fltFaint = fltFaint
		for nodMesh: MeshInstance3D in _arrMeshes:
			nodMesh.transparency = fltFaint


## Seconds the player is behind the ghost (less than 0: in front), or INF when that can't be said.
func gap() -> float:
	if _moment() < 0.0:
		return INF
	var fltAlong: float = nodBike.fltAlong
	if nodBike.fltRound < 0.0: # Rolled back over the line.
		return INF
	var intLow: int = 0
	var intHigh: int = floori(float(_fltNotes.size()) / INT_EACH) - 1
	if fltAlong > _note(intHigh, 5):
		return INF
	while intHigh - intLow > 1:
		var intMiddle: int = floori(float(intLow + intHigh) * 0.5)
		if _note(intMiddle, 5) <= fltAlong:
			intLow = intMiddle
		else:
			intHigh = intMiddle
	var fltWent: float = _note(intHigh, 5) - _note(intLow, 5)
	var fltThen: float = (float(intLow) + clampf((fltAlong - _note(intLow, 5)) / maxf(fltWent, 0.001), 0.0, 1.0)) * FLT_EVERY
	return (_moment() - fltThen) / _fltPace


func _note(intNote: int, intWhat: int) -> float:
	return _fltNotes[intNote * INT_EACH + intWhat]


func _place(intNote: int) -> Vector3:
	return Vector3(_note(intNote, 0), _note(intNote, 1), _note(intNote, 2))


func _make_model() -> void:
	if _nodModel != null:
		remove_child(_nodModel)
		_nodModel.queue_free()
	_arrMeshes.clear()
	_fltFaint = -1.0
	_enmModel = _class_raced()
	_nodModel = make_bike(_enmModel, colGhost)
	add_child(_nodModel)
	for nodPart: Node in _nodModel.find_children("*", "MeshInstance3D", true, false):
		var nodMesh: MeshInstance3D = nodPart as MeshInstance3D
		nodMesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arrMeshes.append(nodMesh)


## What this class is shown by, without colours of its own yet: show_class() is still to be called.
static func new_model(enmOf: MotorbikeController.Class) -> MotorbikeModel:
	var nodNew: MotorbikeModel = null
	match enmOf:
		MotorbikeController.Class.SIDECAR:
			nodNew = SidecarModel.new()
		MotorbikeController.Class.KART:
			nodNew = KartModel.new()
		MotorbikeController.Class.SKATER:
			nodNew = SkaterModel.new()
		MotorbikeController.Class.TROLLEY:
			nodNew = TrolleyModel.new()
		MotorbikeController.Class.GRAND_PRIX:
			nodNew = GrandPrixModel.new()
		MotorbikeController.Class.STOCK_CAR:
			nodNew = StockCarModel.new()
		_:
			nodNew = MotorbikeModel.new()
	nodNew.name = "Model"
	return nodNew


## A bike, sidecar, go-kart, skater, trolley or car of this class with whoever rides it, all in this colour and white, or in a player's own colours if given. Not in the
## tree yet.
static func make_bike(enmOf: MotorbikeController.Class, colOf: Color, arrPaint: Array[Color] = []) -> MotorbikeModel:
	var nodNew: MotorbikeModel = new_model(enmOf)
	nodNew.arrPaint = arrPaint
	nodNew.colBike = colOf
	nodNew.colStripe = Color.WHITE
	nodNew.colSuit = colOf.darkened(0.25)
	nodNew.colHelmet = Color.WHITE
	if nodNew is SidecarModel:
		(nodNew as SidecarModel).colPassenger = colOf.lightened(0.5)
	nodNew.show_class(enmOf, true)
	return nodNew
