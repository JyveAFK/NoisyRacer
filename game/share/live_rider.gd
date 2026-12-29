class_name LiveRider
extends Node3D
## A friend riding along live (LiveRide): their bike, with their name above it. What comes from them are notes of where they
## were, a few at a time, so this shows them a moment late: just so much that the next notes are always here before they are
## needed. When the network gets slower or quicker that moment gets longer or shorter by itself, by riding a little slower or faster
## for a while. If notes stay away the bike goes on a little, then waits where it is, and then disappears.
##
## Drop it in: LiveRide makes them. By hand: new(), nodTerrain and nodBike set, add it to the tree, bolHere on, then hear() with
## what pack() gave.

## A note: milliseconds on the friend's clock, x, y, z, heading, lean, and how they ride (INT_CRASHED, INT_PAUSED).
const INT_NOTE: int = 21
const INT_CRASHED: int = 1
const INT_PAUSED: int = 2
## It is this much later than the slowest notes of the last so many seconds need (s).
const FLT_SPARE: float = 0.06
const FLT_LOOK_BACK: float = 8.0
## How much slower or faster it rides to get to that, and further off than this it jumps there (s).
const FLT_CATCH_UP: float = 0.08
const FLT_FAR_BEHIND: float = 2.5
## The clocks of both computers are compared by the quickest notes of the last so many seconds (clock_gap()).
const FLT_CLOCKS: float = 15.0
## Without notes it goes on for the first of these, and is gone after the second (s).
const FLT_GO_ON: float = 0.4
const FLT_GONE: float = 4.0
## Going on without notes is a guess: when they come, it eases over to where it really was in about this time (s).
const FLT_EASE: float = 0.5
## Longer than this between two notes, or further, is a jump and not ridden (s, m).
const FLT_BREAK: float = 1.0
const FLT_JUMPED: float = 40.0
## Its name can be read from so far (m), and its bike goes see-through where the player's or the camera is nearer than this (m).
const FLT_NAME_FAR: float = 900.0
const VC2_FAINT: Vector2 = Vector2(1.0, 3.0)

static var _texPatch: ImageTexture = null
## The checks have a clock of their own, in seconds.
static var cbClock: Callable = Callable()

var nodTerrain: NoiseTerrain
## The player's bike, for its lamps, its top speed and to fade near it.
var nodBike: RoadBike
var strWho: String = ""
var colRider: Color = Color.WHITE
var enmClass: MotorbikeController.Class = MotorbikeController.Class.SUPERBIKE
## The colours they gave their bike (BikeSetup), or none: it then has colRider, as their name always does.
var arrPaint: Array[Color] = []
## What LiveRide.read_about() made of what they say.
var dicAbout: Dictionary = {}
## On the same land: the places are the player's too.
var bolHere: bool = false
## What is shown now, for its sound: how fast it goes (m/s), and how (INT_CRASHED, INT_PAUSED).
var vc3Going: Vector3 = Vector3.ZERO
var intDoing: int = 0

## The notes, oldest first: when (s on the friend's clock), where, heading, lean and how.
var _fltTimes: PackedFloat64Array = PackedFloat64Array()
var _vc3Places: PackedVector3Array = PackedVector3Array()
var _fltHeadings: PackedFloat32Array = PackedFloat32Array()
var _fltLeans: PackedFloat32Array = PackedFloat32Array()
var _intHow: PackedInt32Array = PackedInt32Array()
## How far the friend's clock is put behind the player's (s), and how far it should be: the oldest that the newest note got to be, of late.
var _fltBehind: float = 0.0
var _fltHeard: float = -INF           # when the last notes came (s, player's clock)
var _vc3Off: Vector3 = Vector3.ZERO    # how far from its notes it is shown, after a guess
var _vc3Shown: Vector3 = Vector3.INF   # where it was shown last, if that was a guess
var _arrWaits: Array[Vector2] = [] # x: when (s, player's clock), y: how old
var _arrCame: Array[Vector2] = []  # the same for the newest of each lot, as it came
var _nodModel: MotorbikeModel = null
var _enmModel: MotorbikeController.Class = MotorbikeController.Class.SUPERBIKE
var _arrMeshes: Array[MeshInstance3D] = []
var _lblName: Label3D = null
var _nodPatch: Decal = null
var _fltFaint: float = -1.0
var _fltCrash: float = 0.0


func _ready() -> void:
	visible = false


# ---------------------------------------------------------------- notes

