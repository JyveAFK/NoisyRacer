class_name SkaterModel
extends MotorbikeModel
## The roller skater you see for a MotorbikeController: legs that push out to the side in turn while the other one glides, arms that
## swing against them, a low tuck to coast in, a skate dragged behind to brake, a crouch with the inside skate in front through bends,
## arms out over jumps and flailing in a wobble. Shapes built in code, or your own model.
##
## Drop it in: nothing to do. The controller makes one the first time it becomes a skater, or uses one you put under it to set these:
##   scnRider   your skater: a skinned character (see SkinnedRider), who pushes, tucks and brakes as the placeholder does, on its skates,
##              or on their own with bolOwnSkates. Without a skeleton: facing -Z, origin on the ground between the skates, and it leans
##              and moves as a whole.
##
## How it moves: each pose below says where the hips, skates and hands belong; they are mixed by what the skater is doing, and
## knees and elbows follow from the lengths of the limbs. A skate on the ground points the way it really moves over it, worked out from
## its path and the speed, so it rolls and never slips sideways: toes far out when setting off, nearly straight on when fast.

## Lengths (m).
const FLT_THIGH: float = 0.45
const FLT_SHIN: float = 0.44
const FLT_UPPER_ARM: float = 0.29
const FLT_FOREARM: float = 0.27
const FLT_BACK: float = 0.47                    # hips to the bottom of the neck
const FLT_ANKLE: float = 0.17                   # above the road, on skates
const FLT_HIP_WIDE: float = 0.1
const FLT_SHOULDER_WIDE: float = 0.19
## One skate's way round a push, by the share of it that is done: when, then to its own side, up, and back (m). It is set down under
## the body, rolls along there, is pushed out to the side, and comes back through the air behind the other.
const ARR_PUSH: Array[Vector4] = [
	Vector4(0.0, 0.03, 0.0, -0.1), Vector4(0.2, 0.13, 0.0, -0.06), Vector4(0.4, 0.29, 0.0, 0.05), Vector4(0.58, 0.52, 0.0, 0.2),
	Vector4(0.72, 0.36, 0.13, 0.5), Vector4(0.86, 0.1, 0.12, 0.3),
]
const FLT_LIFTED: float = 0.58
const FLT_SWAY: float = 0.13                    # how far the hips go from skate to skate (m)
const FLT_MOST_TOE: float = 1.0                 # radians a pushing skate points outwards at the most

## What a pose is made of. The hands are from the shoulders, the skates from the middle of the road under the skater, both for the
## right side as (out, up, back); the body is how far it bends forward, twists to the left and tips to the right (radians).
enum { HIPS, BODY, FOOT_LEFT, FOOT_RIGHT, HAND_LEFT, HAND_RIGHT, TOES }

## Your skinned skater has skates on already: their wheels go on the road, and the skates made here are not shown.
@export var bolOwnSkates: bool = false
@export var colShirt: Color = Color(0.05, 0.55, 0.6)
@export var colShorts: Color = Color(0.13, 0.14, 0.2)
@export var colSkin: Color = Color(0.72, 0.5, 0.36)
@export var colPads: Color = Color(0.08, 0.08, 0.09)
@export var colSkates: Color = Color(0.95, 0.93, 0.88)
@export var colWheels: Color = Color(0.98, 0.45, 0.1)

var fltStride: float = 0.0                      # pushes so far, two (left and right) to each whole number
var _fltPushing: float = 0.0
var _fltDragging: float = 0.0
var _fltMoving: float = 0.0
var _fltCorner: float = 0.0                     # crouched for a bend, 0 .. 1
var _fltSide: float = 1.0                       # to the right .. -1 to the left
var _fltShake: float = 0.0
var _fltClock: float = 0.0
var _fltWasFast: float = 0.0                     # for _guess()
var _fltGains: float = 0.0
var _arrToes: Array[float] = [0.0, 0.0]         # which way each skate points, radians to the right
var _arrWas: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _nodSkates: Array[Node3D] = []
## For the checks: where each skate touches the road, from the model's own origin, and if it does.
var arrTouch: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var arrDown: Array[bool] = [true, true]


