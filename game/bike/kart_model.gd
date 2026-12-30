class_name KartModel
extends MotorbikeModel
## The racing go-kart you see for a MotorbikeController in its go-kart class: four small wheels, a low frame with a wide
## nose and pods along its sides, an engine beside the seat, and a driver whose arms follow the steering wheel. The tail
## slides out, and a crash is a spin with the driver still in the seat. Placeholder shapes built in code, or your own models.
##
## Drop it in: nothing to do. The controller makes one the first time it becomes a go-kart, or uses one you put under it
## (beside the MotorbikeModel) to set these:
##   scnBike    your kart: facing -Z, origin on the ground in its middle. Nodes with these names move if they are there:
##              FrontLeft and FrontRight (they roll and steer), BackLeft and BackRight, their own X being the axle, and
##              Bars, the steering wheel, which turns about its own Y.
##   scnRider   your driver: a skinned character (see SkinnedRider) that bends and steers as the placeholder does, or one without a
##              skeleton, sitting in it with the same origin, who moves as a whole. Left empty, the placeholder's arms
##              turn the wheel.

const FLT_FRONT_WHEEL: float = 0.13
const FLT_BACK_WHEEL: float = 0.14
const VC3_FRONT: Vector3 = Vector3(0.56, FLT_FRONT_WHEEL, -0.55)
const VC3_BACK: Vector3 = Vector3(0.58, FLT_BACK_WHEEL, 0.5)
## The middle of the steering wheel, how far it lies back (radians), and its size.
const VC3_WHEEL: Vector3 = Vector3(0.0, 0.5, -0.17)
const FLT_WHEEL_BACK: float = 0.95
const FLT_WHEEL_WIDE: float = 0.15
## Spinning, it turns this much for each metre it slides (radians), but no faster than the second (radians a second).
const FLT_SPIN: float = 0.45
const FLT_SPIN_MOST: float = 8.0
## The corners of a body's outline seen from the front (_loft()).
const INT_ROUND: int = 20

## Where its front and back wheels are, the middle of the steering wheel, how far that lies back and its size. The cars that
## extend this set their own.
var _vc3Front: Vector3 = VC3_FRONT
var _vc3Back: Vector3 = VC3_BACK
var _vc3Wheel: Vector3 = VC3_WHEEL
var _fltWheelBack: float = FLT_WHEEL_BACK
var _fltWheelWide: float = FLT_WHEEL_WIDE
## How much it rolls outwards in the hardest bends, and how much its nose dips under the brakes (radians).
var _fltRolls: float = 0.03
var _fltDives: float = 0.0
## Spinning, no faster than this (radians a second).
var _fltSpinMost: float = FLT_SPIN_MOST
var _arrFront: Array[Node3D] = []
var _fltSpun: float = 0.0
var _fltSpinClock: float = 0.0


func _init() -> void:
	bolLeans = false
	_intClass = MotorbikeController.Class.KART
	_fltRadius = FLT_BACK_WHEEL
	vc3Lamp = Vector3(0.0, 0.41, -0.83)
	_vc3Tail = Vector3(0.0, 0.27, 0.8)
	_vc3TailSize = Vector3(0.2, 0.05, 0.02)
	_vc3Eyes = Vector3(0.0, 0.8, 0.12)


func _build() -> void:
	super()
	_arrFront.clear()
	for strWheel: String in ["FrontLeft", "FrontRight", "BackLeft", "BackRight"]:
		var nodWheel: Node3D = nodBike.find_child(strWheel, true, false) as Node3D
		if nodWheel == null:
			continue
		_arrWheels.append(nodWheel)
		if strWheel.begins_with("Front"):
			_arrFront.append(nodWheel)
	if _bends():
		_bend_rider(0.0)


