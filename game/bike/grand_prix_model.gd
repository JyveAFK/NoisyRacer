class_name GrandPrixModel
extends KartModel
## The Grand Prix car you see for a MotorbikeController in that class: open wheels, wings at both ends, pods along its sides and
## a hoop over the driver, who lies low in it with only a helmet showing. It moves as KartModel does: the front wheels steer, the
## tail slides out, and a crash is a spin. Placeholder shapes built in code, in no real team's colours, or your own models.
##
## Drop it in: nothing to do. The controller makes one the first time it becomes a Grand Prix car, or uses one you put under it
## (beside the MotorbikeModel) to set scnBike and scnRider: KartModel says which names its nodes need.

const FLT_TYRE: float = 0.36
const VC3_FRONT_AT: Vector3 = Vector3(0.8, FLT_TYRE, -1.7)
const VC3_BACK_AT: Vector3 = Vector3(0.755, FLT_TYRE, 1.7)
const FLT_FRONT_WIDE: float = 0.3
const FLT_BACK_WIDE: float = 0.4


func _init() -> void:
	super()
	_intClass = MotorbikeController.Class.GRAND_PRIX
	_fltRadius = FLT_TYRE
	_vc3Front = VC3_FRONT_AT
	_vc3Back = VC3_BACK_AT
	_vc3Wheel = Vector3(0.0, 0.62, -0.42)
	_fltWheelBack = 1.3
	_fltWheelWide = 0.13
	_fltRolls = 0.008
	_fltDives = 0.006
	_fltSpinMost = 5.0
	vc3Lamp = Vector3(0.0, 0.37, -2.52)
	_vc3Tail = Vector3(0.0, 0.42, 2.44)
	_vc3TailSize = Vector3(0.08, 0.16, 0.02)
	_vc3Eyes = Vector3(0.0, 0.84, -0.1)


func _sits_inside() -> bool:
	return true


## Lying back, feet up in the nose.
func _bend_rider(fltDive: float) -> void:
	var fltOutwards: float = -_fltHang
	var vc3Chest: Vector3 = Vector3(fltOutwards * 0.01, 0.55, 0.12 - fltDive * 0.02)
	var vc3Head: Vector3 = Vector3(fltOutwards * 0.045, 0.78 + _fltStand * 0.02, 0.06 - fltDive * 0.04)
	_vc3Eyes = Vector3(vc3Head.x * 0.7, vc3Head.y + 0.05, vc3Head.z - 0.17)
	var bscTurned: Basis = Basis(Vector3.RIGHT, _fltWheelBack) * Basis(Vector3.UP, _fltBarTurn * 2.2)
	_lay("", [Vector3(0.0, 0.26, -0.12), vc3Chest, vc3Head, _vc3Wheel + bscTurned * Vector3(-_fltWheelWide, 0.0, 0.0), _vc3Wheel + bscTurned * Vector3(_fltWheelWide, 0.0, 0.0),
			Vector3(-0.08, 0.34, -1.05), Vector3(0.08, 0.34, -1.05)], [Vector3(-0.1, 0.42, -0.6), Vector3(0.1, 0.42, -0.6)])
	for strSide: String in ["Left", "Right"]: # Inside the nose, toes up.
		var vc3Heel: Vector3 = Vector3(-0.08 if strSide == "Left" else 0.08, 0.28, -1.06)
		_stretch("Boot" + strSide, vc3Heel, vc3Heel + Vector3(0.0, 0.14, -0.05))


## The post of the hoop stands right before the driver's eyes, who look past it with both; a screen has only one.
func set_seen_from_seat(bolSeat: bool) -> void:
	super(bolSeat)
	var nodPost: Node3D = nodBike.find_child("HoopPost", true, false) as Node3D
	if nodPost != null:
		nodPost.visible = not bolSeat


# ---------------------------------------------------------------- the placeholder car

