class_name TrolleyModel
extends MotorbikeModel
## The shopping trolley with an engine that you see for a MotorbikeController in its trolley class: a wire basket full of shopping on
## four small wheels, an engine on the tray below, and a rider who stands on the rail at the back, holds the handle, and hangs
## out to the inside of a bend to keep it down. It goes up on two wheels when it is turned too hard, one front wheel does as it likes
## (TrolleyWheel), and in a crash it lies on its side and the shopping rolls down the road. Placeholder shapes built in code, or your own models.
##
## Drop it in: nothing to do. The controller makes one the first time it becomes a trolley, or uses one you put under it
## (beside the MotorbikeModel) to set these:
##   scnBike    your trolley: facing -Z, origin on the ground in its middle. Nodes with these names move if they are there:
##              FrontLeft and FrontRight (they roll and swivel; FrontLeft is the bad one), BackLeft and BackRight, their own X being
##              the axle, and Shopping, whose children fall out in a crash.
##   scnRider   your rider: a skinned character (see SkinnedRider) that stands and leans as the placeholder does, or one without a
##              skeleton, standing on the rail with the same origin, who moves as a whole.

const FLT_SMALL_WHEEL: float = 0.085
const VC3_FRONT: Vector3 = Vector3(0.25, FLT_SMALL_WHEEL, -0.5)
const VC3_BACK: Vector3 = Vector3(0.29, FLT_SMALL_WHEEL, 0.42)
## Where the hands and feet are, on the right.
const VC3_HANDLE: Vector3 = Vector3(0.21, 1.03, 0.42)
const VC3_RAIL: Vector3 = Vector3(0.14, 0.26, 0.6)
## The basket: half its width, its floor and its rim, at the front and at the back.
const VC3_BASKET_FRONT: Vector3 = Vector3(0.21, 0.6, 0.88)
const VC3_BASKET_BACK: Vector3 = Vector3(0.28, 0.52, 0.98)
const VC2_BASKET_LONG: Vector2 = Vector2(-0.62, 0.34)
## A ghost has not noted when it is on two wheels: it shows it from the first to the second of these sideways pulls (m/s2), up to so far (radians).
const VC2_GUESS_TIP: Vector2 = Vector2(6.8, 10.0)
const FLT_GUESS_TIP: float = 0.2

var _arrFront: Array[Node3D] = []
var _arrShopping: Array[Node3D] = []
var _arrHomes: Array[Transform3D] = []
var _bolSpilt: bool = false


func _init() -> void:
	bolLeans = false
	_intClass = MotorbikeController.Class.TROLLEY
	_fltRadius = FLT_SMALL_WHEEL
	vc3Lamp = Vector3(0.0, 0.5, -0.66)
	_vc3Tail = Vector3(0.0, 0.4, 0.57)
	_vc3TailSize = Vector3(0.16, 0.05, 0.02)
	_vc3Eyes = Vector3(0.0, 1.58, 0.3)


func _build() -> void:
	super()
	_arrFront.clear()
	_arrShopping.clear()
	_arrHomes.clear()
	_bolSpilt = false
	for strWheel: String in ["FrontLeft", "FrontRight", "BackLeft", "BackRight"]:
		var nodWheel: Node3D = nodBike.find_child(strWheel, true, false) as Node3D
		if nodWheel == null:
			continue
		_arrWheels.append(nodWheel)
		if strWheel.begins_with("Front"):
			_arrFront.append(nodWheel)
	var nodShopping: Node3D = nodBike.find_child("Shopping", true, false) as Node3D
	if nodShopping != null:
		for nodItem: Node in nodShopping.get_children():
			if nodItem is Node3D:
				_arrShopping.append(nodItem as Node3D)
				_arrHomes.append((nodItem as Node3D).transform)
	if _bends():
		_bend_rider(0.0)