## As MotorbikeModel's, but lean is how hard it turns (radians, as a bike would lean), and there may be two more: slide
## and camber (radians). A ghost has not noted those: the slide is then worked out from the lean.
func pose(dicNow: Dictionary, fltDelta: float) -> void:
	var fltLean: float = float(dicNow.lean)
	var fltEase: float = 1.0 - exp(-9.0 * fltDelta)
	_fltSpun = 0.0
	_fltSpinClock = 0.0
	_fltHang = lerpf(_fltHang, clampf(fltLean / 1.1, -1.0, 1.0), fltEase)
	_fltStand = lerpf(_fltStand, 1.0 if bool(dicNow.air) else 0.0, fltEase)
	var fltSlide: float = float(dicNow.get("slide", fltLean * 0.1))
	# It hardly rolls, outwards, on the wheels on that side.
	var fltRoll: float = -_fltHang * _fltRolls
	var vc3Edge: Vector3 = Vector3(_vc3Back.x * signf(fltRoll), 0.0, 0.0)
	var trnRoad: Transform3D = Transform3D(Basis(Vector3.RIGHT, float(dicNow.slope)) * Basis(Vector3.FORWARD, float(dicNow.get("camber", 0.0))), Vector3.ZERO)
	var trnTip: Transform3D = _about(Vector3(0.0, 0.0, _vc3Back.z), Basis(Vector3.RIGHT, float(dicNow.wheelie) - float(dicNow.dive) * _fltDives))
	var trnSlide: Transform3D = _about(Vector3(0.0, 0.0, _vc3Front.z), Basis(Vector3.UP, -fltSlide))
	nodBike.transform = trnRoad * trnSlide * trnTip * _about(vc3Edge, Basis(Vector3.FORWARD, fltRoll))
	nodRider.transform = nodBike.transform * Transform3D(Basis.IDENTITY, Vector3.DOWN * float(dicNow.dip) * 0.2)
	_turn_wheels(float(dicNow.speed), fltDelta)
	# Turned out of the bend a little while the tail is out. The steering wheel turns further than the wheels on the road.
	var fltTurn: float = -float(dicNow.steer) * lerpf(0.5, 0.12, clampf(absf(float(dicNow.speed)) / 25.0, 0.0, 1.0)) + fltSlide * 0.6
	_fltBarTurn = lerpf(_fltBarTurn, fltTurn, fltEase)
	_steer()
	if bolHeadlight:
		_aim_beams(fltLean * 0.4, float(dicNow.slope) + float(dicNow.wheelie))
	if _bends():
		_bend_rider(float(dicNow.dive))
		_follow()


## (Someone with a longer back than the placeholder's sits higher.)
func eyes() -> Vector3:
	if _dicSkinned.has("") and not _sits_inside():
		return nodRider.global_transform * (_dicSkinned[""] as SkinnedRider).eyes()
	return super()


func _steer() -> void:
	for nodWheel: Node3D in _arrFront:
		nodWheel.rotation.y = _fltBarTurn
	if _nodBars != null:
		_nodBars.basis = _bscBars * Basis(Vector3.UP, _fltBarTurn * 2.2)


## The crash: round and round as long as it slides, with the driver holding on.
func pose_crash(fltClock: float, fltSliding: float, _vc3Rider: Vector3, _vc3RiderSpeed: Vector3, fltLean: float) -> void:
	if fltClock < _fltSpinClock:
		_fltSpun = 0.0
		_fltSpinClock = 0.0
	var fltDelta: float = fltClock - _fltSpinClock
	_fltSpinClock = fltClock
	_fltSpun += minf(fltSliding * FLT_SPIN, _fltSpinMost) * fltDelta
	var fltSide: float = 1.0 if fltLean >= 0.0 else -1.0
	nodBike.transform = Transform3D(Basis(Vector3.UP, fltSide * _fltSpun) * Basis(Vector3.FORWARD, fltSide * minf(fltSliding * 0.006, 0.08)), Vector3.ZERO)
	nodRider.transform = nodBike.transform
	_fltBarTurn = lerpf(_fltBarTurn, fltSide * 0.4, 1.0 - exp(-6.0 * fltDelta))
	_steer()
	if _bends():
		_fltHang = lerpf(_fltHang, 0.0, 1.0 - exp(-3.0 * fltDelta))
		_bend_rider(0.0)
		_follow()


# ---------------------------------------------------------------- the placeholder driver

## Sitting back with their legs out in front, pressed outwards in a bend and forwards by the brakes.
func _bend_rider(fltDive: float) -> void:
	var fltOutwards: float = -_fltHang
	var vc3Hips: Vector3 = Vector3(0.0, 0.2 + _fltStand * 0.03, 0.28)
	var vc3Chest: Vector3 = Vector3(fltOutwards * 0.04, 0.57 + _fltStand * 0.04, 0.38 - fltDive * 0.06)
	var vc3Head: Vector3 = vc3Chest + Vector3(fltOutwards * 0.05, 0.24, -0.06 - fltDive * 0.04)
	_vc3Eyes = Vector3(vc3Head.x * 0.7, vc3Head.y - 0.01, vc3Head.z - 0.2)
	var bscTurned: Basis = Basis(Vector3.RIGHT, _fltWheelBack) * Basis(Vector3.UP, _fltBarTurn * 2.2)
	var vc3Left: Vector3 = _vc3Wheel + bscTurned * Vector3(-_fltWheelWide, 0.0, 0.0)
	var vc3Right: Vector3 = _vc3Wheel + bscTurned * Vector3(_fltWheelWide, 0.0, 0.0)
	_lay("", [vc3Hips, vc3Chest, vc3Head, vc3Left, vc3Right, Vector3(-0.17, 0.2, -0.56), Vector3(0.17, 0.2, -0.56)],
			[Vector3(-0.21, 0.4, -0.16), Vector3(0.21, 0.4, -0.16)])
	for strSide: String in ["Left", "Right"]: # Toes up, on the pedals.
		var vc3Heel: Vector3 = Vector3(-0.17 if strSide == "Left" else 0.17, 0.15, -0.58)
		_stretch("Boot" + strSide, vc3Heel, vc3Heel + Vector3(0.0, 0.2, -0.08))


