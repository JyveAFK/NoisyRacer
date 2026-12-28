class_name SidecarModel
extends MotorbikeModel
## The racing sidecar you see for a MotorbikeController in its sidecar class: a low outfit on three wheels with the
## chair on the left, a driver kneeling behind the front wheel, and a passenger who moves by themselves: out over the
## chair in left turns, across behind the driver in right ones, and tucked in on the straights. The tail slides out, and
## in a crash both roll along. Placeholder shapes built in code, or your own models.
##
## Drop it in: nothing to do. The controller makes one the first time it becomes a sidecar, or uses one you put under it
## (beside the MotorbikeModel) to set these:
##   scnBike       your outfit: facing -Z, origin on the ground in its middle. Nodes with these names move if they
##                 are there: FrontWheel, BackWheel, ChairWheel and Bars, as in MotorbikeModel.
##   scnRider      your driver, kneeling on it with the same origin.
##   scnPassenger  your passenger, in the middle of the platform with the same origin. They move as a whole, by
##                 vc3Left and vc3Right. Left empty, the placeholder bends, reaches and hangs out.

const FLT_SMALL_WHEEL: float = 0.27
## The wheels: the front and back ones in line on the right, the chair's on the left (m).
const FLT_LINE: float = 0.3
const FLT_CHAIR: float = -0.72
const VC3_BARS: Vector3 = Vector3(0.3, 0.56, -0.72)
const VC3_HOLD: Vector3 = Vector3(0.22, 0.0, 0.03)      # each hand from the middle of the bars
## Where the passenger's hips, chest, head, hands and feet are (left first): over the chair, in the middle, behind the driver.
const ARR_POSES: Array[Array] = [
	[Vector3(-0.78, 0.42, 0.42), Vector3(-1.12, 0.46, 0.18), Vector3(-1.34, 0.52, 0.08), Vector3(-0.82, 0.42, -0.12), Vector3(-0.5, 0.45, -0.1), Vector3(-0.42, 0.2, 0.82), Vector3(-0.15, 0.2, 0.88)],
	[Vector3(-0.34, 0.47, 0.66), Vector3(-0.3, 0.6, 0.28), Vector3(-0.28, 0.68, 0.06), Vector3(-0.56, 0.4, 0.02), Vector3(-0.06, 0.48, 0.0), Vector3(-0.55, 0.2, 0.92), Vector3(-0.18, 0.2, 0.92)],
	[Vector3(0.12, 0.72, 0.78), Vector3(0.48, 0.8, 0.62), Vector3(0.72, 0.78, 0.5), Vector3(0.2, 0.62, 0.28), Vector3(0.62, 0.5, 0.36), Vector3(-0.42, 0.2, 0.7), Vector3(-0.3, 0.2, 0.96)],
]

@export var scnPassenger: PackedScene
## Your own passenger is moved by this over the chair, and behind the driver.
@export var vc3Left: Vector3 = Vector3(-0.5, -0.05, -0.1)
@export var vc3Right: Vector3 = Vector3(0.45, 0.2, 0.1)
@export var colPassenger: Color = Color(0.9, 0.9, 0.92)

var nodPassenger: Node3D

var _fltAcross: float = 0.0                     # where the passenger is: -1 over the chair .. 1 behind the driver
var _fltDuck: float = 0.0


func _init() -> void:
	_intClass = MotorbikeController.Class.SIDECAR
	_fltRadius = FLT_SMALL_WHEEL
	vc3Lamp = Vector3(0.3, 0.52, -1.24)
	_fltTailTilt = atan(0.45) # As the back of BackCover slopes.
	_vc3Tail = Vector3(0.3, 0.602, 1.162)
	_vc3TailSize = Vector3(0.15, 0.066, 0.02)
	_vc3Eyes = Vector3(0.3, 0.98, -0.3)


func _parts() -> Array[Node3D]:
	return [nodBike, nodRider, nodPassenger]


func _build() -> void:
	super()
	nodPassenger = scnPassenger.instantiate() as Node3D if scnPassenger != null else _make_person("Passenger", "Mate")
	add_child(nodPassenger)
	if scnPassenger == null:
		for strPart: String in ["Head", "Body", "ArmLeft", "ArmRight", "ShinLeft", "ShinRight"]: # To tell the two apart.
			(_dicParts["Mate" + strPart] as MeshInstance3D).material_override = _paint(colPassenger, 0.25 if strPart == "Head" else 0.5)
		_bend_passenger()