## As MotorbikeModel's, but lean is how hard it turns (radians, as a bike would lean), and there may be more: slide, camber and
## tip (radians, how far it is over on two wheels, positive to the right), and wheel (radians the bad one is turned).
func pose(dicNow: Dictionary, fltDelta: float) -> void:
	var fltLean: float = float(dicNow.lean)
	var fltEase: float = 1.0 - exp(-8.0 * fltDelta)
	if _bolSpilt:
		_pick_up()
	_fltHang = lerpf(_fltHang, clampf(fltLean / 0.7, -1.0, 1.0), fltEase)
	_fltTuck = lerpf(_fltTuck, float(dicNow.tuck), fltEase)
	_fltStand = lerpf(_fltStand, 1.0 if bool(dicNow.air) else 0.0, fltEase)
	var fltTip: float = float(dicNow.get("tip", _guess_tip(fltLean)))
	var vc3Edge: Vector3 = Vector3(VC3_BACK.x * signf(fltTip), 0.0, 0.0)
	var trnRoad: Transform3D = Transform3D(Basis(Vector3.RIGHT, float(dicNow.slope)) * Basis(Vector3.FORWARD, float(dicNow.get("camber", 0.0))), Vector3.ZERO)
	# The front comes up in a jump, and the back a little under the brakes.
	var trnPitch: Transform3D = _about(Vector3(0.0, 0.0, VC3_BACK.z), Basis(Vector3.RIGHT, float(dicNow.wheelie)))
	trnPitch = trnPitch * _about(Vector3(0.0, 0.0, VC3_FRONT.z), Basis(Vector3.RIGHT, -0.05 * smoothstep(0.6, 1.0, float(dicNow.dive))))
	var trnSlide: Transform3D = _about(Vector3(0.0, 0.0, VC3_FRONT.z), Basis(Vector3.UP, -float(dicNow.get("slide", 0.0))))
	nodBike.transform = trnRoad * trnSlide * _about(vc3Edge, Basis(Vector3.FORWARD, fltTip)) * trnPitch
	nodRider.transform = nodBike.transform * Transform3D(Basis.IDENTITY, Vector3.DOWN * float(dicNow.dip) * 0.4)
	_turn_wheels(float(dicNow.speed), fltDelta)
	var fltTurn: float = -float(dicNow.steer) * lerpf(0.7, 0.15, clampf(absf(float(dicNow.speed)) / 15.0, 0.0, 1.0))
	_fltBarTurn = lerpf(_fltBarTurn, fltTurn, fltEase)
	for nodWheel: Node3D in _arrFront:
		nodWheel.rotation.y = _fltBarTurn - (float(dicNow.get("wheel", 0.0)) if nodWheel.name == "FrontLeft" else 0.0)
	if bolHeadlight:
		_aim_beams(fltLean * 0.4, float(dicNow.slope) + float(dicNow.wheelie))
	if _bends():
		_bend_rider(float(dicNow.dive))
		_follow()
	else:
		nodRider.transform = nodRider.transform * Transform3D(Basis(Vector3.FORWARD, _fltHang * 0.25), Vector3(_fltHang * 0.1, 0.0, 0.0))


static func _guess_tip(fltLean: float) -> float:
	return -signf(fltLean) * FLT_GUESS_TIP * smoothstep(VC2_GUESS_TIP.x, VC2_GUESS_TIP.y, MotorbikeController.FLT_GRAVITY * absf(tan(fltLean)))


## The crash: over onto its side and round as it slides, the rider rolling along on their own, and the shopping everywhere.
func pose_crash(fltClock: float, fltSliding: float, vc3Rider: Vector3, vc3RiderSpeed: Vector3, fltLean: float) -> void:
	super(fltClock, fltSliding, vc3Rider, vc3RiderSpeed, fltLean)
	var fltSide: float = 1.0 if fltLean >= 0.0 else -1.0
	var fltDown: float = smoothstep(0.0, 0.45, fltClock)
	var trnOver: Transform3D = _about(Vector3(VC3_BACK.x * fltSide, 0.0, 0.0), Basis(Vector3.FORWARD, fltSide * lerpf(absf(fltLean), PI * 0.5, fltDown)))
	nodBike.transform = Transform3D(Basis(Vector3.UP, -fltSide * 2.6 * smoothstep(0.0, 1.6, fltClock)), Vector3.UP * 0.03 * fltDown) * trnOver
	_spill(maxf(fltClock - 0.15, 0.0), fltSide)


