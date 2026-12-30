extends "res://tools/skater_check.gd"
## Checks that skinned characters move as the placeholder riders do, on every vehicle: hands on the bars, feet on the pegs or in the
## skates, elbows and knees bending the right way. It makes two characters in code: one with Godot's bone names in a T pose, and a small one with
## Mixamo's names in an A pose, facing the other way and a hundred times too big inside. Or it tries one of yours (glTF).
## With --out it also takes pictures, which need a display.
## godot --headless --path . -s tools/rider_check.gd [-- --character=FILE.glb]
## godot --path . -s tools/rider_check.gd -- --out=FOLDER [--character=FILE.glb] [--only=skater]

const ARR_POSES: Array[Array] = [["straight", {"tuck": 1.0}], ["right", {"lean": 0.75, "steer": 0.4}], ["left", {"lean": -0.75, "steer": -0.4}],
	["brake", {"dive": 1.0, "brake": 1.0}], ["jump", {"air": true}], ["slow", {"speed": 1.5, "standing": true, "steer": 0.8, "effort": 1.0}], ["push", {"speed": 7.0, "effort": 1.0}]]

const INT_RIDE: int = 7200                      # frames of riding about
const FLT_MOST_TURN: float = 0.9                # radians a limb may turn in one of them (a skate that comes down does 0.7)


