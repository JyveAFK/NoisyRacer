class_name SkinnedRider
extends RefCounted
## Moves your own skinned character as the placeholder riders move: MotorbikeModel, SidecarModel, KartModel, SkaterModel and TrolleyModel bend their
## placeholder as always, unseen, and this turns the character's bones to match. Hands stay on the bars, feet on the pegs, pedals or
## skates, and elbows and knees bend the way they should, whatever the length of the character's own arms and legs.
##
## Drop it in: nothing to do. Set a scene with a Skeleton3D as scnRider or scnPassenger of one of those models. Its bones are found by the
## names of Godot's humanoid skeleton (in the import settings of the character: Skeleton3D > Retarget > Bone Map, a new BoneMap with
## a SkeletonProfileHumanoid), or by the usual names of Mixamo, Unreal and Blender rigs. It may face any way, at any size, in a T or an
## A pose. Animations of its own are switched off. A scene without a skeleton still moves as one stiff piece.
##
## The spine, neck, head, arms, legs, hands and feet are turned, and the fingers are closed once. The face, and any other bones, stay as
## they are; hair or cloth on SkeletonModifier3D nodes (spring bones) works on top.

## The bones it needs, with other names they may have.
const DIC_MIDDLE: Dictionary = {"Hips": ["hips", "pelvis"], "Head": ["head"]}
const DIC_SIDES: Dictionary = {"UpperArm": ["upperarm", "arm"], "LowerArm": ["lowerarm", "forearm"], "Hand": ["hand"],
	"UpperLeg": ["upperleg", "upleg", "thigh"], "LowerLeg": ["lowerleg", "leg", "shin", "calf"], "Foot": ["foot"]}
const FLT_LEG: float = 0.89                     # the placeholder's, hip to ankle (m)
const FLT_BODY: float = 0.8                     # the most from the hips to the head, for those with short legs (m)
const FLT_ROUND: float = 0.32                   # how far the back is rounded when bent right forward, each end (radians)
const FLT_SWING: float = 0.12                   # the most an elbow or knee swings round its limb in a frame (radians)
const FLT_CHIN: float = 0.14                    # from the middle of the placeholder's head down to where a head turns, for bolInside (m)
const FLT_SEAT_LOW: float = 0.1                 # their hips go so far below the placeholder's at the most (m)
const FLT_WRIST: float = 1.0                    # and the most a wrist bends (radians)

## They sit in a closed car: the head stays where the placeholder's is, whatever the length of their back, and hands and feet reach as far as they do.
var bolInside: bool = false

var _nodBones: Skeleton3D = null
var _dicAt: Dictionary = {}                     # "LeftHand" -> its number
var _arrBack: Array[int] = []                   # from above the hips to where the arms begin
var _intNeck: int = -1
var _trnRest: Array[Transform3D] = []           # every bone at rest, in the skeleton
var _bscRest: Basis = Basis.IDENTITY            # to their right, up, and behind them, at rest
var _trnTo: Transform3D = Transform3D.IDENTITY  # from the rider into the skeleton

var _dicHinges: Dictionary = {}                 # "LeftUpperArm" -> what its elbow turned about in the last frame, in the skeleton


## One for this character, or null if it has no skeleton, or not the bones. Scales it so that its legs are as long as the placeholder's,
## or less if that made a giant of it (bolFit).
static func make(nodOwn: Node3D, bolFit: bool = true, fltCurl: float = 0.0) -> SkinnedRider:
	var arrFound: Array[Node] = nodOwn.find_children("*", "Skeleton3D", true, false)
	if nodOwn is Skeleton3D:
		arrFound.push_front(nodOwn)
	if arrFound.is_empty():
		return null
	var objNew: SkinnedRider = SkinnedRider.new()
	objNew._nodBones = arrFound[0] as Skeleton3D
	var arrMissing: PackedStringArray = objNew._find_bones()
	if not arrMissing.is_empty():
		push_warning("%s moves as one stiff piece: its skeleton has no bones for %s. Give it a Bone Map with a SkeletonProfileHumanoid in its import settings." % [nodOwn.name, ", ".join(arrMissing)])
		return null
	objNew._measure()
	if bolFit:
		var fltLeg: float = objNew._long("LeftUpperLeg", "LeftLowerLeg") + objNew._long("LeftLowerLeg", "LeftFoot")
		var fltBody: float = objNew._long("LeftUpperLeg", "Head")
		nodOwn.scale *= minf(FLT_LEG / maxf(fltLeg, 0.001), FLT_BODY / maxf(fltBody, 0.001)) / objNew._from_root(nodOwn).basis.get_scale().y
	objNew._trnTo = objNew._from_root(nodOwn).affine_inverse()
	objNew._close_hands(fltCurl)
	for strKind: String in ["AnimationPlayer", "AnimationTree"]: # They would fight over the bones.
		for nodMixer: Node in nodOwn.find_children("*", strKind, true, false):
			(nodMixer as AnimationMixer).active = false
	return objNew


