extends SceneTree
## Checks riding live with friends: notes there and back, nonsense, how smooth and how late a friend is on made-up networks, and
## going where a friend is, and racing one: the grid, the start, who is where and the list at the end; and a friend
## going to another map than the player's, with the friend's map fetched if need be.
## godot --headless --path . -s tools/live_check.gd [-- --server=http://localhost:5090 --files=FOLDER --out=FOLDER --part=net]
## --files is that server's folder for maps (files/noisyracer/maps), where this puts a small one for a moment. With --server it also opens a ride on a running NoisyServer (JyveAFK/NoisyServer), with a friend who rides ahead, and leaves
## nothing on it. --part=net does only the made-up networks. --out saves pictures (needs a display). It leaves the player's own
## files alone.

const STR_FOLDER: String = "user://live_check"
const FLT_FRAME: float = 1.0 / 60.0

var _intBad: int = 0
var _strOut: String = ""
var _strFiles: String = ""
var _fltClock: float = 1000.0


func _init() -> void:
	_run()


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[live_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _run() -> void:
	var strServer: String = ""
	var bolNet: bool = false
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--server="):
			strServer = strArg.trim_prefix("--server=")
		elif strArg.begins_with("--files="):
			_strFiles = strArg.trim_prefix("--files=")
		elif strArg.begins_with("--out="):
			_strOut = strArg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_strOut)
		elif strArg == "--part=net":
			bolNet = true
	GhostShare.strFolder = STR_FOLDER
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.get_net().arrRoutes.is_empty() or nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	nodMain.choose_route(0)
	_check_net(nodMain)
	if not bolNet:
		_check_notes(nodMain)
		_check_about(nodMain)
		_check_places(nodMain)
		if strServer.is_empty():
			print("[live_check] no --server given: the rest needs one")
		else:
			await _check_server(nodMain, strServer)
	if DirAccess.dir_exists_absolute(STR_FOLDER):
		for strFile: String in DirAccess.get_files_at(STR_FOLDER):
			DirAccess.remove_absolute(STR_FOLDER.path_join(strFile))
		DirAccess.remove_absolute(STR_FOLDER)
	print("[live_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _rider(nodMain: Main) -> LiveRider:
	var nodRider: LiveRider = LiveRider.new()
	nodRider.nodTerrain = nodMain.nodTerrain
	nodRider.nodBike = nodMain.nodBike
	nodRider.strWho = "Sam"
	nodRider.bolHere = true
	root.add_child(nodRider)
	nodRider.set_process(false)
	return nodRider


# ---------------------------------------------------------------- made-up networks

## Where a rider is at this moment (s): round a circle of 300 m at 60 m/s, over hills.
static func _true_place(fltAt: float) -> Vector3:
	return Vector3(cos(fltAt * 0.2) * 300.0, 100.0 + sin(fltAt * 0.7) * 5.0, sin(fltAt * 0.2) * 300.0)


func _check_net(nodMain: Main) -> void:
	LiveRider.cbClock = func() -> float: return _fltClock
	# Name, quickest and slowest way to the server and back (s), share of messages lost for a second, latest it may be (s), and how
	# far from where they rode (m), and how much faster or slower than they did. First where the server is asked again and again.
	for arrNet: Array in [["at home", 0.002, 0.01, 0.0, 1.0, 0.5, 0.2], ["over the internet", 0.04, 0.12, 0.0, 1.25, 0.5, 0.2], ["on a bad phone line", 0.08, 0.4, 0.05, 3.2, 4.0, 1.1]]:
		_try_net(nodMain, arrNet, false)
	for arrNet: Array in [["WebSocket at home", 0.002, 0.01, 0.0, 0.4, 0.5, 0.2], ["WebSocket over the internet", 0.04, 0.12, 0.0, 0.5, 0.5, 0.2], ["WebSocket on a bad phone line", 0.08, 0.4, 0.05, 2.0, 4.0, 1.1]]:
		_try_net(nodMain, arrNet, true)
	LiveRider.cbClock = Callable()


## Two games: one notes and sends as LiveRide does, the other asks at its own moments and shows. With bolPushed every note goes at once, and
## the server passes it on at once: nothing overtakes, and what gets lost holds up the rest for a while.
func _try_net(nodMain: Main, arrNet: Array, bolPushed: bool) -> void:
	var rngNet: RandomNumberGenerator = RandomNumberGenerator.new()
	rngNet.seed = 7
	var nodRider: LiveRider = _rider(nodMain)
	var bytWaiting: PackedByteArray = PackedByteArray()    # noted, and not known to be at the server
	var arrServer: Array[PackedByteArray] = []             # at the server and not fetched
	var arrFlying: Array[Dictionary] = []                  # {"at": when it arrives, "do": Callable}
	var fltNote: float = 0.0
	var fltCame: float = 0.0                               # when the last one that was pushed gets there
	var dicNext: Dictionary[String, float] = {}
	if not bolPushed:
		dicNext = {"send": 0.0, "ask": 0.15}
	var vc3Was: Vector3 = Vector3.INF
	var fltWorst: float = 0.0
	var fltMostLate: float = 0.0
	var fltOff: float = 0.0
	var intHidden: int = 0
	var fltStart: float = _fltClock
	while _fltClock < fltStart + 60.0:
		_fltClock += FLT_FRAME
		fltNote += FLT_FRAME
		if fltNote >= LiveRide.FLT_EVERY:
			fltNote -= LiveRide.FLT_EVERY
			var bytNote: PackedByteArray = LiveRider.pack(roundi(_fltClock * 1000.0) - 500000, _true_place(_fltClock), 0.0, 0.0, 0) # Another clock.
			if bolPushed:
				fltCame = maxf(fltCame, _fltClock + rngNet.randf_range(arrNet[1], arrNet[2]) + (1.0 if rngNet.randf() < float(arrNet[3]) * 0.3 else 0.0))
				arrFlying.append({"at": fltCame, "do": func() -> void: nodRider.hear([bytNote])})
			else:
				bytWaiting.append_array(bytNote)
		for strWhat: String in dicNext:
			if _fltClock < dicNext[strWhat]:
				continue
			var fltThere: float = rngNet.randf_range(arrNet[1], arrNet[2]) * 0.5
			var fltBack: float = rngNet.randf_range(arrNet[1], arrNet[2]) * 0.5
			if rngNet.randf() < float(arrNet[3]): # Lost: it is noticed after a while, and sent again.
				dicNext[strWhat] = _fltClock + 1.0
				continue
			dicNext[strWhat] = _fltClock + maxf(LiveRide.FLT_RIDING, fltThere + fltBack + FLT_FRAME)
			if strWhat == "send":
				var bytNow: PackedByteArray = bytWaiting.duplicate()
				bytWaiting = PackedByteArray()
				arrFlying.append({"at": _fltClock + fltThere, "do": func() -> void: arrServer.append(bytNow)})
			else:
				arrFlying.append({"at": _fltClock + fltThere, "do": func() -> void:
					var arrNews: Array[PackedByteArray] = arrServer.duplicate()
					arrServer.clear()
					arrFlying.append({"at": _fltClock + fltBack, "do": func() -> void: nodRider.hear(arrNews)})})
		for dicOne: Dictionary in arrFlying.duplicate():
			if _fltClock >= float(dicOne.at):
				arrFlying.erase(dicOne)
				(dicOne.do as Callable).call()
		nodRider._process(FLT_FRAME)
		if _fltClock < fltStart + 10.0: # (It is still finding out how late it has to be.)
			continue
		if not nodRider.visible:
			intHidden += 1
			continue
		var vc3Now: Vector3 = nodRider.place()
		var fltLate: float = _fltClock - (nodRider.moment() + 500.0)
		fltMostLate = maxf(fltMostLate, fltLate)
		fltOff = maxf(fltOff, vc3Now.distance_to(_true_place(_fltClock - fltLate)))
		if vc3Was != Vector3.INF:
			fltWorst = maxf(fltWorst, absf(vc3Now.distance_to(vc3Was) / FLT_FRAME - 60.0) / 60.0)
		vc3Was = vc3Now
	_expect(intHidden == 0 and fltMostLate < float(arrNet[4]), "%s: always there, at most %.2f s late" % [arrNet[0], fltMostLate])
	_expect(fltOff < float(arrNet[5]) and fltWorst < float(arrNet[6]), "%s: at most %.2f m from where they rode, and never more than %.0f%% faster or slower" % [arrNet[0], fltOff, fltWorst * 100.0])
	nodRider.free()


# ---------------------------------------------------------------- notes

func _check_notes(nodMain: Main) -> void:
	LiveRider.cbClock = func() -> float: return _fltClock
	var nodRider: LiveRider = _rider(nodMain)
	var bytNote: PackedByteArray = LiveRider.pack(5000, Vector3(1234.5, 67.25, -4321.0), 3.0, -0.8, LiveRider.INT_CRASHED)
	nodRider.hear([bytNote])
	_expect(bytNote.size() == LiveRider.INT_NOTE and nodRider._vc3Places[0] == Vector3(1234.5, 67.25, -4321.0) and absf(nodRider._fltHeadings[0] - 3.0) < 0.001 and absf(nodRider._fltLeans[0] + 0.8) < 0.001 and nodRider._intHow[0] == LiveRider.INT_CRASHED, "a note comes back as it was, in %d bytes" % bytNote.size())
	nodRider.hear([bytNote, PackedByteArray([1, 2, 3]), PackedByteArray(), LiveRider.pack(5100, Vector3(NAN, 0.0, 0.0), 0.0, 0.0, 0), LiveRider.pack(5100, Vector3(0.0, 1.0e9, 0.0), 0.0, 0.0, 0)])
	_expect(nodRider._fltTimes.size() == 1, "twice the same, or nonsense, is left out")
	# Standing still, then put back on the road far away, then silence.
	nodRider.forget()
	var vc3There: Vector3 = Vector3(500.0, 20.0, 0.0)
	var bytAll: PackedByteArray = PackedByteArray()
	for intNote: int in 20:
		bytAll.append_array(LiveRider.pack(20000 + intNote * 100, Vector3(0.0, 20.0, 0.0) if intNote < 10 else vc3There, 0.0, 0.0, 0))
	nodRider.hear([bytAll])
	nodRider._fltBehind = _fltClock - 20.05
	var bolBetween: bool = false
	for intFrame: int in 100:
		_fltClock += FLT_FRAME
		nodRider._process(FLT_FRAME)
		var fltX: float = nodRider.place().x
		bolBetween = bolBetween or (fltX > 0.5 and fltX < 499.5)
	_expect(not bolBetween and nodRider.place().distance_to(vc3There) < 0.1, "put back on the road somewhere else, it does not fly there")
	_fltClock += 2.0
	nodRider._process(FLT_FRAME)
	var bolStays: bool = nodRider.visible
	_fltClock += LiveRider.FLT_GONE
	nodRider._process(FLT_FRAME)
	_expect(bolStays and not nodRider.visible, "without notes it stands a while and is gone then")
	_fltClock += 100.0
	bytAll = PackedByteArray()
	for intNote: int in 10:
		bytAll.append_array(LiveRider.pack(130000 + intNote * 100, vc3There, 0.0, 0.0, LiveRider.INT_PAUSED))
	nodRider.hear([bytAll])
	nodRider._process(FLT_FRAME)
	_expect(nodRider.visible and nodRider.late() < 1.0 and nodRider._lblName.text == "Sam (paused)", "back from a menu it is there at once")
	nodRider.hear([LiveRider.pack(100, vc3There, 0.0, 0.0, 0), LiveRider.pack(200, vc3There, 0.0, 0.0, 0)])
	_expect(nodRider._fltTimes.size() == 2, "and after they started the game again")
	var bolOwn: bool = true
	for enmClass: MotorbikeController.Class in MotorbikeController.Class.values():
		nodRider.enmClass = enmClass
		for intHow: int in [0, LiveRider.INT_CRASHED]:
			nodRider._put(vc3There, 0.0, 0.3, Vector3(0.0, 0.0, -30.0), intHow, FLT_FRAME)
		bolOwn = bolOwn and (nodRider._nodModel is SidecarModel) == (enmClass == MotorbikeController.Class.SIDECAR) and (nodRider._nodModel is KartModel) == (enmClass in [MotorbikeController.Class.KART, MotorbikeController.Class.GRAND_PRIX, MotorbikeController.Class.STOCK_CAR]) and (nodRider._nodModel is GrandPrixModel) == (enmClass == MotorbikeController.Class.GRAND_PRIX) and (nodRider._nodModel is StockCarModel) == (enmClass == MotorbikeController.Class.STOCK_CAR) and (nodRider._nodModel is TrolleyModel) == (enmClass == MotorbikeController.Class.TROLLEY)
	_expect(bolOwn, "every class can be shown, riding and crashed")
	nodRider.free()
	LiveRider.cbClock = Callable()


func _check_about(nodMain: Main) -> void:
	var nodLive: LiveRide = nodMain.nodLive
	var dicAbout: Dictionary = LiveRide.read_about(nodLive.about_me())
	_expect(not dicAbout.is_empty() and nodLive.is_here(dicAbout) and nodLive.is_with(dicAbout), "what one says about oneself can be read, and is here: %s, %s" % [dicAbout.get("title"), dicAbout.get("route")])
	var intGood: int = 0
	for strBad: String in ["", "[]", "{}", nodLive.about_me().replace("\"season\":1", "\"season\":9"), nodLive.about_me().replace("\"bike\":0", "\"bike\":\"x\""), nodLive.about_me().replace("\"seed\":1,", "\"seed\":-1,")]:
		intGood += 1 if not LiveRide.read_about(strBad).is_empty() else 0
	_expect(intGood == 0, "nonsense can't")
	var arrTides: Array[float] = []
	for strTide: String in ["-1.5", "99.0", "\"high\""]:
		arrTides.append(float(LiveRide.read_about(nodLive.about_me().trim_suffix("}") + ",\"tide\":%s}" % strTide).get("tide", 0.0)))
	_expect(is_nan(dicAbout.tide) and arrTides[0] == -1.5 and is_nan(arrTides[1]) and is_nan(arrTides[2]), "a tide is read if there is a good one: %s" % [arrTides])
	nodMain.bolBack = true
	nodMain.choose_route(nodMain.intRoute)
	var dicBack: Dictionary = LiveRide.read_about(nodLive.about_me())
	_expect(bool(dicBack.back) and not bool(dicAbout.back) and dicBack.route == dicAbout.route and nodLive.is_with(dicBack) and not nodLive.is_with(dicAbout), "who rides the route backwards is not with those who don't")
	nodMain.bolBack = false
	nodMain.choose_route(nodMain.intRoute)
	_expect(not LiveRide.read_about(nodLive.about_me().replace("\"back\"", "\"other\"")).is_empty() and not nodLive.is_with(dicBack), "a friend whose game says nothing of it rides forwards")
	dicAbout.back = true
	dicAbout.route = nodMain.get_net().arrRoutes[2].strName
	_expect(nodLive.is_here(dicAbout) and not nodLive.is_with(dicAbout), "another route is the same land, but not the same ride")
	dicAbout.land = "7 roads %d" % RoadNet.INT_VERSION
	_expect(not nodLive.is_here(dicAbout), "another island is not here")
	# (take() saves the settings: put back after.)
	var strWas: String = FileAccess.get_file_as_string(GameSettings.path()) if FileAccess.file_exists(GameSettings.path()) else ""
	var fltTideWas: float = GameSettings.fltTide
	var arrPaint: Array[Color] = [Color.html("112233"), Color.html("ff8800"), Color.html("ffffff"), Color.html("445566")]
	nodLive.nodMain.nodBike.arrPaint = arrPaint
	var arrSeen: Array[Color] = LiveRide.read_about(nodLive.about_me()).paint
	nodLive.nodMain.nodBike.arrPaint = []
	var intPainted: int = 0
	for strPaint: String in ["[]", "7", "[\"112233\",\"ff8800\",\"ffffff\"]", "[\"112233\",\"ff8800\",\"ffffff\",\"red\"]", "[1,2,3,4]"]:
		var dicSaid: Dictionary = LiveRide.read_about(nodLive.about_me().trim_suffix("}") + ",\"paint\":%s}" % strPaint)
		intPainted += 1 if dicSaid.is_empty() or not (dicSaid.paint as Array).is_empty() else 0
	_expect(arrSeen == arrPaint and (dicAbout.paint as Array).is_empty() and intPainted == 0, "a bike's own colours go along, and silly ones are left out")
	dicAbout.merge({"tide": -1.5, "seed": 7, "free": false, "event": RaceEvent.Kind.RACE, "season": 3, "weather": 2, "time": 4}, true)
	dicAbout["race"] = {}
	var strWrong: String = LiveRide.take(dicAbout)
	_expect(strWrong.is_empty() and GameSettings.intSeed == 7 and GameSettings.intRoute == 2 and GameSettings.intEvent == RaceEvent.Kind.PRACTICE and GameSettings.bolBack and int(GameSettings.season()) == 3 and GameSettings.intWeather == 2 and GameSettings.intTime == 4, "going there takes the island, route, way round, season, weather and light, and no rivals")
	_expect(GameSettings.fltTide == -1.5, "and how high the sea is")
	dicAbout.merge({"race": {"at": 1}, "laps": 5, "stops": true}, true)
	_expect(LiveRide.take(dicAbout).is_empty() and GameSettings.intEvent == RaceEvent.Kind.RACE and GameSettings.intLaps == 5 and GameSettings.bolStops, "but to the grid of a race with friends it takes the race, its laps and its stops")
	GameSettings.intEvent = RaceEvent.Kind.PRACTICE
	GameSettings.intLaps = 3
	GameSettings.bolStops = false
	GameSettings.fltTide = fltTideWas
	GameSettings.bolBack = false
	dicAbout.land = "7 roads 0"
	_expect(LiveRide.take(dicAbout).contains("same version"), "not with another version's roads")
	dicAbout.merge({"land": "place_nowhere_at_all", "place": "nowhere-at-all.nrmap", "title": "Nowhere"}, true)
	_expect(LiveRide.take(dicAbout).contains("map file of Nowhere") and GameSettings.strPlace.is_empty(), "nor without the map file")
	if strWas.is_empty():
		DirAccess.remove_absolute(GameSettings.path())
	else:
		var objFile: FileAccess = FileAccess.open(GameSettings.path(), FileAccess.WRITE)
		objFile.store_string(strWas)
		objFile.close()
	GameSettings.intSeed = nodMain.nodTerrain.settings.seed


# ---------------------------------------------------------------- with a server

func _check_server(nodMain: Main, strServer: String) -> void:
	var nodLive: LiveRide = nodMain.nodLive
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[0]
	nodMain.nodShare.setup()
	nodMain.nodShare.nodServer.strUrl = NoisyServer.clean_url(strServer)
	nodMain.nodShare.nodServer.strName = "Ann"
	nodLive.setup()
	var arrTold: Array[String] = []
	nodLive.told.connect(func(strWhat: String) -> void: arrTold.append(strWhat))
	# The friend: only the talking, and a bike that is made up.
	var nodTheirs: NoisyServer = NoisyServer.new()
	nodTheirs.strGame = GhostShare.STR_GAME
	nodTheirs.strUrl = nodMain.nodShare.nodServer.strUrl
	nodTheirs.strKey = NoisyServer.new_key()
	nodTheirs.strCode = NoisyServer.new_code()
	nodTheirs.strName = "Sam"
	root.add_child(nodTheirs)
	var nodFriend: LiveRoom = LiveRoom.new()
	nodFriend.nodServer = nodTheirs
	root.add_child(nodFriend)
	var intHeard: Array[int] = [0]
	nodFriend.heard.connect(func(_intNumber: int, arrData: Array[PackedByteArray]) -> void:
		for bytData: PackedByteArray in arrData:
			intHeard[0] += floori(float(bytData.size()) / LiveRider.INT_NOTE))
	var bytNotes: Array[PackedByteArray] = [PackedByteArray()]
	nodFriend.cbSay = func() -> PackedByteArray:
		var bytNow: PackedByteArray = bytNotes[0]
		bytNotes[0] = PackedByteArray()
		return bytNow
	nodFriend.strInfo = nodLive.about_me().replace("\"riding\":false", "\"riding\":true").replace("\"bike\":0", "\"bike\":3")

	await nodMain.nodShare.nodServer.register()
	nodFriend.enter("ZZZZZ")
	await _until(func() -> bool: return nodFriend.enmState == LiveRoom.State.OUT)
	_expect(nodFriend.strTrouble.contains("share code"), "a code nobody has: %s" % nodFriend.strTrouble)
	var strWrong: String = await nodLive.open()
	await _until(func() -> bool: return nodLive.nodRoom.enmState == LiveRoom.State.IN)
	_expect(strWrong.is_empty() and nodLive.nodRoom.enmState == LiveRoom.State.IN and LiveRide.bolOwn, "a ride is open, with the code %s %s" % [LiveRide.strRide, strWrong])
	nodFriend.enter(LiveRide.strRide)
	await _until(func() -> bool: return nodLive.dicRiders.size() == 1 and nodFriend.enmState == LiveRoom.State.IN)
	_expect(nodFriend.strHostName == "Ann" and nodLive.dicRiders.size() == 1 and arrTold == ["Sam is here"], "a friend joins: %s" % [arrTold])
	if not nodFriend._bolPolling: # As often as the game itself sends.
		nodFriend.fltEvery = LiveRide.FLT_QUICK
	var nodSam: LiveRider = nodLive.dicRiders.values()[0]
	_expect(nodSam.bolHere and nodSam.enmClass == MotorbikeController.Class.SPORTBIKE and not nodSam.visible, "on the same island, on a sportbike, and not to be seen yet")
	# Both ride: the player by itself, the friend 15 m ahead of them.
	nodMain.bolPlaying = true
	nodMain.nodHud.visible = true
	nodMain.nodLoading._bolHiding = true
	(nodMain.get_node("Loading") as CanvasLayer).visible = false
	nodMain.ride_bike(true)
	root.disable_3d = true # Only drawn for the pictures: without a graphics card that takes seconds.
	var nodBike: RoadBike = nodMain.nodBike
	nodBike.fltHelp = 1.0
	var intSeen: int = 0
	var intFrames: int = 0
	var fltFar: float = 0.0
	var intUntil: int = Time.get_ticks_msec() + 12000
	var intNext: int = 0
	while Time.get_ticks_msec() < intUntil:
		await process_frame
		if Time.get_ticks_msec() >= intNext:
			intNext = Time.get_ticks_msec() + 100
			var vc3At: Vector3 = objRoute.beside(nodBike.fltAlong + 15.0, 0.0)
			var vc3Way: Vector3 = objRoute.at(nodBike.fltAlong + 17.0) - objRoute.at(nodBike.fltAlong + 15.0)
			bytNotes[0].append_array(LiveRider.pack(Time.get_ticks_msec(), vc3At, atan2(-vc3Way.x, -vc3Way.z), nodBike.model_lean(), 0))
		intFrames += 1
		if nodSam.visible:
			intSeen += 1
			fltFar = nodSam.place().distance_to(nodMain.nodTerrain.to_world(nodBike.global_position))
	print("[live_check]   %.1f m away, %.2f s late, %d of %d frames, %d notes heard back" % [fltFar, nodSam.late(), intSeen, intFrames, intHeard[0]])
	_expect(intSeen > intFrames * 0.6 and fltFar < 80.0, "the friend can be seen riding")
	_expect(intHeard[0] > 60, "and hears where the player is")
	print("[live_check]   %s, a message there and back in %.0f ms" % ["asking again and again" if nodLive.nodRoom._bolPolling else "over a WebSocket", nodLive.round_trip() * 1000.0])
	_expect(nodLive.round_trip() > 0.0 and (nodLive.nodRoom._bolPolling or nodSam.late() < 0.4), "how long a message takes is known, and over a WebSocket the friend is less late (%.2f s)" % nodSam.late())
	var ctlDot: Control = nodMain.nodMap._dicFriends.values()[0]
	_expect(ctlDot.visible and (nodMain.nodHud.get_node("LiveHud") as LiveHud).get_child_count() == 2, "there is a dot on the map and a line in the corner: %s" % (nodMain.nodHud.get_node("LiveHud").get_child(0) as Label).text)
	if not _strOut.is_empty(): # Standing still, with the friend beside the road ahead, so that it doesn't matter how long it takes.
		nodBike.set_process(false)
		nodSam.set_process(false)
		while nodMain.nodTerrain.is_loading() or nodMain.nodTowns.is_building():
			await process_frame
		var vc3Ahead: Vector3 = objRoute.beside(nodBike.fltAlong + 9.0, 1.2)
		var vc3Then: Vector3 = objRoute.at(nodBike.fltAlong + 11.0) - objRoute.at(nodBike.fltAlong + 9.0)
		nodSam._put(vc3Ahead, atan2(-vc3Then.x, -vc3Then.z), 0.35, vc3Then.normalized() * 30.0, 0, 0.5)
		root.disable_3d = false
		await _picture("live_ride")
		root.disable_3d = true
		nodSam.set_process(true)
		nodBike.set_process(true)
	await _check_behind(nodMain, nodSam, nodFriend, bytNotes)
	# The network goes, and comes back.
	var strUrl: String = nodLive.nodRoom.nodServer.strUrl
	nodLive.nodRoom.nodServer.strUrl = "http://127.0.0.1:9"
	if nodLive.nodRoom._objSocket != null:
		nodLive.nodRoom._objSocket.close(-1)
	await _until(func() -> bool: return nodLive.nodRoom.enmState == LiveRoom.State.WAITING)
	var strTrouble: String = nodLive.nodRoom.strTrouble
	nodLive.nodRoom.nodServer.strUrl = strUrl
	await _until(func() -> bool: return nodLive.nodRoom.enmState == LiveRoom.State.IN)
	_expect(strTrouble.contains("server") and nodLive.nodRoom.enmState == LiveRoom.State.IN and nodLive.dicRiders.size() == 1, "after trouble it comes back by itself (%s)" % strTrouble)
	await _check_race(nodMain, nodFriend, bytNotes)
	await _check_card(nodMain, nodFriend)
	nodFriend.leave()
	await _until(func() -> bool: return nodLive.dicRiders.is_empty())
	_expect(nodLive.dicRiders.is_empty() and arrTold[-1] == "Sam has left", "the friend leaves: %s" % arrTold[-1])
	nodLive.leave()
	_expect(not nodLive.is_on() and LiveRide.strRide.is_empty(), "and so does the player")
	await create_timer(1.0).timeout # (The server hears of it a moment later; a friend who comes before that keeps the ride open.)
	nodFriend.enter(nodMain.nodShare.nodServer.strCode)
	await _until(func() -> bool: return nodFriend.strTrouble.contains("right now"))
	_expect(nodFriend.enmState == LiveRoom.State.WAITING and nodFriend.strTrouble.contains("right now"), "nobody there any more: %s" % nodFriend.strTrouble)
	nodFriend.leave()
	await _check_follow(nodMain, nodFriend)
	for nodOne: NoisyServer in [nodTheirs, nodMain.nodShare.nodServer]:
		await nodOne._ask(HTTPClient.METHOD_DELETE, "players/me", null, true)


## A free ride that starts behind a friend who is out already.
func _check_behind(nodMain: Main, nodSam: LiveRider, nodFriend: LiveRoom, bytNotes: Array[PackedByteArray]) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var strWas: String = nodFriend.strInfo
	nodBike.stop()
	_expect(nodMain.nodLive.to_ride_with() == null and not nodMain.ride_behind_friend(), "nobody to start behind on a route")
	nodMain.bolFree = true
	nodMain.choose_route(0)
	_expect(nodMain.nodLive.to_ride_with() == null, "nor on a free ride while the friend rides a route")
	nodFriend.strInfo = strWas.replace("\"free\":false", "\"free\":true")
	# Along a road that has room, backwards, at 25 m/s.
	var objRoad: RoadLine = nodMain.get_net().arrRoads[0]
	for objOne: RoadLine in nodMain.get_net().arrRoads:
		if objOne.length() > objRoad.length():
			objRoad = objOne
	var fltAlong: Array[float] = [objRoad.length() * 0.6]
	var intNoted: Array[int] = [Time.get_ticks_msec()]
	var cbNote: Callable = func() -> void:
		while Time.get_ticks_msec() - intNoted[0] >= 100:
			intNoted[0] += 100
			fltAlong[0] -= 2.5
			var vc3Way: Vector3 = objRoad.at(fltAlong[0] - 2.0) - objRoad.at(fltAlong[0])
			bytNotes[0].append_array(LiveRider.pack(intNoted[0], objRoad.at(fltAlong[0]), atan2(-vc3Way.x, -vc3Way.z), 0.0, 0))
	process_frame.connect(cbNote)
	await create_timer(5.0).timeout
	await _until(func() -> bool: return nodMain.nodLive.to_ride_with() == nodSam)
	var bolBehind: bool = nodMain.ride_behind_friend()
	var vc3Bike: Vector3 = nodMain.nodTerrain.to_world(nodBike.global_position)
	var vc3To: Vector3 = nodSam.place() - vc3Bike
	print("[live_check]   %.1f m behind, at %.1f m/s, the friend at %.1f m/s" % [vc3To.length(), nodBike.fltSpeed, nodSam.vc3Going.length()])
	_expect(bolBehind and absf(vc3To.length() - nodMain.nodLive.gap()) < 4.0 and vc3To.normalized().dot(nodBike.forward()) > 0.9, "on a free ride the player starts just behind the friend, facing them")
	_expect(nodBike.fltSpeed > 5.0 and nodBike.fltSpeed < 26.0, "and rolling as they do")
	await create_timer(4.0).timeout
	var fltFar: float = nodSam.place().distance_to(nodMain.nodTerrain.to_world(nodBike.global_position))
	_expect(nodSam.visible and fltFar < 150.0, "4 s later they are still together (%.0f m)" % fltFar)
	process_frame.disconnect(cbNote)
	nodFriend.strInfo = strWas
	nodMain.bolFree = false
	nodBike.stop()
	nodMain.choose_route(0)
	nodMain.ride_bike(true)


## Racing friends without a server: what is said, the grid, and who is where.
func _check_places(nodMain: Main) -> void:
	var nodLive: LiveRide = nodMain.nodLive
	var nodRace: RaceEvent = nodMain.nodRace
	nodLive.nodRoom = LiveRoom.new()
	nodLive.nodRoom.intNumber = 1
	nodMain.ride_bike(true)
	nodMain.nodBike.set_process(false)
	nodRace.set_process(false)
	nodRace.prepare(RaceEvent.Kind.RACE, 2, 0.5, false, nodLive.new_race())
	var objLive: LiveRace = nodRace.objLive
	_expect(nodRace.is_live() and nodRace.is_race() and nodRace.arrRiders.size() == 1 and nodMain.nodBike.bolHeld, "a race with friends has no computer riders")
	var dicSaid: Dictionary = JSON.parse_string(JSON.stringify(objLive.say()))
	_expect(int(LiveRace.read(dicSaid).at) == LiveRace.At.GRID and int(LiveRace.read(dicSaid).sky) == objLive.intSky, "being on the grid can be read")
	var intWasLaps: int = nodRace.intLaps
	var bolWasStops: bool = GameSettings.bolStops
	nodRace.intLaps = 5
	GameSettings.bolStops = true
	var bolBikes: bool = objLive._agrees_on_stops({"bike": 0, "stops": true}) and not objLive._agrees_on_stops({"bike": 0, "stops": false})
	_expect(bolBikes and objLive._agrees_on_stops({"bike": MotorbikeController.Class.SKATER, "stops": false}), "bikes have to agree on the stops, a skater comes along without")
	nodRace.intLaps = intWasLaps
	GameSettings.bolStops = bolWasStops
	var dicHome: Dictionary = {"at": 3.0, "sky": 5.0, "id": 7.0, "go": 1000.0, "laps": [90.5, 91.25], "crashes": 1.0, "help": 0.3, "total": 181.75}
	_expect(LiveRace.read(dicHome).total == 181.75 and (LiveRace.read(dicHome).laps as PackedFloat64Array).size() == 2, "and a finish")
	var intGood: int = 0
	for dicBad: Dictionary in [{"at": 9.0}, {"id": 0.0}, {"total": -1.0}, {"total": "x"}, {"go": INF}, {"laps": [1.0, "x"]}, {"laps": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]}, {"laps": 4.0}, {"at": 2.0}]:
		intGood += 1 if not LiveRace.read(dicHome.merged(dicBad, true)).is_empty() else 0
	_expect(intGood == 0 and LiveRace.read(null).is_empty() and LiveRace.read([]).is_empty(), "nonsense can't")
	var intSame: int = 0
	var bolStraight: bool = true
	for intOf: int in range(2, 9):
		for intSpot: int in intOf:
			bolStraight = bolStraight and LiveRace.spot(intSpot, intOf).x >= 0.0 and LiveRace.spot(intSpot, intOf).x <= LiveRace.FLT_STRAIGHT
			for intOther: int in intSpot:
				intSame += 1 if LiveRace.spot(intSpot, intOf).is_equal_approx(LiveRace.spot(intOther, intOf)) else 0
	_expect(intSame == 0 and bolStraight, "everybody has a place of their own on the grid, up to eight")
	# Two laps by a friend who is seen a second late, and crosses the line and the end of the route's points on the way.
	objLive.intId = 7
	objLive._add(2)
	var objSam: LiveRace.Friend = objLive.arrFriends[0]
	objSam.bolIn = true
	var fltLap: float = nodRace.objRoute.length()
	var fltFast: float = fltLap / 90.0
	var fltWorst: float = 0.0
	for intTenth: int in range(0, 1800, 2):
		var fltTime: float = float(intTenth) * 0.1
		if fltTime >= 89.0 and objSam.fltLaps.is_empty(): # (The lap time comes before the friend is seen there.)
			objSam.fltLaps.append(90.0)
		if intTenth % 300 > 20: # Nothing to be seen now and then.
			objLive._place(objSam, nodRace.objRoute.at(fltTime * fltFast), fltTime)
			fltWorst = maxf(fltWorst, absf(objSam.fltFar - fltTime * fltFast))
	_expect(fltWorst < 5.0, "how far a friend is comes from where they are seen, over two laps (at most %.1f m wrong)" % fltWorst)
	_expect(absf(objLive.progress_at(objSam, 100.0) - 100.0 * fltFast) < 60.0, "and where they were before")
	# The player at 180 s is a little less far than the friend was then, but further than the friend is seen.
	var objYou: RaceEvent.Rider = nodRace.objPlayer
	objYou.fltPassed.clear()
	for intNote: int in floori(fltLap * 2.0 / RaceEvent.FLT_NOTE):
		objYou.fltPassed.append(float(intNote) * RaceEvent.FLT_NOTE / fltFast + 0.3)
	objYou.fltLaps.append(90.3)
	objYou.fltBefore = 90.3
	nodMain.nodBike.fltClock = 180.2 - 90.3
	nodMain.nodBike.fltRound = 179.9 * fltFast - fltLap
	_expect(objYou.progress() > objSam.progress() and nodRace.order()[0] == objSam and nodRace.place_of(objYou) == 2, "riders are compared at the same time since Go, not as they are seen")
	_expect(absf(nodRace.gap(objYou, objSam) - 0.3) < 0.15, "with the gap that goes with it: %.2f s" % nodRace.gap(objYou, objSam))
	objSam.fltTotal = 180.3
	objSam.fltOrder = 180.3
	objSam.fltLaps.append(90.3)
	_expect(nodRace.order()[0] == objSam and not objLive.is_over(), "a total that is still to come does not count yet")
	objYou.fltTotal = 180.21
	objYou.fltOrder = 180.21
	_expect(nodRace.order()[0] == objYou and objLive.is_over() and absf(nodRace.gap(objSam, objYou) - 0.09) < 0.001, "at the end the totals count")
	objLive._add(3)
	objLive.arrFriends[1].bolIn = true
	objLive.arrFriends[1].bolOut = true
	_expect(nodRace.order().size() == 2 and objLive.order(true).size() == 3 and objLive.order(true)[2] == objLive.arrFriends[1] and objLive.is_over(), "who left is last on the list, and not waited for")
	nodRace.stop()
	_expect(LiveRace.dicPlaces.size() == 2 and LiveRace.dicPlaces.get(1) == 1 and LiveRace.dicPlaces.get(2) == 2 and not nodRace.is_on(), "the places are kept for the next grid")
	LiveRace.dicPlaces.clear()
	nodRace.set_process(true)
	nodMain.nodBike.stop()
	nodLive.nodRoom.free()
	nodLive.nodRoom = null