## As MotorbikeModel's, but lean is how hard it turns (radians, as a bike would lean), and there may be two more: passenger
## (-1 to 1) and slide (radians). A ghost has not noted those: they are then worked out from the lean.
func pose(dicNow: Dictionary, fltDelta: float) -> void:
	var fltLean: float = float(dicNow.lean)
	var fltEase: float = 1.0 - exp(-10.0 * fltDelta)
	_fltAcross = lerpf(_fltAcross, float(dicNow.get("passenger", clampf(fltLean / 0.35, -1.0, 1.0))), fltEase)
	_fltDuck = lerpf(_fltDuck, float(dicNow.tuck), fltEase)
	_fltHang = lerpf(_fltHang, clampf(fltLean / 0.9, -1.0, 1.0), fltEase)
	_fltStand = lerpf(_fltStand, 1.0 if bool(dicNow.air) else 0.0, fltEase)
	# It rolls outwards on the wheels on that side, and the chair comes up while nobody is over it.
	var fltRoll: float = -fltLean * 0.045
	if fltLean < 0.0:
		fltRoll += -fltLean * 0.07 * (1.0 - clampf(-_fltAcross, 0.0, 1.0))
	var vc3Edge: Vector3 = Vector3(FLT_LINE if fltRoll > 0.0 else FLT_CHAIR, 0.0, 0.0)
	var vc3Front: Vector3 = Vector3(FLT_LINE, 0.0, -0.85)
	var vc3Back: Vector3 = Vector3(0.0, 0.0, 0.85)
	var trnSlide: Transform3D = _about(vc3Front, Basis(Vector3.UP, -float(dicNow.get("slide", fltLean * 0.1))))
	var trnTip: Transform3D = Transform3D(Basis(Vector3.RIGHT, float(dicNow.slope)), Vector3.ZERO) * _about(vc3Back, Basis(Vector3.RIGHT, float(dicNow.wheelie)))
	nodBike.transform = trnSlide * trnTip * _about(vc3Edge, Basis(Vector3.FORWARD, fltRoll))
	var fltDown: float = float(dicNow.dip) * 0.5
	nodRider.transform = nodBike.transform * Transform3D(Basis.IDENTITY, Vector3.DOWN * fltDown)
	nodPassenger.transform = nodRider.transform
	_turn_wheels(float(dicNow.speed), fltDelta)
	if _nodBars != null: # (Turned out of the bend a little while the tail is out.)
		var fltBars: float = -float(dicNow.steer) * lerpf(0.5, 0.05, clampf(absf(float(dicNow.speed)) / 18.0, 0.0, 1.0)) + float(dicNow.get("slide", 0.0)) * 0.8
		_fltBarTurn = lerpf(_fltBarTurn, fltBars, 1.0 - exp(-7.0 * fltDelta))
		_nodBars.basis = _bscBars * Basis(Vector3.UP, _fltBarTurn)
	if bolHeadlight:
		_aim_beams(fltLean * 0.5, float(dicNow.slope) + float(dicNow.wheelie))
	if scnRider == null:
		_bend_rider(float(dicNow.dive))
	if scnPassenger == null:
		_bend_passenger()
	else:
		nodPassenger.position += nodPassenger.basis * (vc3Right * maxf(_fltAcross, 0.0) + vc3Left * maxf(-_fltAcross, 0.0))


## The crash: the outfit spins along flat and rocks, and the two of them roll behind it.
func pose_crash(fltClock: float, fltSliding: float, vc3Rider: Vector3, vc3RiderSpeed: Vector3, fltLean: float) -> void:
	var fltSide: float = 1.0 if fltLean >= 0.0 else -1.0
	var fltRock: float = sin(minf(fltClock * 2.6, PI)) * 0.6
	nodBike.transform = Transform3D(Basis(Vector3.UP, -fltSide * 3.6 * smoothstep(0.0, 1.8, fltClock)), Vector3.ZERO) * _about(Vector3(FLT_LINE if fltSide > 0.0 else FLT_CHAIR, 0.0, 0.0), Basis(Vector3.FORWARD, fltSide * fltRock))
	_turn_wheels(fltSliding, 0.01)
	var fltRoll: float = minf(fltClock, 1.7) * clampf(vc3RiderSpeed.length() * 0.35 + 3.0, 3.0, 9.0)
	var trnBody: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-FLT_LINE, -0.6, 0.0))
	nodRider.global_transform = Transform3D(global_basis * Basis(Vector3.RIGHT, -fltRoll) * Basis(Vector3.FORWARD, fltSide * 1.2), vc3Rider) * trnBody
	var vc3Apart: Vector3 = global_basis * Vector3(-1.3, 0.0, 0.7) * smoothstep(0.0, 0.7, fltClock)
	trnBody.origin = Vector3(0.32, -0.5, -0.4)
	nodPassenger.global_transform = Transform3D(global_basis * Basis(Vector3.RIGHT, -fltRoll * 0.85) * Basis(Vector3.FORWARD, -fltSide), vc3Rider + vc3Apart) * trnBody
	if scnRider == null:
		_bend_rider(0.0)
	if scnPassenger == null:
		_fltAcross = 0.0
		_bend_passenger()