## From the rider's own eyes: without the head, which would be in the way.
func hide_head(bolHide: bool) -> void:
	_nodBones.set_bone_pose_scale(_intNeck if _intNeck >= 0 else _at("Head"), Vector3.ONE * 0.001 if bolHide else Vector3.ONE)


## How high the ankles are above what the character stands on at rest (m), for one with skates of its own.
func ankle() -> float:
	var trnOut: Transform3D = _trnTo.affine_inverse()
	return (trnOut * _trnRest[_at("LeftFoot")].origin).y - trnOut.origin.y


## Where their own eyes are about, in the rider.
func eyes() -> Vector3:
	return _trnTo.affine_inverse() * _nodBones.get_bone_global_pose(_at("Head")).origin + Vector3(0.0, 0.09, -0.1)


## Turns the bones to where these parts of a placeholder are, strWho in front of their names. arrSkates: where the skates are, for
## those who stand on some, and fltAnkle how high above their wheels the ankles are.
func follow(dicParts: Dictionary, strWho: String, arrSkates: Array[Node3D] = [], fltAnkle: float = 0.0) -> void:
	var arrArms: Array[PackedVector3Array] = []
	var arrLegs: Array[PackedVector3Array] = []
	for strSide: String in ["Left", "Right"]:
		arrArms.append(_ends(dicParts[strWho + "Arm" + strSide], dicParts[strWho + "Forearm" + strSide]))
		arrLegs.append(_ends(dicParts[strWho + "Thigh" + strSide], dicParts[strWho + "Shin" + strSide]))
	var bscTo: Basis = _trnTo.basis.orthonormalized()
	var arrFeet: Array[Basis] = []
	for intSide: int in 2:
		if arrSkates.is_empty():
			arrFeet.append(_foot(arrLegs[intSide], bscTo * (dicParts[strWho + "Boot" + ["Left", "Right"][intSide]] as Node3D).basis.y.normalized()))
			continue
		var trnSkate: Transform3D = arrSkates[intSide].transform
		arrFeet.append(bscTo * trnSkate.basis.orthonormalized())
		if fltAnkle > 0.0:
			arrLegs[intSide][2] = _trnTo * (trnSkate * Vector3(0.0, fltAnkle, 0.03))
	var fltPalm: float = _palm()
	var arrWrists: Array[Vector3] = []
	for arrArm: PackedVector3Array in arrArms:
		arrWrists.append(arrArm[2] - (arrArm[2] - arrArm[1]).normalized() * fltPalm)

	_turn_body(arrArms, arrLegs, arrWrists, bscTo, _trnTo * ((dicParts[strWho + "Head"] as Node3D).position + Vector3.DOWN * FLT_CHIN))
	var bscLook: Basis = bscTo * (dicParts[strWho + "Head"] as Node3D).basis.orthonormalized() * _bscRest.inverse()
	if _intNeck >= 0:
		var intBelow: int = _nodBones.get_bone_parent(_intNeck)
		var bscBelow: Basis = _nodBones.get_bone_global_pose(intBelow).basis.orthonormalized() * _trnRest[intBelow].basis.inverse()
		_turn(_intNeck, bscBelow.slerp(bscLook, 0.5))
	_turn(_at("Head"), bscLook)

	for intSide: int in 2:
		var strSide: String = ["Left", "Right"][intSide]
		_reach(strSide + "UpperLeg", strSide + "LowerLeg", strSide + "Foot", arrLegs[intSide][2], _bent(arrLegs[intSide], -bscTo.z), -_bscRest.z)
		_turn(_at(strSide + "Foot"), arrFeet[intSide] * _bscRest.inverse())
		var vc3Way: Vector3 = _bent(arrArms[intSide], -bscTo.y)
		_reach(strSide + "UpperArm", strSide + "LowerArm", strSide + "Hand", arrWrists[intSide], vc3Way, _bscRest.z)
		# The hand goes on from the forearm, and bends at the wrist to where the placeholder's points.
		var bscFore: Basis = _nodBones.get_bone_global_pose(_at(strSide + "LowerArm")).basis.orthonormalized() * _trnRest[_at(strSide + "LowerArm")].basis.inverse()
		var vc3Fore: Vector3 = (bscFore * (_trnRest[_at(strSide + "Hand")].origin - _trnRest[_at(strSide + "LowerArm")].origin)).normalized()
		var qtnWrist: Quaternion = Quaternion(vc3Fore, (arrArms[intSide][2] - arrArms[intSide][1]).normalized())
		var fltWrist: float = qtnWrist.get_angle()
		if fltWrist > FLT_WRIST: # (While the arm swings round: no further than a wrist goes, and less again the nearer that is to backwards.)
			qtnWrist = Quaternion(qtnWrist.get_axis(), FLT_WRIST * (PI - fltWrist) / (PI - FLT_WRIST))
		_turn(_at(strSide + "Hand"), Basis(qtnWrist) * bscFore)