func _init() -> void:
	vc3Lamp = Vector3(0.0, 1.6, -0.3)
	fltLampReach = 90.0
	fltLampStrength = 30.0
	colHelmet = Color(0.95, 0.75, 0.1)
	_intClass = MotorbikeController.Class.SKATER


func _build() -> void:
	super()
	if _dicSkinned.has(""): # The skates still show, on their feet.
		for nodSkate: Node3D in _nodSkates:
			nodSkate.get_parent().remove_child(nodSkate)
			nodRider.add_child(nodSkate)
			nodSkate.visible = not bolOwnSkates


func _finger_curl() -> float:
	return 0.35


func _follow(_strWho: String = "") -> void:
	if _dicSkinned.has(""):
		var objSkinned: SkinnedRider = _dicSkinned[""]
		objSkinned.follow(_dicParts, "", _nodSkates, objSkinned.ankle() if bolOwnSkates else FLT_ANKLE)


## There is no bike: an empty node, which the lamp on the helmet hangs on.
func _make_bike() -> Node3D:
	return Node3D.new()


## The shirt is the body, the boots go with the stripe, and the shorts are the suit.
func _colour(intWhat: int) -> Color:
	if intWhat < arrPaint.size():
		return arrPaint[intWhat]
	var arrOwn: Array[Color] = [colBike, colStripe, colHelmet, colSuit]
	var arrUsual: Array[Color] = [colShirt, colSkates, colHelmet, colShorts]
	return arrOwn[intWhat] if _bolOwnPaint else arrUsual[intWhat]


## As MotorbikeModel's, and there may be more: effort, brake and wobble (0 to 1), and camber (radians the road falls to the right).
## (lean is from upright, so on a tilted road the skates lie as it does.) A ghost or a friend has not noted those: they are then worked out from the speed.
func pose(dicNow: Dictionary, fltDelta: float) -> void:
	var fltSpeed: float = float(dicNow.speed)
	var fltLean: float = float(dicNow.lean)
	var fltEase: float = _share(7.0, fltDelta)
	if not dicNow.has("effort"):
		dicNow = _guess(dicNow, fltDelta)
	_fltTuck = lerpf(_fltTuck, float(dicNow.tuck), fltEase)
	_fltStand = lerpf(_fltStand, 1.0 if bool(dicNow.air) else 0.0, _share(9.0, fltDelta))
	_fltDragging = lerpf(_fltDragging, float(dicNow.get("brake", 0.0)), fltEase)
	_fltMoving = lerpf(_fltMoving, smoothstep(0.2, 1.2, absf(fltSpeed)), fltEase)
	_fltCorner = lerpf(_fltCorner, smoothstep(0.15, 0.45, absf(fltLean)), fltEase)
	_fltSide = lerpf(_fltSide, clampf(fltLean / 0.15, -1.0, 1.0), fltEase)
	var fltAsked: float = float(dicNow.effort)
	_fltPushing = lerpf(_fltPushing, fltAsked * (1.0 - _fltCorner * 0.8), fltEase)
	_fltShake = lerpf(_fltShake, float(dicNow.get("wobble", 0.0)), fltEase)
	_fltClock += fltDelta
	# Short quick steps to set off, long pushes once rolling.
	fltStride += fltDelta * lerpf(1.35, 0.82, clampf(absf(fltSpeed) / 7.0, 0.0, 1.0)) * lerpf(0.75, 1.08, fltAsked) * smoothstep(0.02, 0.2, _fltPushing)
	var bscRoad: Basis = Basis(Vector3.RIGHT, float(dicNow.slope)) * Basis(Vector3.FORWARD, float(dicNow.get("camber", 0.0)))
	nodBike.transform = Transform3D(bscRoad, Vector3.ZERO)
	if not _bends():
		nodRider.transform = Transform3D(bscRoad * Basis(Vector3.FORWARD, fltLean), Vector3.DOWN * float(dicNow.dip))
	else:
		nodRider.transform = nodBike.transform
		_bend(_mix(float(dicNow.dip)), fltLean - float(dicNow.get("camber", 0.0)), fltSpeed, fltDelta)
	if bolHeadlight:
		_nodLamps.position = nodBike.basis.inverse() * (nodRider.transform * _vc3Eyes) - vc3Lamp + Vector3(0.0, 0.1, -0.16)
		_aim_beams(fltLean, float(dicNow.slope))


