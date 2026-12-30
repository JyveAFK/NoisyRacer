class_name StockCarModel
extends KartModel
## The stock car you see for a MotorbikeController in that class: a big closed American saloon made for racing on ovals, with a spoiler
## on the boot, numbers on the doors and roof, and the driver behind the glass on the left. It moves as KartModel does, and rolls and
## dives more, as it is heavy. Placeholder shapes built in code, like no real make or team, or your own models.
##
## Drop it in: nothing to do. The controller makes one the first time it becomes a stock car, or uses one you put under it
## (beside the MotorbikeModel) to set scnBike and scnRider: KartModel says which names its nodes need.

const FLT_TYRE: float = 0.355
const FLT_TYRE_WIDE: float = 0.3
const VC3_FRONT_AT: Vector3 = Vector3(0.86, FLT_TYRE, -1.395)
const VC3_BACK_AT: Vector3 = Vector3(0.86, FLT_TYRE, 1.395)
## How far left of the middle the driver sits (m).
const FLT_SEAT: float = -0.36


func _init() -> void:
	super()
	_intClass = MotorbikeController.Class.STOCK_CAR
	_fltRadius = FLT_TYRE
	_vc3Front = VC3_FRONT_AT
	_vc3Back = VC3_BACK_AT
	_vc3Wheel = Vector3(FLT_SEAT, 0.94, -0.2)
	_fltWheelBack = 1.15
	_fltWheelWide = 0.17
	_fltRolls = 0.045
	_fltDives = 0.022
	_fltSpinMost = 3.6
	vc3Lamp = Vector3(0.0, 0.6, -2.43)
	_vc3Tail = Vector3(0.0, 0.72, 2.47)
	_vc3TailSize = Vector3(1.4, 0.07, 0.02)
	_vc3Eyes = Vector3(FLT_SEAT, 1.13, 0.1)


func _sits_inside() -> bool:
	return true


## Sitting up in the seat on the left, the legs out of sight.
func _bend_rider(fltDive: float) -> void:
	var fltOutwards: float = -_fltHang
	var vc3Chest: Vector3 = Vector3(FLT_SEAT + fltOutwards * 0.02, 0.84, 0.36 - fltDive * 0.03)
	var vc3Head: Vector3 = Vector3(FLT_SEAT + fltOutwards * 0.05, 1.1 + _fltStand * 0.02, 0.29 - fltDive * 0.05)
	_vc3Eyes = Vector3(vc3Head.x, vc3Head.y + 0.03, vc3Head.z - 0.17)
	var bscTurned: Basis = Basis(Vector3.RIGHT, _fltWheelBack) * Basis(Vector3.UP, _fltBarTurn * 2.2)
	_lay("", [Vector3(FLT_SEAT, 0.45, 0.3), vc3Chest, vc3Head, _vc3Wheel + bscTurned * Vector3(-_fltWheelWide, 0.0, 0.0), _vc3Wheel + bscTurned * Vector3(_fltWheelWide, 0.0, 0.0),
			Vector3(FLT_SEAT - 0.12, 0.35, -0.62), Vector3(FLT_SEAT + 0.12, 0.35, -0.62)], [Vector3(FLT_SEAT - 0.14, 0.62, -0.2), Vector3(FLT_SEAT + 0.14, 0.62, -0.2)])


## From inside the roof lining and the tinted glass would only be in the way.
func set_seen_from_seat(bolSeat: bool) -> void:
	super(bolSeat)
	var nodGlass: Node3D = nodBike.find_child("Glass", true, false) as Node3D
	if nodGlass != null:
		nodGlass.visible = not bolSeat


# ---------------------------------------------------------------- the placeholder car