static func pack(intTime: int, vc3At: Vector3, fltHeading: float, fltLean: float, intHow: int) -> PackedByteArray:
	var bytOut: PackedByteArray = PackedByteArray()
	bytOut.resize(INT_NOTE)
	bytOut.encode_u32(0, intTime & 0xFFFFFFFF)
	bytOut.encode_float(4, vc3At.x)
	bytOut.encode_float(8, vc3At.y)
	bytOut.encode_float(12, vc3At.z)
	bytOut.encode_s16(16, roundi(wrapf(fltHeading, -PI, PI) / PI * 32767.0))
	bytOut.encode_s16(18, clampi(roundi(fltLean * 10000.0), -32767, 32767))
	bytOut.encode_u8(20, intHow)
	return bytOut


## Everything new from them, as it came in one go. It is from somebody else's computer, so what makes no sense is left out.
func hear(arrData: Array[PackedByteArray]) -> void:
	var fltNow: float = now()
	var fltWas: float = _fltTimes[-1] if not _fltTimes.is_empty() else -INF
	var bolFirst: bool = _fltTimes.is_empty()
	for bytData: PackedByteArray in arrData:
		if bytData.size() % INT_NOTE != 0:
			continue
		for intAt: int in range(0, bytData.size(), INT_NOTE):
			var fltTime: float = float(bytData.decode_u32(intAt)) * 0.001
			var vc3At: Vector3 = Vector3(bytData.decode_float(intAt + 4), bytData.decode_float(intAt + 8), bytData.decode_float(intAt + 12))
			if not vc3At.is_finite() or vc3At.length() > 1.0e6:
				continue
			if not _fltTimes.is_empty() and fltTime < _fltTimes[-1] - 10.0: # They started the game again.
				forget()
				bolFirst = true
			if not _fltTimes.is_empty() and fltTime <= _fltTimes[-1]: # Sent twice.
				continue
			_fltTimes.append(fltTime)
			_vc3Places.append(vc3At)
			_fltHeadings.append(float(bytData.decode_s16(intAt + 16)) / 32767.0 * PI)
			_fltLeans.append(clampf(float(bytData.decode_s16(intAt + 18)) * 0.0001, -1.5, 1.5))
			_intHow.append(bytData.decode_u8(intAt + 20))
	if _fltTimes.is_empty() or _fltTimes[-1] == fltWas:
		return
	if fltNow - _fltHeard > FLT_GONE: # They are back from a menu.
		bolFirst = true
	_fltHeard = fltNow
	_arrCame.append(Vector2(fltNow, fltNow - _fltTimes[-1]))
	while fltNow - _arrCame[0].x > FLT_CLOCKS:
		_arrCame.pop_front()
	if bolFirst:
		_arrWaits.clear()
		_vc3Off = Vector3.ZERO
		_vc3Shown = Vector3.INF
		_fltBehind = fltNow - _fltTimes[-1] + LiveRide.FLT_RIDING * 2.0
	else:
		_arrWaits.append(Vector2(fltNow, fltNow - fltWas)) # So old was the newest note, just before these came.


## No notes any more: what comes next has nothing to do with them.
func forget() -> void:
	_fltTimes.clear()
	_vc3Places.clear()
	_fltHeadings.clear()
	_fltLeans.clear()
	_intHow.clear()
	_arrWaits.clear()
	_arrCame.clear()


## This computer's clock (s), which the notes go by.
static func now() -> float:
	if cbClock.is_valid():
		return cbClock.call()
	return float(Time.get_ticks_msec()) * 0.001


## How far the player's clock is ahead of the friend's (s), with the least that their notes took to get here still in it. NAN before there are any.
func clock_gap() -> float:
	var fltLeast: float = INF
	for vc2Came: Vector2 in _arrCame:
		fltLeast = minf(fltLeast, vc2Came.y)
	return fltLeast if is_finite(fltLeast) else NAN


## The moment on their clock that is shown now.
func moment() -> float:
	return now() - _fltBehind


## Seconds between when they were somewhere and when they are seen there, as far as can be told: without what the network took at its quickest.
func late() -> float:
	return maxf(_fltTimes[-1] - moment(), 0.0) if not _fltTimes.is_empty() else 0.0


## Makes the moment it is late longer or shorter, as the last seconds ask for.
func _keep_time(fltDelta: float) -> void:
	var fltNow: float = now()
	while not _arrWaits.is_empty() and fltNow - _arrWaits[0].x > FLT_LOOK_BACK:
		_arrWaits.pop_front()
	if not _fltTimes.is_empty(): # Out of notes, their clock waits: so nothing is missed when they come.
		_fltBehind = maxf(_fltBehind, fltNow - _fltTimes[-1] - FLT_GO_ON)
	if _arrWaits.size() < 3: # Too little to go by.
		return
	var fltWanted: float = -INF
	for vc2Wait: Vector2 in _arrWaits:
		fltWanted = maxf(fltWanted, vc2Wait.y)
	fltWanted += FLT_SPARE
	if absf(fltWanted - _fltBehind) > FLT_FAR_BEHIND:
		_fltBehind = fltWanted
	else:
		_fltBehind = move_toward(_fltBehind, fltWanted, FLT_CATCH_UP * fltDelta)


