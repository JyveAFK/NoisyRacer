extends SceneTree
## Checks the roller skater without loading the island: that skates on the ground roll and don't slip, that limbs keep their length, and what
## the legs make of a flat road, a climb and a hill. With --out it also takes pictures of every pose, or with --film the frames of a short
## ride past the camera; both need a display.
## godot --headless --path . -s tools/skater_check.gd
## godot --path . -s tools/skater_check.gd -- --out=FOLDER [--film [--part=0,4]]
## --part takes only the first of four parts of the film, to run them side by side.

const FLT_MPH: float = 2.23694
const FLT_FRAME: float = 1.0 / 60.0

var _intFailed: int = 0
var _nodModel: SkaterModel = null


func _init() -> void:
	_run()


func _run() -> void:
	var strOut: String = ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--out="):
			strOut = strArg.trim_prefix("--out=")
	_nodModel = SkaterModel.new()
	root.add_child(_nodModel)
	await process_frame
	_check_legs()
	_check_skates()
	if strOut != "":
		DirAccess.make_dir_recursive_absolute(strOut)
		_set_stage()
		if OS.get_cmdline_user_args().has("--film"):
			await _film(strOut)
		else:
			await _pictures(strOut)
	print("[skater_check] %s" % ("all good" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _expect(bolRight: bool, strWhat: String) -> void:
	print("[skater_check] %s %s" % ["ok  " if bolRight else "FAIL", strWhat])
	if not bolRight:
		_intFailed += 1


## The speed after so long (s) on this slope (radians up), pushing or not.
func _skate(objLegs: SkateLegs, fltFrom: float, fltSlope: float, fltPush: float, fltSeconds: float) -> float:
	var fltSpeed: float = fltFrom
	for intStep: int in roundi(fltSeconds * 120.0):
		fltSpeed = maxf(fltSpeed + (objLegs.step(1.0 / 120.0, fltSpeed, fltPush, 0.0, 0.0, 1.0, true) - SkateLegs.FLT_GRAVITY * sin(fltSlope)) / 120.0, 0.0)
	return fltSpeed


func _check_legs() -> void:
	var objLegs: SkateLegs = SkateLegs.new()
	var fltFlat: float = _skate(objLegs, 0.0, 0.0, 1.0, 20.0)
	_expect(fltFlat * FLT_MPH > 20.0 and fltFlat * FLT_MPH < 30.0 and objLegs.fltWobble == 0.0, "flat out for 20 s: %.1f mph, stamina %.2f" % [fltFlat * FLT_MPH, objLegs.fltStamina])
	var fltTired: float = _skate(objLegs, fltFlat, 0.0, 1.0, 90.0)
	_expect(fltTired < fltFlat - 0.5 and fltTired * FLT_MPH > 14.0 and objLegs.fltStamina < 0.01, "and until the legs are empty: %.1f mph" % (fltTired * FLT_MPH))
	objLegs = SkateLegs.new()
	var fltUp: float = _skate(objLegs, 8.0, atan(0.1), 1.0, 60.0)
	_expect(fltUp * FLT_MPH > 6.0, "up a hill of 1 in 10 until tired: %.1f mph, stamina %.2f" % [fltUp * FLT_MPH, objLegs.fltStamina])
	var fltDown: float = _skate(objLegs, fltUp, -atan(0.08), 0.0, 60.0)
	_expect(fltDown * FLT_MPH > 40.0 and objLegs.fltStamina > 0.95 and objLegs.fltTuck == 1.0, "tucked down 8 in 100: %.1f mph, rested again (%.2f)" % [fltDown * FLT_MPH, objLegs.fltStamina])
	objLegs = SkateLegs.new()
	objLegs.fltWobbleTime = 0.0
	var fltPushed: float = _skate(objLegs, fltUp, -atan(0.08), 1.0, 60.0)
	_expect(fltPushed < fltDown - 3.0, "pushing down it is slower: %.1f mph" % (fltPushed * FLT_MPH))
	objLegs = SkateLegs.new()
	_skate(objLegs, 20.0, -atan(0.08), 1.0, 1.5)
	var fltWobbled: float = objLegs.fltWobble
	_skate(objLegs, 20.0, -atan(0.08), 0.0, 2.5)
	_expect(fltWobbled > 0.3 and objLegs.fltWobble == 0.0, "and it wobbles (%.2f), until they tuck" % fltWobbled)
	_skate(objLegs, 20.0, -atan(0.08), 1.0, 5.0)
	_expect(objLegs.bolFell, "pushing on regardless is a fall")


func _now(fltSpeed: float, dicMore: Dictionary = {}) -> Dictionary:
	var dicNow: Dictionary = {"lean": 0.0, "slope": 0.0, "wheelie": 0.0, "dip": 0.0, "dive": 0.0, "steer": 0.0, "tuck": 0.0, "speed": fltSpeed,
		"air": false, "standing": false, "effort": 0.0, "brake": 0.0, "wobble": 0.0}
	dicNow.merge(dicMore, true)
	return dicNow


func _hold(dicNow: Dictionary, fltSeconds: float) -> void:
	for intFrame: int in roundi(fltSeconds / FLT_FRAME):
		_nodModel.pose(dicNow, FLT_FRAME)


## How fast the skates on the ground slide across the way they point, while pushing at several speeds.
func _check_skates() -> void:
	for fltSpeed: float in [2.0, 5.0, 10.0]:
		var dicNow: Dictionary = _now(fltSpeed, {"effort": 1.0})
		_hold(dicNow, 3.0)
		var fltMost: float = 0.0
		var fltAll: float = 0.0
		var intSeen: int = 0
		var fltToes: float = 0.0
		var fltLongest: float = 0.0
		var intUp: int = 0
		var fltBent: float = 1.0
		for intFrame: int in 240:
			var arrWas: Array[Vector3] = _nodModel.arrTouch.duplicate()
			var arrDown: Array[bool] = _nodModel.arrDown.duplicate()
			_nodModel.pose(dicNow, FLT_FRAME)
			intUp += 1 if not _nodModel.arrDown[0] and not _nodModel.arrDown[1] else 0
			for intSide: int in 2:
				var nodSkate: Node3D = _nodModel._nodSkates[intSide]
				var strSide: String = ["Left", "Right"][intSide]
				# An elbow bends the forearm forwards, never back.
				var vc3Arm: Vector3 = (_nodModel._dicParts["Arm" + strSide] as Node3D).basis.y.normalized()
				var vc3Fore: Vector3 = (_nodModel._dicParts["Forearm" + strSide] as Node3D).basis.y.normalized()
				fltBent = minf(fltBent, vc3Arm.cross(vc3Fore).x)
				for strLimb: String in ["Thigh", "Shin"]:
					fltLongest = maxf(fltLongest, (_nodModel._dicParts[strLimb + strSide] as Node3D).basis.y.length())
				if not arrDown[intSide] or not _nodModel.arrDown[intSide]:
					continue
				var vc3Over: Vector3 = (_nodModel.arrTouch[intSide] - arrWas[intSide]) / FLT_FRAME + Vector3(0.0, 0.0, -fltSpeed)
				var vc3Side: Vector3 = (nodSkate.basis.x * Vector3(1.0, 0.0, 1.0)).normalized()
				var fltSlip: float = absf(vc3Over.dot(vc3Side))
				fltMost = maxf(fltMost, fltSlip)
				fltAll += fltSlip
				intSeen += 1
				fltToes = maxf(fltToes, absf(_nodModel._arrToes[intSide]))
		_expect(fltAll / float(intSeen) < 0.12 and fltMost < 0.8 and intUp == 0, "at %.0f mph skates roll: %.2f m/s sideways on average, %.2f at most, toes out %.0f degrees, always one down" % [fltSpeed * FLT_MPH, fltAll / float(intSeen), fltMost, rad_to_deg(fltToes)])
		_expect(fltBent > 0.0, "elbows only bend forwards (%.2f)" % fltBent)
		_expect(fltLongest < SkaterModel.FLT_THIGH + 0.02, "and legs keep their length (%.3f m)" % fltLongest)


# ---------------------------------------------------------------- pictures

var _nodCamera: Camera3D = null
var _nodRoad: Node3D = null


func _set_stage() -> void:
	var nodSun: DirectionalLight3D = DirectionalLight3D.new()
	nodSun.rotation_degrees = Vector3(-50.0, 40.0, 0.0)
	nodSun.shadow_enabled = true
	nodSun.directional_shadow_max_distance = 20.0
	root.add_child(nodSun)
	var envSky: Environment = Environment.new()
	envSky.background_mode = Environment.BG_COLOR
	envSky.background_color = Color(0.62, 0.75, 0.86)
	envSky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	envSky.ambient_light_color = Color(0.75, 0.82, 0.9)
	envSky.ambient_light_energy = 0.6
	var nodSky: WorldEnvironment = WorldEnvironment.new()
	nodSky.environment = envSky
	root.add_child(nodSky)
	_nodRoad = Node3D.new()
	root.add_child(_nodRoad)
	MotorbikeModel._add(_nodRoad, "Grass", MotorbikeModel._box(Vector3(200.0, 0.1, 200.0)), Vector3(0.0, -0.07, 0.0), MotorbikeModel._paint(Color(0.32, 0.47, 0.2), 1.0))
	MotorbikeModel._add(_nodRoad, "Tarmac", MotorbikeModel._box(Vector3(7.0, 0.1, 200.0)), Vector3(0.0, -0.05, 0.0), MotorbikeModel._paint(Color(0.24, 0.24, 0.26), 0.9))
	for intDash: int in 34:
		MotorbikeModel._add(_nodRoad, "Dash", MotorbikeModel._box(Vector3(0.1, 0.1, 2.0)), Vector3(-1.6, -0.048, -100.0 + float(intDash) * 6.0), MotorbikeModel._paint(Color(0.9, 0.9, 0.88), 0.8))
	_nodCamera = Camera3D.new()
	_nodCamera.fov = 32.0
	root.add_child(_nodCamera)
	_nodCamera.make_current()


func _look_from(vc3From: Vector3, vc3At: Vector3 = Vector3(0.0, 0.78, 0.05)) -> void:
	_nodCamera.look_at_from_position(vc3From, vc3At)


func _shoot(strPath: String) -> void:
	for intFrame: int in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(strPath)


func _pictures(strOut: String) -> void:
	root.size = Vector2i(480, 540)
	var dicPush: Dictionary = _now(7.0, {"effort": 1.0})
	for strView: String in ["side", "front", "behind"]:
		_look_from({"side": Vector3(4.6, 1.2, -0.4), "front": Vector3(1.6, 1.2, -4.4), "behind": Vector3(0.0, 1.7, 4.6)}[strView])
		_hold(dicPush, 2.0)
		while fposmod(_nodModel.fltStride, 1.0) > 0.03:
			_nodModel.pose(dicPush, FLT_FRAME * 0.5)
		for intShot: int in 8:
			await _shoot(strOut.path_join("push_%s_%d.png" % [strView, intShot]))
			var fltTo: float = _nodModel.fltStride + 0.125
			while _nodModel.fltStride < fltTo:
				_nodModel.pose(dicPush, FLT_FRAME * 0.5)
		for arrOne: Array in [["stand", _now(0.0)], ["roll", _now(6.0)], ["tuck", _now(17.0, {"tuck": 1.0})], ["bend", _now(12.0, {"lean": 0.6})], ["left", _now(12.0, {"lean": -0.6})],
				["brake", _now(8.0, {"brake": 1.0})], ["jump", _now(15.0, {"air": true})], ["wobble", _now(17.0, {"effort": 1.0, "wobble": 0.8})]]:
			_hold(arrOne[1], 2.0)
			await _shoot(strOut.path_join("%s_%s.png" % [arrOne[0], strView]))


## A made-up ride: off from a standstill, pushing, over a crest, tucked in, a bend each way, a wobble, and a stop.
func _film(strOut: String) -> void:
	root.size = Vector2i(960, 540)
	var fltPart: PackedFloat64Array = PackedFloat64Array([0.0, 1.0])
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--part="):
			fltPart = strArg.trim_prefix("--part=").split_floats(",")
	var intFrames: int = 26 * 30
	var objLegs: SkateLegs = SkateLegs.new()
	var fltSpeed: float = 0.0
	var fltGone: float = 0.0
	var fltLean: float = 0.0
	var fltRound: float = 0.0
	for intFrame: int in intFrames:
		var fltAt: float = float(intFrame) / 30.0
		var bolPush: bool = (fltAt > 1.0 and fltAt < 10.0) or (fltAt > 17.5 and fltAt < 19.3)
		var fltDownhill: float = 0.09 * smoothstep(9.5, 11.0, fltAt) * (1.0 - smoothstep(19.5, 21.0, fltAt))
		var bolBrake: bool = fltAt > 20.8
		var fltBend: float = 0.55 * smoothstep(13.0, 13.8, fltAt) * (1.0 - smoothstep(14.6, 15.2, fltAt)) - 0.55 * smoothstep(15.2, 16.0, fltAt) * (1.0 - smoothstep(16.6, 17.3, fltAt))
		for intStep: int in 4:
			fltSpeed = maxf(fltSpeed + (objLegs.step(1.0 / 120.0, fltSpeed, 1.0 if bolPush else 0.0, 1.0 if bolBrake else 0.0, absf(fltBend), 1.0, true) - 5.0 * objLegs.fltDrag + SkateLegs.FLT_GRAVITY * sin(fltDownhill) * 1.6) / 120.0, 0.0)
		fltGone += fltSpeed / 30.0
		fltLean = lerpf(fltLean, fltBend, 0.25)
		_nodModel.pose(_now(fltSpeed, {"effort": objLegs.fltEffort, "tuck": objLegs.fltTuck, "brake": objLegs.fltDrag, "wobble": objLegs.fltWobble, "lean": fltLean, "slope": -fltDownhill}), 1.0 / 30.0)
		_nodRoad.transform = Transform3D(Basis(Vector3.RIGHT, -fltDownhill), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, fposmod(fltGone, 6.0)))
		# Round them slowly, from the front to the side to behind.
		fltRound = lerpf(-0.5, 3.6, smoothstep(0.0, 25.0, fltAt))
		_look_from(Vector3(sin(fltRound) * 5.2, 1.5, -cos(fltRound) * 5.2))
		if floori(float(intFrame) * fltPart[1] / float(intFrames)) == int(fltPart[0]):
			await _shoot(strOut.path_join("film_%04d.png" % intFrame))