## The same with what a ghost's skater must have been doing: braking if they get slower quickly, tucked in down a hill or when too fast to push, and
## otherwise pushing.
func _guess(dicNow: Dictionary, fltDelta: float) -> Dictionary:
	var fltSpeed: float = float(dicNow.speed)
	if fltDelta > 0.0:
		_fltGains = lerpf(_fltGains, clampf((fltSpeed - _fltWasFast) / fltDelta, -9.0, 9.0), _share(4.0, fltDelta))
	_fltWasFast = fltSpeed
	var bolBrakes: bool = _fltGains < -2.0 and fltSpeed > 1.0
	var bolTucks: bool = not bolBrakes and fltSpeed > SkateLegs.VC2_TUCK_SPEED.y and (float(dicNow.slope) < -0.035 or fltSpeed > SkateLegs.FLT_PUSH_SPEED)
	var dicOut: Dictionary = dicNow.duplicate()
	dicOut.merge({"brake": 1.0 if bolBrakes else 0.0, "tuck": 1.0 if bolTucks else 0.0, "effort": 1.0 if not bolBrakes and not bolTucks and fltSpeed > 0.4 else 0.0}, true)
	return dicOut


## The crash: rolling along, arms and legs in.
func pose_crash(fltClock: float, _fltSliding: float, vc3Rider: Vector3, vc3RiderSpeed: Vector3, fltLean: float) -> void:
	var fltSide: float = 1.0 if fltLean >= 0.0 else -1.0
	var fltRoll: float = minf(fltClock, 1.7) * clampf(vc3RiderSpeed.length() * 0.35 + 2.0, 2.0, 7.0)
	var bscRoll: Basis = Basis(Vector3.RIGHT, -fltRoll) * Basis(Vector3.FORWARD, fltSide * minf(fltClock * 3.0, 1.2))
	nodRider.global_transform = Transform3D(global_basis * bscRoll, vc3Rider) * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.65, 0.0))
	nodBike.global_transform = nodRider.global_transform
	if _bends():
		var fltFlail: float = sin(fltClock * 9.0) * maxf(1.0 - fltClock * 0.5, 0.0)
		var vc3Pose: PackedVector3Array = _tuck()
		vc3Pose[HAND_LEFT] = Vector3(0.35, 0.05 + fltFlail * 0.2, -0.25)
		vc3Pose[HAND_RIGHT] = Vector3(0.35, 0.05 - fltFlail * 0.2, -0.25)
		vc3Pose[FOOT_LEFT] += Vector3(0.08, 0.12, 0.2 + fltFlail * 0.15)
		vc3Pose[FOOT_RIGHT] += Vector3(0.08, 0.12, 0.1 - fltFlail * 0.15)
		_bend(vc3Pose, 0.0, 0.0, 0.01)


## From the skater's own eyes only the hands, knees and skates show.
func set_seen_from_seat(bolSeat: bool) -> void:
	super(bolSeat)
	for strPart: String in ["Peak", "Stripe", "ShoulderLeft", "ShoulderRight"]:
		if _dicParts.has(strPart):
			(_dicParts[strPart] as MeshInstance3D).visible = not bolSeat


# ---------------------------------------------------------------- the poses