# ---------------------------------------------------------------- showing it

func _process(fltDelta: float) -> void:
	_keep_time(fltDelta)
	_show(fltDelta)


func _show(fltDelta: float) -> void:
	var fltAt: float = moment()
	# What was ridden before the note before this one is not needed any more.
	while _fltTimes.size() > 3 and _fltTimes[2] <= fltAt:
		_fltTimes.remove_at(0)
		_vc3Places.remove_at(0)
		_fltHeadings.remove_at(0)
		_fltLeans.remove_at(0)
		_intHow.remove_at(0)
	if not bolHere or _fltTimes.size() < 2 or fltAt < _fltTimes[0] or now() - _fltHeard > FLT_GONE:
		visible = false
		return
	var intNote: int = 0
	while intNote < _fltTimes.size() - 2 and _fltTimes[intNote + 1] <= fltAt:
		intNote += 1
	var fltLong: float = _fltTimes[intNote + 1] - _fltTimes[intNote]
	var vc3From: Vector3 = _vc3Places[intNote]
	var vc3To: Vector3 = _vc3Places[intNote + 1]
	var bolBreak: bool = fltLong > FLT_BREAK or vc3From.distance_to(vc3To) > FLT_JUMPED
	# Up to 1 between the two notes; more is past the last one.
	var fltPart: float = minf(fltAt - _fltTimes[intNote], fltLong + FLT_GO_ON) / fltLong
	if bolBreak:
		fltPart = 0.0 if fltPart < 1.0 else 1.0
	var vc3At: Vector3 = vc3From.lerp(vc3To, fltPart)
	if fltPart < 1.0 and not bolBreak and intNote > 0 and intNote + 2 < _fltTimes.size() and vc3To.distance_to(_vc3Places[intNote + 2]) < FLT_JUMPED and _vc3Places[intNote - 1].distance_to(vc3From) < FLT_JUMPED:
		vc3At = vc3From.cubic_interpolate_in_time(vc3To, _vc3Places[intNote - 1], _vc3Places[intNote + 2], fltPart, fltLong, _fltTimes[intNote - 1] - _fltTimes[intNote], _fltTimes[intNote + 2] - _fltTimes[intNote])
	var fltTurned: float = minf(fltPart, 1.0)
	var intHow: int = _intHow[intNote if fltPart < 1.0 else intNote + 1]
	var vc3Speed: Vector3 = (vc3To - vc3From) / fltLong if not bolBreak and fltAt < _fltTimes[-1] + FLT_GO_ON else Vector3.ZERO
	var bolGuess: bool = fltAt > _fltTimes[-1]
	if _vc3Shown != Vector3.INF and not bolGuess:
		_vc3Off = _vc3Shown - vc3At if _vc3Shown.distance_to(vc3At) < FLT_JUMPED else Vector3.ZERO
	_vc3Off *= exp(-3.0 / FLT_EASE * fltDelta) if not bolGuess else 1.0
	vc3At += _vc3Off
	_vc3Shown = vc3At if bolGuess else Vector3.INF
	_put(vc3At, lerp_angle(_fltHeadings[intNote], _fltHeadings[intNote + 1], fltTurned), lerpf(_fltLeans[intNote], _fltLeans[intNote + 1], fltTurned), vc3Speed, intHow, fltDelta)