func set_seen_from_seat(bolSeat: bool) -> void:
	super(bolSeat)
	if _dicParts.has("ArmLeft"): # Low behind the screen, the driver sees only their hands.
		for strPart: String in ["ThighLeft", "ThighRight"]:
			(_dicParts[strPart] as MeshInstance3D).visible = not bolSeat


static func _about(vc3Point: Vector3, bscTurn: Basis) -> Transform3D:
	return Transform3D(bscTurn, vc3Point - bscTurn * vc3Point)


# ---------------------------------------------------------------- the placeholder driver and passenger

## The driver kneels, chest down behind the screen, and only moves a little.
func _bend_rider(fltDive: float) -> void:
	var fltDuck: float = _fltDuck * 0.07
	var vc3Hips: Vector3 = Vector3(FLT_LINE + _fltHang * 0.05, 0.62 + _fltStand * 0.05, 0.42)
	var vc3Chest: Vector3 = Vector3(FLT_LINE + _fltHang * 0.1, 0.78 - fltDuck + fltDive * 0.04, -0.06)
	var vc3Head: Vector3 = vc3Chest + Vector3(_fltHang * 0.04, 0.15 - fltDuck * 0.3, -0.22)
	_vc3Eyes = Vector3(FLT_LINE + _fltHang * 0.1, 0.98 - fltDuck * 0.6, -0.12)
	var arrHands: Array[Vector3] = []
	for fltOut: float in [-1.0, 1.0]:
		arrHands.append(VC3_BARS + Basis(Vector3.UP, _fltBarTurn) * (VC3_HOLD * Vector3(fltOut, 1.0, 1.0)))
	_lay("", [vc3Hips, vc3Chest, vc3Head, arrHands[0], arrHands[1], Vector3(FLT_LINE - 0.2, 0.3, 0.72), Vector3(FLT_LINE + 0.2, 0.3, 0.72)],
			[Vector3(FLT_LINE - 0.22, 0.3, 0.2), Vector3(FLT_LINE + 0.22, 0.3, 0.2)])


func _bend_passenger() -> void:
	var arrTo: Array = ARR_POSES[2] if _fltAcross > 0.0 else ARR_POSES[0]
	var fltShare: float = smoothstep(0.0, 1.0, absf(_fltAcross))
	var arrNow: Array[Vector3] = []
	for intJoint: int in ARR_POSES[1].size():
		arrNow.append((ARR_POSES[1][intJoint] as Vector3).lerp(arrTo[intJoint], fltShare))
	arrNow[0].y += _fltStand * 0.08
	arrNow[1].y += _fltStand * 0.06 - _fltDuck * 0.06 * (1.0 - fltShare)
	arrNow[2].y += _fltStand * 0.06 - _fltDuck * 0.08 * (1.0 - fltShare)
	var arrKnees: Array[Vector3] = []
	for intSide: int in 2: # Between the hips and the feet, bent forwards.
		arrKnees.append(arrNow[0].lerp(arrNow[5 + intSide], 0.45) + Vector3(-0.08 if intSide == 0 else 0.08, -0.04, -0.2 * (1.0 - fltShare * 0.6)))
	_lay("Mate", arrNow, arrKnees)