## The hips, and a back that is a little round when it is bent forward. It leans further towards hands or feet that are out of reach.
func _turn_body(arrArms: Array[PackedVector3Array], arrLegs: Array[PackedVector3Array], arrWrists: Array[Vector3], bscTo: Basis, vc3Head: Vector3) -> void:
	var vc3Hips: Vector3 = (arrLegs[0][0] + arrLegs[1][0]) * 0.5
	var vc3Up: Vector3 = (arrArms[0][0] + arrArms[1][0]) * 0.5 - vc3Hips
	var vc3HipsRight: Vector3 = arrLegs[1][0] - arrLegs[0][0]
	var vc3Right: Vector3 = arrArms[1][0] - arrArms[0][0]
	var vc3RestHips: Vector3 = (_trnRest[_at("LeftUpperLeg")].origin + _trnRest[_at("RightUpperLeg")].origin) * 0.5
	var fltArm: float = (_long("LeftUpperArm", "LeftLowerArm") + _long("LeftLowerArm", "LeftHand")) * 0.985
	var fltLeg: float = (_long("LeftUpperLeg", "LeftLowerLeg") + _long("LeftLowerLeg", "LeftFoot")) * 0.995
	var fltBack: float = ((_trnRest[_at("LeftUpperArm")].origin + _trnRest[_at("RightUpperArm")].origin) * 0.5 - vc3RestHips).length()
	vc3Up = vc3Up.normalized() * fltBack
	if bolInside: # A longer back lies back further, or it would go through the floor.
		var fltTall: float = (_trnRest[_at("Head")].origin - vc3RestHips).length()
		var fltFloor: float = (vc3Hips - vc3Head).dot(bscTo.y) - FLT_SEAT_LOW / _trnTo.affine_inverse().basis.get_scale().y
		var fltDown: float = maxf(-fltTall * vc3Up.normalized().dot(bscTo.y), fltFloor)
		vc3Hips = vc3Head + bscTo.y * fltDown - bscTo.z * sqrt(maxf(fltTall * fltTall - fltDown * fltDown, 0.0))
		vc3Up = (vc3Head - vc3Hips).normalized() * fltBack
	for intTry: int in 0 if bolInside else 8:
		var bscHips: Basis = _upright(vc3Up, vc3HipsRight) * _bscRest.inverse()
		var bscBody: Basis = _upright(vc3Up, vc3Right) * _bscRest.inverse()
		var vc3Down: Vector3 = Vector3.ZERO
		var vc3Out: Vector3 = Vector3.ZERO
		for intSide: int in 2:
			var strSide: String = ["Left", "Right"][intSide]
			vc3Down += _short(vc3Hips + bscHips * (_trnRest[_at(strSide + "UpperLeg")].origin - vc3RestHips), arrLegs[intSide][2], fltLeg)
			vc3Out += _short(vc3Hips + bscBody * (_trnRest[_at(strSide + "UpperArm")].origin - vc3RestHips), arrWrists[intSide], fltArm)
		# (What leaning can't do, sliding along does.)
		vc3Hips += vc3Down + vc3Up.normalized() * maxf(vc3Out.dot(vc3Up.normalized()), 0.0) * 0.5
		vc3Up = (vc3Up + vc3Out).normalized() * fltBack
	var fltRound: float = FLT_ROUND * clampf(vc3Up.normalized().dot(-bscTo.z), 0.0, 1.0)
	var bscNow: Basis = _upright(vc3Up, vc3HipsRight)
	var bscLow: Basis = bscNow * Basis(Vector3.RIGHT, fltRound) * _bscRest.inverse()
	var intHips: int = _at("Hips")
	var vc3At: Vector3 = vc3Hips + bscLow * (_trnRest[intHips].origin - vc3RestHips)
	var intBelow: int = _nodBones.get_bone_parent(intHips)
	_nodBones.set_bone_pose_position(intHips, _nodBones.get_bone_global_pose(intBelow).affine_inverse() * vc3At if intBelow >= 0 else vc3At)
	_turn(intHips, bscLow)
	for intBone: int in _arrBack.size():
		var fltShare: float = float(intBone + 1) / float(_arrBack.size())
		bscNow = _upright(vc3Up, vc3HipsRight.lerp(vc3Right, fltShare))
		_turn(_arrBack[intBone], bscNow * Basis(Vector3.RIGHT, fltRound * (1.0 - 2.0 * fltShare)) * _bscRest.inverse())