## A race against the friend, from the grid to the results.
func _check_race(nodMain: Main, nodFriend: LiveRoom, bytNotes: Array[PackedByteArray]) -> void:
	var nodRace: RaceEvent = nodMain.nodRace
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[0]
	var intEvent: int = GameSettings.intEvent
	var intLaps: int = GameSettings.intLaps
	var strWas: String = nodFriend.strInfo
	var ctlGrid: GridCard = nodMain.nodHud.get_node("GridCard") as GridCard
	GameSettings.intEvent = RaceEvent.Kind.RACE
	GameSettings.intLaps = 1
	nodBike.stop()
	nodMain.ride_bike(true)
	nodRace.prepare(RaceEvent.Kind.RACE, 1, 0.5, false, nodMain.nodLive.new_race())
	nodRace.go()
	await create_timer(1.0).timeout
	_expect(nodRace.enmState == RaceEvent.State.WAITING and ctlGrid.visible and ctlGrid._btnStart.visible and ctlGrid._btnStart.disabled, "alone on the grid it waits: %s" % ctlGrid._lblWait.text)
	# The friend comes to the grid, and stands there; then 1 m a tenth of a second from Go.
	var strGrid: String = strWas.replace("\"event\":0", "\"event\":2").replace("\"laps\":%d" % intLaps, "\"laps\":1").trim_suffix("}")
	nodFriend.strInfo = strGrid + ",\"race\":{\"at\":1,\"sky\":5}}"
	var intTheirGo: Array[int] = [0]
	var intNoted: Array[int] = [Time.get_ticks_msec()]
	var cbNote: Callable = func() -> void:
		while Time.get_ticks_msec() - intNoted[0] >= 100:
			intNoted[0] += 100
			var fltFar: float = maxf(float(intNoted[0] - intTheirGo[0]) * 0.01, 0.0) if intTheirGo[0] > 0 else 0.0
			var vc3Way: Vector3 = objRoute.at(fltFar + 2.0) - objRoute.at(fltFar)
			bytNotes[0].append_array(LiveRider.pack(intNoted[0], objRoute.beside(fltFar, 1.5), atan2(-vc3Way.x, -vc3Way.z), 0.0, 0))
	process_frame.connect(cbNote)
	await _until(func() -> bool: return nodRace.objLive.arrFriends.size() == 1)
	await create_timer(1.0).timeout
	_expect(ctlGrid._btnStart.visible and not ctlGrid._btnStart.disabled and (ctlGrid._boxRiders.get_child(1) as Label).text == "Sam is ready" and nodRace.enmState == RaceEvent.State.WAITING, "the friend is on the grid: %s" % ctlGrid._btnStart.text)
	await _picture("live_grid")
	nodBike.fltHelp = 1.0
	ctlGrid._btnStart.pressed.emit()
	await _until(func() -> bool: return str(nodFriend.dicOthers.values()[0].info).contains("\"at\":2"))
	var dicTheirs: Dictionary = LiveRide.read_about(str(nodFriend.dicOthers.values()[0].info)).race
	var fltLead: float = nodRace.objLive.to_go()
	intTheirGo[0] = int(dicTheirs.go) # (It is the same computer, so the clock is the same.)
	_expect(int(dicTheirs.id) == nodRace.objLive.intId and fltLead > 3.0 and not ctlGrid.visible, "the friend hears of the start %.1f s before Go" % fltLead)
	nodFriend.strInfo = strGrid + ",\"race\":{\"at\":2,\"sky\":5,\"id\":%d,\"go\":%d}}" % [dicTheirs.id, dicTheirs.go]
	await _until(func() -> bool: return nodRace.enmState == RaceEvent.State.RUNNING)
	_expect(absi(Time.get_ticks_msec() - intTheirGo[0]) < 100, "Go comes when it was said (%d ms off)" % (Time.get_ticks_msec() - intTheirGo[0]))
	await create_timer(8.0).timeout
	var objSam: LiveRace.Friend = nodRace.objLive.arrFriends[0]
	_expect(nodRace.order()[0] == nodRace.objPlayer and objSam.fltFar > 60.0 and absf(objSam.fltFar - objSam.fltNow * 10.0) < 5.0, "the player leads, and the friend is %.0f m on after %.1f s" % [objSam.fltFar, objSam.fltNow])
	_expect((nodMain.nodHud.get_node("RaceHud") as RaceHud)._lblMain.text.begins_with("1st of 2"), "along the top: %s" % (nodMain.nodHud.get_node("RaceHud") as RaceHud)._lblMain.text)
	await _picture("live_racing")
	# Home: first the friend, then the player.
	nodFriend.strInfo = strGrid + ",\"race\":{\"at\":3,\"sky\":5,\"id\":%d,\"go\":%d,\"laps\":[6.0],\"total\":6.0,\"help\":0.3}}" % [dicTheirs.id, dicTheirs.go]
	await _until(func() -> bool: return objSam.is_done())
	nodBike.fltRound = objRoute.length()
	await _until(func() -> bool: return nodRace.enmState == RaceEvent.State.FINISHED)
	_expect(nodRace.place_of(nodRace.objPlayer) == 2 and nodRace.objLive.is_over() and str(nodMain.nodLive.about_me()).contains("\"total\""), "the friend was home first, and hears of the player's total")
	var ctlResults: ResultsCard = ResultsCard.new()
	ctlResults.nodRace = nodRace
	nodMain._show_menu(ctlResults)
	await process_frame
	_expect(ctlResults._lblTitle.text == "You came 2nd" and ctlResults._grdRiders.get_child_count() == 10 and (ctlResults._grdRiders.get_child(1) as Label).text == "Sam", "the results: %s, %s" % [ctlResults._lblTitle.text, ctlResults._lblVerdict.text])
	await _picture("live_results")
	nodMain._show_menu(null)
	process_frame.disconnect(cbNote)
	nodRace.stop()
	LiveRace.dicPlaces.clear()
	nodFriend.strInfo = strWas
	GameSettings.intEvent = intEvent
	GameSettings.intLaps = intLaps
	nodBike.stop()
	nodMain.ride_bike(true)
	await create_timer(1.0).timeout


