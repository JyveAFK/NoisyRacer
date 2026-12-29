extends SceneTree
## Checks sharing ghosts: packing laps, telling roads apart, what is refused, and the friend's ghost on the road.
## godot --headless --path . -s tools/share_check.gd [-- --server=http://localhost:5090 --out=FOLDER]
## With --server it also goes through all of it with a running NoisyServer (JyveAFK/NoisyServer), as two players that are
## taken off it again at the end, and the Friends card. --out saves pictures (needs a display). It leaves the player's own
## files alone.

const STR_FOLDER: String = "user://share_check"

var _intBad: int = 0
var _strOut: String = ""


func _init() -> void:
	_run()


func _run() -> void:
	var strServer: String = ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--server="):
			strServer = strArg.trim_prefix("--server=")
		elif strArg.begins_with("--out="):
			_strOut = strArg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_strOut)
	_check_typed()
	GhostShare.strFolder = STR_FOLDER.path_join("friend")
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.get_net().arrRoutes.is_empty() or nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	nodMain.choose_route(0)
	_check_laps(nodMain)
	_check_first_server(nodMain)
	if strServer.is_empty():
		print("[share_check] no --server given: the rest needs one")
	else:
		await _check_server(nodMain, strServer)
	for strPart: String in ["friend", "own"]:
		for strFile: String in DirAccess.get_files_at(STR_FOLDER.path_join(strPart)):
			DirAccess.remove_absolute(STR_FOLDER.path_join(strPart).path_join(strFile))
		DirAccess.remove_absolute(STR_FOLDER.path_join(strPart))
	DirAccess.remove_absolute(STR_FOLDER)
	print("[share_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[share_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _check_typed() -> void:
	var dicUrls: Dictionary[String, String] = {
		"ghosts.example.com": "https://ghosts.example.com", " https://a.example/games/ ": "https://a.example/games", "http://a.example": "http://a.example",
		"192.168.1.20:5090": "http://192.168.1.20:5090", "localhost:5090": "http://localhost:5090", "172.20.0.1": "http://172.20.0.1",
		"172.40.0.1": "https://172.40.0.1", "10.example.com": "https://10.example.com", "": "", "two words": "", "ftp://a.example": "", "https://": "",
	}
	var arrWrong: Array[String] = []
	for strTyped: String in dicUrls:
		if NoisyServer.clean_url(strTyped) != dicUrls[strTyped]:
			arrWrong.append("%s gives %s" % [strTyped, NoisyServer.clean_url(strTyped)])
	_expect(arrWrong.is_empty(), "addresses as typed %s" % [arrWrong])
	_expect(NoisyServer.clean_code(" abc23 ") == "ABC23" and NoisyServer.clean_code("ABC10") == "" and NoisyServer.clean_code("ABCD") == "" and NoisyServer.clean_code(NoisyServer.new_code()) != "", "share codes as typed")
	_expect(NoisyServer.new_key().length() == 64 and NoisyServer.new_key() != NoisyServer.new_key(), "keys")
	_expect(NoisyServer.clean_name("  A\nn\tn ") == "Ann", "names")


## The address in server_settings.tres reaches a player who typed none, also when another version of the game has another.
func _check_first_server(nodMain: Main) -> void:
	var objServer: ServerSettings = GhostShare.objServer
	var strBefore: String = objServer.strAddress
	var strUsed: PackedStringArray = PackedStringArray()
	for strAddress: String in ["old.example.com", "new.example.com", ""] as Array[String]:
		objServer.strAddress = strAddress
		strUsed.append(_address_after_start(nodMain, ""))
	_expect(strUsed == PackedStringArray(["https://old.example.com", "https://new.example.com", ""]), "the server the game is exported with: %s" % strUsed)
	objServer.strAddress = "new.example.com"
	_address_after_start(nodMain, "https://typed.example.com")
	_expect(_address_after_start(nodMain, "") == "https://typed.example.com", "one that the player typed stays")
	objServer.strAddress = strBefore
	DirAccess.remove_absolute(GhostShare._path())


## The address after starting the game, and then saves, with another one typed if there is one.
func _address_after_start(nodMain: Main, strTyped: String) -> String:
	var nodShare: GhostShare = GhostShare.new()
	nodShare.nodGhost = nodMain.nodGhost
	nodShare.setup()
	var strFound: String = nodShare.nodServer.strUrl
	if not strTyped.is_empty():
		nodShare.nodServer.strUrl = strTyped
	nodShare.save()
	nodShare.free()
	return strFound


## A lap at this share of racing speed.
func _make_lap(objRoute: RoadRoute, fltPace: float) -> Dictionary:
	var fltNotes: PackedFloat32Array = PackedFloat32Array()
	var fltAlong: float = 0.0
	while fltAlong < objRoute.length():
		var vc3At: Vector3 = objRoute.beside(fltAlong)
		var vc3Way: Vector3 = objRoute.at(fltAlong + 2.0) - objRoute.at(fltAlong)
		fltNotes.append_array([vc3At.x, vc3At.y, vc3At.z, atan2(-vc3Way.x, -vc3Way.z), 0.0, fltAlong])
		fltAlong += objRoute.speed_at(fltAlong) * fltPace * GhostBike.FLT_EVERY
	return {"time": float(fltNotes.size()) / float(GhostBike.INT_EACH) * GhostBike.FLT_EVERY, "notes": fltNotes}


func _check_laps(nodMain: Main) -> void:
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[0]
	var objOther: RoadRoute = nodMain.get_net().arrRoutes[3]
	var dicLap: Dictionary = _make_lap(objRoute, 0.8)
	var fltNotes: PackedFloat32Array = dicLap.notes
	var bytPacked: PackedByteArray = GhostShare.pack(fltNotes)
	_expect(GhostShare.unpack(bytPacked) == fltNotes, "a lap of %s comes back as it was (%d KB, packed %d KB)" % [ViewHud.clock(dicLap.time), roundi(fltNotes.size() / 256.0), roundi(bytPacked.size() / 1024.0)])
	_expect(GhostShare.unpack("nonsense, and then some more".to_utf8_buffer()).is_empty() and GhostShare.unpack(PackedByteArray()).is_empty(), "nonsense is not")
	_expect(GhostShare.is_lap(fltNotes, dicLap.time, objRoute), "it is a lap of this route")
	_expect(not GhostShare.is_lap(fltNotes, dicLap.time, objOther) and not GhostShare.is_lap(fltNotes, float(dicLap.time) - 20.0, objRoute) and not GhostShare.is_lap(fltNotes, "300", objRoute), "but not of another, nor in another time")
	var fltBad: PackedFloat32Array = fltNotes.duplicate()
	fltBad[600] = NAN
	_expect(not GhostShare.is_lap(fltBad, dicLap.time, objRoute) and not GhostShare.is_lap(fltNotes.slice(1), dicLap.time, objRoute), "nor with holes in it")
	var strInfo: String = JSON.stringify({"marks": GhostShare.marks(objRoute)})
	_expect(GhostShare.fits(strInfo, objRoute) and not GhostShare.fits(strInfo, objOther), "the same road is told from another")
	var fltTold: Array[float] = []
	for varHelp: Variant in [0.3, RideStats.FLT_UNKNOWN, 7.0, "lots", null]:
		fltTold.append(GhostShare._help_of("easy_standing", JSON.stringify({"help": varHelp})))
	_expect(fltTold == [0.3, -1.0, -1.0, -1.0, -1.0] and GhostShare._help_of("easy_standing", strInfo) == -1.0 and GhostShare._help_of("wet_own_flying", strInfo) == 0.0, "the riding help of a lap comes with it, and is not known of older ones")
	var intMoved: PackedInt32Array = GhostShare.marks(objRoute)
	intMoved[7] += 2
	var bolNear: bool = GhostShare.same_road(intMoved, objRoute)
	intMoved[7] += 8
	_expect(bolNear and not GhostShare.same_road(intMoved, objRoute), "2 m off is the same road, 10 m is not")
	_expect(not GhostShare.fits("", objRoute) and not GhostShare.fits("[1]", objRoute) and not GhostShare.fits("{\"marks\":[\"a\"]}", objRoute), "nonsense fits no road")
	var strFound: String = ""
	for objOne: RoadRoute in nodMain.get_net().arrRoutes:
		nodMain.nodShare._objRoute = objOne
		if nodMain.nodShare.board() in strFound or nodMain.nodShare.board().length() > 64:
			strFound = "twice, or too long: " + nodMain.nodShare.board()
			break
		strFound += nodMain.nodShare.board() + " "
	_expect(not strFound.begins_with("twice"), "every route has its own name on the server, such as %s" % strFound.get_slice(" ", 0))
	# On the road.
	nodMain.nodShare._objRoute = objRoute
	var nodFriend: FriendGhost = nodMain.nodFriend
	var nodBike: RoadBike = nodMain.nodBike
	nodMain.ride_bike(true)
	nodBike.set_process(false)
	nodFriend.race(objRoute, {"name": "", "code": "ABC23", "slot": "own_standing", "time": dicLap.time, "notes": fltNotes})
	nodFriend._show()
	_expect(nodFriend.visible and nodFriend._nodModel.global_position.distance_to(nodBike.global_position) < 1.0 and nodFriend._lblName.text.begins_with("ABC23"), "the friend's ghost starts beside the player: %s" % nodFriend._lblName.text)
	nodBike.fltClock = 20.0
	nodFriend._show()
	_expect(nodMain.nodTerrain.to_world(nodFriend._nodModel.global_position).distance_to(Vector3(fltNotes[1200], fltNotes[1201], fltNotes[1202])) < 0.5, "and is where the friend was after 20 s")
	nodFriend.race(objRoute, {"name": "", "code": "ABC23", "slot": "easy_standing", "time": dicLap.time, "help": 0.3, "notes": fltNotes})
	nodBike.fltHelp = 0.2
	nodFriend._show()
	_expect(is_equal_approx(nodFriend._moment(), 18.0) and nodFriend._lblName.text.ends_with("10% slower"), "ridden with more help than the player has, it is slower, and says so: %s" % nodFriend._lblName.text.replace("\n", ", "))
	nodBike.fltHelp = 0.0
	nodFriend.race(objRoute, {})
	nodFriend._show()
	_expect(not nodFriend.visible, "and goes when not wanted")
	nodMain.ride_bike(false)


func _check_server(nodMain: Main, strServer: String) -> void:
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[0]
	var nodShare: GhostShare = nodMain.nodShare
	var strFriendFolder: String = GhostShare.strFolder
	# The one who shares.
	GhostShare.strFolder = STR_FOLDER.path_join("own")
	var nodOwn: GhostShare = GhostShare.new()
	nodOwn.nodTerrain = nodMain.nodTerrain
	nodOwn.nodGhost = nodMain.nodGhost
	nodOwn.nodFriend = FriendGhost.new()
	nodMain.add_child(nodOwn)
	nodOwn.setup()
	nodOwn.nodServer.strUrl = NoisyServer.clean_url(strServer)
	nodOwn.nodServer.strName = "Sam"
	var dicBefore: Dictionary = nodMain.nodGhost.dicBest
	nodMain.nodGhost.dicBest = {"own_standing": _make_lap(objRoute, 0.8), "wet_easy_flying": _make_lap(objRoute, 0.7)}
	var dicAnswer: Dictionary = await nodOwn.nodServer.check()
	_expect(dicAnswer.ok, "the server is there %s" % dicAnswer.get("error", ""))
	nodOwn.prepare(objRoute)
	_expect(nodOwn.nodServer.strKey.is_empty() and not nodOwn._bolSending, "nothing is sent before it is switched on")
	nodOwn.share(true)
	await _sent(nodOwn)
	_expect(nodOwn._dicSent.size() == 2 and nodOwn.nodServer.bolRegistered, "two laps are sent: %s" % nodOwn.strState)
	var strCode: String = nodOwn.nodServer.strCode
	var cfgFile: ConfigFile = ConfigFile.new()
	cfgFile.load(GhostShare._path())
	_expect(cfgFile.get_value("player", "code", "") == strCode and (cfgFile.get_value("server", "sent", {}) as Dictionary).size() == 2, "and that is remembered")
	# The friend.
	GhostShare.strFolder = strFriendFolder
	nodShare.setup()
	nodShare.nodServer.strUrl = NoisyServer.clean_url(strServer)
	nodShare.prepare(objRoute)
	dicAnswer = await nodShare.look_up(strCode)
	_expect(dicAnswer.ok and dicAnswer.name == "Sam" and dicAnswer.laps.size() == 2 and dicAnswer.laps[0].slot == "own_standing", "a friend sees both with the code %s" % strCode)
	_expect(nodShare.nodServer.strKey.is_empty(), "without a key of their own")
	var strWrong: String = await nodShare.race(strCode, "own_standing")
	_expect(strWrong.is_empty() and nodMain.nodFriend.dicLap.get("notes") == nodMain.nodGhost.dicBest.own_standing.notes, "and races one %s" % strWrong)
	nodShare.prepare(nodMain.get_net().arrRoutes[3])
	var bolNone: bool = nodMain.nodFriend.dicLap.is_empty()
	nodShare.prepare(objRoute)
	_expect(bolNone and nodMain.nodFriend.dicLap.get("name") == "Sam", "it is there again on that route, and only there")
	await _check_card(nodMain, strCode)
	# A better lap, and one on a road that is no longer the same.
	GhostShare.strFolder = STR_FOLDER.path_join("own")
	var fltFirst: float = nodMain.nodGhost.dicBest.own_standing.time
	nodMain.nodGhost.dicBest.own_standing = _make_lap(objRoute, 0.9)
	nodMain.nodGhost.best_kept.emit()
	await _sent(nodOwn)
	await nodOwn.nodServer.put_entry(GhostShare.STR_KIND, nodOwn.board(), "easy_flying", 200.0, JSON.stringify({"marks": GhostShare.marks(nodMain.get_net().arrRoutes[3])}), PackedByteArray([1, 2, 3]))
	await nodOwn.nodServer.put_entry(GhostShare.STR_KIND, nodOwn.board(), "easy_standing", 200.0, JSON.stringify({"marks": GhostShare.marks(objRoute)}), PackedByteArray([1, 2, 3]))
	GhostShare.strFolder = strFriendFolder
	dicAnswer = await nodShare.look_up(strCode)
	_expect(dicAnswer.laps.size() == 3 and dicAnswer.others == 1 and float(dicAnswer.laps[1].time) < fltFirst, "a better lap takes its place, and one on another road is not offered")
	_expect(not (await nodShare.race(strCode, "easy_flying")).is_empty() and not (await nodShare.race(strCode, "easy_standing")).is_empty() and nodMain.nodFriend.dicLap.time == fltFirst, "nor raced, nor is nonsense")
	_expect(not (await nodShare.look_up("ZZZZZ")).ok, "an unknown code: %s" % (await nodShare.look_up("ZZZZZ")).error)
	nodShare.race_nobody()
	nodShare.prepare(objRoute)
	_expect(nodMain.nodFriend.dicLap.is_empty(), "racing nobody is remembered as well")
	# Trouble.
	GhostShare.strFolder = STR_FOLDER.path_join("own")
	nodOwn.nodServer.strUrl = "http://127.0.0.1:9"
	nodOwn.send_laps()
	await _sent(nodOwn)
	_expect(nodOwn.strState.contains("sent later"), "no server: %s" % nodOwn.strState)
	nodOwn.nodServer.strUrl = NoisyServer.clean_url(strServer)
	await nodOwn.nodServer._ask(HTTPClient.METHOD_DELETE, "players/me", null, true)
	nodOwn.nodServer.bolRegistered = true # As if the server had lost its data while the game runs.
	dicAnswer = await nodOwn.nodServer.put_entry(GhostShare.STR_KIND, nodOwn.board(), "own_flying", 200.0, "", PackedByteArray([1]))
	_expect(dicAnswer.ok and nodOwn.nodServer.strCode == strCode, "a server that forgot the player gets them back, with the same code")
	strWrong = await nodOwn.remove_laps()
	dicAnswer = await nodOwn.nodServer.fetch_list(GhostShare.STR_KIND, strCode, nodOwn.board())
	_expect(strWrong.is_empty() and dicAnswer.entries.is_empty() and not nodOwn.bolUpload and nodOwn._dicSent.is_empty(), "taking the laps off the server")
	await nodOwn.nodServer._ask(HTTPClient.METHOD_DELETE, "players/me", null, true)
	nodMain.nodGhost.dicBest = dicBefore
	nodOwn.nodFriend.free()
	nodOwn.queue_free()
	GhostShare.strFolder = strFriendFolder


func _sent(nodOwn: GhostShare) -> void:
	while nodOwn._bolSending:
		await process_frame


## The friend's Friends card, and their ghost on the road.
func _check_card(nodMain: Main, strCode: String) -> void:
	if not _strOut.is_empty():
		(nodMain.get_node("Loading") as LoadingScreen).visible = false
		await _built(nodMain)
	GameSettings.intSeed = nodMain.nodTerrain.settings.seed
	GameSettings.intTrees = nodMain._intTrees
	GameSettings.intSeason = int(nodMain.enmSeason) + 1
	var ctlBack: Control = Control.new()
	ctlBack.theme = Ui.theme()
	ctlBack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nodMain.nodMenus.add_child(ctlBack)
	var nodCard: ShareMenu = ShareMenu.new()
	nodCard.nodMain = nodMain
	ctlBack.add_child(nodCard)
	nodCard.open()
	nodCard._use_server(true)
	nodCard._edtFriend.text = strCode.to_lower()
	nodCard._find()
	for intFrame: int in 600:
		await process_frame
		if nodCard._boxLaps.get_child_count() == 3 and nodCard._lblServer.text.begins_with("The server is"):
			break
	_expect(nodCard._boxLaps.get_child_count() == 3 and nodCard._lblServer.text == "The server is there.", "the card lists them (%s)" % nodCard._lblServer.text)
	_expect(nodCard._lblRacing.text.begins_with("Racing Sam") and nodCard._btnNobody.visible, "and says who is raced: %s" % nodCard._lblRacing.text.replace("\n", ", "))
	_expect(Rect2(Vector2.ZERO, ctlBack.size).encloses(nodCard.get_global_rect()), "it fits on the screen (%s)" % nodCard.get_global_rect())
	await _picture("friends")
	(nodCard._boxLaps.get_child(2) as Button).pressed.emit()
	for intFrame: int in 600:
		await process_frame
		if nodMain.nodFriend.dicLap.slot == "wet_easy_flying":
			break
	_expect(nodMain.nodFriend.dicLap.slot == "wet_easy_flying", "picking the other one")
	await nodMain.nodShare.race(strCode, "own_standing")
	nodCard.open()
	nodCard._edtFriend.text = "ABC"
	nodCard._find()
	_expect((nodCard._boxLaps.get_child(0) as Label).text.contains("5 letters"), "and a code that is none")
	ctlBack.free()
	if _strOut.is_empty():
		return
	nodMain.ride_bike(true)
	nodMain.nodBike.set_process(false)
	await _built(nodMain)
	# The player's own ghost beside it, on a slower lap.
	var dicOwn: Dictionary = nodMain.nodGhost.dicBest
	nodMain.nodGhost.dicBest = {"own_standing": _make_lap(nodMain.get_net().arrRoutes[0], 0.5)}
	nodMain.nodGhost.bolOn = true
	for fltAhead: float in [0.8, 5.0]:
		nodMain.nodBike.fltClock = fltAhead
		await _picture("ride_%.0f" % fltAhead)
	nodMain.nodGhost.bolOn = false
	nodMain.nodGhost.dicBest = dicOwn
	nodMain.ride_bike(false)


## Waits for the ground, without drawing it: much quicker without a graphics card.
func _built(nodMain: Main) -> void:
	for intFrame: int in 3:
		await process_frame
	root.disable_3d = true
	while nodMain.nodTerrain.is_loading() or nodMain.nodTowns.is_building():
		await process_frame
	root.disable_3d = false


func _picture(strName: String) -> void:
	if _strOut.is_empty():
		return
	for intFrame: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_strOut.path_join(strName + ".png"))