## An arm or a leg, with its end where it should be and the joint in the middle on the side of vc3Way. vc3RestWay is that side at rest.
func _reach(strFirst: String, strSecond: String, strEnd: String, vc3To: Vector3, vc3Way: Vector3, vc3RestWay: Vector3) -> void:
	var vc3From: Vector3 = _nodBones.get_bone_global_pose(_at(strFirst)).origin
	# Both bones turn about the joint's own hinge. (Not by vc3Way: a limb folded up past it would spin half a turn about its length.)
	var vc3Hinge: Vector3 = _ease_hinge(strFirst, (vc3To - vc3From).normalized(), vc3Way)
	var vc3Middle: Vector3 = joint(vc3From, vc3To, _long(strFirst, strSecond), _long(strSecond, strEnd), vc3Hinge.cross(vc3To - vc3From))
	var vc3Rest: Vector3 = _trnRest[_at(strSecond)].origin
	_turn(_at(strFirst), _hinged(vc3Middle - vc3From, vc3Hinge) * _frame(vc3Rest - _trnRest[_at(strFirst)].origin, vc3RestWay).inverse())
	_turn(_at(strSecond), _hinged(vc3To - vc3Middle, vc3Hinge) * _frame(_trnRest[_at(strEnd)].origin - vc3Rest, vc3RestWay).inverse())


## Which way a limb's elbow or knee is hinged, across vc3Along, to bend towards vc3Way. A limb that is nearly straight, or points where its
## elbow should go, can have that change its mind in a moment: then it swings round there over some frames.
func _ease_hinge(strLimb: String, vc3Along: Vector3, vc3Way: Vector3) -> Vector3:
	var vc3Hinge: Vector3 = vc3Along.cross(vc3Way).normalized()
	if _dicHinges.has(strLimb):
		var vc3Was: Vector3 = _dicHinges[strLimb]
		vc3Was = (vc3Was - vc3Along * vc3Was.dot(vc3Along)).normalized()
		if vc3Was != Vector3.ZERO:
			var fltFar: float = vc3Was.signed_angle_to(vc3Hinge, vc3Along)
			vc3Hinge = vc3Was.rotated(vc3Along, clampf(fltFar, -FLT_SWING, FLT_SWING))
	_dicHinges[strLimb] = vc3Hinge
	return vc3Hinge


## Where a knee or elbow is between two ends, bent towards vc3Way.
static func joint(vc3From: Vector3, vc3To: Vector3, fltFirst: float, fltSecond: float, vc3Way: Vector3) -> Vector3:
	var vc3Along: Vector3 = vc3To - vc3From
	var fltLong: float = clampf(vc3Along.length(), absf(fltFirst - fltSecond) * 1.001, (fltFirst + fltSecond) * 0.9999)
	vc3Along = vc3Along.normalized()
	var fltTo: float = (fltFirst * fltFirst - fltSecond * fltSecond + fltLong * fltLong) / (2.0 * fltLong)
	var vc3Out: Vector3 = (vc3Way - vc3Along * vc3Way.dot(vc3Along)).normalized()
	return vc3From + vc3Along * fltTo + vc3Out * sqrt(maxf(fltFirst * fltFirst - fltTo * fltTo, 0.0))