## What the skater does now, out of all of them.
func _mix(fltDip: float) -> PackedVector3Array:
	var vc3Now: PackedVector3Array = _blend(_stand(), _roll(), _fltMoving)
	vc3Now = _blend(vc3Now, _push(fltStride), smoothstep(0.0, 0.6, _fltPushing))
	vc3Now = _blend(vc3Now, _tuck(), smoothstep(0.0, 1.0, _fltTuck))
	vc3Now = _blend(vc3Now, _turn(), _fltCorner * (1.0 - _fltPushing * 0.5))
	vc3Now = _blend(vc3Now, _brake(), smoothstep(0.0, 1.0, _fltDragging) * _fltMoving)
	vc3Now = _blend(vc3Now, _jump(), _fltStand)
	vc3Now[HIPS].y -= fltDip * 1.4
	if _fltShake > 0.01: # Hips one way, shoulders the other, arms going round to save it.
		var fltFast: float = _fltClock * 13.0
		var fltMuch: float = _fltShake * _fltShake * 0.6 + _fltShake * 0.4
		vc3Now[HIPS].x += sin(fltFast) * 0.09 * fltMuch
		vc3Now[BODY] += Vector3(-0.35 * fltMuch, sin(fltFast * 0.7) * 0.25 * fltMuch, -sin(fltFast + 0.5) * 0.3 * fltMuch)
		vc3Now[HAND_LEFT] = vc3Now[HAND_LEFT].lerp(Vector3(0.44, 0.08 + sin(fltFast * 0.8) * 0.26, -0.08 + cos(fltFast * 0.8) * 0.2), minf(fltMuch * 1.6, 1.0))
		vc3Now[HAND_RIGHT] = vc3Now[HAND_RIGHT].lerp(Vector3(0.44, 0.08 - sin(fltFast * 0.8 + 0.6) * 0.26, -0.08 - cos(fltFast * 0.8) * 0.2), minf(fltMuch * 1.6, 1.0))
	return vc3Now


static func _pose_of(vc3Hips: Vector3, vc3Body: Vector3, vc3FootLeft: Vector3, vc3FootRight: Vector3, vc3HandLeft: Vector3, vc3HandRight: Vector3, vc3Toes: Vector3 = Vector3.ZERO) -> PackedVector3Array:
	return PackedVector3Array([vc3Hips, vc3Body, vc3FootLeft, vc3FootRight, vc3HandLeft, vc3HandRight, vc3Toes])


## Standing still, breathing, heels together. (Toes: the left and right skate's own direction, and how much it goes by that.)
func _stand() -> PackedVector3Array:
	var fltBreath: float = sin(_fltClock * 2.4) * 0.008
	return _pose_of(Vector3(0.0, 0.98 + fltBreath, 0.0), Vector3(0.1, 0.0, 0.0), Vector3(0.13, 0.0, 0.03), Vector3(0.13, 0.0, -0.03), Vector3(0.12, -0.5, -0.06), Vector3(0.12, -0.5, -0.06), Vector3(-0.35, 0.35, 1.0))


## Rolling along upright, knees soft, one skate a little in front.
func _roll() -> PackedVector3Array:
	return _pose_of(Vector3(0.0, 0.9, 0.06), Vector3(0.45, 0.0, 0.0), Vector3(0.12, 0.0, -0.1), Vector3(0.12, 0.0, 0.1), Vector3(0.16, -0.43, -0.2), Vector3(0.16, -0.43, -0.2))


## Pushing: the right skate is set down at a whole number, the left one half way to the next.
func _push(fltAt: float) -> PackedVector3Array:
	var fltTurn: float = fltAt * TAU
	var fltOver: float = sin(fltTurn)           # over the right skate at 1
	var fltSwing: float = -cos(fltTurn - 0.25)   # the right arm in front at 1, as its own leg ends its push
	var fltLow: float = cos(fltTurn * 2.0) * 0.025
	return _pose_of(Vector3(fltOver * FLT_SWAY, 0.8 + fltLow, 0.13), Vector3(0.86, fltSwing * 0.2, fltOver * 0.1),
		_step(fltAt + 0.5), _step(fltAt), _swing(-fltSwing), _swing(fltSwing))


## Where a skate is, this far through its own push.
static func _step(fltAt: float) -> Vector3:
	var fltPart: float = fposmod(fltAt, 1.0)
	var intLast: int = ARR_PUSH.size() - 1
	while ARR_PUSH[intLast].x > fltPart:
		intLast -= 1
	var vc4From: Vector4 = ARR_PUSH[intLast]
	var vc4To: Vector4 = _key(intLast + 1)
	var vc4Before: Vector4 = _key(intLast - 1)
	var vc4After: Vector4 = _key(intLast + 2)
	var fltShare: float = (fltPart - vc4From.x) / (vc4To.x - vc4From.x)
	var vc3Out: Vector3 = _three(vc4From).cubic_interpolate_in_time(_three(vc4To), _three(vc4Before), _three(vc4After), fltShare, vc4To.x - vc4From.x, vc4Before.x - vc4From.x, vc4After.x - vc4From.x)
	vc3Out.y = maxf(vc3Out.y, 0.0) if fltPart > FLT_LIFTED else 0.0
	return vc3Out