func _run() -> void:
	var strOut: String = ""
	var strOwn: String = ""
	var strOnly: String = ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--out="):
			strOut = strArg.trim_prefix("--out=")
		elif strArg.begins_with("--character="):
			strOwn = strArg.trim_prefix("--character=")
		elif strArg.begins_with("--only="):
			strOnly = strArg.trim_prefix("--only=")
	var dicCharacters: Dictionary = {}
	if strOwn != "":
		dicCharacters["own"] = _load_character(strOwn)
	else:
		dicCharacters["humanoid"] = _make_character(false)
		dicCharacters["small"] = _make_character(true)
	await process_frame
	if strOut != "":
		DirAccess.make_dir_recursive_absolute(strOut)
		_set_stage()
		root.size = Vector2i(540, 480)
	for strCharacter: String in dicCharacters:
		for strModel: String in ["bike", "sidecar", "kart", "skater", "trolley", "grand_prix", "stock_car"]:
			if strOnly != "" and strOnly != strModel:
				continue
			await _try(strCharacter, dicCharacters[strCharacter], strModel, strOut)
	await _check_runner(dicCharacters, strOut)
	_check_own_skates(dicCharacters.values()[0])
	_check_stiff()
	print("[rider_check] %s" % ("all good" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _expect(bolRight: bool, strWhat: String) -> void:
	print("[rider_check] %s %s" % ["ok  " if bolRight else "FAIL", strWhat])
	if not bolRight:
		_intFailed += 1


func _new_model(strModel: String) -> MotorbikeModel:
	match strModel:
		"sidecar":
			return SidecarModel.new()
		"kart":
			return KartModel.new()
		"skater":
			return SkaterModel.new()
		"trolley":
			return TrolleyModel.new()
		"grand_prix":
			return GrandPrixModel.new()
		"stock_car":
			return StockCarModel.new()
	return MotorbikeModel.new()


func _try(strCharacter: String, scnCharacter: PackedScene, strModel: String, strOut: String) -> void:
	var nodModel: MotorbikeModel = _new_model(strModel)
	nodModel.scnRider = scnCharacter
	if nodModel is SidecarModel:
		(nodModel as SidecarModel).scnPassenger = scnCharacter
	root.add_child(nodModel)
	var fltHands: float = 0.0
	var strWorst: String = ""
	var fltFeet: float = 0.0
	var fltBent: float = 1.0
	var intMade: int = nodModel._dicSkinned.size()
	for arrPose: Array in ARR_POSES:
		if arrPose[0] == "push" and strModel != "skater":
			continue
		var dicNow: Dictionary = _now(25.0, arrPose[1])
		for intFrame: int in 150:
			nodModel.pose(dicNow, FLT_FRAME)
			if intFrame % 5 > 0:
				continue
			for strWho: String in nodModel._dicSkinned:
				var arrOff: Array[float] = _measure(nodModel, strWho)
				if arrOff[0] > fltHands:
					fltHands = arrOff[0]
					strWorst = "%s%s, frame %d" % [arrPose[0], "" if strWho == "" else " (passenger)", intFrame]
				fltFeet = maxf(fltFeet, arrOff[1])
				if intFrame > 60: # (Until then they may still be swinging round there.)
					fltBent = minf(fltBent, arrOff[2])
		if strOut != "":
			for strView: String in ["side", "front"]:
				_look_from({"side": Vector3(4.6, 1.3, -0.6), "front": Vector3(1.9, 1.5, -4.2)}[strView], Vector3(0.0, 0.8, 0.0))
				await _shoot(strOut.path_join("%s_%s_%s_%s.png" % [strCharacter, strModel, arrPose[0], strView]))
	_expect(intMade == (2 if strModel == "sidecar" else 1), "%s, %s: the bones are found" % [strCharacter, strModel])
	_expect(fltHands < 0.05, "  hands where they should be, %.3f m off at the most: %s" % [fltHands, strWorst])
	_expect(fltFeet < 0.03 or nodModel._sits_inside(), "  feet too, %.3f m" % fltFeet)
	_expect(fltBent > -0.02, "  elbows and knees bend the right way (%.2f)" % fltBent)
	for intFrame: int in 60:
		nodModel.pose(_now(25.0), FLT_FRAME)
	var bolForwards: bool = true
	for strWho: String in nodModel._dicSkinned:
		var objSkinned: SkinnedRider = nodModel._dicSkinned[strWho]
		var vc3Right: Vector3 = objSkinned._nodBones.get_bone_global_pose(objSkinned._at("RightUpperArm")).origin - objSkinned._nodBones.get_bone_global_pose(objSkinned._at("LeftUpperArm")).origin
		bolForwards = bolForwards and (objSkinned._trnTo.affine_inverse().basis * vc3Right).normalized().x > 0.7
	_expect(bolForwards, "  they face forwards")
	nodModel.set_seen_from_seat(true)
	if strOut != "":
		nodModel.pose(_now(25.0), FLT_FRAME)
		_nodCamera.fov = 70.0
		_look_from(nodModel.eyes(), nodModel.eyes() + Vector3(0.0, -0.2, -1.0))
		await _shoot(strOut.path_join("%s_%s_seat.png" % [strCharacter, strModel]))
		_nodCamera.fov = 32.0
	nodModel.set_seen_from_seat(false)
	_check_smooth(nodModel, strModel)
	nodModel.pose_crash(0.5, 5.0, Vector3(0.0, 0.8, 0.0), Vector3(0.0, 0.0, -5.0), 0.3)
	nodModel.queue_free()
	await process_frame


## Rides about at random for a while: no arm, leg, hand or foot may spin round from one frame to the next, which crumples the skin.
func _check_smooth(nodModel: MotorbikeModel, strModel: String) -> void:
	var rngRide: RandomNumberGenerator = RandomNumberGenerator.new()
	rngRide.seed = 7
	var fltMost: float = 0.0
	var strWorst: String = ""
	var dicWas: Dictionary = {}
	var dicTo: Dictionary = {}
	var dicNow: Dictionary = _now(0.0)
	for intFrame: int in INT_RIDE:
		if intFrame % 60 == 0: # Something else to do.
			var bolSlow: bool = rngRide.randf() < 0.2 # Stood on the pegs in a slow turn, which hardly leans.
			var fltLean: float = rngRide.randf_range(-0.9, 0.9)
			dicTo = _now(2.0 if bolSlow else rngRide.randf_range(3.0, 60.0), {"lean": fltLean * (0.2 if bolSlow else 1.0), "steer": fltLean, "standing": bolSlow,
				"tuck": 0.0 if bolSlow else float(rngRide.randi_range(0, 1)), "dive": float(rngRide.randi_range(0, 1)), "air": not bolSlow and rngRide.randf() < 0.15,
				"effort": rngRide.randf(), "brake": rngRide.randf() if rngRide.randf() < 0.3 else 0.0, "passenger": clampf(fltLean * 2.0, -1.0, 1.0)})
			dicNow["standing"] = false
			dicNow["air"] = false
		for strWhat: String in dicTo: # As fast as the controller goes from one to the other.
			if dicTo[strWhat] is bool:
				if absf(float(dicNow.speed) - float(dicTo.speed)) < 1.0:
					dicNow[strWhat] = dicTo[strWhat]
			else:
				var fltStep: float = {"lean": 0.038, "speed": 2.0}.get(strWhat, 0.05)
				dicNow[strWhat] = move_toward(float(dicNow.get(strWhat, 0.0)), float(dicTo[strWhat]), fltStep)
		nodModel.pose(dicNow, FLT_FRAME)
		for strWho: String in nodModel._dicSkinned:
			var objSkinned: SkinnedRider = nodModel._dicSkinned[strWho]
			for strSide: String in ["Left", "Right"]:
				for strBone: String in SkinnedRider.DIC_SIDES:
					var qtnNow: Quaternion = objSkinned._nodBones.get_bone_global_pose(objSkinned._at(strSide + strBone)).basis.get_rotation_quaternion()
					var strKey: String = strWho + strSide + strBone
					var fltTurned: float = qtnNow.angle_to(dicWas.get(strKey, qtnNow))
					dicWas[strKey] = qtnNow
					if fltTurned > fltMost and intFrame > 0:
						fltMost = fltTurned
						strWorst = "%s, frame %d" % [strKey, intFrame]
	_expect(fltMost < FLT_MOST_TURN, "  nothing spins round, %.2f radians in a frame at the most: %s (%s)" % [fltMost, strWorst, strModel])


## How far the hands and feet are from where the placeholder has them (m), and how much elbows and knees bend the right way.
func _measure(nodModel: MotorbikeModel, strWho: String) -> Array[float]:
	var objSkinned: SkinnedRider = nodModel._dicSkinned[strWho]
	var trnOut: Transform3D = objSkinned._trnTo.affine_inverse()
	var arrOut: Array[float] = [0.0, 0.0, 1.0]
	for strSide: String in ["Left", "Right"]:
		var arrAt: Dictionary = {}
		for strBone: String in SkinnedRider.DIC_SIDES:
			arrAt[strBone] = trnOut * objSkinned._nodBones.get_bone_global_pose(objSkinned._at(strSide + strBone)).origin
		var nodFore: Node3D = nodModel._dicParts[strWho + "Forearm" + strSide]
		var nodShin: Node3D = nodModel._dicParts[strWho + "Shin" + strSide]
		var vc3Wrist: Vector3 = nodFore.position + nodFore.basis.y * 0.5 - nodFore.basis.y.normalized() * objSkinned._palm() * trnOut.basis.get_scale().y
		arrOut[0] = maxf(arrOut[0], vc3Wrist.distance_to(arrAt.Hand))
		arrOut[1] = maxf(arrOut[1], (nodShin.position + nodShin.basis.y * 0.5).distance_to(arrAt.Foot))
		for arrLimb: Array in [["Arm", "Forearm", "UpperArm", "LowerArm", "Hand"], ["Thigh", "Shin", "UpperLeg", "LowerLeg", "Foot"]]:
			var vc3Hinge: Vector3 = (nodModel._dicParts[strWho + arrLimb[0] + strSide] as Node3D).basis.y.cross((nodModel._dicParts[strWho + arrLimb[1] + strSide] as Node3D).basis.y).normalized()
			var vc3Own: Vector3 = (arrAt[arrLimb[3]] - arrAt[arrLimb[2]]).normalized().cross((arrAt[arrLimb[4]] - arrAt[arrLimb[3]]).normalized())
			arrOut[2] = minf(arrOut[2], vc3Own.dot(vc3Hinge))
	return arrOut


## A model of your own without bones still moves as one piece.
func _check_stiff() -> void:
	var nodBox: Node3D = Node3D.new()
	var scnBox: PackedScene = PackedScene.new()
	scnBox.pack(nodBox)
	nodBox.free()
	var bolRight: bool = true
	for strModel: String in ["bike", "sidecar", "kart", "skater", "trolley", "grand_prix", "stock_car"]:
		var nodModel: MotorbikeModel = _new_model(strModel)
		nodModel.scnRider = scnBox
		root.add_child(nodModel)
		nodModel.pose(_now(25.0, {"lean": 0.5}), FLT_FRAME)
		nodModel.set_seen_from_seat(true)
		bolRight = bolRight and nodModel._dicSkinned.is_empty() and not nodModel._bends() and not nodModel.nodRider.visible
		nodModel.queue_free()
	_expect(bolRight, "a model without a skeleton moves as one piece")


## The run to the cabin in the pits.
func _check_runner(dicCharacters: Dictionary, strOut: String) -> void:
	for strCharacter: String in dicCharacters:
		var nodRunner: RunningRider = RunningRider.new()
		root.add_child(nodRunner)
		nodRunner.play(dicCharacters[strCharacter])
		var fltFeet: float = 1.0
		var fltMost: float = 0.0
		var dicWas: Dictionary = {}
		for intFrame: int in 180:
			nodRunner.run_to(Vector3.ZERO, Vector3(0.0, 0.0, -100.0), float(intFrame) * 0.07, false)
			for strBone: String in ["LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg", "LeftHand", "RightHand"]:
				var trnBone: Transform3D = nodRunner._objOwn._nodBones.global_transform * nodRunner._objOwn._nodBones.get_bone_global_pose(nodRunner._objOwn._at(strBone))
				var qtnNow: Quaternion = trnBone.basis.get_rotation_quaternion()
				fltMost = maxf(fltMost, qtnNow.angle_to(dicWas.get(strBone, qtnNow)))
				dicWas[strBone] = qtnNow
				if strBone.ends_with("Foot"):
					fltFeet = minf(fltFeet, trnBone.origin.y)
			if strOut != "" and intFrame % 4 == 0 and intFrame < 24:
				var vc3At: Vector3 = nodRunner.global_position
				_look_from(vc3At + Vector3(4.6, 1.3, -0.6), vc3At + Vector3(0.0, 0.8, 0.0))
				await _shoot(strOut.path_join("%s_runner_%d.png" % [strCharacter, intFrame]))
		_expect(fltFeet > 0.0 and fltFeet < 0.15 and fltMost < FLT_MOST_TURN, "%s, running: ankles %.2f m above the ground at the least, %.2f radians in a frame at the most" % [strCharacter, fltFeet, fltMost])
		nodRunner.queue_free()
		await process_frame


## Those who have skates on already: their ankles are as high above the road as they made them, and ours are not seen.
func _check_own_skates(scnCharacter: PackedScene) -> void:
	var nodModel: SkaterModel = SkaterModel.new()
	nodModel.scnRider = scnCharacter
	nodModel.bolOwnSkates = true
	root.add_child(nodModel)
	for intFrame: int in 60:
		nodModel.pose(_now(0.0), FLT_FRAME)
	var objSkinned: SkinnedRider = nodModel._dicSkinned[""]
	var fltHigh: float = (objSkinned._trnTo.affine_inverse() * objSkinned._nodBones.get_bone_global_pose(objSkinned._at("LeftFoot")).origin).y
	_expect(absf(fltHigh - objSkinned.ankle()) < 0.02 and not nodModel._nodSkates[0].visible, "with skates of their own, ankles %.3f m above the road, made at %.3f" % [fltHigh, objSkinned.ankle()])
	nodModel.queue_free()


func _load_character(strPath: String) -> PackedScene:
	var docFile: GLTFDocument = GLTFDocument.new()
	var staFile: GLTFState = GLTFState.new()
	docFile.append_from_file(strPath, staFile)
	var nodMade: Node = docFile.generate_scene(staFile)
	var scnOut: PackedScene = PackedScene.new()
	scnOut.pack(nodMade)
	nodMade.free()
	return scnOut


# ---------------------------------------------------------------- characters made in code

## Bone, the one it hangs from, and where it is for a person 1.75 m high, facing +Z with the arms out (so left is +X).
const ARR_BONES: Array[Array] = [
	["Hips", "", Vector3(0.0, 0.98, 0.0)], ["Spine", "Hips", Vector3(0.0, 1.08, -0.01)], ["Chest", "Spine", Vector3(0.0, 1.2, -0.02)],
	["UpperChest", "Chest", Vector3(0.0, 1.32, -0.02)], ["Neck", "UpperChest", Vector3(0.0, 1.5, -0.02)], ["Head", "Neck", Vector3(0.0, 1.58, 0.0)],
	["LeftShoulder", "UpperChest", Vector3(0.05, 1.44, -0.01)], ["LeftUpperArm", "LeftShoulder", Vector3(0.18, 1.44, -0.02)],
	["LeftLowerArm", "LeftUpperArm", Vector3(0.46, 1.44, -0.03)], ["LeftHand", "LeftLowerArm", Vector3(0.72, 1.44, -0.02)],
	["LeftMiddleProximal", "LeftHand", Vector3(0.81, 1.44, -0.02)], ["LeftMiddleDistal", "LeftMiddleProximal", Vector3(0.86, 1.44, -0.02)],
	["LeftUpperLeg", "Hips", Vector3(0.09, 0.92, 0.0)], ["LeftLowerLeg", "LeftUpperLeg", Vector3(0.09, 0.5, 0.01)],
	["LeftFoot", "LeftLowerLeg", Vector3(0.09, 0.08, -0.02)], ["LeftToes", "LeftFoot", Vector3(0.09, 0.02, 0.11)],
]
const DIC_MIXAMO: Dictionary = {"Chest": "Spine1", "UpperChest": "Spine2", "LeftUpperArm": "LeftArm", "LeftLowerArm": "LeftForeArm", "LeftUpperLeg": "LeftUpLeg",
	"LeftLowerLeg": "LeftLeg", "LeftToes": "LeftToeBase", "LeftMiddleProximal": "LeftHandMiddle1", "LeftMiddleDistal": "LeftHandMiddle2"}


## bolOther: a small one with a big head and short arms, in an A pose, with Mixamo's names, facing -Z in a node scaled by 0.01.
func _make_character(bolOther: bool) -> PackedScene:
	var nodRoot: Node3D = Node3D.new()
	var nodBones: Skeleton3D = Skeleton3D.new()
	nodRoot.add_child(nodBones)
	var stBody: SurfaceTool = SurfaceTool.new()
	stBody.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dicAt: Dictionary = {}
	var fltBig: float = 100.0 if bolOther else 1.0
	for strSide: String in ["Left", "Right"]:
		for arrBone: Array in ARR_BONES:
			var bolMiddle: bool = not (arrBone[0] as String).begins_with("Left")
			if bolMiddle and strSide == "Right":
				continue
			var vc3At: Vector3 = arrBone[2]
			if bolOther:
				vc3At *= 0.72
				if vc3At.x > 0.13 and vc3At.y > 0.8: # The arms down, and shorter.
					vc3At = Vector3(0.13, 1.037, -0.014) + Basis(Vector3.BACK, -0.8) * (vc3At - Vector3(0.13, 1.037, -0.014)) * 0.9
			if strSide == "Right":
				vc3At.x = -vc3At.x
			dicAt[(arrBone[0] as String).replace("Left", strSide)] = vc3At
	for strBone: String in dicAt:
		var arrBone: Array = ARR_BONES.filter(func(arrOne: Array) -> bool: return arrOne[0] == strBone.replace("Right", "Left"))[0]
		var strBelow: String = (arrBone[1] as String).replace("Left", "Right" if strBone.begins_with("Right") else "Left")
		var intBone: int = nodBones.add_bone(_bone_name(strBone, bolOther))
		# Turned any odd way at rest, as they come.
		var bscRest: Basis = Basis.from_euler(Vector3(0.7 * intBone, 1.9 * intBone, 0.4 * intBone))
		var trnBone: Transform3D = Transform3D(bscRest, (dicAt[strBone] as Vector3) * fltBig)
		if strBelow != "":
			var intBelow: int = nodBones.find_bone(_bone_name(strBelow, bolOther))
			nodBones.set_bone_parent(intBone, intBelow)
			nodBones.set_bone_rest(intBone, nodBones.get_bone_global_rest(intBelow).affine_inverse() * trnBone)
			if strBelow not in ["Hips", "UpperChest"]:
				_add_limb(stBody, dicAt[strBelow], dicAt[strBone], intBelow, fltBig, 0.075 if strBelow.contains("Leg") else 0.05)
		else:
			nodBones.set_bone_rest(intBone, trnBone)
	nodBones.reset_bone_poses()
	var intChest: int = nodBones.find_bone(_bone_name("UpperChest", bolOther))
	_add_ball(stBody, (dicAt.Hips as Vector3), Vector3(0.16, 0.13, 0.12), 0, fltBig, Color(0.2, 0.25, 0.5))
	_add_ball(stBody, (dicAt.Chest as Vector3) + Vector3(0.0, 0.06, 0.0), Vector3(0.18, 0.2, 0.13), intChest, fltBig, Color(0.75, 0.3, 0.2))
	var fltHead: float = 0.13 if not bolOther else 0.17
	var intHead: int = nodBones.find_bone(_bone_name("Head", bolOther))
	_add_ball(stBody, (dicAt.Head as Vector3) + Vector3(0.0, fltHead * 0.8, 0.0), Vector3(0.1, 0.13, 0.115) * fltHead / 0.13, intHead, fltBig, Color(0.85, 0.65, 0.5))
	_add_ball(stBody, (dicAt.Head as Vector3) + Vector3(0.0, fltHead * 0.75, fltHead * 0.95), Vector3(0.02, 0.03, 0.04), intHead, fltBig, Color(0.8, 0.4, 0.3))
	var nodBody: MeshInstance3D = MeshInstance3D.new()
	nodBody.mesh = stBody.commit()
	var matBody: StandardMaterial3D = MotorbikeModel._paint(Color.WHITE, 0.7)
	matBody.vertex_color_use_as_albedo = true
	nodBody.material_override = matBody
	nodBones.add_child(nodBody)
	nodBody.skin = nodBones.create_skin_from_rest_transforms()
	nodBody.skeleton = NodePath("..")
	if bolOther:
		nodBones.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 0.01), Vector3.ZERO)
	nodBones.owner = nodRoot
	nodBody.owner = nodRoot
	var scnOut: PackedScene = PackedScene.new()
	scnOut.pack(nodRoot)
	nodRoot.free()
	return scnOut