## Turns a bone from how it is at rest by this much, in the skeleton. (Those it hangs from first.)
func _turn(intBone: int, bscBy: Basis) -> void:
	var bscWanted: Basis = bscBy * _trnRest[intBone].basis
	var intBelow: int = _nodBones.get_bone_parent(intBone)
	if intBelow >= 0:
		bscWanted = _nodBones.get_bone_global_pose(intBelow).basis.orthonormalized().inverse() * bscWanted
	_nodBones.set_bone_pose_rotation(intBone, bscWanted.orthonormalized().get_rotation_quaternion())


## A limb of the placeholder in the skeleton: where it starts, bends and ends.
func _ends(nodFirst: Node3D, nodSecond: Node3D) -> PackedVector3Array:
	return PackedVector3Array([_trnTo * (nodFirst.position - nodFirst.basis.y * 0.5), _trnTo * (nodSecond.position - nodSecond.basis.y * 0.5),
		_trnTo * (nodSecond.position + nodSecond.basis.y * 0.5)])


## The side to which a limb bends. Straight ones have none: vc3Else.
static func _bent(arrLimb: PackedVector3Array, vc3Else: Vector3) -> Vector3:
	var vc3Along: Vector3 = (arrLimb[2] - arrLimb[0]).normalized()
	var vc3Way: Vector3 = arrLimb[1] - arrLimb[0]
	vc3Way -= vc3Along * vc3Way.dot(vc3Along)
	return vc3Way.normalized() if vc3Way.length() > (arrLimb[1] - arrLimb[0]).length() * 0.01 else vc3Else


## A foot that points this way, its instep to the front of the shin.
static func _foot(arrLeg: PackedVector3Array, vc3Toes: Vector3) -> Basis:
	var vc3Shin: Vector3 = (arrLeg[2] - arrLeg[1]).normalized()
	var vc3Right: Vector3 = (arrLeg[2] - arrLeg[0]).cross(_bent(arrLeg, -vc3Shin)).normalized()
	vc3Right = (vc3Right - vc3Toes * vc3Right.dot(vc3Toes)).normalized()
	return Basis(vc3Right, vc3Right.cross(vc3Toes), -vc3Toes)


## How far, and which way, something is out of reach.
static func _short(vc3From: Vector3, vc3To: Vector3, fltReach: float) -> Vector3:
	var vc3Way: Vector3 = vc3To - vc3From
	return vc3Way.normalized() * maxf(vc3Way.length() - fltReach, 0.0)


static func _frame(vc3Along: Vector3, vc3Way: Vector3) -> Basis:
	var vc3Y: Vector3 = vc3Along.normalized()
	var vc3Z: Vector3 = (vc3Way - vc3Y * vc3Way.dot(vc3Y)).normalized()
	return Basis(vc3Y.cross(vc3Z), vc3Y, vc3Z)


## The same for a limb that bends about this hinge.
static func _hinged(vc3Along: Vector3, vc3Hinge: Vector3) -> Basis:
	var vc3Y: Vector3 = vc3Along.normalized()
	var vc3X: Vector3 = (vc3Hinge - vc3Y * vc3Hinge.dot(vc3Y)).normalized()
	return Basis(vc3X, vc3Y, vc3X.cross(vc3Y))


static func _upright(vc3Up: Vector3, vc3Right: Vector3) -> Basis:
	var vc3Y: Vector3 = vc3Up.normalized()
	var vc3X: Vector3 = (vc3Right - vc3Y * vc3Right.dot(vc3Y)).normalized()
	return Basis(vc3X, vc3Y, vc3X.cross(vc3Y))


# ---------------------------------------------------------------- the character's own bones

func _at(strBone: String) -> int:
	return int(_dicAt[strBone])


func _long(strFrom: String, strTo: String) -> float:
	return _trnRest[_at(strFrom)].origin.distance_to(_trnRest[_at(strTo)].origin)


## From the wrist to the middle of the hand.
func _palm() -> float:
	return _long("LeftLowerArm", "LeftHand") * 0.33


func _from_root(nodOwn: Node3D) -> Transform3D:
	var trnOut: Transform3D = nodOwn.transform
	var nodAt: Node = _nodBones
	var trnIn: Transform3D = Transform3D.IDENTITY
	while nodAt != nodOwn:
		if nodAt is Node3D:
			trnIn = (nodAt as Node3D).transform * trnIn
		nodAt = nodAt.get_parent()
	return trnOut * trnIn


