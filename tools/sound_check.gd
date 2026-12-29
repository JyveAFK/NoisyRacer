extends SceneTree
## Listens to the game: every engine's files, and then a ride, with what should be heard and what not. It runs in real time, about
## 80 seconds; --part=ride and --part=friend each do about half, and can run at the same time.
## godot --headless --path . -s tools/sound_check.gd -- [--out=FOLDER --class=0 --seconds=30 --only=ride --part=friend]
## --out saves what it heard there as ride_<class>.wav: a standing start on auto, riding for --seconds, on the bike of --class
## (MotorbikeController.Class, or -1 for all of them). --only=ride leaves the checks out.

var _intBad: int = 0
var _nodMain: Main
var _nodSound: RideSound


func _init() -> void:
	_run()


func _run() -> void:
	var strOut: String = ""
	var intClass: int = 0
	var fltSeconds: float = 30.0
	var bolChecks: bool = true
	var strPart: String = ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--out="):
			strOut = strArg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(strOut)
		elif strArg.begins_with("--class="):
			intClass = int(strArg.trim_prefix("--class="))
		elif strArg.begins_with("--seconds="):
			fltSeconds = float(strArg.trim_prefix("--seconds="))
		elif strArg.begins_with("--part="):
			strPart = strArg.trim_prefix("--part=")
		elif strArg == "--only=ride":
			bolChecks = false
	_nodMain = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	_nodMain.bolShowTitle = false
	root.add_child(_nodMain)
	_nodSound = _nodMain.get_node("Sounds") as RideSound
	while _nodMain.get_net() == null or _nodMain.get_net().arrRoutes.is_empty() or _nodMain.nodTerrain.get_cell_count() == 0 or _nodMain.nodLoading.is_covering():
		root.disable_3d = true
		await process_frame
	_nodMain.nodTerrain.set_process(false)
	_nodMain.choose_route(0)
	if bolChecks:
		if strPart != "friend":
			_check_engines()
			await _check_ride()
		if strPart != "ride":
			await _check_friend()
	if not strOut.is_empty():
		for intOne: int in MotorbikeController.ARR_CLASS_NAMES.size() if intClass < 0 else 1:
			await _record(strOut, (intOne if intClass < 0 else intClass) as MotorbikeController.Class, fltSeconds)
	print("[sound_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	_nodMain.free()
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[sound_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _check_engines() -> void:
	_expect(EngineSound.rpm_of("on_09500.ogg", "on_") == 9500.0 and EngineSound.rpm_of("off_800.WAV", "off_") == 800.0 and EngineSound.rpm_of("on_09500.ogg.import", "on_") == 0.0, "a file's name says what it is")
	for intOne: int in MotorbikeController.ARR_CLASS_NAMES.size():
		var resEngine: EngineSound = _nodSound.engine_of(intOne as MotorbikeController.Class)
		var strName: String = MotorbikeController.ARR_CLASS_NAMES[intOne]
		_expect((resEngine != null) == (intOne != MotorbikeController.Class.SKATER), "%s: %s" % [strName, "an engine" if resEngine != null else "no engine"])
		if resEngine == null:
			continue
		var arrOn: Array[EngineSound.Loop] = resEngine.loops(true)
		var fltBent: float = 0.0
		for intLoop: int in arrOn.size() - 1:
			fltBent = maxf(fltBent, arrOn[intLoop + 1].fltRpm / arrOn[intLoop].fltRpm)
		_expect(not arrOn.is_empty(), "%s: %d sounds pulling, %d with the throttle shut, at most %.2f times apart" % [strName, arrOn.size(), resEngine.loops(false).size(), fltBent])


func _wait(fltSeconds: float) -> void:
	await create_timer(fltSeconds).timeout


## The loudest there is on a bus over some time (dB), in the left ear or the right.
func _loudest(strBus: String, fltSeconds: float, bolRight: bool = false) -> float:
	var fltMost: float = -200.0
	var intUntil: int = Time.get_ticks_msec() + roundi(fltSeconds * 1000.0)
	while Time.get_ticks_msec() < intUntil:
		await process_frame
		var intBus: int = AudioServer.get_bus_index(strBus)
		fltMost = maxf(fltMost, AudioServer.get_bus_peak_volume_right_db(intBus, 0) if bolRight else AudioServer.get_bus_peak_volume_left_db(intBus, 0))
	return fltMost


func _check_ride() -> void:
	var nodBike: RoadBike = _nodMain.nodBike
	_nodMain.nodWeather.fltHold = 0.0
	_nodMain.nodWeather.settle()
	_nodMain.ride_bike(true)
	nodBike.fltHelp = 1.0
	await _wait(0.5)
	_expect(await _loudest("Master", 0.5) < -60.0, "silence on the title screen")
	_nodMain.bolPlaying = true
	await _wait(5.0)
	var fltEngine: float = await _loudest("Engine", 1.0)
	_expect(fltEngine > -30.0 and _nodSound.objOwn.fltRevs > 0.3, "pulling away: engine at %.1f dB, revs %.2f, %.0f mph" % [fltEngine, _nodSound.objOwn.fltRevs, nodBike.fltSpeed * ViewHud.FLT_MPH])
	await _wait(5.0)
	var fltMaster: float = await _loudest("Master", 1.0)
	_expect(fltMaster > -25.0 and fltMaster < 0.0, "at speed: all at %.1f dB, wind %.1f, tyres and road %.1f" % [fltMaster, await _loudest("Wind", 0.3), await _loudest("Sound", 0.3)])
	_expect(_nodSound.dicNow["tyre_road"] > 0.01 and _nodSound.dicNow["tyre_wet"] == 0.0 and _nodSound.dicNow["rain"] == 0.0, "dry road under the tyres, no rain")
	_nodMain.nodWeather.fltHold = 1.0
	_nodMain.nodWeather.settle()
	await _wait(1.0)
	_expect(_nodSound.dicNow["rain"] > 0.05 and _nodSound.dicNow["tyre_wet"] > 0.01, "rain, and a wet road")
	# As if every road was in a tunnel.
	for objRoad: RoadLine in _nodMain.get_net().arrRoads:
		objRoad.vc2Tunnels.append(Vector2(0.0, objRoad.length()))
	await _wait(1.0)
	var intOwn: int = AudioServer.get_bus_index(RideSound.STR_OWN)
	var fxEcho: AudioEffectReverb = AudioServer.get_bus_effect(intOwn, 3) as AudioEffectReverb
	_expect(AudioServer.is_bus_effect_enabled(intOwn, 3) and is_equal_approx(fxEcho.wet, _nodSound.fltEcho), "in a tunnel the engine comes back off the walls")
	_expect(_nodSound.dicNow["rain"] < 0.01 and _nodSound.dicNow["tyre_wet"] < 0.01 and _nodMain.nodBike.fltSurface == 1.0, "no rain in there, and a dry road")
	for objRoad: RoadLine in _nodMain.get_net().arrRoads:
		objRoad.vc2Tunnels.clear()
	await _wait(1.0)
	_expect(not AudioServer.is_bus_effect_enabled(intOwn, 3) and _nodSound.dicNow["rain"] > 0.05, "outside again there is no echo, and the rain is back")
	_nodMain.nodWeather.fltHold = 0.0
	_nodMain.nodWeather.settle()

	paused = true
	await _wait(0.3)
	_expect(await _loudest("Master", 0.4) < -60.0, "silence while paused")
	paused = false
	await _wait(0.5)
	_expect(await _loudest("Engine", 0.5) > -30.0, "and on again")

	AudioServer.set_bus_mute(AudioServer.get_bus_index("Engine"), true)
	await _wait(0.2)
	_expect(await _loudest("Engine", 0.3) < -60.0 and await _loudest("Master", 0.3) > -40.0, "engines off with their slider, the rest goes on")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Engine"), false)

	var nodRival: RivalBike = RivalBike.new()
	nodRival.nodTerrain = nodBike.nodTerrain
	nodRival.nodSides = nodBike.nodSides
	nodRival.set_like(nodBike)
	_nodMain.add_child(nodRival)
	nodRival.set_class(MotorbikeController.Class.SIDECAR)
	nodRival.start(nodBike.objRoute, nodBike.fltAlong + 20.0, 20.0)
	nodRival.set_process(false)
	nodBike.arrOthers.append(nodRival)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(RideSound.STR_OWN), true)
	await _wait(0.4)
	_expect(_nodSound.dicOthers.size() == 1 and await _loudest("Engine", 0.3) > -50.0, "a rival's engine near by")
	nodBike.arrOthers.clear()
	nodRival.free()
	await _wait(0.2)
	_expect(_nodSound.dicOthers.is_empty() and await _loudest("Engine", 0.3) < -60.0, "gone with the rival")
	AudioServer.set_bus_mute(AudioServer.get_bus_index(RideSound.STR_OWN), false)

	nodBike.crash("hit a wall")
	var fltCrash: float = await _loudest("Sound", 0.5)
	_expect(fltCrash > -20.0, "a crash at %.1f dB" % fltCrash)
	await _wait(4.0)
	_expect(not nodBike.bolCrashed and _nodSound.dicNow["scrape"] < 0.01, "back on, and nothing scrapes any more")
	_nodMain.ride_bike(false)
	await _wait(0.5)
	_expect(await _loudest("Engine", 0.4) < -60.0, "no engine when flying")
	_nodMain.bolPlaying = false
	await _wait(0.3)


## A friend riding live: first beside and behind the camera at places of our choosing, then riding what the player rode a moment ago.
func _check_friend() -> void:
	var nodBike: RoadBike = _nodMain.nodBike
	_nodMain.ride_bike(true)
	nodBike.fltHelp = 1.0
	_nodMain.bolPlaying = true
	var nodFriend: LiveRider = LiveRider.new()
	nodFriend.nodTerrain = _nodMain.nodTerrain
	nodFriend.nodBike = nodBike
	nodFriend.enmClass = MotorbikeController.Class.SPORTBIKE
	nodFriend.bolHere = true
	_nodMain.nodLive.add_child(nodFriend)
	nodFriend.set_process(false)
	_nodMain.nodLive.dicRiders[99] = nodFriend
	await _wait(0.2)
	_expect(_nodSound.dicOthers.is_empty(), "a friend who can't be seen makes no sound")
	var arrFar: Array[Vector2] = []
	for vc2At: Vector2 in [Vector2(-8.0, 0.0), Vector2(8.0, 0.0), Vector2(16.0, 0.0), Vector2(32.0, 0.0), Vector2(100.0, 0.0), Vector2(230.0, 0.0)]:
		await _hold_friend(nodFriend, vc2At.x, 0.5)
		if _nodSound.dicOthers.is_empty():
			arrFar.append(Vector2(-200.0, -200.0))
			continue
		arrFar.append(await _hold_friend(nodFriend, vc2At.x, 0.6))
	var objFriend: RideSound.Other = _nodSound.dicOthers.get(nodFriend.get_instance_id())
	_expect(arrFar[0].x > arrFar[0].y + 6.0 and arrFar[1].y > arrFar[1].x + 6.0, "8 m to the left %.1f dB left and %.1f right, 8 m to the right %.1f and %.1f" % [arrFar[0].x, arrFar[0].y, arrFar[1].x, arrFar[1].y])
	_expect(arrFar[1].y > -35.0 and arrFar[1].y - arrFar[2].y > 8.0 and arrFar[2].y - arrFar[3].y > 8.0 and arrFar[3].y - arrFar[4].y > 12.0, "fades quickly: 8 m %.1f dB, 16 m %.1f, 32 m %.1f, 100 m %.1f" % [arrFar[1].y, arrFar[2].y, arrFar[3].y, arrFar[4].y])
	_expect(objFriend == null and arrFar[5].y == -200.0, "nothing from 230 m")
	await _hold_friend(nodFriend, 8.0, 0.3)
	objFriend = _nodSound.dicOthers.get(nodFriend.get_instance_id())
	_expect(objFriend != null and objFriend.objVoice.resEngine == _nodSound.engine_of(MotorbikeController.Class.SPORTBIKE), "with the engine of the friend's bike")
	nodFriend.enmClass = MotorbikeController.Class.SIDECAR
	await _hold_friend(nodFriend, 8.0, 0.3)
	objFriend = _nodSound.dicOthers.get(nodFriend.get_instance_id())
	_expect(_nodSound.dicOthers.size() == 1 and objFriend.objVoice.resEngine == _nodSound.engine_of(MotorbikeController.Class.SIDECAR), "and of another one after a change")
	await _hold_friend(nodFriend, 8.0, 0.3, LiveRider.INT_PAUSED)
	_expect(_nodSound.dicOthers.is_empty(), "quiet when the friend has paused")
	await _hold_friend(nodFriend, 8.0, 0.3)
	paused = true
	await _wait(0.3)
	_expect(await _loudest("Master", 0.4) < -60.0, "a friend is not heard while the player has paused")
	paused = false

	nodFriend.enmClass = nodBike.enmClass
	nodFriend.set_process(true)
	var arrRode: Array[Vector4] = [] # when, revs, throttle, gear
	var intNoted: int = 0
	var fltRevsOff: float = 0.0
	var intSameGear: int = 0
	var intSamePull: int = 0
	var intSeen: int = 0
	var intTurns: int = 0
	var intGear: int = 0
	var intStart: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() < intStart + 20000:
		await process_frame
		var intNow: int = Time.get_ticks_msec()
		arrRode.append(Vector4(float(intNow - intStart) * 0.001, nodBike.fltRevs, nodBike.fltThrottle, float(nodBike.intGear)))
		if intNow - intNoted >= 100:
			intNoted = intNow
			nodFriend.hear([LiveRider.pack(intNow, nodBike.nodTerrain.to_world(nodBike.global_position), nodBike.fltHeading, nodBike.model_lean(), 0)] as Array[PackedByteArray])
		objFriend = _nodSound.dicOthers.get(nodFriend.get_instance_id())
		if intNow < intStart + 4000 or objFriend == null or objFriend.objGuess == null:
			continue
		while arrRode.size() > 1 and arrRode[1].x < nodFriend.moment() - float(intStart) * 0.001:
			arrRode.pop_front()
		intSeen += 1
		fltRevsOff += absf(objFriend.objGuess.fltRevs - arrRode[0].y)
		intSameGear += 1 if objFriend.objGuess.intGear == int(arrRode[0].w) else 0
		intSamePull += 1 if absf(objFriend.objGuess.fltThrottle - arrRode[0].z) < 0.35 else 0
		if intGear != 0 and objFriend.objGuess.intGear != intGear:
			intTurns += 1
		intGear = objFriend.objGuess.intGear
	var fltSeen: float = maxf(float(intSeen), 1.0)
	_expect(intSeen > 100 and fltRevsOff / fltSeen < 0.06 and float(intSameGear) / fltSeen > 0.85 and float(intSamePull) / fltSeen > 0.7, "a friend's engine from the way they ride: revs %.3f off, the same gear %.0f%% and throttle %.0f%% of the time, %d gear changes" % [fltRevsOff / fltSeen, 100.0 * float(intSameGear) / fltSeen, 100.0 * float(intSamePull) / fltSeen, intTurns])
	_nodMain.nodLive.dicRiders.erase(99)
	nodFriend.free()
	await _wait(0.3)
	_expect(_nodSound.dicOthers.is_empty() and await _loudest(RideSound.STR_OTHERS, 0.3) < -60.0, "gone with the friend")
	_nodMain.ride_bike(false)
	_nodMain.bolPlaying = false


## Keeps a friend so far to the right of the camera for a while, riding along. Gives back how loud the others are in the left and the right ear (dB).
func _hold_friend(nodFriend: LiveRider, fltRight: float, fltSeconds: float, intHow: int = 0) -> Vector2:
	var vc2Loud: Vector2 = Vector2(-200.0, -200.0)
	var intBus: int = AudioServer.get_bus_index(RideSound.STR_OTHERS)
	var intUntil: int = Time.get_ticks_msec() + roundi(fltSeconds * 1000.0)
	while Time.get_ticks_msec() < intUntil:
		var camNow: Camera3D = root.get_camera_3d()
		var vc3Aside: Vector3 = Vector3(camNow.global_basis.x.x, 0.0, camNow.global_basis.x.z).normalized()
		nodFriend._put(_nodMain.nodTerrain.to_world(camNow.global_position + vc3Aside * fltRight), _nodMain.nodBike.fltHeading, 0.0, _nodMain.nodBike.forward() * 50.0, intHow, 0.016)
		await process_frame
		vc2Loud.x = maxf(vc2Loud.x, AudioServer.get_bus_peak_volume_left_db(intBus, 0))
		vc2Loud.y = maxf(vc2Loud.y, AudioServer.get_bus_peak_volume_right_db(intBus, 0))
	return vc2Loud


func _record(strFolder: String, enmClass: MotorbikeController.Class, fltSeconds: float) -> void:
	var fxTape: AudioEffectRecord = AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, fxTape)
	_nodMain.nodWeather.fltHold = 0.0
	_nodMain.nodWeather.settle()
	_nodMain.choose_bike(enmClass)
	_nodMain.nodBike.fltHelp = 1.0
	_nodMain.ride_bike(true)
	_nodMain.nodBike.bolHeld = true
	_nodMain.bolPlaying = true
	await _wait(0.3)
	fxTape.set_recording_active(true)
	await _wait(1.0)
	_nodMain.nodBike.bolHeld = false
	await _wait(fltSeconds)
	fxTape.set_recording_active(false)
	var strFile: String = strFolder.path_join("ride_%s.wav" % MotorbikeController.ARR_CLASS_NAMES[enmClass].to_lower())
	fxTape.get_recording().save_to_wav(strFile)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	_nodMain.ride_bike(false)
	_nodMain.bolPlaying = false
	print("[sound_check]     %s: at most %.0f mph" % [strFile, _nodMain.nodBike.fltSpeed * ViewHud.FLT_MPH])