func _make_bike() -> Node3D:
	var nodRoot: Node3D = Node3D.new()
	nodRoot.name = "StockCar"
	var matPaint: StandardMaterial3D = _paint(_colour(0), 0.22)
	var matStripe: StandardMaterial3D = _paint(_colour(1), 0.3)
	var matDark: StandardMaterial3D = _paint(Color(0.05, 0.05, 0.055), 0.6)
	var matMetal: StandardMaterial3D = _paint(Color(0.5, 0.51, 0.53), 0.35)
	matMetal.metallic = 0.7
	var matGlass: StandardMaterial3D = _paint(Color(0.08, 0.1, 0.12, 0.55), 0.05)
	matGlass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# The body up to the windows, and a stripe along the bonnet, the roof and the boot.
	_add(nodRoot, "Body", _loft([
		Vector4(-2.44, 0.8, 0.2, 0.56), Vector4(-2.36, 0.9, 0.15, 0.64), Vector4(-2.05, 0.97, 0.13, 0.72), Vector4(-1.4, 0.99, 0.13, 0.81), Vector4(-0.8, 1.0, 0.13, 0.87), Vector4(0.0, 1.0, 0.13, 0.89),
		Vector4(0.9, 1.0, 0.13, 0.91), Vector4(1.5, 0.99, 0.14, 0.93), Vector4(2.1, 0.97, 0.17, 0.92), Vector4(2.38, 0.92, 0.22, 0.89), Vector4(2.46, 0.86, 0.3, 0.82),
	], 6.0), Vector3.ZERO, matPaint)
	for fltOut: float in [-0.3, 0.3]:
		_add(nodRoot, "Stripe", _loft([Vector4(-2.36, 0.13, 0.5, 0.648), Vector4(-2.05, 0.13, 0.6, 0.728), Vector4(-1.4, 0.13, 0.7, 0.818), Vector4(-0.86, 0.13, 0.7, 0.872)], 12.0), Vector3(fltOut, 0.0, 0.0), matStripe)
		_add(nodRoot, "BootStripe", _loft([Vector4(1.42, 0.13, 0.8, 0.936), Vector4(1.6, 0.13, 0.8, 0.937), Vector4(2.1, 0.13, 0.8, 0.928), Vector4(2.36, 0.13, 0.8, 0.9)], 12.0), Vector3(fltOut, 0.0, 0.0), matStripe)
	# The glass all round, and the roof on its pillars.
	_add(nodRoot, "Glass", _loft([Vector4(-0.84, 0.76, 0.8, 0.88), Vector4(-0.12, 0.66, 0.8, 1.27), Vector4(0.62, 0.66, 0.8, 1.29), Vector4(1.42, 0.74, 0.8, 0.95)], 7.0), Vector3.ZERO, matGlass)
	_add(nodRoot, "Roof", _loft([Vector4(-0.14, 0.62, 1.262, 1.29), Vector4(0.2, 0.665, 1.265, 1.325), Vector4(0.5, 0.665, 1.265, 1.325), Vector4(0.68, 0.62, 1.262, 1.29)], 7.0), Vector3.ZERO, matPaint)
	_add(nodRoot, "Dash", _box(Vector3(1.24, 0.1, 0.25)), Vector3(0.0, 0.9, -0.5), matDark)
	_add(nodRoot, "Seat", _loft([Vector4(0.46, 0.24, 0.5, 1.12), Vector4(0.54, 0.24, 0.5, 1.12)]), Vector3(FLT_SEAT, 0.0, 0.0), matDark)
	for fltOut: float in [-1.0, 1.0]:
		var strSide: String = "Left" if fltOut < 0.0 else "Right"
		_bar(nodRoot, "FrontPillar", Vector3(fltOut * 0.75, 0.86, -0.82), Vector3(fltOut * 0.63, 1.28, -0.1), 0.028, matPaint)
		_bar(nodRoot, "MiddlePillar", Vector3(fltOut * 0.76, 0.88, 0.5), Vector3(fltOut * 0.65, 1.28, 0.44), 0.03, matPaint)
		_bar(nodRoot, "BackPillar", Vector3(fltOut * 0.76, 0.9, 1.36), Vector3(fltOut * 0.64, 1.28, 0.6), 0.055, matPaint)
		_bar(nodRoot, "Cage", Vector3(fltOut * 0.6, 0.86, 0.62), Vector3(-fltOut * 0.6, 1.24, 0.6), 0.02, matMetal)
		# Dark arches, and the wheels a little proud of them.
		for vc3Hub: Vector3 in [VC3_FRONT_AT, VC3_BACK_AT]:
			_add(nodRoot, "Arch", _tube(0.43, 0.1), Vector3(fltOut * 0.957, FLT_TYRE + 0.03, vc3Hub.z), matDark).rotation.z = PI * 0.5
		var nodFront: Node3D = _car_wheel("Front" + strSide, FLT_TYRE_WIDE, FLT_TYRE, _colour(1))
		nodFront.position = VC3_FRONT_AT * Vector3(fltOut, 1.0, 1.0)
		nodRoot.add_child(nodFront)
		var nodBack: Node3D = _car_wheel("Back" + strSide, FLT_TYRE_WIDE, FLT_TYRE, _colour(1))
		nodBack.position = VC3_BACK_AT * Vector3(fltOut, 1.0, 1.0)
		nodRoot.add_child(nodBack)
		_add_number(nodRoot, Transform3D(Basis(Vector3.UP, fltOut * PI * 0.5), Vector3(fltOut * 1.002, 0.54, 0.05)), 0.5, matStripe)
		_add(nodRoot, "Skirt", _box(Vector3(0.02, 0.07, 1.8)), Vector3(fltOut * 0.985, 0.15, 0.0), matStripe)
		_add(nodRoot, "Lamp", _box(Vector3(0.36, 0.12, 0.05)), Vector3(fltOut * 0.6, 0.55, -2.4), _paint(Color(0.85, 0.87, 0.9), 0.15)).rotation.y = fltOut * -0.25
	_add_number(nodRoot, Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 1.327, 0.34)), 0.55, matStripe)
	# Both ends: the grille and the splitter, the spoiler, the lights and the pipes on the right.
	_add(nodRoot, "Grille", _box(Vector3(0.95, 0.12, 0.04)), Vector3(0.0, 0.34, -2.43), matDark)
	_add(nodRoot, "Splitter", _box(Vector3(1.84, 0.025, 0.4)), Vector3(0.0, 0.11, -2.3), matDark)
	_add(nodRoot, "Spoiler", _box(Vector3(1.62, 0.2, 0.014)), Vector3(0.0, 1.0, 2.37), matStripe).rotation.x = 0.5
	_add(nodRoot, "TailLight", _box(Vector3(1.4, 0.06, 0.02)), Vector3(0.0, 0.72, 2.46), _paint(Color(0.8, 0.03, 0.03), 0.3))
	_add(nodRoot, "TailPanel", _box(Vector3(1.3, 0.16, 0.02)), Vector3(0.0, 0.42, 2.46), matDark)
	for fltAlong: float in [0.72, 0.82]:
		_bar(nodRoot, "Exhaust", Vector3(0.8, 0.13, fltAlong), Vector3(1.03, 0.13, fltAlong), 0.035, matMetal)
	_add_steering_wheel(nodRoot, matDark, matMetal)
	return nodRoot


## A 7 made of two bars, this high (m), lying in trnAt's x and y.
static func _add_number(nodRoot: Node3D, trnAt: Transform3D, fltHigh: float, matLook: Material) -> void:
	var nodNumber: Node3D = Node3D.new()
	nodNumber.name = "Number"
	nodNumber.transform = trnAt
	nodRoot.add_child(nodNumber)
	_add(nodNumber, "Top", _box(Vector3(fltHigh * 0.66, fltHigh * 0.2, 0.016)), Vector3(0.0, fltHigh * 0.4, 0.0), matLook)
	_add(nodNumber, "Down", _box(Vector3(fltHigh * 0.21, fltHigh * 0.9, 0.012)), Vector3(fltHigh * 0.04, -fltHigh * 0.03, 0.0), matLook).rotation.z = -0.42