## "mixamorig:LeftArm", "upper_arm.L" and "LeftUpperArm" without what differs.
static func _plain(strBone: String) -> String:
	var strOut: String = strBone.get_slice(":", strBone.get_slice_count(":") - 1).to_lower().trim_prefix("mixamorig")
	for strDrop: String in ["_", ".", " ", "-"]:
		strOut = strOut.replace(strDrop, "")
	return strOut


## Finds the bones, and says which are missing.
func _find_bones() -> PackedStringArray:
	var dicPlain: Dictionary = {}
	for intBone: int in _nodBones.get_bone_count():
		dicPlain.get_or_add(_plain(_nodBones.get_bone_name(intBone)), intBone)
	var dicNames: Dictionary = DIC_MIDDLE.duplicate()
	for strPart: String in DIC_SIDES:
		for strSide: String in ["Left", "Right"]:
			var arrNames: Array[String] = []
			for strName: String in DIC_SIDES[strPart]:
				arrNames.append(strSide.to_lower() + strName)
				arrNames.append(strName + strSide.left(1).to_lower())
			dicNames[strSide + strPart] = arrNames
	var arrMissing: PackedStringArray = PackedStringArray()
	for strBone: String in dicNames:
		for strName: String in dicNames[strBone]:
			if dicPlain.has(strName):
				_dicAt[strBone] = dicPlain[strName]
				break
		if not _dicAt.has(strBone):
			arrMissing.append(strBone)
	return arrMissing


func _measure() -> void:
	for intBone: int in _nodBones.get_bone_count():
		var trnBone: Transform3D = _nodBones.get_bone_global_rest(intBone)
		_trnRest.append(Transform3D(trnBone.basis.orthonormalized(), trnBone.origin))
	_nodBones.reset_bone_poses()
	var vc3Hips: Vector3 = (_trnRest[_at("LeftUpperLeg")].origin + _trnRest[_at("RightUpperLeg")].origin) * 0.5
	_bscRest = _upright(_trnRest[_at("Head")].origin - vc3Hips, _trnRest[_at("RightUpperLeg")].origin - _trnRest[_at("LeftUpperLeg")].origin)
	# The back goes up to the last bone that both arms hang from.
	var arrLeft: Array[int] = _down_from(_at("LeftUpperArm"))
	for intBone: int in _down_from(_at("RightUpperArm")):
		if intBone in arrLeft:
			_arrBack.push_front(intBone)
	var intNeck: int = _nodBones.get_bone_parent(_at("Head"))
	if intNeck >= 0 and intNeck != _at("Hips") and intNeck not in _arrBack:
		_intNeck = intNeck


## The bones it hangs from, up to the hips.
func _down_from(intBone: int) -> Array[int]:
	var arrOut: Array[int] = []
	var intAt: int = _nodBones.get_bone_parent(intBone)
	while intAt >= 0 and intAt != _at("Hips"):
		arrOut.append(intAt)
		intAt = _nodBones.get_bone_parent(intAt)
	return arrOut


## Bends every joint of the fingers by so much (radians), towards the palm. Not the thumbs.
func _close_hands(fltCurl: float) -> void:
	for strSide: String in ["Left", "Right"]:
		var intHand: int = _at(strSide + "Hand")
		var vc3Arm: Vector3 = (_trnRest[intHand].origin - _trnRest[_at(strSide + "LowerArm")].origin).normalized()
		var vc3Palm: Vector3 = _bscRest.z.cross(vc3Arm) * (1.0 if strSide == "Left" else -1.0)
		var arrTodo: Array[int] = []
		arrTodo.assign(_nodBones.get_bone_children(intHand))
		while not arrTodo.is_empty():
			var intBone: int = arrTodo.pop_back()
			if _nodBones.get_bone_name(intBone).to_lower().contains("thumb"):
				continue
			var arrNext: PackedInt32Array = _nodBones.get_bone_children(intBone)
			arrTodo.append_array(Array(arrNext))
			var vc3Finger: Vector3 = vc3Arm
			if not arrNext.is_empty():
				vc3Finger = _trnRest[arrNext[0]].origin - _trnRest[intBone].origin
			var vc3Axis: Vector3 = vc3Finger.cross(vc3Palm)
			if vc3Axis.length_squared() > 0.0:
				var bscBelow: Basis = _trnRest[_nodBones.get_bone_parent(intBone)].basis
				var bscBent: Basis = bscBelow.inverse() * Basis(vc3Axis.normalized(), fltCurl) * _trnRest[intBone].basis
				_nodBones.set_bone_pose_rotation(intBone, bscBent.get_rotation_quaternion())