func _make_bike() -> Node3D:
	var nodRoot: Node3D = Node3D.new()
	nodRoot.name = "GrandPrixCar"
	var matPaint: StandardMaterial3D = _paint(_colour(0), 0.25)
	var matStripe: StandardMaterial3D = _paint(_colour(1), 0.3)
	var matDark: StandardMaterial3D = _paint(Color(0.05, 0.05, 0.055), 0.5)
	var matMetal: StandardMaterial3D = _paint(Color(0.5, 0.51, 0.53), 0.35)
	matMetal.metallic = 0.7
	# The nose and the tub, down to the cockpit's floor where the driver sits, and the engine's cover behind them.
	_add(nodRoot, "Nose", _loft([
		Vector4(-2.56, 0.07, 0.24, 0.31), Vector4(-2.45, 0.11, 0.2, 0.36), Vector4(-2.0, 0.15, 0.2, 0.44), Vector4(-1.4, 0.21, 0.17, 0.56), Vector4(-0.8, 0.28, 0.12, 0.65), Vector4(-0.6, 0.31, 0.1, 0.66),
	]), Vector3.ZERO, matPaint)
	_add(nodRoot, "Tub", _loft([Vector4(-0.6, 0.31, 0.1, 0.5), Vector4(0.0, 0.34, 0.08, 0.48), Vector4(0.3, 0.34, 0.08, 0.5)]), Vector3.ZERO, matDark)
	_add(nodRoot, "Cover", _loft([
		Vector4(0.24, 0.19, 0.3, 0.99), Vector4(0.5, 0.2, 0.12, 0.99), Vector4(0.9, 0.18, 0.12, 0.86), Vector4(1.4, 0.14, 0.14, 0.66), Vector4(1.9, 0.1, 0.18, 0.5), Vector4(2.25, 0.07, 0.24, 0.42),
	], 3.0), Vector3.ZERO, matPaint)
	_add(nodRoot, "Intake", _loft([Vector4(0.232, 0.12, 0.84, 0.97), Vector4(0.26, 0.12, 0.84, 0.97)], 3.0), Vector3.ZERO, matDark)
	_add(nodRoot, "Fin", _box(Vector3(0.014, 0.3, 1.0)), Vector3(0.0, 0.72, 1.55), matPaint)
	_add(nodRoot, "NoseStripe", _loft([Vector4(-2.42, 0.045, 0.3, 0.372), Vector4(-2.0, 0.06, 0.38, 0.446), Vector4(-1.4, 0.08, 0.5, 0.566), Vector4(-0.8, 0.1, 0.6, 0.656), Vector4(-0.62, 0.1, 0.6, 0.666)], 6.0), Vector3.ZERO, matStripe)
	for fltOut: float in [-1.0, 1.0]:
		var strSide: String = "Left" if fltOut < 0.0 else "Right"
		# The cockpit's sides, up to the driver's shoulders.
		_add(nodRoot, "Shoulder", _loft([Vector4(-0.62, 0.05, 0.3, 0.655), Vector4(-0.2, 0.06, 0.2, 0.68), Vector4(0.32, 0.075, 0.2, 0.75), Vector4(0.62, 0.05, 0.2, 0.7)]), Vector3(fltOut * 0.265, 0.0, 0.0), matPaint)
		# The pods, with their mouths, and a stripe along each.
		_add(nodRoot, "Pod", _loft([Vector4(-0.42, 0.2, 0.3, 0.6), Vector4(-0.1, 0.24, 0.16, 0.61), Vector4(0.5, 0.22, 0.09, 0.52), Vector4(1.05, 0.14, 0.09, 0.32), Vector4(1.4, 0.07, 0.09, 0.18)]), Vector3(fltOut * 0.5, 0.0, 0.0), matPaint)
		_add(nodRoot, "Mouth", _loft([Vector4(-0.428, 0.16, 0.36, 0.56), Vector4(-0.4, 0.16, 0.36, 0.56)]), Vector3(fltOut * 0.5, 0.0, 0.0), matDark)
		_add(nodRoot, "PodStripe", _box(Vector3(0.012, 0.09, 0.62)), Vector3(fltOut * 0.737, 0.42, 0.1), matStripe).rotation = Vector3(0.1, fltOut * -0.02, 0.0)
		_add(nodRoot, "Mirror", _box(Vector3(0.15, 0.06, 0.05)), Vector3(fltOut * 0.52, 0.74, -0.5), matStripe)
		_bar(nodRoot, "MirrorArm", Vector3(fltOut * 0.28, 0.63, -0.46), Vector3(fltOut * 0.5, 0.73, -0.48), 0.009, matDark)
		# What holds the wheels.
		for fltHigh: float in [0.24, 0.42]:
			for fltAlong: float in [-0.22, 0.2]:
				_bar(nodRoot, "Arm", Vector3(fltOut * 0.16, fltHigh + 0.02, VC3_FRONT_AT.z + fltAlong), Vector3(fltOut * 0.68, fltHigh, VC3_FRONT_AT.z), 0.012, matDark)
				_bar(nodRoot, "Arm", Vector3(fltOut * 0.1, fltHigh, VC3_BACK_AT.z - 0.1 + fltAlong), Vector3(fltOut * 0.6, fltHigh, VC3_BACK_AT.z), 0.012, matDark)
		_bar(nodRoot, "Driveshaft", Vector3(fltOut * 0.1, FLT_TYRE, VC3_BACK_AT.z), Vector3(fltOut * 0.6, FLT_TYRE, VC3_BACK_AT.z), 0.03, matMetal)
		var nodFront: Node3D = _car_wheel("Front" + strSide, FLT_FRONT_WIDE, FLT_TYRE, _colour(1))
		nodFront.position = VC3_FRONT_AT * Vector3(fltOut, 1.0, 1.0)
		nodRoot.add_child(nodFront)
		var nodBack: Node3D = _car_wheel("Back" + strSide, FLT_BACK_WIDE, FLT_TYRE, _colour(1))
		nodBack.position = VC3_BACK_AT * Vector3(fltOut, 1.0, 1.0)
		nodRoot.add_child(nodBack)
		# The ends of the wings.
		_add(nodRoot, "FrontWingEnd", _box(Vector3(0.02, 0.2, 0.42)), Vector3(fltOut * 0.94, 0.18, -2.42), matPaint)
		_add(nodRoot, "BackWingEnd", _box(Vector3(0.02, 0.5, 0.46)), Vector3(fltOut * 0.52, 0.72, 2.4), matPaint)
		_bar(nodRoot, "WingPost", Vector3(fltOut * 0.09, 0.26, -2.42), Vector3(fltOut * 0.1, 0.13, -2.46), 0.018, matPaint)
		# The hoop over the driver, round from the post to behind their shoulders.
		var arrHoop: Array[Vector3] = [Vector3(0.0, 0.92, -0.46), Vector3(0.12, 0.925, -0.42), Vector3(0.22, 0.925, -0.28), Vector3(0.265, 0.915, -0.05), Vector3(0.27, 0.87, 0.2), Vector3(0.26, 0.72, 0.42)]
		for intPart: int in arrHoop.size() - 1:
			var vc3Out: Vector3 = Vector3(fltOut, 1.0, 1.0)
			_bar(nodRoot, "Hoop", arrHoop[intPart] * vc3Out, arrHoop[intPart + 1] * vc3Out, 0.026, matDark)
	_bar(nodRoot, "HoopPost", Vector3(0.0, 0.64, -0.68), Vector3(0.0, 0.92, -0.46), 0.018, matDark)
	# Under it all the floor, and the wings: each blade steeper than the one before it.
	_add(nodRoot, "Floor", _box(Vector3(1.5, 0.03, 2.7)), Vector3(0.0, 0.07, 0.15), matDark)
	_add(nodRoot, "Diffuser", _box(Vector3(1.0, 0.02, 0.6)), Vector3(0.0, 0.15, 1.95), matDark).rotation.x = -0.25
	for intBlade: int in 3:
		var fltBlade: float = float(intBlade)
		_add(nodRoot, "FrontWing", _box(Vector3(1.88, 0.014, 0.2)), Vector3(0.0, 0.11 + 0.045 * fltBlade, -2.52 + 0.13 * fltBlade), matStripe if intBlade == 2 else matPaint).rotation.x = -0.08 - 0.16 * fltBlade
	_add(nodRoot, "BackWing", _box(Vector3(1.03, 0.025, 0.3)), Vector3(0.0, 0.83, 2.33), matPaint).rotation.x = -0.16
	_add(nodRoot, "BackFlap", _box(Vector3(1.03, 0.018, 0.17)), Vector3(0.0, 0.92, 2.52), matStripe).rotation.x = -0.75
	_add(nodRoot, "LowWing", _box(Vector3(1.03, 0.018, 0.16)), Vector3(0.0, 0.5, 2.36), matDark).rotation.x = -0.25
	_bar(nodRoot, "BackWingPost", Vector3(0.0, 0.36, 2.1), Vector3(0.0, 0.83, 2.34), 0.022, matDark)
	_add(nodRoot, "TailLight", _box(Vector3(0.07, 0.15, 0.02)), Vector3(0.0, 0.42, 2.43), _paint(Color(0.8, 0.03, 0.03), 0.3))
	_bar(nodRoot, "TailBox", Vector3(0.0, 0.36, 2.2), Vector3(0.0, 0.38, 2.42), 0.05, matDark)
	_bar(nodRoot, "Exhaust", Vector3(0.0, 0.5, 1.9), Vector3(0.0, 0.52, 2.3), 0.045, matMetal)
	_add_steering_wheel(nodRoot, matDark, matMetal)
	return nodRoot
