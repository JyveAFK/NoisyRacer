extends SceneTree
## Checks riding live with friends: notes there and back, nonsense, how smooth and how late a friend is on made-up networks, and
## going where a friend is.
## godot --headless --path . -s tools/live_check.gd [-- --server=http://localhost:5090 --out=FOLDER --part=net]
## With --server it also opens a ride on a running NoisyServer (JyveAFK/NoisyServer), with a friend who rides ahead, and leaves
## nothing on it. --part=net does only the made-up networks. --out saves pictures (needs a display). It leaves the player's own
## files alone.

const STR_FOLDER: String = "user://live_check"
const FLT_FRAME: float = 1.0 / 60.0

var _intBad: int = 0
var _strOut: String = ""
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
	# far from where they rode (m), and how much faster or slower than they did.
	for arrNet: Array in [["at home", 0.002, 0.01, 0.0, 1.0, 0.5, 0.2], ["over the internet", 0.04, 0.12, 0.0, 1.25, 0.5, 0.2], ["on a bad phone line", 0.08, 0.4, 0.05, 3.2, 4.0, 1.1]]:
		_try_net(nodMain, arrNet)
	LiveRider.cbClock = Callable()


## Two games: one notes and sends as LiveRide does, the other asks at its own moments and shows.
func _try_net(nodMain: Main, arrNet: Array) -> void:
	var rngNet: RandomNumberGenerator = RandomNumberGenerator.new()
	rngNet.seed = 7
	var nodRider: LiveRider = _rider(nodMain)
	var bytWaiting: PackedByteArray = PackedByteArray()    # noted, and not known to be at the server
	var arrServer: Array[PackedByteArray] = []             # at the server and not fetched
	var arrFlying: Array[Dictionary] = []                  # {"at": when it arrives, "do": Callable}
	var fltNote: float = 0.0
	var dicNext: Dictionary[String, float] = {"send": 0.0, "ask": 0.15}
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
			bytWaiting.append_array(LiveRider.pack(roundi(_fltClock * 1000.0) - 500000, _true_place(_fltClock), 0.0, 0.0, 0)) # Another clock.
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
	nodRider._forget()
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
		bolOwn = bolOwn and (nodRider._nodModel is SidecarModel) == (enmClass == MotorbikeController.Class.SIDECAR) and (nodRider._nodModel is KartModel) == (enmClass == MotorbikeController.Class.KART)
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
	var strWrong: String = LiveRide.take(dicAbout)
	_expect(strWrong.is_empty() and GameSettings.intSeed == 7 and GameSettings.intRoute == 2 and GameSettings.intEvent == RaceEvent.Kind.PRACTICE and GameSettings.bolBack and int(GameSettings.season()) == 3 and GameSettings.intWeather == 2 and GameSettings.intTime == 4, "going there takes the island, route, way round, season, weather and light, and no rivals")
	_expect(GameSettings.fltTide == -1.5, "and how high the sea is")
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
	await _until(func() -> bool: return nodLive.nodRoom.enmState == LiveRoom.State.WAITING)
	var strTrouble: String = nodLive.nodRoom.strTrouble
	nodLive.nodRoom.nodServer.strUrl = strUrl
	await _until(func() -> bool: return nodLive.nodRoom.enmState == LiveRoom.State.IN)
	_expect(strTrouble.contains("server") and nodLive.nodRoom.enmState == LiveRoom.State.IN and nodLive.dicRiders.size() == 1, "after trouble it comes back by itself (%s)" % strTrouble)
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