## Each piece hops out over the side it lies on and rolls away down the road.
func _spill(fltClock: float, fltSide: float) -> void:
	_bolSpilt = true
	var trnBack: Transform3D = nodBike.transform.affine_inverse()
	for intItem: int in _arrShopping.size():
		var trnHome: Transform3D = _arrHomes[intItem]
		var fltOwn: float = fmod(float(intItem) * 0.618, 1.0)            # Each in its own way, always the same.
		var fltGone: float = 1.0 - exp(-1.6 * fltClock)
		var fltHigh: float = trnHome.origin.y * maxf(1.0 - fltClock * (2.4 + fltOwn), 0.0)
		fltHigh += 0.35 * absf(sin(fltClock * 6.5 + fltOwn)) * exp(-2.5 * fltClock) * smoothstep(0.0, 0.2, fltClock)
		var vc3Out: Vector3 = Vector3(trnHome.origin.x + fltSide * (0.5 + 2.2 * fltOwn) * fltGone, fltHigh + 0.07 * minf(fltClock * 4.0, 1.0), trnHome.origin.z - (1.5 + 4.5 * fmod(fltOwn * 5.0, 1.0)) * fltGone)
		var bscRoll: Basis = Basis(Vector3(1.0, fltOwn, 0.3).normalized(), -9.0 * fltGone * (0.6 + fltOwn)) * trnHome.basis
		_arrShopping[intItem].transform = trnBack * Transform3D(bscRoll, vc3Out)


func _pick_up() -> void:
	_bolSpilt = false
	for intItem: int in _arrShopping.size():
		_arrShopping[intItem].transform = _arrHomes[intItem]


# ---------------------------------------------------------------- the placeholder rider

## Stood on the rail behind the basket: crouched behind it at speed, and out to the inside in a bend.
func _bend_rider(fltDive: float) -> void:
	var fltSide: float = _fltHang
	var fltFar: float = absf(fltSide)
	var vc3Hips: Vector3 = Vector3(fltSide * 0.27, 1.02 - fltFar * 0.14 + _fltStand * 0.05, 0.74).lerp(Vector3(fltSide * 0.27, 0.84, 0.88), _fltTuck)
	var vc3Chest: Vector3 = Vector3(fltSide * 0.45, 1.44 - fltFar * 0.17 + _fltStand * 0.05, 0.66).lerp(Vector3(fltSide * 0.42, 1.17, 0.6), _fltTuck)
	vc3Hips.z += 0.08 * fltDive
	vc3Chest += Vector3(0.0, 0.0, 0.1) * fltDive
	var vc3Head: Vector3 = vc3Chest + Vector3(fltSide * 0.08, 0.23, -0.07).lerp(Vector3(fltSide * 0.04, 0.19, -0.15), _fltTuck)
	_vc3Eyes = Vector3(vc3Head.x * 0.8, vc3Head.y + 0.03, vc3Head.z - 0.16)
	var arrAt: Array[Vector3] = [vc3Hips, vc3Chest, vc3Head]
	var arrKnees: Array[Vector3] = []
	for vc3Spot: Vector3 in [VC3_HANDLE, VC3_RAIL]:
		for fltOut: float in [-1.0, 1.0]:
			arrAt.append(vc3Spot * Vector3(fltOut, 1.0, 1.0))
	for fltOut: float in [-1.0, 1.0]: # The knees go forwards as far as the legs are too long for the way.
		var vc3Foot: Vector3 = VC3_RAIL * Vector3(fltOut, 1.0, 1.0)
		var fltSpare: float = clampf(0.95 - vc3Foot.distance_to(vc3Hips), 0.03, 0.4)
		arrKnees.append(vc3Foot.lerp(vc3Hips, 0.5) + Vector3(fltOut * 0.05, 0.02, -0.12 - fltSpare * 0.45))
	_lay("", arrAt, arrKnees)
	for intSide: int in 2: # Toes forwards on the rail.
		var vc3Foot: Vector3 = arrAt[5 + intSide]
		_stretch("Boot" + ("Left" if intSide == 0 else "Right"), vc3Foot + Vector3(0.0, -0.03, 0.08), vc3Foot + Vector3(0.0, -0.04, -0.14))


# ---------------------------------------------------------------- the placeholder trolley