static func _bone_name(strBone: String, bolOther: bool) -> String:
	if not bolOther:
		return strBone
	var strLeft: String = strBone.replace("Right", "Left")
	return "mixamorig_" + (DIC_MIXAMO.get(strLeft, strLeft) as String).replace("Left", "Right" if strBone.begins_with("Right") else "Left")


func _add_limb(stBody: SurfaceTool, vc3From: Vector3, vc3To: Vector3, intBone: int, fltBig: float, fltThick: float) -> void:
	var bscAlong: Basis = Basis(Quaternion(Vector3.UP, (vc3To - vc3From).normalized()))
	var trnAt: Transform3D = Transform3D(bscAlong, (vc3From + vc3To) * 0.5)
	_add_shape(stBody, trnAt * Transform3D(Basis.from_scale(Vector3(fltThick, vc3From.distance_to(vc3To) * 0.5 + fltThick * 0.6, fltThick)), Vector3.ZERO), intBone, fltBig, Color.from_hsv(fposmod(float(intBone) * 0.13, 1.0), 0.45, 0.8))


func _add_ball(stBody: SurfaceTool, vc3At: Vector3, vc3Size: Vector3, intBone: int, fltBig: float, colLook: Color) -> void:
	_add_shape(stBody, Transform3D(Basis.from_scale(vc3Size), vc3At), intBone, fltBig, colLook)


func _add_shape(stBody: SurfaceTool, trnAt: Transform3D, intBone: int, fltBig: float, colLook: Color) -> void:
	var arrBall: Array = MotorbikeModel._ball(1.0).get_mesh_arrays()
	var bscNormals: Basis = trnAt.basis.inverse().transposed()
	for intCorner: int in (arrBall[Mesh.ARRAY_INDEX] as PackedInt32Array):
		var vc3Ball: Vector3 = (arrBall[Mesh.ARRAY_VERTEX] as PackedVector3Array)[intCorner]
		stBody.set_color(colLook)
		stBody.set_normal((bscNormals * vc3Ball).normalized())
		stBody.set_bones(PackedInt32Array([intBone, 0, 0, 0]))
		stBody.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		stBody.add_vertex(trnAt * vc3Ball * fltBig)
