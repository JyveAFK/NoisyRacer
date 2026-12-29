extends SceneTree
## Checks the classes of bike: what each can do, the sidecar with its passenger, width and racing line, the go-kart, the trolley, the two cars, and that laps, ghosts
## and numbers are kept apart, with those from before there were classes as the superbike's.
## godot --headless --path . -s tools/class_check.gd
## A lap by the automatic rider in a class: bike_check.gd with --class. The player's own numbers and ghosts are left alone.

const STR_STATS: String = "user://class_check_stats"
const SIDECAR: MotorbikeController.Class = MotorbikeController.Class.SIDECAR
const KART: MotorbikeController.Class = MotorbikeController.Class.KART
const SUPERBIKE: MotorbikeController.Class = MotorbikeController.Class.SUPERBIKE

var _intBad: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	RideStats.strFolder = STR_STATS
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.get_net().arrRoutes.is_empty() or nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	nodMain.nodTerrain.set_process(false)
	nodMain.choose_route(0)
	nodMain.ride_bike(true)
	nodMain.nodBike.set_process(false)
	for intFrame: int in 3: # The barriers need to be in the physics world.
		await physics_frame
	_check_classes(nodMain)
	_check_skater(nodMain)
	_check_sidecar(nodMain)
	_check_kart(nodMain)
	_check_trolley(nodMain)
	_check_cars(nodMain)
	_check_walls(nodMain)
	_check_line(nodMain)
	_check_kept(nodMain)
	nodMain.free()
	for strFile: String in DirAccess.get_files_at(STR_STATS):
		DirAccess.remove_absolute(STR_STATS.path_join(strFile))
	DirAccess.remove_absolute(STR_STATS)
	print("[class_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[class_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _pass(nodBike: RoadBike, fltSeconds: float) -> void:
	for intFrame: int in roundi(fltSeconds * 60.0):
		nodBike._process(1.0 / 60.0)


## Somewhere straight and level for a while.
func _straight(objRoute: RoadRoute) -> float:
	var fltFrom: float = 1000.0
	while fltFrom < objRoute.length() and range(0, 900, 10).any(func(intOn: int) -> bool: return absf(objRoute.bend_at(fltFrom + intOn)) > 0.0015 or absf(objRoute.at(fltFrom + intOn).y - objRoute.at(fltFrom).y) > 25.0):
		fltFrom += 20.0
	return fltFrom


func _check_classes(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[0]
	_expect(nodBike.pace().same_as(RoadRoute.Pace.new()), "a superbike has the usual racing speeds")
	var fltFlat: Callable = nodBike.cbGroundHeight
	nodBike.cbGroundHeight = func(_fltX: float, _fltZ: float) -> float: return 0.0
	nodBike.cbWall = Callable()
	nodBike.cbBank = Callable()
	nodBike.cbGrip = Callable()
	nodBike.fltGrip = 1.0
	var intMask: int = nodBike.intWallMask
	nodBike.intWallMask = 0
	nodBike.bolUseOverride = true
	var fltTops: Array[float] = []
	var fltTimes: Array[float] = []
	var fltLaps: Array[float] = []
	var fltTips: Array[float] = []
	for intClass: int in MotorbikeController.ARR_CLASS_NAMES.size():
		nodMain.choose_bike(intClass as MotorbikeController.Class)
		nodBike.set_process(false)
		nodBike.place(Transform3D.IDENTITY)
		nodBike.fltThrottleOverride = 1.0
		nodBike.fltBrakeOverride = 0.0
		nodBike.fltSteerOverride = 0.0
		var fltTime: float = 0.0
		while nodBike.fltSpeed < 44.7 and fltTime < 30.0:
			_ride(nodBike)
			fltTime += 1.0 / 60.0
		fltTimes.append(fltTime)
		nodBike.fltSteerOverride = 1.0
		var fltTip: float = 0.0
		while absf(nodBike.fltLean) < 0.6 and fltTip < 5.0:
			_ride(nodBike)
			fltTip += 1.0 / 60.0
		fltTips.append(fltTip)
		nodBike.fltSteerOverride = 0.0
		for intFrame: int in 3600:
			_ride(nodBike)
		fltTops.append(nodBike.fltSpeed)
		fltLaps.append(objRoute.fltLapTime)
	print("[class_check]     class: 0 to 100 mph, tips in, top speed, racing lap")
	for intClass: int in fltTops.size():
		print("[class_check]     %s: %.1f s, %.2f s, %.0f mph, %s" % [MotorbikeController.ARR_CLASS_NAMES[intClass], fltTimes[intClass], fltTips[intClass], fltTops[intClass] * ViewHud.FLT_MPH, ViewHud.clock(fltLaps[intClass])])
	_expect(fltTops[0] > fltTops[1] and fltTops[1] > fltTops[2] and fltTops[2] > fltTops[3] and fltTops[4] < fltTops[2], "top speeds in order")
	_expect(fltTimes[0] < fltTimes[1] and fltTimes[1] < fltTimes[2] and fltTimes[2] < fltTimes[3], "and to 100 mph")
	_expect(fltTips[3] < fltTips[2] and fltTips[2] < fltTips[0], "the lighter ones tip in quicker")
	_expect(fltLaps[0] < fltLaps[1] and fltLaps[1] < fltLaps[2] and fltLaps[2] < fltLaps[3] and fltLaps[3] < fltLaps[4] and fltTops[5] < fltTops[4] and fltTimes[5] > fltTimes[4], "and lap times in order")
	nodMain.choose_bike(SUPERBIKE)
	_expect(nodBike.pace().same_as(RoadRoute.Pace.new()) and not nodBike.bolSidecar and nodBike.fltWider == 0.0 and not nodBike.nodModel is SidecarModel and nodBike.nodModel.visible and objRoute.fltShift.is_empty() and absf(objRoute.fltLapTime - fltLaps[0]) < 0.001, "back to a superbike, just as it was")
	nodBike.bolUseOverride = false
	nodBike.intWallMask = intMask
	nodBike.cbGroundHeight = fltFlat
	nodBike.cbWall = nodBike._wall_at
	nodBike.cbBank = nodBike._bank_at
	nodBike.cbGrip = nodBike._grip_at


## One frame of the controller alone, on a flat plain.
func _ride(nodBike: RoadBike) -> void:
	nodBike._read_controls(1.0 / 60.0)
	for intStep: int in 2:
		nodBike._ride(1.0 / 120.0)
	nodBike._pose(1.0 / 60.0)


## On a level plain: pushing, tucking in, braking, a bend, and falling over after wobbling for too long.
func _check_skater(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	nodMain.choose_bike(MotorbikeController.Class.SKATER)
	nodBike.set_process(false)
	_expect(nodBike.nodModel is SkaterModel and nodBike.nodModel.visible and nodBike.bolSkates and GhostBike.make_bike(MotorbikeController.Class.SKATER, Color.RED) is SkaterModel, "skates have a skater, and so does their ghost")
	_expect(not RaceEvent.can_stop(RaceEvent.INT_MOST_LAPS, MotorbikeController.Class.SKATER) and RaceEvent.can_stop(RaceEvent.INT_MOST_LAPS, SUPERBIKE), "and no pit stops")
	var arrKept: Array[Callable] = [nodBike.cbGroundHeight, nodBike.cbWall, nodBike.cbBank, nodBike.cbGrip]
	nodBike.cbGroundHeight = func(_fltX: float, _fltZ: float) -> float: return 0.0
	nodBike.cbWall = Callable()
	nodBike.cbBank = Callable()
	nodBike.cbGrip = Callable()
	nodBike.fltGrip = 1.0
	nodBike.bolUseOverride = true
	nodBike.place(Transform3D.IDENTITY)
	nodBike.objLegs.reset(true)
	nodBike.fltThrottleOverride = 1.0
	for intFrame: int in 900:
		_ride(nodBike)
	var fltPushed: float = nodBike.fltSpeed
	_expect(fltPushed > 10.0 and fltPushed < 13.5 and nodBike.objLegs.fltStamina < 0.8 and not nodBike.bolCrashed, "15 s of pushing: %.0f mph, legs at %.0f%%" % [fltPushed * ViewHud.FLT_MPH, nodBike.objLegs.fltStamina * 100.0])
	nodBike.fltThrottleOverride = 0.0
	for intFrame: int in 120:
		_ride(nodBike)
	_expect(nodBike.objLegs.fltTuck > 0.99 and nodBike.fltSpeed > fltPushed - 1.5, "let go: tucked in, still %.0f mph after 2 s" % (nodBike.fltSpeed * ViewHud.FLT_MPH))
	nodBike.fltSteerOverride = 1.0
	for intFrame: int in 90:
		_ride(nodBike)
	_expect(not nodBike.bolCrashed and absf(1.0 / nodBike.bend()) < 25.0 and nodBike.objLegs.fltWobble < 0.4, "leaned all the way: round a bend of %.0f m at %.0f degrees" % [1.0 / nodBike.bend(), rad_to_deg(nodBike.fltLean)])
	nodBike.fltSteerOverride = 0.0
	nodBike.fltBrakeOverride = 1.0
	var fltFrom: float = nodBike.fltSpeed
	var fltTime: float = 0.0
	while nodBike.fltSpeed > 0.5 and fltTime < 20.0:
		_ride(nodBike)
		fltTime += 1.0 / 60.0
	_expect(fltTime < 5.0, "braking from %.0f mph takes %.1f s" % [fltFrom * ViewHud.FLT_MPH, fltTime])
	nodBike.fltBrakeOverride = 0.0
	nodBike.place(Transform3D.IDENTITY, 19.0)
	nodBike.fltThrottleOverride = 1.0
	for intFrame: int in 240:
		nodBike.fltSpeed = 19.0 # As down a steep hill.
		if not nodBike.bolCrashed:
			_ride(nodBike)
	_expect(nodBike.bolCrashed, "pushing on at 42 mph is a fall")
	nodBike.place(Transform3D.IDENTITY)
	nodBike.fltThrottleOverride = 0.0
	nodBike.bolUseOverride = false
	nodBike.cbGroundHeight = arrKept[0]
	nodBike.cbWall = arrKept[1]
	nodBike.cbBank = arrKept[2]
	nodBike.cbGrip = arrKept[3]
	nodMain.choose_bike(SUPERBIKE)
	_expect(not nodBike.bolSkates and nodBike.nodModel.visible and nodBike.fltTopSpeed == nodBike.own_number("fltTopSpeed"), "and back on a superbike")


func _check_sidecar(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	nodBike.nodModel.bolHeadlight = true
	nodMain.choose_bike(SIDECAR)
	var nodModel: SidecarModel = nodBike.nodModel as SidecarModel
	_expect(nodModel != null and nodModel.visible and nodModel.bolHeadlight and nodModel.nodPassenger != null and nodBike.get_children().filter(func(nodPart: Node) -> bool: return nodPart is MotorbikeModel and (nodPart as MotorbikeModel).visible).size() == 1, "the sidecar has its own model, with two on it and the headlight still on")
	nodModel.bolHeadlight = false
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[0]
	var fltFrom: float = _straight(objRoute)
	nodBike.start(objRoute, fltFrom, 30.0)
	nodBike.set_process(false)
	nodBike.bolUseOverride = true
	nodBike.fltThrottleOverride = 1.0
	var fltMiddle: float = _passenger_at(nodModel)
	var fltPulls: Array[float] = []
	var fltHeads: Array[float] = []
	var fltEarly: Array[float] = []
	for fltSide: float in [-1.0, 1.0]:
		nodBike.start(objRoute, fltFrom, 30.0)
		nodBike.set_process(false)
		nodBike.fltSteerOverride = fltSide
		_pass(nodBike, 0.05)
		fltEarly.append(nodBike.most_lean(fltSide))
		_pass(nodBike, 0.75)
		fltPulls.append(nodBike.most_lean(fltSide))
		fltHeads.append(_passenger_at(nodModel))
	_expect(fltHeads[0] < fltMiddle - 0.6 and fltHeads[1] > fltMiddle + 0.6, "the passenger goes %.1f m out to the left and %.1f m to the right" % [fltMiddle - fltHeads[0], fltHeads[1] - fltMiddle])
	_expect(fltEarly[0] < fltPulls[0] - 0.05 and fltEarly[1] < fltPulls[1] - 0.05 and fltPulls[0] < fltPulls[1], "it turns harder once they are there, and hardest to the right: %.0f to %.0f° and %.0f to %.0f°" % [rad_to_deg(fltEarly[0]), rad_to_deg(fltPulls[0]), rad_to_deg(fltEarly[1]), rad_to_deg(fltPulls[1])])
	_expect(nodBike.fltSlide > 0.05 and absf(nodBike.fltShownLean) < 0.06 and nodBike.fltWheelie < 0.05, "its tail slides out %.0f° under power, and it hardly rolls" % rad_to_deg(nodBike.fltSlide))
	# Flat out from a standstill the front stays down.
	nodBike.start(objRoute, fltFrom)
	nodBike.set_process(false)
	nodBike.fltSteerOverride = 0.0
	var fltUp: float = 0.0
	for intFrame: int in 240:
		nodBike._process(1.0 / 60.0)
		fltUp = maxf(fltUp, nodBike.fltWheelie if nodBike.bolGrounded else 0.0)
	_expect(fltUp < 0.03, "no wheelies")
	# Round at walking pace.
	nodBike.start(objRoute, fltFrom, 4.0)
	nodBike.set_process(false)
	nodBike.fltThrottleOverride = 0.0
	nodBike.fltSteerOverride = 1.0
	_pass(nodBike, 3.0)
	var recRound: Rect2 = Rect2(nodBike.global_position.x, nodBike.global_position.z, 0.0, 0.0)
	for intFrame: int in 720:
		nodBike._process(1.0 / 60.0)
		recRound = recRound.expand(Vector2(nodBike.global_position.x, nodBike.global_position.z))
	_expect(recRound.size.x > 5.0 and recRound.size.x < 8.0 and not nodBike.bolStanding, "it turns round in %.1f m" % recRound.size.x)
	# Sideways onto the grass: it slides, and does not fall over.
	var arrWhy: Array[String] = []
	var cbCrashed: Callable = func(strWhy: String) -> void: arrWhy.append(strWhy)
	nodBike.crashed.connect(cbCrashed)
	nodBike.cbWall = Callable()
	nodBike.cbBank = Callable()
	nodBike.start(objRoute, fltFrom, 35.0)
	nodBike.set_process(false)
	nodBike.fltThrottleOverride = 0.5
	_pass(nodBike, 2.5)
	_expect(not arrWhy.has("lost grip"), "full lock onto the grass is no fall %s" % [arrWhy])
	nodBike.crash("on purpose")
	_pass(nodBike, 1.0)
	_expect(nodModel.nodPassenger.global_position.distance_to(nodModel.nodRider.global_position) > 0.5, "in a crash the two come apart")
	_pass(nodBike, 2.5)
	_expect(not nodBike.bolCrashed, "and are back on after 3 seconds")
	nodBike.cbWall = nodBike._wall_at
	nodBike.cbBank = nodBike._bank_at
	nodBike.crashed.disconnect(cbCrashed)
	nodBike.fltSteerOverride = 0.0
	nodBike.fltThrottleOverride = 0.0
	nodBike.bolUseOverride = false


## The go-kart turns harder than anything with two wheels, lies as the road does, and spins with its driver in the seat.
func _check_kart(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[0]
	var fltFrom: float = _straight(objRoute)
	var fltPulls: Array[float] = []
	nodBike.cbWall = Callable()
	nodBike.cbBank = Callable()
	nodBike.bolUseOverride = true
	# (Measured in the first half second: after that it is off the road.)
	for intTry: int in 4:
		nodMain.choose_bike([SUPERBIKE, SIDECAR, KART, KART][intTry])
		nodBike.start(objRoute, fltFrom, 25.0)
		nodBike.set_process(false)
		nodBike.fltThrottleOverride = 0.6
		nodBike.fltBrakeOverride = 0.0
		nodBike.fltSteerOverride = 0.5 if intTry == 3 else 1.0
		var fltMost: float = 0.0
		for intFrame: int in 30:
			nodBike._process(1.0 / 60.0)
			fltMost = maxf(fltMost, nodBike.side_pull())
		fltPulls.append(fltMost)
	_expect(nodBike.nodModel is KartModel and nodBike.nodModel.visible, "the go-kart has its own model")
	_expect(fltPulls[2] > 1.5 * maxf(fltPulls[0], fltPulls[1]), "it turns in hardest: %.1f m/s2 within half a second, a superbike %.1f, the sidecar %.1f" % [fltPulls[2], fltPulls[0], fltPulls[1]])
	_expect(absf(fltPulls[3] / fltPulls[2] - 0.5) < 0.05, "half the steering is half the pull: %.1f m/s2" % fltPulls[3])
	var nodKart: KartModel = nodBike.nodModel as KartModel
	for nodModel: MotorbikeModel in [nodKart, nodBike._nodSidecarModel]:
		nodModel.pose({"lean": 0.0, "slope": 0.0, "wheelie": 0.0, "dip": 0.0, "dive": 0.0, "tuck": 0.0, "air": false, "standing": false, "speed": 30.0, "steer": 0.0, "slide": 0.0, "camber": 0.2}, 5.0)
		var vc3Right: Vector3 = nodModel.nodBike.transform.basis.x
		_expect(absf(atan2(-vc3Right.y, vc3Right.x) - 0.2) < 0.02, "the %s lies as a banked road does" % ("go-kart" if nodModel is KartModel else "sidecar"))
	nodBike.start(objRoute, fltFrom, 30.0)
	nodBike.set_process(false)
	nodBike.fltSteerOverride = 0.0
	nodBike.crash("on purpose")
	var fltFar: float = 0.0
	var fltTurned: float = 0.0
	for intFrame: int in 120:
		var bscWas: Basis = nodKart.nodBike.transform.basis
		nodBike._process(1.0 / 60.0)
		fltTurned += bscWas.z.angle_to(nodKart.nodBike.transform.basis.z)
		fltFar = maxf(fltFar, nodKart.nodRider.position.distance_to(nodKart.nodBike.position))
	_expect(fltTurned > PI and fltFar < 0.1, "a crash is a spin (%.0f°) with the driver in the seat" % rad_to_deg(fltTurned))
	_pass(nodBike, 1.5)
	_expect(not nodBike.bolCrashed and nodKart.nodBike.transform.basis.z.angle_to(Vector3.BACK) < 0.3, "and it is off again after 3 seconds, the right way round")
	nodBike.cbWall = nodBike._wall_at
	nodBike.cbBank = nodBike._bank_at
	nodBike.fltSteerOverride = 0.0
	nodBike.fltThrottleOverride = 0.0
	nodBike.bolUseOverride = false


## On a level plain the trolley goes up on two wheels, comes down again, or tips over; the riding help's steering never tips it; and one wheel strays.
func _check_trolley(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	nodMain.choose_bike(MotorbikeController.Class.TROLLEY)
	nodBike.set_process(false)
	var nodModel: TrolleyModel = nodBike.nodModel as TrolleyModel
	_expect(nodModel != null and nodModel.visible and GhostBike.make_bike(MotorbikeController.Class.TROLLEY, Color.RED) is TrolleyModel, "the trolley has its own model, and so does its ghost")
	var arrKept: Array[Callable] = [nodBike.cbGroundHeight, nodBike.cbWall, nodBike.cbBank, nodBike.cbGrip]
	nodBike.cbGroundHeight = func(_fltX: float, _fltZ: float) -> float: return 0.0
	nodBike.cbWall = Callable()
	nodBike.cbBank = Callable()
	nodBike.cbGrip = Callable()
	nodBike.fltGrip = 1.0
	nodBike.fltCamber = 0.0
	var intMask: int = nodBike.intWallMask
	nodBike.intWallMask = 0
	nodBike.bolUseOverride = true
	nodBike.fltThrottleOverride = 0.6
	nodBike.fltBrakeOverride = 0.0
	nodBike.objWheel.objDice.seed = 1
	var arrWhy: Array[String] = []
	var cbCrashed: Callable = func(strWhy: String) -> void: arrWhy.append(strWhy)
	nodBike.crashed.connect(cbCrashed)
	for fltSide: float in [-1.0, 1.0]:
		nodBike.place(Transform3D.IDENTITY, 20.0)
		nodBike.fltSteerOverride = fltSide
		var fltTime: float = 0.0
		while nodBike.fltTip * -fltSide < 0.5 and fltTime < 5.0:
			_ride(nodBike)
			fltTime += 1.0 / 60.0
		var fltUp: float = (nodModel.nodBike.transform * Vector3(TrolleyModel.VC3_BACK.x * fltSide, 0.0, TrolleyModel.VC3_BACK.z)).y
		var fltDown: float = (nodModel.nodBike.transform * Vector3(-TrolleyModel.VC3_BACK.x * fltSide, 0.0, TrolleyModel.VC3_BACK.z)).y
		_expect(fltUp > 0.08 and absf(fltDown) < 0.02 and arrWhy.is_empty(), "turned hard to the %s its inside wheels are %.0f cm up after %.1f s" % ["left" if fltSide < 0.0 else "right", fltUp * 100.0, fltTime])
		nodBike.fltSteerOverride = 0.0
		fltTime = 0.0
		while nodBike.fltTip != 0.0 and fltTime < 5.0:
			_ride(nodBike)
			fltTime += 1.0 / 60.0
		_expect(arrWhy.is_empty() and fltTime < 1.0, "let go, and they are down again %.1f s later" % fltTime)
		nodBike.fltSteerOverride = fltSide
		fltTime = 0.0
		while not nodBike.bolCrashed and fltTime < 5.0:
			_ride(nodBike)
			fltTime += 1.0 / 60.0
		_expect(arrWhy == ["tipped over"] and fltTime > 0.6 and fltTime < 2.0 and signf(nodBike._vc3RiderSpeed.dot(nodBike.forward().cross(Vector3.UP))) == -fltSide, "held on, and it tips over after %.1f s, throwing its rider to the outside" % fltTime)
		for intFrame: int in 90:
			nodBike.step(1.0 / 60.0)
			nodBike._pose(1.0 / 60.0)
		var fltLowest: float = INF
		for nodItem: Node3D in nodModel._arrShopping:
			fltLowest = minf(fltLowest, (nodModel.nodBike.transform * nodItem.transform).origin.y)
		_expect(absf(nodModel.nodBike.transform.basis.y.y) < 0.1 and fltLowest > 0.0 and fltLowest < 0.2, "it lies on its side with the shopping on the road")
		arrWhy.clear()
	# Flat out in as tight a bend as the riding help will steer it.
	nodBike.place(Transform3D.IDENTITY, 20.0)
	var fltMost: float = 0.0
	for intFrame: int in 3600:
		nodBike.fltSteerOverride = clampf(nodBike.steer_for(1.2 * (1.0 if intFrame % 400 < 200 else -1.0), 0.8), -1.0, 1.0)
		_ride(nodBike)
		fltMost = maxf(fltMost, absf(nodBike.fltTip))
	_expect(arrWhy.is_empty() and fltMost < 0.8, "steered by the riding help through hard bends for a minute it stays up, at most %.0f%% over" % (fltMost * 100.0))
	nodBike.place(Transform3D.IDENTITY, 25.0)
	nodBike.fltSteerOverride = 0.0
	var vc2Pull: Vector2 = Vector2.ZERO
	var fltFlutter: float = 0.0
	for intFrame: int in 3600:
		_ride(nodBike)
		vc2Pull = Vector2(minf(vc2Pull.x, nodBike.objWheel.fltPull), maxf(vc2Pull.y, nodBike.objWheel.fltPull))
		fltFlutter = maxf(fltFlutter, nodBike.objWheel.fltFlutter)
	_expect(vc2Pull.x < -1.0 and vc2Pull.y > 1.0 and fltFlutter > 0.9 and arrWhy.is_empty(), "hands off for a minute: its wheel pulls up to %.1f m/s2 left and %.1f right, and flutters" % [-vc2Pull.x, vc2Pull.y])
	nodBike.crashed.disconnect(cbCrashed)
	nodBike.fltThrottleOverride = 0.0
	nodBike.bolUseOverride = false
	nodBike.intWallMask = intMask
	nodBike.cbGroundHeight = arrKept[0]
	nodBike.cbWall = arrKept[1]
	nodBike.cbBank = arrKept[2]
	nodBike.cbGrip = arrKept[3]


func _passenger_at(nodModel: SidecarModel) -> float:
	return (nodModel._dicParts["MateHead"] as Node3D).position.x


## The Grand Prix car holds and brakes far harder at speed than slowly, stays down where the stock car takes off, and both have models of their own.
func _check_cars(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	nodMain.choose_bike(MotorbikeController.Class.GRAND_PRIX)
	nodBike.set_process(false)
	var arrKept: Array[Callable] = [nodBike.cbGroundHeight, nodBike.cbWall, nodBike.cbBank, nodBike.cbGrip]
	nodBike.cbGroundHeight = func(_fltX: float, _fltZ: float) -> float: return 0.0
	nodBike.cbWall = Callable()
	nodBike.cbBank = Callable()
	nodBike.cbGrip = Callable()
	nodBike.fltGrip = 1.0
	nodBike.fltCamber = 0.0
	var intMask: int = nodBike.intWallMask
	nodBike.intWallMask = 0
	nodBike.bolUseOverride = true
	var dicPulls: Dictionary = {}
	var dicJumps: Dictionary = {}
	for enmClass: MotorbikeController.Class in [MotorbikeController.Class.GRAND_PRIX, MotorbikeController.Class.STOCK_CAR]:
		nodMain.choose_bike(enmClass)
		nodBike.set_process(false)
		var nodGhost: MotorbikeModel = GhostBike.new_model(enmClass)
		var bolSame: bool = nodBike.nodModel.get_script() == nodGhost.get_script()
		nodGhost.free()
		_expect(nodBike.nodModel.visible and bolSame and nodBike.nodModel is KartModel, "the %s has its own model" % MotorbikeController.ARR_CLASS_NAMES[enmClass])
		var fltPulls: Array[float] = []
		var fltBrakes: Array[float] = []
		for fltFast: float in [20.0, 70.0]:
			nodBike.place(Transform3D.IDENTITY, fltFast)
			nodBike.fltThrottleOverride = 0.0
			nodBike.fltBrakeOverride = 0.0
			nodBike.fltSteerOverride = 1.0
			var fltMost: float = 0.0
			for intFrame: int in 60:
				nodBike.fltSpeed = fltFast
				_ride(nodBike)
				fltMost = maxf(fltMost, nodBike.side_pull())
			fltPulls.append(fltMost)
			nodBike.place(Transform3D.IDENTITY, fltFast)
			nodBike.fltSteerOverride = 0.0
			nodBike.fltBrakeOverride = 1.0
			for intFrame: int in 6:
				_ride(nodBike)
			fltBrakes.append((fltFast - nodBike.fltSpeed) / 0.1)
		dicPulls[enmClass] = [fltPulls, fltBrakes]
		# Over a crest of 260 m radius at 60 m/s: a bike's weight is not enough for that.
		nodBike.cbGroundHeight = func(_fltX: float, fltZ: float) -> float: return -pow(clampf(-fltZ - 60.0, 0.0, 70.0), 2.0) / 520.0
		nodBike.place(Transform3D.IDENTITY, 60.0)
		nodBike.fltBrakeOverride = 0.0
		nodBike.fltThrottleOverride = 0.6
		var intAir: int = 0
		for intFrame: int in 110:
			_ride(nodBike)
			intAir += int(not nodBike.bolGrounded)
		dicJumps[enmClass] = intAir
		nodBike.cbGroundHeight = func(_fltX: float, _fltZ: float) -> float: return 0.0
	var arrWings: Array = dicPulls[MotorbikeController.Class.GRAND_PRIX]
	var arrHeavy: Array = dicPulls[MotorbikeController.Class.STOCK_CAR]
	_expect(arrWings[0][1] > arrWings[0][0] * 1.6 and arrWings[1][1] > arrWings[1][0] * 1.5, "the Grand Prix car holds %.0f m/s2 at 45 mph and %.0f at 157, and brakes at %.0f and %.0f" % [arrWings[0][0], arrWings[0][1], arrWings[1][0], arrWings[1][1]])
	_expect(arrHeavy[0][1] < arrHeavy[0][0] * 1.2 and arrHeavy[0][1] < arrWings[0][0], "the stock car %.0f and %.0f, and brakes at %.0f and %.0f" % [arrHeavy[0][0], arrHeavy[0][1], arrHeavy[1][0], arrHeavy[1][1]])
	_expect(dicJumps[MotorbikeController.Class.GRAND_PRIX] == 0 and dicJumps[MotorbikeController.Class.STOCK_CAR] > 5, "over a crest the wings hold it down (%d frames in the air), where the stock car takes off (%d)" % [dicJumps[MotorbikeController.Class.GRAND_PRIX], dicJumps[MotorbikeController.Class.STOCK_CAR]])
	nodBike.fltThrottleOverride = 0.0
	nodBike.bolUseOverride = false
	nodBike.intWallMask = intMask
	nodBike.cbGroundHeight = arrKept[0]
	nodBike.cbWall = arrKept[1]
	nodBike.cbBank = arrKept[2]
	nodBike.cbGrip = arrKept[3]


## Along a hedge or wall, closer and closer: how near the middle of it gets.
func _check_walls(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objSides: RoadSides = nodMain.get_net().objSides
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[0]
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	var fltAlong: float = 1000.0
	var objWall: RoadSides.Run = null
	while fltAlong < objRoute.length() - 200.0: # On the right, of either kind.
		objSpot.intRoad = -1
		objSides.find(objRoute.at(fltAlong), objSpot)
		var vc3Right: Vector3 = objRoute.at(fltAlong + 2.0) - objRoute.at(fltAlong)
		var fltSide: float = signf(objSpot.vc2Right.dot(Vector2(-vc3Right.z, vc3Right.x)))
		objWall = objSides.part_at(objSpot, fltSide, RoadSides.Part.HEDGE)
		if objWall != null and objSpot.fltAlong > objWall.fltFrom + 80.0 and objSpot.fltAlong < objWall.fltTo - 80.0 and absf(objRoute.bend_at(fltAlong)) < 0.001:
			break
		fltAlong += 20.0
	var fltNear: Array[float] = []
	nodBike.bolUseOverride = true
	for enmClass: MotorbikeController.Class in [SUPERBIKE, SIDECAR]:
		nodMain.choose_bike(enmClass)
		nodBike.start(objRoute, fltAlong, 8.0)
		nodBike.set_process(false)
		nodBike.fltThrottleOverride = 0.3
		nodBike.fltSteerOverride = 0.0
		nodBike.fltHeading -= 0.25
		var fltMost: float = 0.0
		for intFrame: int in 180:
			nodBike._process(1.0 / 60.0)
			fltMost = maxf(fltMost, nodBike.fltAcross)
		fltNear.append(fltMost)
	nodBike.bolUseOverride = false
	nodBike.fltThrottleOverride = 0.0
	_expect(fltNear[0] - fltNear[1] > 0.3 and fltNear[0] - fltNear[1] < 0.8, "it meets a hedge sooner than a bike: %.1f m from the middle, against %.1f" % [fltNear[1], fltNear[0]])


func _check_line(nodMain: Main) -> void:
	var objNet: RoadNet = nodMain.get_net()
	nodMain.choose_bike(SIDECAR)
	var intTook: int = Time.get_ticks_msec()
	var fltMost: float = 0.0
	var fltStep: float = 0.0
	var intInside: int = 0
	var intBends: int = 0
	var fltSaves: Array[String] = []
	for objRoute: RoadRoute in objNet.arrRoutes:
		objRoute.use_pace(nodMain.nodBike.pace())
		var fltBefore: float = objRoute.fltShift[-1]
		for intPoint: int in objRoute.fltShift.size():
			var fltAlong: float = float(intPoint) * RoadRoute.FLT_STEP
			fltMost = maxf(fltMost, absf(objRoute.fltShift[intPoint]))
			fltStep = maxf(fltStep, absf(objRoute.fltShift[intPoint] - fltBefore))
			fltBefore = objRoute.fltShift[intPoint]
			if absf(objRoute.bend_at(fltAlong)) > 0.008 and objRoute.fltRight[intPoint] - objRoute.fltLeft[intPoint] > 4.0:
				intBends += 1
				intInside += 1 if objRoute.bend_at(fltAlong) * objRoute.fltShift[intPoint] > 0.0 else 0
		var fltWith: float = objRoute.fltLapTime
		var objMiddle: RoadRoute.Pace = nodMain.nodBike.pace()
		objMiddle.bolLine = false
		objRoute.use_pace(objMiddle)
		fltSaves.append("%.1f" % (objRoute.fltLapTime - fltWith))
		_expect(objRoute.fltLapTime > fltWith, "%s: the racing line is quicker than the middle" % objRoute.strName)
	print("[class_check]     seconds saved: %s; all of it took %d ms" % [", ".join(fltSaves), Time.get_ticks_msec() - intTook])
	_expect(fltMost < RoadRoute.FLT_MOST and fltStep < 0.7, "it stays on the road (%.1f m from the middle at most) without steps (%.2f m)" % [fltMost, fltStep])
	_expect(float(intInside) > float(intBends) * 0.9, "and is on the inside in %d%% of the tight places" % roundi(100.0 * float(intInside) / float(intBends)))
	nodMain.choose_bike(SUPERBIKE)


## Laps, ghosts and numbers by class.
func _check_kept(nodMain: Main) -> void:
	var nodGhost: GhostRider = nodMain.nodGhost
	var nodStats: RideStats = nodMain.nodStats
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[0]
	var arrNames: Array[String] = GhostRider.lap_names()
	var bolRight: bool = arrNames.size() == 8 * MotorbikeController.ARR_CLASS_NAMES.size()
	for intName: int in arrNames.size():
		bolRight = bolRight and arrNames.count(arrNames[intName]) == 1 and int(RoadBike.class_of(arrNames[intName])) == floori(float(intName) / 8.0) and arrNames[intName].length() <= 64
	_expect(bolRight and arrNames[0] == "own_standing", "every lap's name says its class: %s, %s" % [arrNames[0], arrNames[-1]])
	_expect(GhostRider.about_lap("sidecar_wet_easy_flying") == "Sidecar, flying start, wet road, with riding help" and GhostRider.about_lap("own_standing") == "Superbike, standing start, dry road, riding alone", "and in words")
	# Numbers from before there were classes.
	var cfgOld: ConfigFile = ConfigFile.new()
	cfgOld.set_value("island", "version", RideStats.INT_VERSION)
	cfgOld.set_value("island", "metres", 5000.0)
	cfgOld.set_value(objRoute.strName, "key", hash(objRoute.vc3Points))
	cfgOld.set_value(objRoute.strName, "alone_laps", 3)
	cfgOld.set_value(objRoute.strName, "alone_best", 400.0)
	cfgOld.set_value(objRoute.strName, "alone_last", PackedFloat64Array([410.0, 400.0]))
	DirAccess.make_dir_recursive_absolute(STR_STATS)
	cfgOld.save(RideStats.path((nodMain.nodTerrain.settings as IslandSettings).file_key()))
	nodStats.prepare(nodMain.get_net())
	_expect(nodStats.laps(objRoute.strName, "dry").intCount == 3 and nodStats.laps(objRoute.strName, "dry").arrBest[0].fltSeconds == 400.0 and nodStats.laps(objRoute.strName, "sidecar_dry").intCount == 0, "numbers from before the classes are the superbike's")
	var dicBefore: Dictionary = nodGhost.dicBest
	nodGhost.dicBest = {"own_standing": {"time": 400.0, "notes": PackedFloat32Array()}}
	nodMain.choose_bike(SIDECAR)
	nodBike.start(objRoute)
	nodBike.set_process(false)
	_expect(nodGhost._to_race().is_empty() and not nodGhost.dicBest.is_empty(), "a superbike's lap is not the sidecar's ghost")
	nodBike.lapped.disconnect(nodGhost._on_lapped) # (So that it saves nothing.)
	nodBike.lapped.emit(500.0)
	nodStats.dicRoutes.clear()
	nodStats.prepare(nodMain.get_net())
	_expect(nodStats.laps(objRoute.strName, "sidecar_dry").arrBest[0].fltSeconds == 500.0 and nodStats.laps(objRoute.strName, "dry").arrBest[0].fltSeconds == 400.0, "a sidecar's lap is counted apart, and saved")
	# Its ghost, and a friend's on something else.
	var fltNotes: PackedFloat32Array = PackedFloat32Array()
	for intNote: int in 100:
		var vc3At: Vector3 = objRoute.beside(float(intNote))
		fltNotes.append_array([vc3At.x, vc3At.y, vc3At.z, 0.0, 0.0, float(intNote)])
	nodGhost.dicBest["sidecar_own_standing"] = {"time": 500.0, "notes": fltNotes}
	nodGhost.bolOn = true
	nodGhost._show()
	_expect(nodGhost.visible and nodGhost._nodModel is SidecarModel, "the sidecar's ghost is a sidecar")
	nodMain.nodFriend.race(objRoute, {"name": "Sam", "code": "ABC23", "slot": "wet_own_standing", "time": 10.0, "notes": fltNotes})
	nodMain.nodFriend._show()
	var bolBike: bool = nodMain.nodFriend.visible and not nodMain.nodFriend._nodModel is SidecarModel
	nodMain.nodFriend.race(objRoute, {"name": "Sam", "code": "ABC23", "slot": "sidecar_wet_own_standing", "time": 10.0, "notes": fltNotes})
	nodMain.nodFriend._show()
	_expect(bolBike and nodMain.nodFriend._nodModel is SidecarModel, "and a friend's is whatever theirs was ridden on")
	nodGhost.bolOn = false
	nodMain.nodFriend.race(objRoute, {})
	nodGhost.dicBest = dicBefore
	nodMain.choose_bike(SUPERBIKE)