# ---------------------------------------------------------------- the placeholder kart

func _make_bike() -> Node3D:
	var nodRoot: Node3D = Node3D.new()
	nodRoot.name = "Kart"
	var matPaint: StandardMaterial3D = _paint(_colour(0), 0.3)
	var matStripe: StandardMaterial3D = _paint(_colour(1), 0.35)
	var matDark: StandardMaterial3D = _paint(Color(0.09, 0.09, 0.1), 0.6)
	var matMetal: StandardMaterial3D = _paint(Color(0.55, 0.56, 0.58), 0.35)
	matMetal.metallic = 0.7
	# The floor between the rails of the frame, and the axles.
	_add(nodRoot, "Floor", _box(Vector3(0.62, 0.02, 1.0)), Vector3(0.0, 0.06, -0.22), matDark)
	for fltOut: float in [-1.0, 1.0]:
		_add(nodRoot, "Rail", _tube(0.018, 1.3), Vector3(fltOut * 0.33, 0.075, -0.07), matMetal).rotation.x = PI * 0.5
	_add(nodRoot, "BackAxle", _tube(0.022, VC3_BACK.x * 2.0), Vector3(0.0, VC3_BACK.y, VC3_BACK.z), matMetal).rotation.z = PI * 0.5
	_add(nodRoot, "FrontAxle", _tube(0.018, VC3_FRONT.x * 2.0), Vector3(0.0, VC3_FRONT.y - 0.01, VC3_FRONT.z), matMetal).rotation.z = PI * 0.5
	# The nose, the pods and the bumper.
	var nodNose: MeshInstance3D = _add(nodRoot, "Nose", _wedge(Vector3(1.16, 0.26, 0.2), 0.72), Vector3(0.0, 0.15, -0.84), matPaint)
	nodNose.rotation.x = -PI * 0.5
	_add(nodRoot, "NoseStripe", _box(Vector3(0.3, 0.012, 0.19)), Vector3(0.0, 0.246, -0.82), matStripe).rotation.x = -0.13
	_add(nodRoot, "Panel", _box(Vector3(0.28, 0.24, 0.02)), Vector3(0.0, 0.38, -0.62), matPaint).rotation.x = -0.75
	_add(nodRoot, "Number", _box(Vector3(0.18, 0.15, 0.024)), Vector3(0.0, 0.381, -0.621), matStripe).rotation.x = -0.75
	for fltOut: float in [-1.0, 1.0]:
		_add(nodRoot, "Pod", _box(Vector3(0.22, 0.15, 0.62)), Vector3(fltOut * 0.56, 0.16, -0.02), matPaint)
		_add(nodRoot, "PodStripe", _box(Vector3(0.226, 0.035, 0.56)), Vector3(fltOut * 0.56, 0.17, -0.02), matStripe)
	_add(nodRoot, "Bumper", _box(Vector3(1.24, 0.12, 0.07)), Vector3(0.0, 0.17, 0.74), matDark)
	_add(nodRoot, "TailLight", _box(Vector3(0.18, 0.04, 0.02)), Vector3(0.0, 0.27, 0.79), _paint(Color(0.8, 0.03, 0.03), 0.3))
	_add(nodRoot, "TailPlate", _box(Vector3(0.26, 0.12, 0.03)), Vector3(0.0, 0.27, 0.768), matDark)
	# The seat, the engine and its pipe on the right, the tank between the knees, and the pedals.
	_add(nodRoot, "Seat", _box(Vector3(0.38, 0.05, 0.34)), Vector3(0.0, 0.1, 0.24), matDark)
	_add(nodRoot, "SeatBack", _box(Vector3(0.38, 0.46, 0.04)), Vector3(0.0, 0.31, 0.5), matDark).rotation.x = 0.28
	for fltOut: float in [-1.0, 1.0]:
		_add(nodRoot, "SeatSide", _box(Vector3(0.03, 0.2, 0.34)), Vector3(fltOut * 0.19, 0.2, 0.3), matDark)
	_add(nodRoot, "Engine", _box(Vector3(0.2, 0.2, 0.22)), Vector3(0.36, 0.22, 0.36), matMetal)
	_add(nodRoot, "Cylinder", _tube(0.07, 0.16), Vector3(0.36, 0.39, 0.34), matDark)
	_add(nodRoot, "Radiator", _box(Vector3(0.05, 0.28, 0.24)), Vector3(-0.35, 0.29, 0.2), matMetal)
	var nodPipe: MeshInstance3D = _add(nodRoot, "Exhaust", _tube(0.05, 0.5), Vector3(0.36, 0.3, 0.66), matMetal)
	nodPipe.rotation.x = PI * 0.5
	_add(nodRoot, "Tank", _box(Vector3(0.2, 0.15, 0.26)), Vector3(0.0, 0.15, -0.28), matStripe)
	for fltOut: float in [-1.0, 1.0]:
		_add(nodRoot, "Pedal", _box(Vector3(0.05, 0.16, 0.015)), Vector3(fltOut * 0.17, 0.22, -0.68), matMetal).rotation.x = -0.3
		var strSide: String = "Left" if fltOut < 0.0 else "Right"
		var nodFront: Node3D = _kart_wheel("Front" + strSide, 0.13, FLT_FRONT_WHEEL)
		nodFront.position = VC3_FRONT * Vector3(fltOut, 1.0, 1.0)
		nodRoot.add_child(nodFront)
		var nodBack: Node3D = _kart_wheel("Back" + strSide, 0.21, FLT_BACK_WHEEL)
		nodBack.position = VC3_BACK * Vector3(fltOut, 1.0, 1.0)
		nodRoot.add_child(nodBack)
	_add_steering_wheel(nodRoot, matDark, matMetal)
	return nodRoot


