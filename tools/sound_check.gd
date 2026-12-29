extends SceneTree
## Listens to the game: every engine's files, and then a ride, with what should be heard and what not. It runs in real time, about
## 50 seconds.
## godot --headless --path . -s tools/sound_check.gd -- [--out=FOLDER --class=0 --seconds=30 --only=ride]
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
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--out="):
			strOut = strArg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(strOut)
		elif strArg.begins_with("--class="):
			intClass = int(strArg.trim_prefix("--class="))
		elif strArg.begins_with("--seconds="):
			fltSeconds = float(strArg.trim_prefix("--seconds="))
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
		_check_engines()
		await _check_ride()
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
		_expect(resEngine != null, "%s has an engine" % strName)
		if resEngine == null:
			continue
		var arrOn: Array[EngineSound.Loop] = resEngine.loops(true)
		var fltBent: float = 0.0
		for intLoop: int in arrOn.size() - 1:
			fltBent = maxf(fltBent, arrOn[intLoop + 1].fltRpm / arrOn[intLoop].fltRpm)
		_expect(not arrOn.is_empty(), "%s: %d sounds pulling, %d with the throttle shut, at most %.2f times apart" % [strName, arrOn.size(), resEngine.loops(false).size(), fltBent])


func _wait(fltSeconds: float) -> void:
	await create_timer(fltSeconds).timeout


## The loudest there is on a bus over some time (dB).
func _loudest(strBus: String, fltSeconds: float) -> float:
	var fltMost: float = -200.0
	var intUntil: int = Time.get_ticks_msec() + roundi(fltSeconds * 1000.0)
	while Time.get_ticks_msec() < intUntil:
		await process_frame
		fltMost = maxf(fltMost, AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index(strBus), 0))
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
	_expect(_nodSound.dicRivals.size() == 1 and await _loudest("Engine", 0.3) > -50.0, "a rival's engine near by")
	nodBike.arrOthers.clear()
	nodRival.free()
	await _wait(0.2)
	_expect(_nodSound.dicRivals.is_empty() and await _loudest("Engine", 0.3) < -60.0, "gone with the rival")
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
