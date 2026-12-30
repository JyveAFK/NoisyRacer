extends SceneTree
## Takes a picture from each viewpoint. Needs a display. Waits for the ground to finish building.
## godot --path . -s tools/screenshot.gd -- --out=FOLDER [--views=1,3 --look=x,z,up,turn,down --ride=route,metres --place=FILE --seed=N
##     --season=winter --weather=0.8 --time=1 --speed=90 --tide=-2.5 --back]
## --look adds a view of your own: world x and z, metres above the ground, and which way to face and
## how far down, in degrees. --ride is the ride-along view that far round a route (0 is the test
## lap), or with --back round it backwards. Both repeatable. --place loads the map file of a real place instead of the island,
## --seed the land of another seed (1000001 is a round lake, 2000001 a long one: see LandStyle). --season, --weather (0 fair
## to 1 the worst) and --time (GameSettings.ARR_TIME_NAMES, from 0) change how it is outside; --speed (m/s) shows the
## rain as it looks at that speed on the rides. --free=x,z,way,map puts the bike on the road nearest there on a free ride,
## setting off that way (degrees, 0 is north), with every street if the place has them; map 1 also shows the read-outs
## and the full map, 2 the zoomed one. --tide is how high the sea is at a place with beaches (PlaceSettings.VC2_TIDE). --free is
## repeatable; --views and --look then show that land.

var _strOut: String = "user://shots"
var _fltSpeed: float = 0.0


func _init() -> void:
	_run()


func _run() -> void:
	var intViews: PackedInt32Array = PackedInt32Array([1, 2, 3, 4, 5, 6, 7, 8, 9])
	var arrLooks: Array[PackedFloat64Array] = []
	var arrRides: Array[PackedFloat64Array] = []
	var arrFree: Array[PackedFloat64Array] = []
	var strPlace: String = ""
	var intSeed: int = 0
	var enmSeason: Seasons.Season = Seasons.Season.SUMMER
	var fltWeather: float = 0.0
	var fltTide: float = 0.0
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--out="):
			_strOut = strArg.trim_prefix("--out=")
		elif strArg.begins_with("--views="):
			intViews.clear()
			for strView: String in strArg.trim_prefix("--views=").split(",", false):
				intViews.append(int(strView))
		elif strArg.begins_with("--look="):
			arrLooks.append(strArg.trim_prefix("--look=").split_floats(","))
		elif strArg.begins_with("--ride="):
			arrRides.append(strArg.trim_prefix("--ride=").split_floats(","))
		elif strArg.begins_with("--place="):
			strPlace = strArg.trim_prefix("--place=")
		elif strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		elif strArg.begins_with("--free="):
			arrFree.append(strArg.trim_prefix("--free=").split_floats(","))
		elif strArg.begins_with("--season="):
			enmSeason = Seasons.ARR_NAMES.find(strArg.trim_prefix("--season=").capitalize()) as Seasons.Season
		elif strArg.begins_with("--weather="):
			fltWeather = float(strArg.trim_prefix("--weather="))
		elif strArg.begins_with("--time="):
			GameSettings.intTime = int(strArg.trim_prefix("--time="))
		elif strArg.begins_with("--speed="):
			_fltSpeed = float(strArg.trim_prefix("--speed="))
		elif strArg.begins_with("--tide="):
			fltTide = float(strArg.trim_prefix("--tide="))
	DirAccess.make_dir_recursive_absolute(_strOut)
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	nodMain.strPlacePath = strPlace
	if intSeed > 0:
		nodMain.nodTerrain.settings = IslandBuilder.for_seed(nodMain.nodTerrain.settings.duplicate() as IslandSettings, intSeed)
	nodMain.bolFree = not arrFree.is_empty()
	nodMain.enmSeason = enmSeason
	nodMain.bolBack = OS.get_cmdline_user_args().has("--back")
	root.add_child(nodMain)
	nodMain.nodTerrain.target_fps = 0
	(nodMain.get_node("HUD") as CanvasLayer).visible = false
	while nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	(nodMain.get_node("Loading") as LoadingScreen).visible = false
	nodMain.use_tide(fltTide)
	if fltWeather > 0.0 or enmSeason == Seasons.Season.WINTER:
		nodMain.nodWeather.intMode = Weather.Mode.CHANGING
		nodMain.nodWeather.fltHold = fltWeather
		nodMain.nodWeather.settle()
	nodMain.use_time()
	for intView: int in intViews:
		nodMain.nodCamera.go_to_view(intView - 1)
		await _shoot(nodMain, "view_%d" % intView)
	for intLook: int in arrLooks.size():
		var fltLook: PackedFloat64Array = arrLooks[intLook]
		var vc2Origin: Vector2 = nodMain.nodTerrain.get_origin()
		nodMain.nodCamera.global_position = Vector3(fltLook[0] - vc2Origin.x, nodMain.nodTerrain.settings.height(fltLook[0], fltLook[1]) + fltLook[2], fltLook[1] - vc2Origin.y)
		nodMain.nodCamera.rotation_degrees = Vector3(-fltLook[4], fltLook[3], 0.0)
		await _shoot(nodMain, "look_%d" % (intLook + 1))
	for intRide: int in arrRides.size():
		nodMain.choose_route(int(arrRides[intRide][0]))
		nodMain.ride(true)
		nodMain.nodRide.start(nodMain.chosen_route(), arrRides[intRide][1])
		nodMain.nodRide.set_process(false)
		await _shoot(nodMain, "ride_%d" % (intRide + 1))
	for intFree: int in arrFree.size():
		(nodMain.get_node("HUD") as CanvasLayer).visible = arrFree[intFree].size() > 3 and arrFree[intFree][3] >= 1.0
		nodMain.nodMap.show_view(RouteMap.View.ZOOMED if arrFree[intFree].size() > 3 and arrFree[intFree][3] >= 2.0 else RouteMap.View.FULL)
		nodMain.nodFree.start_near(nodMain.get_net(), Vector2(arrFree[intFree][0], arrFree[intFree][1]), Vector2.from_angle(deg_to_rad(arrFree[intFree][2] - 90.0)))
		nodMain.nodBike.start(nodMain.nodFree.objRoute, nodMain.nodFree.fltStart)
		nodMain.nodBike.set_process(false)
		nodMain.nodBike.step(0.001)
		await _shoot(nodMain, "free_%d" % (intFree + 1))
	quit()


func _shoot(nodMain: Main, strName: String) -> void:
	for intFrame: int in 3:
		await process_frame
	root.disable_3d = true # Nothing to draw until it is built: much quicker without a graphics card.
	while nodMain.nodTerrain.is_loading() or nodMain.nodTowns.is_building() or nodMain.nodSides.is_building() or nodMain.nodRoads.is_building():
		await process_frame
	root.disable_3d = false
	for intFrame: int in 4:
		await process_frame
	if nodMain.nodRide.objRoute != null:
		nodMain.nodRide.step(0.0)
		if _fltSpeed > 0.0:
			nodMain.nodWeather.vc3Moving = -nodMain.nodRide.global_basis.z * _fltSpeed
			nodMain.nodWeather.set_process(false)
			nodMain.nodWeather.show_falling(nodMain.nodRide.global_position, 0.0)
			await process_frame
	await RenderingServer.frame_post_draw
	var strPath: String = _strOut.path_join(strName + ".png")
	print("[screenshot] %s %s" % [strPath, error_string(root.get_texture().get_image().save_png(strPath))])