static func _key(intAt: int) -> Vector4:
	var intMany: int = ARR_PUSH.size()
	return ARR_PUSH[posmod(intAt, intMany)] + Vector4(float(floori(float(intAt) / float(intMany))), 0.0, 0.0, 0.0)


static func _three(vc4Of: Vector4) -> Vector3:
	return Vector3(vc4Of.y, vc4Of.z, vc4Of.w)


## A hand: in front and across the chest at 1, up behind the back at -1.
static func _swing(fltFront: float) -> Vector3:
	var fltShare: float = (fltFront + 1.0) * 0.5
	var vc3Back: Vector3 = Vector3(0.18, -0.12, 0.46)
	var vc3Low: Vector3 = Vector3(0.14, -0.74, 0.0)
	var vc3Front: Vector3 = Vector3(-0.16, -0.06, -0.46)
	return vc3Back.lerp(vc3Low, fltShare).lerp(vc3Low.lerp(vc3Front, fltShare), fltShare)


## Down low, back flat, hands together in front of the chin.
func _tuck() -> PackedVector3Array:
	var fltFeel: float = sin(_fltClock * 1.7) * 0.01
	return _pose_of(Vector3(0.0, 0.62 + fltFeel, 0.24), Vector3(1.3, 0.0, 0.0), Vector3(0.1, 0.0, -0.08), Vector3(0.1, 0.0, 0.08), Vector3(-0.15, -0.1, -0.4), Vector3(-0.15, -0.13, -0.4))


## Low through a bend: the inside skate in front, the outside leg longer and behind, the inside hand reaching down.
func _turn() -> PackedVector3Array:
	var fltRight: float = clampf(_fltSide * 0.5 + 0.5, 0.0, 1.0)
	var vc3In: Vector3 = Vector3(0.1, 0.0, -0.24)
	var vc3Out: Vector3 = Vector3(0.2, 0.0, 0.18)
	var vc3InHand: Vector3 = Vector3(0.24, -0.42, -0.16)
	var vc3OutHand: Vector3 = Vector3(0.34, -0.12, -0.26)
	return _pose_of(Vector3(0.0, 0.7, 0.1), Vector3(0.85, -_fltSide * 0.22, 0.0), vc3Out.lerp(vc3In, 1.0 - fltRight), vc3Out.lerp(vc3In, fltRight),
		vc3OutHand.lerp(vc3InHand, 1.0 - fltRight), vc3OutHand.lerp(vc3InHand, fltRight))


## The left skate rolls on with the weight on it, and the right one is dragged behind, across the way it goes.
func _brake() -> PackedVector3Array:
	var fltRub: float = sin(_fltClock * 47.0) * 0.006
	return _pose_of(Vector3(-0.03, 0.8, 0.06), Vector3(0.28, 0.12, 0.0), Vector3(0.05, 0.0, -0.16), Vector3(0.03, 0.0, 0.42 + fltRub), Vector3(0.4, -0.2, -0.28), Vector3(0.42, -0.14, -0.2), Vector3(0.0, 1.25, 0.95))


func _jump() -> PackedVector3Array:
	return _pose_of(Vector3(0.0, 0.8, 0.1), Vector3(0.6, 0.0, 0.0), Vector3(0.17, 0.07, -0.12), Vector3(0.17, 0.07, 0.08), Vector3(0.45, 0.1, -0.16), Vector3(0.45, 0.1, -0.16))


static func _blend(vc3From: PackedVector3Array, vc3To: PackedVector3Array, fltShare: float) -> PackedVector3Array:
	if fltShare <= 0.0:
		return vc3From
	var vc3Out: PackedVector3Array = PackedVector3Array()
	for intPart: int in vc3From.size():
		vc3Out.append(vc3From[intPart].lerp(vc3To[intPart], minf(fltShare, 1.0)))
	return vc3Out


# ---------------------------------------------------------------- from a pose to a body