func _make_bike() -> Node3D:
	var nodRoot: Node3D = Node3D.new()
	nodRoot.name = "Trolley"
	var matPaint: StandardMaterial3D = _paint(_colour(0), 0.3)
	var matStripe: StandardMaterial3D = _paint(_colour(1), 0.35)
	var matDark: StandardMaterial3D = _paint(Color(0.09, 0.09, 0.1), 0.6)
	var matMetal: StandardMaterial3D = _paint(Color(0.66, 0.68, 0.7), 0.3)
	matMetal.metallic = 0.7
	_add(nodRoot, "Wires", _wires(_basket()), Vector3.ZERO, matMetal)
	_add(nodRoot, "Frame", _wires(_frame()), Vector3.ZERO, matMetal)
	# The handle, the sign on the front, and the child's seat folded up.
	_add(nodRoot, "Handle", _tube(0.022, 0.6), Vector3(0.0, VC3_HANDLE.y, VC3_HANDLE.z), matPaint).rotation.z = PI * 0.5
	_add(nodRoot, "Sign", _box(Vector3(0.36, 0.2, 0.02)), Vector3(0.0, 0.75, VC2_BASKET_LONG.x - 0.02), matPaint)
	_add(nodRoot, "Number", _box(Vector3(0.16, 0.14, 0.024)), Vector3(0.0, 0.75, VC2_BASKET_LONG.x - 0.022), matStripe)
	_add(nodRoot, "ChildSeat", _box(Vector3(0.42, 0.24, 0.02)), Vector3(0.0, 0.84, 0.28), matStripe).rotation.x = -0.12
	for fltOut: float in [-1.0, 1.0]:
		_add(nodRoot, "SideStripe", _box(Vector3(0.014, 0.07, 0.84)), Vector3(fltOut * 0.262, 0.95, -0.14), matPaint).rotation = Vector3(-0.09, -fltOut * 0.07, 0.0)
	# The engine on the tray, its tank, and a pipe down each side.
	_add(nodRoot, "Tray", _box(Vector3(0.46, 0.02, 0.78)), Vector3(0.0, 0.22, 0.02), matDark)
	_add(nodRoot, "Engine", _box(Vector3(0.26, 0.17, 0.3)), Vector3(0.0, 0.32, 0.12), matDark)
	_add(nodRoot, "Cylinder", _tube(0.075, 0.2), Vector3(0.0, 0.36, -0.1), matMetal).rotation.x = PI * 0.5 - 0.35
	_add(nodRoot, "Starter", _tube(0.09, 0.05), Vector3(0.0, 0.33, 0.29), matPaint).rotation.x = PI * 0.5
	_add(nodRoot, "Tank", _box(Vector3(0.24, 0.12, 0.16)), Vector3(0.0, 0.3, -0.27), matStripe)
	for fltOut: float in [-1.0, 1.0]:
		_add(nodRoot, "Exhaust", _tube(0.035, 0.5), Vector3(fltOut * 0.2, 0.29, 0.36), matMetal).rotation.x = PI * 0.5 - 0.12
	_add(nodRoot, "Rail", _tube(0.018, 0.5), Vector3(0.0, VC3_RAIL.y - 0.085, VC3_RAIL.z), matMetal).rotation.z = PI * 0.5
	_add(nodRoot, "Board", _box(Vector3(0.44, 0.015, 0.17)), Vector3(0.0, VC3_RAIL.y - 0.07, VC3_RAIL.z), matDark)
	_add(nodRoot, "TailLight", _box(Vector3(0.14, 0.04, 0.02)), Vector3(0.0, 0.4, 0.56), _paint(Color(0.8, 0.03, 0.03), 0.3))
	_add(nodRoot, "TailPlate", _box(Vector3(0.2, 0.09, 0.03)), Vector3(0.0, 0.4, 0.538), matDark)
	for fltOut: float in [-1.0, 1.0]:
		var strSide: String = "Left" if fltOut < 0.0 else "Right"
		var nodFront: Node3D = _small_wheel("Front" + strSide, _colour(1) if fltOut < 0.0 else Color(0.5, 0.5, 0.52))
		nodFront.position = VC3_FRONT * Vector3(fltOut, 1.0, 1.0)
		nodRoot.add_child(nodFront)
		var nodBack: Node3D = _small_wheel("Back" + strSide, Color(0.5, 0.5, 0.52))
		nodBack.position = VC3_BACK * Vector3(fltOut, 1.0, 1.0)
		nodRoot.add_child(nodBack)
	nodRoot.add_child(_shopping())
	return nodRoot