## The Friends card while in a ride with a friend who goes to another route.
func _check_card(nodMain: Main, nodFriend: LiveRoom) -> void:
	nodMain.nodMap.visible = _strOut.is_empty()
	var ctlBack: Control = Control.new()
	ctlBack.theme = Ui.theme()
	ctlBack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nodMain.nodMenus.add_child(ctlBack)
	var nodCard: ShareMenu = ShareMenu.new()
	nodCard.nodMain = nodMain
	ctlBack.add_child(nodCard)
	nodCard.open()
	await process_frame
	_expect(nodCard._boxLive.visible and nodCard._lblLive.text.contains(LiveRide.strRide) and nodCard._boxRiders.get_child_count() == 1 and not nodCard._btnGo.visible, "the card has the ride: %s" % nodCard._lblLive.text)
	nodFriend.strInfo = nodFriend.strInfo.replace(nodMain.get_net().arrRoutes[0].strName, nodMain.get_net().arrRoutes[2].strName)
	await _until(func() -> bool: return nodCard._btnGo.visible)
	_expect(nodCard._btnGo.visible and nodCard._btnGo.text == "Go to Sam's road", "and offers to go where the friend is: %s" % (nodCard._boxRiders.get_child(0) as Label).text)
	await process_frame
	_expect(Rect2(Vector2.ZERO, ctlBack.size).encloses(nodCard.get_global_rect()), "it fits on the screen (%s)" % nodCard.get_global_rect())
	await _picture("live_card")
	nodCard._show_side(false)
	await process_frame
	await process_frame
	_expect(nodCard._boxGhost.visible and not nodCard._boxLive.visible and Rect2(Vector2.ZERO, ctlBack.size).encloses(nodCard.get_global_rect()), "the other side is the ghosts")
	await _picture("ghost_card")
	ctlBack.free()