## Lays out a person's parts (strWho in front of their names): hips, chest, head, hands and feet, left ones first, and
## their knees.
func _lay(strWho: String, arrAt: Array[Vector3], arrKnees: Array[Vector3]) -> void:
	var vc3Along: Vector3 = (arrAt[1] - arrAt[0]).normalized()
	var vc3Side: Vector3 = vc3Along.cross(Vector3.UP).normalized() # To their right.
	(_dicParts[strWho + "Hips"] as Node3D).position = arrAt[0]
	_stretch(strWho + "Body", arrAt[0], arrAt[1])
	(_dicParts[strWho + "Hump"] as Node3D).position = arrAt[1].lerp(arrAt[0], 0.12) + Vector3(0.0, 0.1, 0.0)
	_stretch(strWho + "Neck", arrAt[1], arrAt[2])
	(_dicParts[strWho + "Head"] as Node3D).position = arrAt[2]
	(_dicParts[strWho + "Visor"] as Node3D).position = arrAt[2] + Vector3(0.0, 0.01, -0.075)
	for intSide: int in 2:
		var fltOut: float = -1.0 if intSide == 0 else 1.0
		var strSide: String = "Left" if intSide == 0 else "Right"
		var vc3Shoulder: Vector3 = arrAt[1] + vc3Side * fltOut * 0.18
		var vc3Hand: Vector3 = arrAt[3 + intSide]
		var vc3Elbow: Vector3 = (vc3Shoulder + vc3Hand) * 0.5 + vc3Side * fltOut * 0.09 + Vector3(0.0, -0.04, 0.0)
		_stretch(strWho + "Arm" + strSide, vc3Shoulder, vc3Elbow)
		_stretch(strWho + "Forearm" + strSide, vc3Elbow, vc3Hand)
		_stretch(strWho + "Thigh" + strSide, arrAt[0] + vc3Side * fltOut * 0.09, arrKnees[intSide])
		var vc3Foot: Vector3 = arrAt[5 + intSide]
		_stretch(strWho + "Shin" + strSide, arrKnees[intSide], vc3Foot)
		_stretch(strWho + "Boot" + strSide, vc3Foot, vc3Foot + Vector3(0.0, -0.05, 0.17))


# ---------------------------------------------------------------- the placeholder outfit