## The steering wheel on its column.
func _add_steering_wheel(nodRoot: Node3D, matDark: Material, matMetal: Material) -> void:
	var nodColumn: MeshInstance3D = _add(nodRoot, "Column", _tube(0.014, 0.5), _vc3Wheel - Basis(Vector3.RIGHT, _fltWheelBack).y * 0.25, matMetal)
	nodColumn.rotation.x = _fltWheelBack
	var nodBars: Node3D = Node3D.new()
	nodBars.name = "Bars"
	nodBars.position = _vc3Wheel
	nodBars.rotation.x = _fltWheelBack
	nodRoot.add_child(nodBars)
	var mshRim: TorusMesh = TorusMesh.new()
	mshRim.outer_radius = _fltWheelWide + 0.015
	mshRim.inner_radius = _fltWheelWide - 0.015
	mshRim.rings = 24
	mshRim.ring_segments = 8
	_add(nodBars, "Rim", mshRim, Vector3.ZERO, matDark)
	_add(nodBars, "Spokes", _box(Vector3(_fltWheelWide * 2.0, 0.01, 0.03)), Vector3.ZERO, matMetal)
	_add(nodBars, "Display", _box(Vector3(0.1, 0.03, 0.06)), Vector3(0.0, 0.01, -0.02), matDark)


## A smooth body through these outlines, from front to back: each is where it is along the car (z), half its width, its underside and its
## top (m). fltSquare is how square the outlines are: 2 is an oval, 8 nearly a box.
static func _loft(arrOutlines: Array[Vector4], fltSquare: float = 4.0) -> ArrayMesh:
	var stShape: SurfaceTool = SurfaceTool.new()
	stShape.begin(Mesh.PRIMITIVE_TRIANGLES)
	stShape.set_smooth_group(0)
	for intOutline: int in arrOutlines.size() - 1:
		for intCorner: int in INT_ROUND:
			var arrAt: Array[Vector3] = [
				_on_outline(arrOutlines[intOutline], intCorner, fltSquare), _on_outline(arrOutlines[intOutline], intCorner + 1, fltSquare),
				_on_outline(arrOutlines[intOutline + 1], intCorner + 1, fltSquare), _on_outline(arrOutlines[intOutline + 1], intCorner, fltSquare),
			]
			for intPoint: int in [0, 2, 1, 0, 3, 2]:
				stShape.add_vertex(arrAt[intPoint])
	stShape.set_smooth_group(-1)
	for bolFront: bool in [true, false]: # The two ends, flat.
		var vc4End: Vector4 = arrOutlines[0] if bolFront else arrOutlines[-1]
		for intCorner: int in INT_ROUND:
			stShape.add_vertex(Vector3(0.0, (vc4End.z + vc4End.w) * 0.5, vc4End.x))
			stShape.add_vertex(_on_outline(vc4End, intCorner + (0 if bolFront else 1), fltSquare))
			stShape.add_vertex(_on_outline(vc4End, intCorner + (1 if bolFront else 0), fltSquare))
	stShape.generate_normals()
	return stShape.commit()