func _bend(vc3Pose: PackedVector3Array, fltLean: float, fltSpeed: float, fltDelta: float) -> void:
	# The skates stay on the road, and the rest leans over them.
	var bscLean: Basis = Basis(Vector3.FORWARD, fltLean)
	var vc3Hips: Vector3 = bscLean * vc3Pose[HIPS]
	var vc3Body: Vector3 = vc3Pose[BODY]
	# The shoulders are held a little more upright than the hips.
	var bscBody: Basis = Basis(Vector3.FORWARD, fltLean * 0.75 + vc3Body.z) * Basis(Vector3.UP, vc3Body.y) * Basis(Vector3.RIGHT, -vc3Body.x)
	var bscLevel: Basis = Basis(Vector3.FORWARD, fltLean * 0.75 + vc3Body.z) * Basis(Vector3.UP, vc3Body.y)
	var vc3Neck: Vector3 = vc3Hips + bscBody.y * FLT_BACK
	var vc3Chest: Vector3 = vc3Hips + bscBody.y * FLT_BACK * 0.82
	var vc3Head: Vector3 = vc3Neck + bscBody.y * 0.09 + bscLevel * Vector3(0.0, 0.11, -0.05)
	_vc3Eyes = vc3Head + bscLevel * Vector3(0.0, 0.05, -0.12)
	_place("Hips", vc3Hips, bscBody)
	_place("Body", vc3Hips + bscBody.y * FLT_BACK * 0.52, bscBody)
	_stretch("Neck", vc3Neck - bscBody.y * 0.03, vc3Head)
	# Looking where they go, whatever the back does.
	var bscLook: Basis = Basis(Vector3.FORWARD, fltLean * 0.45) * Basis(Vector3.RIGHT, -vc3Body.x * 0.12)
	_place("Head", vc3Head, bscLook)
	_place("Visor", vc3Head + bscLook * Vector3(0.0, -0.045, -0.045), bscLook)
	_place("Peak", vc3Head + bscLook * Vector3(0.0, 0.035, -0.15), bscLook)
	_place("Stripe", vc3Head, bscLook)
	for intSide: int in 2:
		var fltOut: float = -1.0 if intSide == 0 else 1.0
		var strSide: String = "Left" if intSide == 0 else "Right"
		var vc3Mirror: Vector3 = Vector3(fltOut, 1.0, 1.0)
		var vc3Shoulder: Vector3 = vc3Chest + bscBody * Vector3(fltOut * FLT_SHOULDER_WIDE, 0.02, 0.0)
		var vc3Hand: Vector3 = vc3Shoulder + bscLevel * (vc3Pose[HAND_LEFT + intSide] * vc3Mirror)
		vc3Hand = _within(vc3Shoulder, vc3Hand, FLT_UPPER_ARM + FLT_FOREARM)
		var vc3Elbow: Vector3 = SkinnedRider.joint(vc3Shoulder, vc3Hand, FLT_UPPER_ARM, FLT_FOREARM, bscLevel * _elbow_way(bscLevel.inverse() * (vc3Hand - vc3Shoulder), fltOut))
		_place("Shoulder" + strSide, vc3Shoulder, bscBody)
		_stretch("Arm" + strSide, vc3Shoulder, vc3Elbow)
		_place("Elbow" + strSide, vc3Elbow, bscBody)
		_stretch("Forearm" + strSide, vc3Elbow, vc3Hand)
		_place("Hand" + strSide, vc3Hand, bscBody)
		_place_leg(intSide, strSide, fltOut, vc3Pose, vc3Hips + bscBody.x * fltOut * FLT_HIP_WIDE, fltLean, fltSpeed, fltDelta)
	_follow()