## The bike at this place in the island, going so fast.
func _put(vc3At: Vector3, fltHeading: float, fltLean: float, vc3Speed: Vector3, intHow: int, fltDelta: float) -> void:
	if _nodModel == null or _enmModel != enmClass or _nodModel.arrPaint != arrPaint:
		_make_model()
	visible = true
	vc3Going = vc3Speed
	intDoing = intHow
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	_nodModel.global_transform = Transform3D(Basis(Vector3.UP, fltHeading), vc3At - Vector3(vc2Origin.x, 0.0, vc2Origin.y))
	if _nodModel.bolHeadlight != nodBike.nodModel.bolHeadlight:
		_nodModel.bolHeadlight = nodBike.nodModel.bolHeadlight
	var fltFlat: float = Vector2(vc3Speed.x, vc3Speed.z).length()
	var fltSpeed: float = fltFlat * (1.0 if vc3Speed.dot(-_nodModel.global_basis.z) >= 0.0 else -1.0)
	if intHow == INT_CRASHED:
		_fltCrash += fltDelta
		# Where the rider goes is not in the notes: rolling along beside the bike.
		_nodModel.pose_crash(_fltCrash, fltFlat, _nodModel.global_position + _nodModel.global_basis.x * minf(_fltCrash, 1.0) * 1.4 + Vector3.UP * 0.35, vc3Speed, fltLean)
	else:
		_fltCrash = 0.0
		_nodModel.pose({
			"lean": fltLean, "slope": atan2(vc3Speed.y, fltFlat) if fltFlat > 5.0 else 0.0, "wheelie": 0.0, "dip": 0.0, "dive": 0.0, "steer": 0.0,
			"tuck": smoothstep(0.35, 0.75, absf(fltSpeed) / nodBike.fltTopSpeed), "speed": fltSpeed, "air": false, "standing": false,
		}, fltDelta)
	_nodPatch.global_transform = Transform3D(Basis(Vector3.UP, fltHeading), _nodModel.global_position + _nodModel.global_basis.x * (sin(fltLean) * 0.55 if _nodModel.bolLeans else 0.0))
	_label_it(intHow)
	_fade(intHow)


## Where they are on the island, if they can be seen.
func place() -> Vector3:
	return nodTerrain.to_world(_nodModel.global_position)


## The bike itself, or null before there is one. (This node stays where it is.)
func bike() -> MotorbikeModel:
	return _nodModel


func _label_it(intHow: int) -> void:
	var camNow: Camera3D = get_viewport().get_camera_3d()
	_lblName.global_position = _nodModel.global_position + Vector3(0.0, FriendGhost.FLT_NAME_HIGH, 0.0)
	if camNow == null:
		return
	var fltFar: float = camNow.global_position.distance_to(_lblName.global_position)
	_lblName.visible = fltFar < FLT_NAME_FAR
	_lblName.text = strWho + (" (paused)" if intHow == INT_PAUSED else "")
	_lblName.modulate.a = 0.95 * smoothstep(1.5, 4.0, fltFar)
	_lblName.outline_modulate.a = _lblName.modulate.a


## See-through where it would be in the way, as nobody touches: on top of the player's bike or right before the camera. And
## for somebody who has paused.
func _fade(intHow: int) -> void:
	var fltNear: float = INF
	var camNow: Camera3D = get_viewport().get_camera_3d()
	if camNow != null:
		fltNear = camNow.global_position.distance_to(_nodModel.global_position)
	if nodBike.visible:
		fltNear = minf(fltNear, nodBike.global_position.distance_to(_nodModel.global_position))
	var fltFaint: float = maxf(0.75 * (1.0 - smoothstep(VC2_FAINT.x, VC2_FAINT.y, fltNear)), 0.6 if intHow == INT_PAUSED else 0.0)
	if absf(fltFaint - _fltFaint) > 0.01 or (fltFaint == 0.0 and _fltFaint != 0.0):
		_fltFaint = fltFaint
		for nodMesh: MeshInstance3D in _arrMeshes:
			nodMesh.transparency = fltFaint


func _make_model() -> void:
	if _nodModel != null:
		remove_child(_nodModel)
		_nodModel.queue_free()
	_arrMeshes.clear()
	_fltFaint = -1.0
	_enmModel = enmClass
	_nodModel = GhostBike.make_bike(_enmModel, colRider, arrPaint)
	add_child(_nodModel)
	for nodPart: Node in _nodModel.find_children("*", "MeshInstance3D", true, false):
		var nodMesh: MeshInstance3D = nodPart as MeshInstance3D
		nodMesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodMesh.layers = 1 << (BikeShadow.INT_LAYER - 1)
		_arrMeshes.append(nodMesh)
	if _lblName != null:
		return
	_lblName = FriendGhost.make_name(colRider.lightened(0.35))
	add_child(_lblName)
	if _texPatch == null:
		_texPatch = BikeShadow.make_patch()
	_nodPatch = Decal.new()
	_nodPatch.texture_albedo = _texPatch
	_nodPatch.modulate = Color.BLACK
	_nodPatch.size = Vector3(1.9, BikeShadow.FLT_DEEP * 2.0, 3.3)
	_nodPatch.cull_mask = 0xFFFFF & ~(1 << (BikeShadow.INT_LAYER - 1))
	_nodPatch.upper_fade = 0.2
	_nodPatch.lower_fade = 0.2
	_nodPatch.normal_fade = 0.2
	add_child(_nodPatch)
