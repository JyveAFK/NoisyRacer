extends SceneTree
## Checks the free ride, on a small real place of its own with every street in its file, and on the island: picks it on
## the title card as a player would, rides by itself, chooses a turning with the lean, and with the brakes too
## where it has less help, turns off without any, looks at the ends of the streets and their signs, comes back from a dead end, and goes back to racing.
## godot --headless --path . -s tools/free_check.gd [-- --file=PATH --seconds=120 --part=place|island --class=0]
## --file rides the streets of that map file (or in a big city's, the roads of its routes) by itself instead, for so long from each of its starts, and prints how
## it went. --class is the bike it rides there and on the island,
## by MotorbikeController.Class. The player's own settings and numbers are left alone.

const STR_FILE: String = "free-check.nrmap"
const STR_STATS: String = "user://free-check"
const INT_WIDE: int = 401
const INT_LONG: int = 301
const FLT_STEP: float = 5.0
## The road out of the made-up town is shut this far before its end (m).
const FLT_CLOSED: float = 120.0
const FLT_TICK: float = 1.0 / 60.0

var _intBad: int = 0
var _intCrashes: int = 0
var _enmClass: MotorbikeController.Class = MotorbikeController.Class.SUPERBIKE


func _init() -> void:
	_run()


func _run() -> void:
	GameSettings.bolUnlockAll = true # Every vehicle, whatever was earned: tools/campaign_check.gd looks after that.
	var strFile: String = ""
	var strPart: String = ""
	var fltSeconds: float = 120.0
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--file="):
			strFile = strArg.trim_prefix("--file=")
		elif strArg.begins_with("--seconds="):
			fltSeconds = float(strArg.trim_prefix("--seconds="))
		elif strArg.begins_with("--class="):
			_enmClass = int(strArg.trim_prefix("--class=")) as MotorbikeController.Class
		elif strArg.begins_with("--part="):
			strPart = strArg.trim_prefix("--part=")
	RideStats.strFolder = STR_STATS
	if not strFile.is_empty():
		await _ride_file(strFile, fltSeconds)
	else:
		if strPart in ["", "place"]:
			await _check_place()
		if strPart in ["", "island"]:
			await _check_island()
	if DirAccess.dir_exists_absolute(STR_STATS):
		for strOld: String in DirAccess.get_files_at(STR_STATS):
			DirAccess.remove_absolute(STR_STATS.path_join(strOld))
		DirAccess.remove_absolute(STR_STATS)
	print("[free_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[free_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


# ---------------------------------------------------------------- a small town

func _write(strPath: String, bolStreets: bool, dicChange: Dictionary = {}) -> void:
	var zipFile: ZIPPacker = ZIPPacker.new()
	zipFile.open(strPath)
	var intHeights: PackedInt32Array = PackedInt32Array()
	intHeights.resize(INT_WIDE * INT_LONG)
	intHeights.fill(30 * 64)
	var arrCourse: Array[Dictionary] = []
	for fltSide: float in [-1.0, 1.0]:
		arrCourse.append(_road("Race road", 0, 1, [Vector2(-500.0, -400.0), Vector2(-300.0, -400.0 + 100.0 * fltSide), Vector2(300.0, -400.0 + 100.0 * fltSide), Vector2(500.0, -400.0)]))
	var dicAbout: Dictionary = {
		"format": PlaceMap.INT_FORMAT, "name": "Free check", "based_on": "Nowhere, England", "warning": "Not for redistribution.", "credits": ["Nobody"],
		"wide": INT_WIDE, "long": INT_LONG, "step": FLT_STEP, "lowest": 0.0, "unit": 1.0 / 64.0, "sea": 0.0,
		"course": {"nodes": [_node(Vector2(-500.0, -400.0), 26.0), _node(Vector2(500.0, -400.0), 26.0)], "roads": arrCourse, "routes": [{"name": "The lap", "roads": [0, -2]}]},
	}
	var dicFiles: Dictionary[String, PackedByteArray] = {"map.json": JSON.stringify(dicAbout).to_utf8_buffer(), "heights": intHeights.to_byte_array()}
	if bolStreets:
		var intPoints: PackedInt32Array = PackedInt32Array()
		var dicStreets: Dictionary = _streets(intPoints)
		dicStreets.merge(dicChange, true)
		dicFiles["streets.json"] = JSON.stringify(dicStreets).to_utf8_buffer()
		dicFiles["streets"] = intPoints.to_byte_array()
	for strName: String in dicFiles:
		zipFile.start_file(strName)
		zipFile.write_file(dicFiles[strName])
		zipFile.close_file()
	zipFile.close()


static func _node(vc2At: Vector2, fltTurn: float) -> Dictionary:
	return {"name": "", "x": vc2At.x, "y": 30.0, "z": vc2At.y}.merged({"turn": fltTurn} if fltTurn > 0.0 else {"end": true})


static func _road(strName: String, intFrom: int, intTo: int, arrCorners: Array[Vector2]) -> Dictionary:
	var vc2Points: PackedVector2Array = RoadPlanner._resample(PackedVector2Array(arrCorners), 4.0)
	var arrLine: Array = []
	for vc2Point: Vector2 in vc2Points:
		arrLine.append_array([vc2Point.x, 30.0, vc2Point.y])
	return {"name": strName, "from": intFrom, "to": intTo, "step": RoadPlanner._long(vc2Points) / float(vc2Points.size() - 1), "line": arrLine, "beside": ["houses"]}


## Four streets round a block, a long one west that ends by itself, and a lane north that does too.
func _streets(intPoints: PackedInt32Array) -> Dictionary:
	var arrNodes: Array[Dictionary] = [_node(Vector2(0.0, 0.0), 12.0), _node(Vector2(400.0, 0.0), 12.0).merged({"lights": true}), _node(Vector2(400.0, 300.0), 12.0), _node(Vector2(0.0, 300.0), 12.0),
			_node(Vector2(-500.0, 0.0), 0.0), _node(Vector2(400.0, -200.0), 0.0), _node(Vector2(400.0, 700.0), 0.0).merged({"closed": FLT_CLOSED})]
	var arrRoads: Array[Dictionary] = []
	for arrPlan: Array in [["North street", 0, 1], ["East street", 1, 2], ["South street", 2, 3], ["West street", 3, 0], ["Long road", 0, 4], ["The lane", 1, 5], ["Out of town", 2, 6]]:
		var dicFrom: Dictionary = arrNodes[arrPlan[1]]
		var dicTo: Dictionary = arrNodes[arrPlan[2]]
		var dicRoad: Dictionary = _road(arrPlan[0], arrPlan[1], arrPlan[2], [Vector2(dicFrom.x, dicFrom.z), Vector2(dicTo.x, dicTo.z)])
		var arrLine: Array = dicRoad.line
		dicRoad.erase("line")
		@warning_ignore("integer_division") # Three numbers a point.
		dicRoad.merge({"first": intPoints.size() / 3, "count": arrLine.size() / 3, "lane": arrPlan[0] == "The lane"})
		for fltNumber: float in arrLine:
			intPoints.append(roundi(fltNumber * 1000.0))
		arrRoads.append(dicRoad)
	return {"starts": [{"name": "The lap", "x": 100.0, "z": 0.0, "way": [1.0, 0.0]}, {"name": "The long road", "x": -100.0, "z": 0.0, "way": [-1.0, 0.0]}], "nodes": arrNodes, "roads": arrRoads}


# ---------------------------------------------------------------- the checks

func _check_place() -> void:
	DirAccess.make_dir_recursive_absolute(PlaceMap.STR_FOLDER)
	var strPath: String = PlaceMap.STR_FOLDER.path_join(STR_FILE)
	for dicWrong: Dictionary in [{"starts": "none"}, {"starts": [{"name": "Lost"}]}, {"nodes": [{"name": "One"}]}, {"roads": [{"name": "Nowhere", "from": 0, "to": 9}]}] as Array[Dictionary]:
		_write(strPath, true, dicWrong)
		_expect(not PlaceMap.open(strPath, true).strFault.is_empty() and PlaceMap.open(strPath).strFault.is_empty(), "streets with wrong %s are refused, and only then" % dicWrong.keys()[0])
	await _check_dual(strPath)
	_write(strPath, true)
	var bolHad: bool = FileAccess.file_exists(GameSettings.STR_PATH)
	var bytHad: PackedByteArray = FileAccess.get_file_as_bytes(GameSettings.STR_PATH) if bolHad else PackedByteArray()
	if bolHad:
		DirAccess.remove_absolute(GameSettings.STR_PATH)
	GameSettings.setup()
	GameSettings.strPlace = STR_FILE
	GameSettings.bolFree = false
	GameSettings.fltHelp = RoadBike.FLT_AUTO
	change_scene_to_file("res://game/main.tscn")
	await _check_streets(await _loaded())
	# A file from before there were streets in it.
	_write(strPath, false)
	GameSettings.bolFree = true
	change_scene_to_file("res://game/main.tscn")
	var nodMain: Main = await _loaded()
	_expect(nodMain.bolFree and not nodMain.get_net().bolStreets and not nodMain.needs_loading() and nodMain.can_ride(), "an old file is ridden freely on the roads of its routes")
	_expect((nodMain._ctlMenu as TitleMenu)._lblRoute.text == TitleMenu.STR_OLD_MAP, "and the title card says so")
	current_scene.queue_free()
	await process_frame
	DirAccess.remove_absolute(strPath)
	GameSettings.strPlace = ""
	GameSettings.bolFree = false
	if bolHad:
		FileAccess.open(GameSettings.STR_PATH, FileAccess.WRITE).store_buffer(bytHad)
	elif FileAccess.file_exists(GameSettings.STR_PATH):
		DirAccess.remove_absolute(GameSettings.STR_PATH)


## North street and Long road as one dual carriageway past West street, without a gap there: which ways one can go, and
## that one keeps to the left of the grass. Long road's end is wide enough to turn round in.
func _check_dual(strPath: String) -> void:
	await process_frame
	_write(strPath, true)
	var objPlace: PlaceMap = PlaceMap.open(strPath, true)
	for intRoad: int in [0, 4]:
		var dicRoad: Dictionary = objPlace.dicStreets.roads[intRoad]
		var arrApart: Array = []
		for intPoint: int in int(dicRoad.count): # The sides come together towards the far ends.
			arrApart.append(minf(3.0, float(int(dicRoad.count) - 1 - intPoint) * 0.1))
		dicRoad["apart"] = arrApart
	objPlace.dicStreets.nodes[0]["turn"] = 20.0
	objPlace.dicStreets.nodes[0]["gap"] = false
	var resLand: PlaceSettings = PlaceSettings.make(IslandSettings.new(), objPlace)
	await resLand.prepare()
	var objNet: RoadNet = resLand.objRoads
	var objJunction: RoadJunction = objNet.junction_of(0)
	var objNorth: RoadLine = objNet.arrRoads[0]
	_expect(objJunction.goes_on() and objJunction.on_reserve(0.0, 0.0) and objJunction.on_reserve(0.0, 2.9) and not objJunction.on_reserve(0.0, 3.1), "a dual carriageway's grass goes on past a junction without a gap")
	_expect(objNorth.reserve(100.0) == 3.0 and is_equal_approx(objNorth.half(100.0), 10.5) and is_equal_approx(objNorth.own_side(100.0), 6.75) and objNorth.reserve(objNorth.length() - 20.0) == 0.0 and objNorth.vc2Reserves.size() == 1 and objNorth.intNoses[0] == 2, "it is as wide as the file says, up to where the sides come together")
	_expect(objNorth.barrier(100.0).is_equal_approx(Vector2(3.0 - RoadWidths.FLT_RAIL_IN, 1.0)) and objNorth.barrier(objNorth.vc2Reserves[0].x + 0.1).y == 1.0 and objNorth.barrier(objNorth.vc2Reserves[0].y - 1.0).y == 0.0, "its barrier goes on past that junction, and stops before the sides come together")
	_expect(objJunction.hit(Vector3(0.0, 0.0, 2.5), Vector3(0.0, 0.0, 2.0), 0.1).y > 0.9 and objJunction.hit(Vector3(0.0, 0.0, -2.5), Vector3(0.0, 0.0, 2.5), 0.1).y < -0.9 and objJunction.hit(Vector3(0.0, 0.0, 3.5), Vector3(0.0, 0.0, 3.0), 0.1) == Vector2.ZERO, "a bike can't cross it there")
	var nodFree: FreeRide = FreeRide.new()
	nodFree._objNet = objNet
	var arrGoes: Array[String] = []
	for arrFrom: Array in [[0, false], [4, false], [3, true]]:
		arrGoes.append(",".join(nodFree._ways_on(0, arrFrom[0], arrFrom[1]).map(func(dicWay: Dictionary) -> String: return str(dicWay.road))))
	_expect(arrGoes == ["3,4", "0", "4"] or arrGoes == ["4,3", "0", "4"], "nobody turns across it: only left in and left out (%s)" % " / ".join(arrGoes))
	nodFree.free()
	for arrWay: Array in [[4, false, 0, true], [0, false, 4, true], [3, true, 4, true], [0, false, 3, false]]:
		var bolForward: Array[bool] = [arrWay[1], arrWay[3]]
		var objRoute: RoadRoute = objNet.open_route(PackedInt32Array([arrWay[0], arrWay[2]]), bolForward, "Dual")
		var strBad: String = ""
		var objSpot: RoadSides.Spot = RoadSides.Spot.new()
		for intPoint: int in range(2, objRoute.vc3Points.size() - 2):
			var fltAlong: float = float(intPoint) * RoadRoute.FLT_STEP
			var vc3At: Vector3 = objRoute.beside(fltAlong)
			var vc3On: Vector3 = objRoute.at(fltAlong + 1.0) - objRoute.at(fltAlong - 1.0)
			objNet.objSides.find(vc3At, objSpot)
			var fltHalf: float = objNet.arrRoads[objSpot.intRoad].reserve(objSpot.fltAlong)
			var fltAcross: float = objSpot.across(vc3At.x, vc3At.z) * signf(objSpot.vc2Right.orthogonal().dot(Vector2(vc3On.x, vc3On.z)))
			if fltHalf > 0.0 and fltAcross > -fltHalf - 1.0 or objJunction.room_at(vc3At.x, vc3At.z) < 1.0 or RoadPlanner.bend(objRoute.at(fltAlong - 4.0), objRoute.at(fltAlong), objRoute.at(fltAlong + 4.0)) > 0.2:
				strBad = "%.0f m along, %.1f m across" % [fltAlong, fltAcross]
		_expect(strBad.is_empty(), "from road %d to %d one keeps left of the grass %s" % [arrWay[0], arrWay[2], strBad])
	_expect(is_equal_approx(objNet.arrRoads[4].half(objNet.arrRoads[4].length()), RoadNet.FLT_HALF_WIDTH + RoadWidths.FLT_END_WIDER) and objNet.arrRoads[5].fltExtra[-1] < 0.0 and objNet.arrRoads[6].fltExtra[-1] == 0.0, "a dead end is wider, but not a lane's or one that is shut")


func _check_streets(nodRace: Main) -> void:
	_expect(not nodRace.get_net().bolStreets and nodRace.get_net().arrRoutes.size() == 1, "to race, only the roads of the routes are loaded")
	nodRace.nodStats.laps("The lap", RideStats.STR_DRY).add(61.5, 0.2)
	nodRace.nodStats._bolChanged = true
	nodRace.nodStats.save()
	var ctlTitle: TitleMenu = nodRace._ctlMenu as TitleMenu
	ctlTitle._arrKinds[-1].pressed.emit()
	_expect(GameSettings.bolFree and nodRace.needs_loading() and ctlTitle._lblStart.text.begins_with("Loads every street first"), "picking free ride offers to load every street")
	var intSidecar: int = GameSettings.ARR_BIKE_ORDER.find(MotorbikeController.Class.SIDECAR)
	_expect(ctlTitle._rowBike.is_visible_in_tree() and ctlTitle._optBike.item_count == GameSettings.ARR_BIKE_ORDER.size(), "with every bike to choose from, before they are loaded")
	ctlTitle._optBike.select(intSidecar)
	ctlTitle._optBike.item_selected.emit(intSidecar)
	_expect(ctlTitle._lblStart.text.begins_with("Loads every street first") and nodRace.needs_loading(), "and choosing one still offers to load them")
	reload_current_scene() # (Not with Start, which would go straight on to the ride.)
	await process_frame
	var nodMain: Main = await _loaded()
	var objNet: RoadNet = nodMain.get_net()
	var objLights: RoadLights = objNet.junction_of(1).objLights
	_expect(objLights != null and objLights.arrPoles.size() >= 3 and objNet.junction_of(0).objLights == null, "traffic lights where the map has them, and nowhere else")
	ctlTitle = nodMain._ctlMenu as TitleMenu
	_expect(objNet.bolStreets and objNet.arrRoads.size() == 7 and not nodMain.needs_loading(), "and then they are there")
	_expect(ctlTitle._optRoute.item_count == 2 and ctlTitle._btnRide.text == "Ride freely" and ctlTitle._lblPick.text == "Start", "with its starts to choose from")
	_expect(ctlTitle._rowBike.is_visible_in_tree() and ctlTitle._optBike.selected == intSidecar and nodMain.nodBike.enmClass == MotorbikeController.Class.SIDECAR, "and the bike that was chosen")
	var intSuperbike: int = GameSettings.ARR_BIKE_ORDER.find(MotorbikeController.Class.SUPERBIKE)
	ctlTitle._optBike.select(intSuperbike)
	ctlTitle._optBike.item_selected.emit(intSuperbike)
	_expect(nodMain.nodBike.enmClass == MotorbikeController.Class.SUPERBIKE, "or another one now")
	await process_frame # (The barriers that stood there before go with the next frame.)
	_expect(ctlTitle._pnlCard.size.y < 900.0, "the card fits on a screen 900 high (%.0f)" % ctlTitle._pnlCard.size.y) # (Without a display the window is another shape.)
	_expect(nodMain.nodBarriers.get_child_count() == 5 and not nodMain.nodStart.visible, "no start line, and barriers only across the road out of the map (%d parts)" % nodMain.nodBarriers.get_child_count())
	var fltShut: float = 300.0 + 400.0 - FLT_CLOSED
	_expect(nodMain.nodBarriers.get_children().all(func(nodPart: Node) -> bool: return absf(nodMain.nodTerrain.to_world((nodPart as Node3D).global_position).z - fltShut) < 2.0), "which stand where the file says")
	_expect(absf(float(objNet.nearest_road(Vector2(400.0, 690.0)).along) - (400.0 - FLT_CLOSED - 12.0)) < 1.0, "and nobody gets on behind them")
	var nodStreets: StreetView = nodMain.nodRoads._nodStreets
	while nodStreets.is_building():
		await process_frame
	_expect(nodStreets.count_shown().y > 0, "the streets are drawn (%s squares)" % nodStreets.count_shown())
	ctlTitle.ride_pressed.emit()
	while nodMain.nodLoading.is_covering():
		await process_frame
	_by_hand(nodMain)
	var nodBike: RoadBike = nodMain.nodBike
	_expect(nodBike.objRoute != null and nodBike.objRoute.bolOpen and nodMain.nodFree.road_name() == "North street", "the bike is on its first street")
	# By itself, round and round.
	await _go(nodMain, 150.0)
	_expect(_intCrashes == 0 and nodBike.intLap == 0, "by itself it rides on for 150 s without a crash or a lap")
	_expect(nodMain.nodStats.fltMetres == 0.0, "which counts for nothing")
	# Off at the lane, chosen with the lean, and back from where that ends.
	_start_on(nodMain, Vector2(100.0, 0.0), Vector2.RIGHT)
	await _go(nodMain, 3.0)
	Input.action_press("bike_left")
	await _go(nodMain, 0.6)
	Input.action_release("bike_left")
	await _go(nodMain, 0.2)
	_expect(nodBike.objRoute.intRoads[1 if nodBike.objRoute.intRoads[0] == 0 else 2] == 5, "a lean to the left chooses the lane there")
	var bolOnLane: Array[bool] = [false]
	await _go(nodMain, 25.0, func() -> void: bolOnLane[0] = bolOnLane[0] or nodMain.nodFree.road_name() == "The lane")
	_expect(bolOnLane[0] and _intCrashes == 0, "and it turns off there")
	await _go(nodMain, 25.0)
	_expect(nodMain.nodFree.road_name() != "The lane" and _intCrashes == 0, "turns round where the lane ends and comes back (now on %s)" % nodMain.nodFree.road_name())
	await _check_choosing(nodMain)
	_check_roads(nodMain)
	# Up to the barriers, and back.
	_start_on(nodMain, Vector2(400.0, 500.0), Vector2.DOWN)
	var fltFurthest: Array[float] = [0.0]
	await _go(nodMain, 30.0, func() -> void: fltFurthest[0] = maxf(fltFurthest[0], nodMain.nodTerrain.to_world(nodBike.global_position).z))
	_expect(fltFurthest[0] > fltShut - 30.0 and fltFurthest[0] < fltShut and _intCrashes == 0, "it turns round before the barriers (%.0f m from them)" % (fltShut - fltFurthest[0]))
	nodBike.fltHelp = 0.0
	_start_on(nodMain, Vector2(400.0, 500.0), Vector2.DOWN)
	fltFurthest[0] = 0.0
	Input.action_press("bike_throttle")
	await _go(nodMain, 6.0, func() -> void: fltFurthest[0] = maxf(fltFurthest[0], nodMain.nodTerrain.to_world(nodBike.global_position).z))
	Input.action_release("bike_throttle")
	_expect(fltFurthest[0] > fltShut - 5.0 and fltFurthest[0] < fltShut + 1.0 and _intCrashes == 1, "and nobody rides through them")
	_intCrashes = 0
	await _go(nodMain, 5.0)
	# Without help: put on another road, or facing back, the way ahead follows.
	nodBike.fltHelp = 0.0
	_start_on(nodMain, Vector2(100.0, 0.0), Vector2.RIGHT)
	_put(nodMain, Vector3(400.0, 30.0, 100.0), PI)
	await _go(nodMain, 0.5)
	_expect(nodMain.nodFree.road_name() == "East street" and absf(nodBike.fltAcross) < 3.0, "on another road the way ahead goes on from there")
	_put(nodMain, Vector3(400.0, 30.0, 150.0), 0.0)
	await _go(nodMain, 1.5)
	var vc3Way: Vector3 = nodBike.objRoute.at(nodBike.fltAlong + 2.0) - nodBike.objRoute.at(nodBike.fltAlong)
	_expect(vc3Way.normalized().dot(nodBike.forward()) > 0.9, "facing back it goes the other way")
	_put(nodMain, Vector3(150.0, 30.0, 150.0), 0.0)
	nodBike.crash("the check says so")
	await _go(nodMain, 6.0)
	_expect(not nodBike.bolCrashed and absf(nodBike.fltAcross) < 4.0, "after a crash far off it is back on a road (%s)" % nodMain.nodFree.road_name())
	_expect(nodMain.nodStats.intCrashes == 2, "which is counted, as the one into the barriers is")
	nodMain.nodStats.save()
	var cfgFile: ConfigFile = ConfigFile.new()
	cfgFile.load(RideStats.path((nodMain.nodTerrain.settings as IslandSettings).file_key()))
	_expect(cfgFile.get_value("The lap", "dry_best", null) == PackedFloat64Array([61.5, 0.2]) and cfgFile.get_value("island", "crashes", 0) == 2, "and the lap times from racing are still in the file")
	nodMain.pause()
	await process_frame
	_expect(nodMain._ctlMenu is PauseMenu, "it can be paused")
	(nodMain._ctlMenu as PauseMenu).resume_pressed.emit()
	for intView: int in RouteMap.View.size():
		nodMain.nodMap.show_view(intView as RouteMap.View)
		await process_frame
		await process_frame
	GameSettings.bolFree = false
	_expect(nodMain.needs_loading(), "going back to racing loads the routes again")
	GameSettings.bolFree = true


## With less help than auto a lean alone is only steering: it takes the brakes too. And what a road goes on as.
func _check_choosing(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	nodBike.fltHelp = RoadBike.FLT_EASY
	for bolBrake: bool in [false, true]:
		_start_on(nodMain, Vector2(200.0, 0.0), Vector2.RIGHT)
		var bolChose: Array[bool] = [false]
		var intBefore: int = _next_road(nodMain)
		Input.action_press("bike_throttle")
		await _go(nodMain, 12.0, func() -> void:
			var bolThere: bool = nodMain.nodTerrain.to_world(nodBike.global_position).x > 345.0 and nodMain.nodFree.road_name() == "North street"
			if bolThere:
				Input.action_press("bike_left")
				if bolBrake:
					Input.action_release("bike_throttle")
					Input.action_press("bike_brake")
			else:
				Input.action_release("bike_left")
				Input.action_release("bike_brake")
			bolChose[0] = bolChose[0] or (nodMain.nodFree.road_name() == "North street" and _next_road(nodMain) == 5))
		for strAction: String in ["bike_throttle", "bike_brake", "bike_left"]:
			Input.action_release(strAction)
		_expect(intBefore == 1 and bolChose[0] == bolBrake, "with easy riding a held lean %s" % ("chooses the side road when braking for it" if bolBrake else "alone doesn't choose a side road"))
	nodBike.fltHelp = RoadBike.FLT_AUTO
	# The lane is the other way at the end of North street: worth it with the same name, or if the rest is smaller still.
	var objLane: RoadLine = nodMain.get_net().arrRoads[5]
	objLane.strName = "North street"
	_start_on(nodMain, Vector2(200.0, 0.0), Vector2.RIGHT)
	_expect(_next_road(nodMain) == 5, "the way ahead stays on the road of the same name")
	objLane.strName = "The lane"
	var arrRoads: Array[RoadLine] = nodMain.get_net().arrRoads
	arrRoads[0].intRank = 2
	arrRoads[4].intRank = 5
	arrRoads[3].intRank = 2
	_start_on(nodMain, Vector2(200.0, 0.0), Vector2.LEFT)
	_expect(_next_road(nodMain) == 3, "and turns with the main road where only a small one goes straight on")
	for objRoad: RoadLine in arrRoads:
		objRoad.intRank = -1


## The ends of the streets, their mouths at the junctions, and the signs with their names.
func _check_roads(nodMain: Main) -> void:
	var objNet: RoadNet = nodMain.get_net()
	var objLong: RoadLine = objNet.arrRoads[4]
	_expect(objLong.bolDeadEnd and objLong.fltEndPath > 0.0, "a street's dead end is closed by the pavement (%.1f m wide)" % objLong.fltEndPath)
	_expect(objNet.arrRoads[5].fltEndPath == 0.0 and not objNet.arrRoads[6].bolDeadEnd, "but not a lane's, or a road out of the map")
	var fltGap: float = 0.0
	for objJunction: RoadJunction in objNet.arrJunctions:
		for intEnd: int in objJunction.arrEnds.size():
			var objRoad: RoadLine = objNet.arrRoads[int(objJunction.arrEnds[intEnd].road)]
			var bolStart: bool = bool(objJunction.arrEnds[intEnd].start)
			var fltAt: float = objJunction.fltTurn if bolStart else objRoad.length() - objJunction.fltTurn
			var vc3Left: Vector3 = objJunction.edge(intEnd, objJunction.next(intEnd), 0.0)[0]
			var vc3On: Vector3 = objRoad.at(fltAt + 1.0) - objRoad.at(fltAt - 1.0)
			var vc3Right: Vector3 = objRoad.swing(vc3On.cross(Vector3.UP).normalized(), fltAt) * objRoad.half(fltAt)
			fltGap = maxf(fltGap, minf(vc3Left.distance_to(objRoad.at(fltAt) + vc3Right), vc3Left.distance_to(objRoad.at(fltAt) - vc3Right)))
	_expect(fltGap < 0.05, "the roads end where their junctions begin (%.3f m)" % fltGap)
	var intSigns: Vector2i = Vector2i.ZERO
	for objPlace: RoadPlaces.Place in objNet.objPlaces.arrPlaces:
		if objPlace.intSort == RoadPlaces.Sort.STREET:
			var bolStart: bool = objPlace.fltAlong * 2.0 < objNet.arrRoads[objPlace.intRoad].length()
			intSigns += Vector2i(1, int(objPlace.intFacing == (1 if bolStart else -1)))
	_expect(intSigns.x > 0 and intSigns.x == intSigns.y, "the streets' names face those who turn in (%d of %d)" % [intSigns.y, intSigns.x])


func _check_island() -> void:
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	nodMain.bolFree = true
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.nodFree.objRoute == null:
		await process_frame
	nodMain.choose_bike(_enmClass)
	_expect(nodMain.nodBarriers.get_child_count() == 0 and not nodMain.nodStart.visible, "on the island the free ride has no barriers or start line")
	_expect(nodMain.route_names().size() == nodMain.get_net().arrRoutes.size(), "and starts at any route")
	for intStart: int in [0, 5]:
		nodMain.choose_route(intStart)
		nodMain.ride_bike(true)
		_by_hand(nodMain)
		nodMain.nodBike.fltHelp = RoadBike.FLT_AUTO
		await _go(nodMain, 120.0)
		_expect(_intCrashes == 0, "by itself from %s for 120 s, now on %s" % [nodMain.route_names()[intStart], nodMain.nodFree.road_name()])
	GameSettings.bolFree = false
	nodMain.bolFree = false
	nodMain.choose_route(0)
	_expect(nodMain.nodBarriers.get_child_count() > 0 and nodMain.nodStart.visible and nodMain.nodFree.objRoute == null, "back to racing the barriers are out again")
	nodMain.queue_free()
	await process_frame


func _ride_file(strFile: String, fltSeconds: float) -> void:
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	nodMain.bolFree = true
	nodMain.strPlacePath = strFile
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.nodFree.objRoute == null:
		await process_frame
	nodMain.choose_bike(_enmClass)
	var objNet: RoadNet = nodMain.get_net()
	var intShut: int = range(objNet.arrRoads.size()).filter(func(intRoad: int) -> bool: return objNet.is_shut(intRoad)).size()
	_expect(objNet.bolStreets or intShut > 0, "%s has %d roads, %d of them shut" % [strFile.get_file(), objNet.arrRoads.size(), intShut])
	for intStart: int in nodMain.route_names().size():
		nodMain.choose_route(intStart)
		nodMain.ride_bike(true)
		_by_hand(nodMain)
		nodMain.nodBike.fltHelp = RoadBike.FLT_AUTO
		var dicNames: Dictionary[String, bool] = {}
		var fltGone: Array[float] = [0.0]
		var intOnShut: Array[int] = [0]
		await _go(nodMain, fltSeconds, func() -> void:
			dicNames[nodMain.nodFree.road_name()] = true
			intOnShut[0] += int(Array(nodMain.nodFree.objRoute.intRoads).any(objNet.is_shut))
			fltGone[0] += nodMain.nodBike.fltSpeed * FLT_TICK)
		_expect(_intCrashes == 0 and fltGone[0] > fltSeconds * 5.0, "by itself from %s: %.1f km on %d roads, %d crashes" % [nodMain.route_names()[intStart], fltGone[0] / 1000.0, dicNames.size(), _intCrashes])
		_expect(intOnShut[0] == 0, "and never up a road that is shut")


# ---------------------------------------------------------------- helpers

func _loaded() -> Main:
	while current_scene == null or (current_scene as Main).nodLoading.is_covering() or (current_scene as Main)._ctlMenu == null:
		await process_frame
	return current_scene as Main


## The road that comes after the one the bike is on, or -1.
func _next_road(nodMain: Main) -> int:
	var intItem: int = nodMain.nodFree._item() + 1
	return nodMain.nodBike.objRoute.intRoads[intItem] if intItem < nodMain.nodBike.objRoute.intRoads.size() else -1


func _by_hand(nodMain: Main) -> void:
	nodMain.nodTerrain.set_process(false)
	nodMain.nodBike.set_process(false)
	_intCrashes = 0
	if not nodMain.nodBike.crashed.is_connected(_on_crashed):
		nodMain.nodBike.crashed.connect(_on_crashed)


func _on_crashed(strWhy: String) -> void:
	_intCrashes += 1
	print("[free_check]     crash: %s" % strWhy)


func _start_on(nodMain: Main, vc2At: Vector2, vc2Way: Vector2) -> void:
	nodMain.nodFree.start_near(nodMain.get_net(), vc2At, vc2Way)
	nodMain.nodBike.start(nodMain.nodFree.objRoute, nodMain.nodFree.fltStart)
	nodMain.nodBike.set_process(false)
	_intCrashes = 0


## The bike, standing still, somewhere else. fltTurn 0 faces north.
func _put(nodMain: Main, vc3World: Vector3, fltTurn: float) -> void:
	var vc2Origin: Vector2 = nodMain.nodTerrain.get_origin()
	nodMain.nodBike.place(Transform3D(Basis(Vector3.UP, fltTurn), vc3World - Vector3(vc2Origin.x, 0.0, vc2Origin.y)))


func _go(nodMain: Main, fltSeconds: float, cbEach: Callable = Callable()) -> void:
	for intStep: int in roundi(fltSeconds / FLT_TICK):
		nodMain.nodBike._read_controls(FLT_TICK)
		nodMain.nodBike.step(FLT_TICK)
		if cbEach.is_valid():
			cbEach.call()
		if intStep % 6 == 0: # (The way ahead is made on a worker thread.)
			await process_frame