func _make_bike() -> Node3D:
	var nodRoot: Node3D = Node3D.new()
	nodRoot.name = "Outfit"
	var matPaint: StandardMaterial3D = _paint(_colour(0), 0.3)
	var matStripe: StandardMaterial3D = _paint(_colour(1), 0.35)
	var matDark: StandardMaterial3D = _paint(Color(0.1, 0.1, 0.11), 0.6)
	var matMetal: StandardMaterial3D = _paint(Color(0.55, 0.56, 0.58), 0.35)
	matMetal.metallic = 0.7
	# The floor, and the low nose over the front wheel.
	_add(nodRoot, "Floor", _box(Vector3(1.0, 0.05, 1.45)), Vector3(-0.32, 0.12, 0.38), matDark)
	_add(nodRoot, "Keel", _box(Vector3(0.5, 0.14, 1.7)), Vector3(FLT_LINE, 0.18, 0.2), matDark)
	var nodNose: MeshInstance3D = _add(nodRoot, "Nose", _wedge(Vector3(0.62, 0.62, 0.42), 0.3), Vector3(FLT_LINE, 0.38, -1.02), matPaint)
	nodNose.rotation.x = -PI * 0.5
	for fltOut: float in [-1.0, 1.0]:
		_add(nodRoot, "Side", _box(Vector3(0.05, 0.36, 1.0)), Vector3(FLT_LINE + fltOut * 0.3, 0.36, -0.28), matPaint)
		# (Shorter than the side: ends in one plane would flicker.)
		_add(nodRoot, "Stripe", _box(Vector3(0.066, 0.07, 0.96)), Vector3(FLT_LINE + fltOut * 0.3, 0.4, -0.28), matStripe)
	_add(nodRoot, "Cowl", _box(Vector3(0.6, 0.05, 0.42)), Vector3(FLT_LINE, 0.57, -0.98), matPaint).rotation.x = 0.12
	var matGlass: StandardMaterial3D = _paint(Color(0.35, 0.42, 0.5, 0.4), 0.05)
	matGlass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_add(nodRoot, "Screen", _box(Vector3(0.44, 0.26, 0.012)), Vector3(FLT_LINE, 0.68, -0.82), matGlass).rotation.x = -0.9
	_add(nodRoot, "Number", _box(Vector3(0.24, 0.2, 0.02)), Vector3(FLT_LINE, 0.36, -1.335), matStripe)
	_add(nodRoot, "Dash", _box(Vector3(0.18, 0.09, 0.03)), Vector3(FLT_LINE, 0.62, -0.8), matDark).rotation.x = -0.5
	# The engine under the driver, whose knees go in the trays beside it.
	_add(nodRoot, "Engine", _box(Vector3(0.24, 0.3, 0.55)), Vector3(FLT_LINE, 0.36, 0.05), matMetal)
	_add(nodRoot, "ChestPad", _box(Vector3(0.22, 0.08, 0.5)), Vector3(FLT_LINE, 0.56, 0.08), matDark)
	for fltOut: float in [-1.0, 1.0]:
		_add(nodRoot, "Tray", _box(Vector3(0.16, 0.05, 0.75)), Vector3(FLT_LINE + fltOut * 0.21, 0.22, 0.42), matDark)
	# The cover over the back wheel, which the passenger lies across.
	_add(nodRoot, "BackCover", _wedge(Vector3(0.36, 0.2, 0.72), 0.75), Vector3(FLT_LINE, 0.56, 0.86), matPaint)
	_add(nodRoot, "BackSide", _box(Vector3(0.04, 0.3, 0.66)), Vector3(FLT_LINE + 0.17, 0.36, 0.86), matPaint)
	_add(nodRoot, "TailLight", _box(Vector3(0.14, 0.06, 0.02)), _vc3Tail - Vector3(0.0, 0.002, 0.005), _paint(Color(0.8, 0.03, 0.03), 0.3)).rotation.x = -_fltTailTilt
	var nodPipe: MeshInstance3D = _add(nodRoot, "Exhaust", _tube(0.05, 0.5), Vector3(FLT_LINE + 0.26, 0.3, 0.82), matMetal)
	nodPipe.rotation.x = PI * 0.5
	# The chair: a small nose, the cover of its wheel and the handles.
	var nodChair: MeshInstance3D = _add(nodRoot, "ChairNose", _wedge(Vector3(0.62, 0.5, 0.24), 0.35), Vector3(-0.42, 0.24, -0.52), matPaint)
	nodChair.rotation.x = -PI * 0.5
	_add(nodRoot, "ChairSide", _box(Vector3(0.05, 0.16, 0.62)), Vector3(FLT_CHAIR - 0.16, 0.24, 0.02), matPaint)
	_add(nodRoot, "ChairGuard", _box(Vector3(0.24, 0.04, 0.56)), Vector3(FLT_CHAIR, 0.575, 0.42), matPaint)
	_add(nodRoot, "ChairStripe", _box(Vector3(0.08, 0.044, 0.565)), Vector3(FLT_CHAIR, 0.577, 0.42), matStripe)
	_handle(nodRoot, "HandleLeft", Vector3(-0.56, 0.14, 0.02), 0.27, matMetal)
	_handle(nodRoot, "HandleMiddle", Vector3(-0.06, 0.14, 0.0), 0.35, matMetal)
	var nodBack: Node3D = _wheel("BackWheel", 0.22, FLT_SMALL_WHEEL)
	nodBack.position = Vector3(FLT_LINE, FLT_SMALL_WHEEL, 0.85)
	nodRoot.add_child(nodBack)
	var nodSide: Node3D = _wheel("ChairWheel", 0.17, FLT_SMALL_WHEEL)
	nodSide.position = Vector3(FLT_CHAIR, FLT_SMALL_WHEEL, 0.42)
	nodRoot.add_child(nodSide)
	var nodBars: Node3D = Node3D.new()
	nodBars.name = "Bars"
	nodBars.position = VC3_BARS
	nodRoot.add_child(nodBars)
	for fltOut: float in [-1.0, 1.0]:
		_add(nodBars, "Grip", _tube(0.018, 0.2), Vector3(fltOut * 0.2, 0.0, 0.03), matDark).rotation.z = PI * 0.5
	var nodFront: Node3D = _wheel("FrontWheel", 0.17, FLT_SMALL_WHEEL)
	nodFront.position = Vector3(0.0, FLT_SMALL_WHEEL - VC3_BARS.y, -0.85 - VC3_BARS.z)
	nodBars.add_child(nodFront)
	return nodRoot


## A hoop to hold on to, standing on the floor here.
func _handle(nodRoot: Node3D, strName: String, vc3At: Vector3, fltHigh: float, matLook: Material) -> void:
	for fltAhead: float in [-0.07, 0.07]:
		_add(nodRoot, strName, _tube(0.013, fltHigh), vc3At + Vector3(0.0, fltHigh * 0.5, fltAhead), matLook)
	_add(nodRoot, strName + "Top", _tube(0.013, 0.166), vc3At + Vector3(0.0, fltHigh, 0.0), matLook).rotation.x = PI * 0.5