func _place_leg(intSide: int, strSide: String, fltOut: float, vc3Pose: PackedVector3Array, vc3Hip: Vector3, fltLean: float, fltSpeed: float, fltDelta: float) -> void:
	var vc3Foot: Vector3 = vc3Pose[FOOT_LEFT + intSide] * Vector3(fltOut, 1.0, 1.0)
	var bolDown: bool = vc3Foot.y < 0.015
	var fltToes: float = _toes(intSide, fltOut, vc3Foot, bolDown, fltSpeed, fltDelta)
	var vc3Toes: Vector3 = vc3Pose[TOES]
	fltToes = lerpf(fltToes, vc3Toes.x if intSide == 0 else vc3Toes.y, vc3Toes.z)
	_arrToes[intSide] = fltToes
	arrTouch[intSide] = vc3Foot
	arrDown[intSide] = bolDown
	var bscSkate: Basis = Basis(Vector3.UP, -fltToes)
	# It tips over with the leg, on the edges of its wheels, and toes down while it is in the air.
	var vc3Leg: Vector3 = (vc3Hip - vc3Foot).normalized()
	var fltTip: float = clampf(atan2(vc3Leg.dot(bscSkate.x), vc3Leg.y) * 0.8, -0.9, 0.9)
	bscSkate = bscSkate * Basis(Vector3.FORWARD, fltTip) * Basis(Vector3.RIGHT, -clampf(vc3Foot.y * 3.5, 0.0, 0.6))
	var vc3Ankle: Vector3 = vc3Foot + bscSkate * Vector3(0.0, FLT_ANKLE, 0.03)
	var vc3Reached: Vector3 = _within(vc3Hip, vc3Ankle, FLT_THIGH + FLT_SHIN)
	# (Too far for the leg: the hips come down to it rather than the skate leaving the road.)
	if not vc3Reached.is_equal_approx(vc3Ankle):
		vc3Hip += vc3Ankle - vc3Reached
	var vc3Forward: Vector3 = bscSkate * Vector3(0.0, 0.0, -1.0)
	var vc3Knee: Vector3 = SkinnedRider.joint(vc3Hip, vc3Ankle, FLT_THIGH, FLT_SHIN, (Vector3(fltLean * 0.4 + fltOut * 0.12, 0.25, -1.0) + vc3Forward * 0.6).normalized())
	_stretch("Thigh" + strSide, vc3Hip, vc3Knee)
	_place("Knee" + strSide, vc3Knee, Basis.IDENTITY)
	_stretch("Shin" + strSide, vc3Knee, vc3Ankle)
	_nodSkates[intSide].transform = Transform3D(bscSkate, vc3Foot)


## Which way a skate points so that its wheels roll (radians to the right): the way it moves over the road, which is how fast it goes
## to the side against how fast the road goes by under it.
func _toes(intSide: int, fltOut: float, vc3Foot: Vector3, bolDown: bool, fltSpeed: float, fltDelta: float) -> float:
	var vc3Was: Vector3 = _arrWas[intSide]
	_arrWas[intSide] = vc3Foot
	if fltDelta <= 0.0 or not vc3Was.is_finite():
		return _arrToes[intSide]
	if not bolDown: # Turning in the air to how it will be set down.
		return lerpf(_arrToes[intSide], fltOut * 0.08, _share(9.0, fltDelta))
	var vc3Went: Vector3 = (vc3Foot - vc3Was) / fltDelta
	var fltRolled: float = maxf(absf(fltSpeed) - vc3Went.z, 0.6)
	var fltWanted: float = clampf(atan2(vc3Went.x, fltRolled), -FLT_MOST_TOE, FLT_MOST_TOE)
	return lerpf(_arrToes[intSide], fltWanted, _share(60.0, fltDelta))


## The side of the arm that the elbow points to: behind a hanging arm, below one held in front, and above one swung back, as an elbow only
## bends forwards.
static func _elbow_way(vc3Arm: Vector3, fltOut: float) -> Vector3:
	return vc3Arm.normalized().cross(Vector3.RIGHT) + Vector3(fltOut * 0.35, -0.1, 0.2)


static func _within(vc3From: Vector3, vc3To: Vector3, fltMost: float) -> Vector3:
	return vc3From + (vc3To - vc3From).limit_length(fltMost * 0.998)


static func _share(fltRate: float, fltDelta: float) -> float:
	return 1.0 - exp(-fltRate * fltDelta)


func _place(strPart: String, vc3At: Vector3, bscTurn: Basis) -> void:
	(_dicParts[strPart] as Node3D).transform = Transform3D(bscTurn, vc3At)


# ---------------------------------------------------------------- the placeholder skater