## The wires of the basket, as pairs of ends.
func _basket() -> PackedVector3Array:
	var vc3Lines: PackedVector3Array = PackedVector3Array()
	# Along it, up the sides and across the floor.
	for fltOut: float in [-1.0, 1.0]:
		for intHigh: int in 5:
			var fltUp: float = float(intHigh) / 4.0
			vc3Lines.append_array([_on_basket(fltOut, fltUp, 0.0), _on_basket(fltOut, fltUp, 1.0)])
		for intAlong: int in 13:
			vc3Lines.append_array([_on_basket(fltOut, 0.0, float(intAlong) / 12.0), _on_basket(fltOut, 1.0, float(intAlong) / 12.0)])
	for intAcross: int in 5:
		var fltAcross: float = float(intAcross) * 0.4 - 0.8
		vc3Lines.append_array([_on_basket(fltAcross, 0.0, 0.0), _on_basket(fltAcross, 0.0, 1.0)])
		for fltEnd: float in [0.0, 1.0]:
			vc3Lines.append_array([_on_basket(fltAcross, 0.0, fltEnd), _on_basket(fltAcross, 1.0, fltEnd)])
	for intAlong: int in 7:
		vc3Lines.append_array([_on_basket(-1.0, 0.0, float(intAlong) / 6.0), _on_basket(1.0, 0.0, float(intAlong) / 6.0)])
	for intHigh: int in range(1, 5):
		for fltEnd: float in [0.0, 1.0]:
			vc3Lines.append_array([_on_basket(-1.0, float(intHigh) / 4.0, fltEnd), _on_basket(1.0, float(intHigh) / 4.0, fltEnd)])
	return vc3Lines


## A place on the basket: across it (-1 to 1), up from its floor and back from its front (0 to 1).
func _on_basket(fltAcross: float, fltUp: float, fltBack: float) -> Vector3:
	var vc3Here: Vector3 = VC3_BASKET_FRONT.lerp(VC3_BASKET_BACK, fltBack)
	return Vector3(vc3Here.x * fltAcross * lerpf(0.86, 1.0, fltUp), lerpf(vc3Here.y, vc3Here.z, fltUp), lerpf(VC2_BASKET_LONG.x + 0.04 * (1.0 - fltUp), VC2_BASKET_LONG.y, fltBack))


## The thicker tubes under it and up to the handle. (Drawn double, side by side, as all of these are as thin as the wires.)
func _frame() -> PackedVector3Array:
	var vc3Lines: PackedVector3Array = PackedVector3Array()
	for fltOut: float in [-1.0, 1.0]:
		var vc3Side: Vector3 = Vector3(fltOut, 1.0, 1.0)
		for vc3Thick: Vector3 in [Vector3.ZERO, Vector3(0.009, 0.0, 0.0), Vector3(0.0, 0.009, 0.009)]:
			for arrLine: Array in [[Vector3(0.25, 0.2, -0.52), Vector3(0.27, 0.2, 0.6)], [Vector3(0.27, 0.2, 0.42), Vector3(0.27, 0.55, 0.36)],
					[Vector3(0.25, 0.2, -0.4), Vector3(0.24, 0.55, 0.2)], [Vector3(0.27, 0.55, 0.36), Vector3(0.29, 1.03, 0.42)],
					[Vector3(0.215, 0.2, -0.5), Vector3(0.215, 0.085, -0.5)], [Vector3(0.255, 0.2, 0.42), Vector3(0.255, 0.085, 0.42)]]:
				vc3Lines.append_array([(arrLine[0] as Vector3) * vc3Side + vc3Thick, (arrLine[1] as Vector3) * vc3Side + vc3Thick])
	return vc3Lines