static func _on_outline(vc4At: Vector4, intCorner: int, fltSquare: float) -> Vector3:
	var fltTurn: float = TAU * float(intCorner % INT_ROUND) / float(INT_ROUND)
	var vc2Way: Vector2 = Vector2(cos(fltTurn), sin(fltTurn))
	var vc2Out: Vector2 = Vector2(signf(vc2Way.x) * pow(absf(vc2Way.x), 2.0 / fltSquare), signf(vc2Way.y) * pow(absf(vc2Way.y), 2.0 / fltSquare))
	return Vector3(vc2Out.x * vc4At.y, lerpf(vc4At.z, vc4At.w, vc2Out.y * 0.5 + 0.5), vc4At.x)


## A round bar from one place to another.
static func _bar(nodParent: Node3D, strName: String, vc3A: Vector3, vc3B: Vector3, fltRadius: float, matLook: Material) -> MeshInstance3D:
	var nodBar: MeshInstance3D = _add(nodParent, strName, _tube(fltRadius, vc3A.distance_to(vc3B)), (vc3A + vc3B) * 0.5, matLook)
	var vc3Up: Vector3 = (vc3B - vc3A).normalized()
	var vc3Side: Vector3 = vc3Up.cross(Vector3.BACK if absf(vc3Up.z) < 0.9 else Vector3.RIGHT).normalized()
	nodBar.basis = Basis(vc3Side, vc3Up, vc3Side.cross(vc3Up))
	return nodBar


## A racing car's wheel: smooth, with a coloured ring on each side of the tyre and arms that show it rolling.
func _car_wheel(strName: String, fltWide: float, fltRadius: float, colRing: Color) -> Node3D:
	var nodWheel: Node3D = Node3D.new()
	nodWheel.name = strName
	_add(nodWheel, "Tyre", _tube(fltRadius, fltWide), Vector3.ZERO, _paint(Color(0.045, 0.045, 0.05), 0.85)).rotation.z = PI * 0.5
	_add(nodWheel, "Ring", _tube(fltRadius * 0.86, fltWide + 0.006), Vector3.ZERO, _paint(colRing, 0.5)).rotation.z = PI * 0.5
	_add(nodWheel, "Wall", _tube(fltRadius * 0.81, fltWide + 0.01), Vector3.ZERO, _paint(Color(0.045, 0.045, 0.05), 0.85)).rotation.z = PI * 0.5
	_add(nodWheel, "Rim", _tube(fltRadius * 0.66, fltWide + 0.014), Vector3.ZERO, _paint(Color(0.16, 0.16, 0.18), 0.4)).rotation.z = PI * 0.5
	var matArm: StandardMaterial3D = _paint(Color(0.62, 0.63, 0.66), 0.35)
	for intArm: int in 5:
		var nodArm: MeshInstance3D = _add(nodWheel, "Arm", _box(Vector3(fltWide + 0.022, fltRadius * 0.6, 0.045)), Vector3.ZERO, matArm)
		nodArm.basis = Basis(Vector3.RIGHT, TAU * float(intArm) / 5.0)
		nodArm.position = nodArm.basis.y * fltRadius * 0.33
	return nodWheel


## Small, wide and smooth, with a hub whose arms show it rolling.
func _kart_wheel(strName: String, fltWide: float, fltRadius: float) -> Node3D:
	var nodWheel: Node3D = Node3D.new()
	nodWheel.name = strName
	_add(nodWheel, "Tyre", _tube(fltRadius, fltWide), Vector3.ZERO, _paint(Color(0.05, 0.05, 0.055), 0.85)).rotation.z = PI * 0.5
	var matRim: StandardMaterial3D = _paint(Color(0.75, 0.62, 0.2), 0.3)
	for intArm: int in 3:
		_add(nodWheel, "Arm", _box(Vector3(fltWide + 0.01, fltRadius * 1.2, 0.03)), Vector3.ZERO, matRim).rotation.x = PI * float(intArm) / 3.0
	return nodWheel