func _make_rider() -> Node3D:
	var nodRoot: Node3D = Node3D.new()
	nodRoot.name = "Rider"
	_nodSkates.clear()
	_arrWas = [Vector3.INF, Vector3.INF]
	var matShirt: StandardMaterial3D = _paint(_colour(0), 0.7)
	var matShorts: StandardMaterial3D = _paint(_colour(3), 0.75)
	var matSkin: StandardMaterial3D = _paint(colSuit.lightened(0.3) if _bolOwnPaint and arrPaint.is_empty() else colSkin, 0.6)
	var matPads: StandardMaterial3D = _paint(colPads, 0.5)
	var matHelmet: StandardMaterial3D = _paint(_colour(2), 0.25)
	var matStripe: StandardMaterial3D = _paint(_colour(1), 0.35)
	_part(nodRoot, "Hips", _egg(Vector3(0.165, 0.14, 0.14)), matShorts)
	_part(nodRoot, "Body", _egg(Vector3(0.19, 0.29, 0.125)), matShirt)
	_part(nodRoot, "Neck", _limb(0.055, 0.05), matSkin)
	_part(nodRoot, "Head", _egg(Vector3(0.115, 0.13, 0.135)), matHelmet)
	_part(nodRoot, "Visor", _egg(Vector3(0.085, 0.09, 0.1)), matSkin)
	_part(nodRoot, "Peak", _box(Vector3(0.14, 0.012, 0.07)), matPads)
	_part(nodRoot, "Stripe", _egg(Vector3(0.03, 0.134, 0.139)), matStripe)
	for strSide: String in ["Left", "Right"]:
		_part(nodRoot, "Shoulder" + strSide, _ball(0.07), matShirt)
		_part(nodRoot, "Arm" + strSide, _limb(0.045, 0.055), matShirt)
		_part(nodRoot, "Elbow" + strSide, _ball(0.052), matPads)
		_part(nodRoot, "Forearm" + strSide, _limb(0.033, 0.043), matSkin)
		_part(nodRoot, "Hand" + strSide, _ball(0.047), matPads)
		_part(nodRoot, "Thigh" + strSide, _limb(0.065, 0.095), matShorts)
		_part(nodRoot, "Knee" + strSide, _ball(0.073), matPads)
		_part(nodRoot, "Shin" + strSide, _limb(0.045, 0.062), matSkin)
		var nodSkate: Node3D = _make_skate()
		nodSkate.name = "Skate" + strSide
		nodRoot.add_child(nodSkate)
		_nodSkates.append(nodSkate)
	return nodRoot


func _part(nodRoot: Node3D, strPart: String, mshShape: Mesh, matLook: Material) -> void:
	_dicParts[strPart] = _add(nodRoot, strPart, mshShape, Vector3.ZERO, matLook)


## A boot on four wheels in a row, its origin where they touch the road.
func _make_skate() -> Node3D:
	var nodSkate: Node3D = Node3D.new()
	var matBoot: StandardMaterial3D = _paint(_colour(1), 0.45)
	var matFrame: StandardMaterial3D = _paint(colPads, 0.4)
	var matWheel: StandardMaterial3D = _paint(colBike if _bolOwnPaint and arrPaint.is_empty() else colWheels, 0.5)
	var nodCuff: MeshInstance3D = _add(nodSkate, "Cuff", _limb(0.062, 0.068), Vector3(0.0, 0.215, 0.045), matBoot)
	nodCuff.scale = Vector3(1.0, 0.17, 1.15)
	_add(nodSkate, "Boot", _egg(Vector3(0.055, 0.058, 0.145)), Vector3(0.0, 0.14, -0.03), matBoot)
	_add(nodSkate, "Buckle", _box(Vector3(0.13, 0.022, 0.05)), Vector3(0.0, 0.235, 0.0), matFrame)
	_add(nodSkate, "Frame", _box(Vector3(0.034, 0.05, 0.25)), Vector3(0.0, 0.075, -0.02), matFrame)
	for intWheel: int in 4:
		_add(nodSkate, "Wheel", _tube(0.04, 0.026), Vector3(0.0, 0.04, -0.145 + float(intWheel) * 0.083), matWheel).rotation.z = PI * 0.5
	return nodSkate


static func _egg(vc3Radius: Vector3) -> ArrayMesh:
	var mshBall: SphereMesh = _ball(1.0)
	var stEgg: SurfaceTool = SurfaceTool.new()
	stEgg.append_from(mshBall, 0, Transform3D(Basis.from_scale(vc3Radius), Vector3.ZERO))
	return stEgg.commit()