## In the ride of a friend who goes to another map: the question on the road, and their map from the server. (Not going there: that loads the
## scene again.)
func _check_follow(nodMain: Main, nodFriend: LiveRoom) -> void:
	const STR_MAP: String = "live-check-hill.nrmap"
	var nodLive: LiveRide = nodMain.nodLive
	var ctlFollow: FollowCard = nodMain.nodHud.get_node("FollowCard") as FollowCard
	nodFriend.enter(nodFriend.nodServer.strCode)
	await nodLive.join(nodFriend.nodServer.strCode)
	await _until(func() -> bool: return nodLive.dicRiders.size() == 1)
	var strWas: String = nodFriend.strInfo
	_expect(nodLive.whose_offer() == 0 and not ctlFollow.visible, "nothing to follow while the friend is on the same island")
	var dicSaid: Dictionary = JSON.parse_string(strWas)
	dicSaid.merge({"land": PlaceSettings.key_of("Live check hill"), "title": "Live check hill", "place": STR_MAP, "riding": false}, true)
	nodFriend.strInfo = JSON.stringify(dicSaid)
	await _until(func() -> bool: return not LiveRide.strMoved.is_empty())
	await process_frame
	_expect(nodLive.whose_offer() == 0 and not ctlFollow.visible, "nor when they are on another map but not riding yet")
	dicSaid.riding = true
	nodFriend.strInfo = JSON.stringify(dicSaid)
	await _until(func() -> bool: return ctlFollow.visible)
	await process_frame
	await process_frame
	_expect(ctlFollow.visible and ctlFollow._lblAsk.text == "Sam moved to Live check hill. Follow?", "then it asks: %s" % ctlFollow._lblAsk.text)
	_expect(nodMain.get_viewport().get_visible_rect().encloses(ctlFollow.get_global_rect()) and ctlFollow.size.y < 200.0 and ctlFollow.covers(ctlFollow.get_global_rect().get_center()), "on the screen (%s)" % ctlFollow.get_global_rect())
	await _picture("live_follow")
	_expect(LiveRide.lacks_map(nodLive.dicRiders.values()[0].dicAbout), "the map is not here")
	ctlFollow.follow()
	_expect(not nodLive.strFetching.is_empty(), "so it looks on the server: %s" % nodLive.strFetching)
	await _until(func() -> bool: return nodLive.strFetching.is_empty())
	await process_frame
	await process_frame
	_expect(ctlFollow._lblAsk.text.contains("Ask Sam for the file %s" % STR_MAP) and ctlFollow._btnFollow.text.begins_with("Try again"), "which has none either: %s" % ctlFollow._lblAsk.text)
	await _picture("live_follow_missing")
	if not _strFiles.is_empty():
		var strThere: String = _strFiles.path_join(STR_MAP)
		var strHere: String = PlaceMap.STR_FOLDER.path_join(STR_MAP)
		_write_map(strThere, "Live check hill")
		var dicAbout: Dictionary = nodLive.dicRiders.values()[0].dicAbout
		_write_map(strHere, "My own")
		var strWrong: String = await nodLive._fetch_map(dicAbout, "Sam")
		_expect(strWrong.contains("another map in a file called") and PlaceMap.about(strHere).get("name") == "My own", "the player's own file of that name stays: %s" % strWrong)
		DirAccess.remove_absolute(strHere)
		var arrSaid: Array[String] = []
		var cbSaid: Callable = func() -> void: arrSaid.append(nodLive.strFetching)
		nodLive.fetching.connect(cbSaid)
		strWrong = await nodLive._fetch_map(dicAbout, "Sam")
		nodLive.fetching.disconnect(cbSaid)
		_expect(strWrong.is_empty() and not LiveRide.lacks_map(dicAbout) and arrSaid.size() > 2 and arrSaid[-1].is_empty(), "once the server has it, it comes: %s %s" % [arrSaid, strWrong])
		PlaceMap.remove(STR_MAP)
		MapInfo.forget(STR_MAP)
		var cfgKept: ConfigFile = MapStore._kept()
		if cfgKept.has_section_key("maps", STR_MAP):
			cfgKept.erase_section_key("maps", STR_MAP)
			cfgKept.save(MapStore.STR_KEPT)
		nodLive._fetch_map(dicAbout, "Sam")
		nodLive.stop_fetching()
		await create_timer(1.0).timeout
		_expect(nodLive.strFetching.is_empty() and LiveRide.lacks_map(dicAbout), "stopped, nothing comes")
		# Under another name on the server, but the same place.
		DirAccess.rename_absolute(strThere, _strFiles.path_join("live-check-other.nrmap"))
		var objStore: MapStore = MapStore.new(nodMain.nodShare.nodServer)
		await objStore.look()
		_expect(objStore.find("x.nrmap", PlaceSettings.key_of("Live check other")).get("file") == "live-check-other.nrmap" and objStore.find("x.nrmap", "place_x").is_empty(), "a map is known by its place, whatever its file is called")
		DirAccess.remove_absolute(_strFiles.path_join("live-check-other.nrmap"))
	ctlFollow.stay()
	await process_frame
	await process_frame
	_expect(not ctlFollow.visible and nodLive.whose_offer() == 0, "Stay here is the end of it")
	nodFriend.strInfo = strWas
	await _until(func() -> bool: return nodLive.dicRiders.size() == 1 and nodLive.dicRiders.values()[0].bolHere)
	nodFriend.strInfo = JSON.stringify(dicSaid)
	await _until(func() -> bool: return ctlFollow.visible)
	_expect(ctlFollow.visible, "until they have been here and go again")
	nodLive.leave()
	nodFriend.leave()
	await process_frame
	await process_frame
	_expect(LiveRide.strHostLand.is_empty() and not ctlFollow.visible, "and nobody asks out of a ride")


## The smallest map file there is.
static func _write_map(strPath: String, strName: String) -> void:
	DirAccess.make_dir_recursive_absolute(strPath.get_base_dir())
	var zipFile: ZIPPacker = ZIPPacker.new()
	zipFile.open(strPath)
	zipFile.start_file("map.json")
	zipFile.write_file(JSON.stringify({"format": PlaceMap.INT_FORMAT, "name": strName}).to_utf8_buffer())
	zipFile.close_file()
	zipFile.close()


## Waits for this, but no more than 15 seconds.
func _until(cbDone: Callable) -> void:
	var intUntil: int = Time.get_ticks_msec() + 15000
	while not cbDone.call() and Time.get_ticks_msec() < intUntil:
		await process_frame


func _picture(strName: String) -> void:
	if _strOut.is_empty():
		return
	for intFrame: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_strOut.path_join(strName + ".png"))