## Thin square bars between these pairs of points, all in one piece: hundreds of parts would cost far more to draw.
static func _wires(vc3Lines: PackedVector3Array, fltThick: float = 0.008) -> ArrayMesh:
	var stShape: SurfaceTool = SurfaceTool.new()
	stShape.begin(Mesh.PRIMITIVE_TRIANGLES)
	for intLine: int in range(0, vc3Lines.size(), 2):
		var vc3From: Vector3 = vc3Lines[intLine]
		var vc3To: Vector3 = vc3Lines[intLine + 1]
		var vc3Along: Vector3 = (vc3To - vc3From).normalized()
		var vc3Side: Vector3 = vc3Along.cross(Vector3.UP if absf(vc3Along.y) < 0.9 else Vector3.RIGHT).normalized()
		var vc3Up: Vector3 = vc3Side.cross(vc3Along)
		for intFace: int in 4:
			var fltTurn: float = PI * 0.5 * float(intFace)
			var vc3Out: Vector3 = vc3Side * cos(fltTurn) + vc3Up * sin(fltTurn)
			var vc3Over: Vector3 = vc3Along.cross(vc3Out) * fltThick * 0.5
			var vc3Face: Vector3 = vc3Out * fltThick * 0.5
			stShape.set_normal(vc3Out)
			for vc3Corner: Vector3 in [vc3From - vc3Over, vc3To + vc3Over, vc3To - vc3Over, vc3From - vc3Over, vc3From + vc3Over, vc3To + vc3Over]:
				stShape.add_vertex(vc3Corner + vc3Face)
	return stShape.commit()


## A castor's wheel, with a stripe that shows it rolling.
func _small_wheel(strName: String, colHub: Color) -> Node3D:
	var nodWheel: Node3D = Node3D.new()
	nodWheel.name = strName
	_add(nodWheel, "Tyre", _tube(FLT_SMALL_WHEEL, 0.045), Vector3.ZERO, _paint(Color(0.05, 0.05, 0.055), 0.85)).rotation.z = PI * 0.5
	_add(nodWheel, "Hub", _box(Vector3(0.055, FLT_SMALL_WHEEL * 1.3, 0.03)), Vector3.ZERO, _paint(colHub, 0.4))
	return nodWheel


## Somebody's shopping, without any names on it.
func _shopping() -> Node3D:
	var nodAll: Node3D = Node3D.new()
	nodAll.name = "Shopping"
	var arrItems: Array[Array] = [
		[_box(Vector3(0.2, 0.3, 0.08)), Vector3(-0.09, 0.78, -0.5), Vector3(0.1, 0.2, 0.05), Color(0.9, 0.6, 0.12)],      # cereal
		[_box(Vector3(0.18, 0.26, 0.07)), Vector3(0.1, 0.76, -0.46), Vector3(-0.1, -0.3, 0.1), Color(0.2, 0.45, 0.8)],
		[_tube(0.045, 0.28), Vector3(-0.13, 0.76, -0.3), Vector3(0.1, 0.0, 0.15), Color(0.93, 0.93, 0.9)],               # milk
		[_tube(0.04, 0.12), Vector3(0.02, 0.68, -0.28), Vector3(0.0, 0.0, 0.0), Color(0.75, 0.12, 0.1)],                 # tins
		[_tube(0.04, 0.12), Vector3(0.12, 0.67, -0.24), Vector3(0.0, 0.0, 1.4), Color(0.3, 0.55, 0.2)],
		[_ball(0.085), Vector3(-0.05, 0.7, -0.12), Vector3.ZERO, Color(0.45, 0.68, 0.25)],                                # a cabbage
		[_tube(0.035, 0.52), Vector3(0.13, 0.88, -0.08), Vector3(0.35, 0.0, -0.12), Color(0.8, 0.58, 0.3)],               # a long loaf
		[_box(Vector3(0.24, 0.13, 0.13)), Vector3(-0.08, 0.65, 0.08), Vector3(0.0, 0.3, 0.0), Color(0.88, 0.8, 0.9)],     # loo rolls
		[_ball(0.045), Vector3(0.12, 0.63, 0.1), Vector3.ZERO, Color(0.95, 0.5, 0.08)],                                   # oranges
		[_ball(0.045), Vector3(0.05, 0.62, 0.17), Vector3.ZERO, Color(0.95, 0.5, 0.08)],
		[_ball(0.045), Vector3(0.15, 0.62, 0.2), Vector3.ZERO, Color(0.95, 0.5, 0.08)],
	]
	for arrItem: Array in arrItems:
		_add(nodAll, "Item", arrItem[0] as Mesh, arrItem[1] as Vector3, _paint(arrItem[3] as Color, 0.6)).rotation = arrItem[2] as Vector3
	return nodAll
