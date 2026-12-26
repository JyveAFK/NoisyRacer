extends SceneTree
## Checks the island for one or more seeds, without a display: one piece of land inside the map, a
## mountain of about the right height, the sea in sight from the mountain view, flat ground for the
## town, and the saved map (same heights when loaded, ignored when damaged or for other settings).
## Exits with code 1 if anything fails. --picture=FOLDER also draws a small map of each seed, and
## --shape-only leaves out the saved map (to run several seeds side by side).
## Uses its own files in user://maps, for seeds from 900001 up, and removes them afterwards.
## godot --headless --path . -s tools/island_check.gd [-- --seeds=1,2,3 --picture=FOLDER --shape-only]

const INT_TEST_SEED: int = 900001
const FLT_LOOK_STEP: float = 80.0

var _intFailed: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	var intSeeds: PackedInt32Array = PackedInt32Array([1])
	var strPicture: String = ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seeds="):
			intSeeds.clear()
			for strSeed: String in strArg.trim_prefix("--seeds=").split(","):
				intSeeds.append(int(strSeed))
		elif strArg.begins_with("--picture="):
			strPicture = strArg.trim_prefix("--picture=")
	for intSeed: int in intSeeds:
		await _check_shape(intSeed, strPicture)
	if not OS.get_cmdline_user_args().has("--shape-only"):
		await _check_saving()
	print("[island_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _settings(intSeed: int, bolSave: bool) -> IslandSettings:
	var resIsland: IslandSettings = (load("res://game/island/island.tres") as IslandSettings).duplicate() as IslandSettings
	resIsland.seed = intSeed
	resIsland.bolSaveMap = bolSave
	return resIsland


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[island_check]   %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1


func _check_shape(intSeed: int, strPicture: String) -> void:
	print("[island_check] seed %d" % intSeed)
	var resIsland: IslandSettings = _settings(intSeed, false)
	await resIsland.prepare()
	var intWide: int = int(IslandMap.FLT_HALF_X * 2.0 / FLT_LOOK_STEP) + 1
	var intLong: int = int(IslandMap.FLT_HALF_Z * 2.0 / FLT_LOOK_STEP) + 1
	var fltHeights: PackedFloat32Array = PackedFloat32Array()
	var fltTop: float = -INF
	var vc2Top: Vector2 = Vector2.ZERO
	var intLand: int = 0
	var bolEdgeDry: bool = false
	for intV: int in intLong:
		for intU: int in intWide:
			var vc2At: Vector2 = Vector2(float(intU) * FLT_LOOK_STEP - IslandMap.FLT_HALF_X, float(intV) * FLT_LOOK_STEP - IslandMap.FLT_HALF_Z)
			var fltH: float = resIsland.height(vc2At.x, vc2At.y)
			fltHeights.append(fltH)
			if fltH > 0.0:
				intLand += 1
				if intU == 0 or intV == 0 or intU == intWide - 1 or intV == intLong - 1:
					bolEdgeDry = true
			if fltH > fltTop:
				fltTop = fltH
				vc2Top = vc2At
	if strPicture != "":
		_draw(resIsland, fltHeights, intWide, intLong, strPicture.path_join("island_%d.png" % intSeed))
	var fltArea: float = float(intLand) * FLT_LOOK_STEP * FLT_LOOK_STEP / 1000000.0
	var intMain: int = _flood(fltHeights, intWide, intLong, resIsland.vc2Peak)
	_expect(not bolEdgeDry, "sea all round the edge of the map")
	_expect(float(intMain) > float(intLand) * 0.97, "one main island: %.1f%% of %.0f square km" % [100.0 * float(intMain) / float(maxi(intLand, 1)), fltArea])
	_expect(fltArea > 480.0 and fltArea < 680.0, "about the Isle of Man's size (572 square km)")
	# The plain is low, and the hills part at the valley.
	var fltPlain: float = -INF
	var fltPass: float = INF
	for intStep: int in 81:
		var fltAcross: float = (float(intStep) - 40.0) * 100.0
		var vc2Plain: Vector2 = Vector2(fltAcross, resIsland.fltPeakAlong - 10000.0).rotated(resIsland.fltTilt)
		fltPlain = maxf(fltPlain, resIsland.height(vc2Plain.x, vc2Plain.y))
	for intStep: int in 61:
		var vc2Pass: Vector2 = Vector2(0.0, resIsland.fltValleyAlong + (float(intStep) - 30.0) * 100.0).rotated(resIsland.fltTilt)
		fltPass = minf(fltPass, resIsland.height(vc2Pass.x, vc2Pass.y))
	_expect(fltPlain < 90.0, "the northern plain is below %.0f m" % fltPlain)
	_expect(fltPass < 130.0 and fltPass > 0.0, "the central valley's floor is at %.0f m" % fltPass)
	_expect(fltTop > resIsland.fltPeakHeight * 0.85 and fltTop < resIsland.fltPeakHeight * 1.35, "highest ground %.0f m, %.0f m from the mountain's middle" % [fltTop, vc2Top.distance_to(resIsland.vc2Peak)])
	_expect(vc2Top.distance_to(resIsland.vc2Peak) < 1500.0, "and it is the mountain")
	_expect(resIsland.height(resIsland.vc2Bay.x, resIsland.vc2Bay.y) < -5.0, "the bay is water")
	# From the mountain view: how much of the beach and the town land is in sight?
	var arrTown: Array[Vector2] = resIsland.town_points()
	var intSeen: int = 0
	for vc2Spot: Vector2 in arrTown:
		if resIsland.can_see(resIsland.vc2View, 6.0, vc2Spot):
			intSeen += 1
	_expect(float(intSeen) >= float(arrTown.size()) * 0.7, "%d of %d spots round the bay in sight from the mountain view (%.0f m up)" % [intSeen, arrTown.size(), resIsland.height(resIsland.vc2View.x, resIsland.vc2View.y)])
	# Gentle land for the town, behind the beach on the mountain's side.
	var vc2In: Vector2 = (resIsland.vc2Peak - resIsland.vc2Bay).normalized()
	var intGentle: int = 0
	var intSpots: int = 0
	for intOut: int in 9:
		for intSide: int in 13:
			var vc2At: Vector2 = resIsland.vc2Bay + vc2In.rotated((float(intSide) - 6.0) * 0.1) * (resIsland.fltBayRadius + 250.0 + float(intOut) * 100.0)
			var fltAcross: float = (resIsland.height(vc2At.x + 20.0, vc2At.y) - resIsland.height(vc2At.x - 20.0, vc2At.y)) / 40.0
			var fltAlong: float = (resIsland.height(vc2At.x, vc2At.y + 20.0) - resIsland.height(vc2At.x, vc2At.y - 20.0)) / 40.0
			intSpots += 1
			if Vector2(fltAcross, fltAlong).length() < 0.1:
				intGentle += 1
	_expect(float(intGentle) >= float(intSpots) * 0.8, "%.0f%% of the town land is gentler than 1 in 10" % (100.0 * float(intGentle) / float(intSpots)))


## How many squares of land join up with the one at vc2From.
func _flood(fltHeights: PackedFloat32Array, intWide: int, intLong: int, vc2From: Vector2) -> int:
	var bytSeen: PackedByteArray = PackedByteArray()
	bytSeen.resize(fltHeights.size())
	var intStart: int = roundi((vc2From.y + IslandMap.FLT_HALF_Z) / FLT_LOOK_STEP) * intWide + roundi((vc2From.x + IslandMap.FLT_HALF_X) / FLT_LOOK_STEP)
	var intTodo: PackedInt32Array = PackedInt32Array([intStart])
	bytSeen[intStart] = 1
	var intCount: int = 0
	while not intTodo.is_empty():
		var intAt: int = intTodo[intTodo.size() - 1]
		intTodo.resize(intTodo.size() - 1)
		intCount += 1
		var intU: int = intAt % intWide
		for intNext: int in [intAt - 1 if intU > 0 else -1, intAt + 1 if intU < intWide - 1 else -1, intAt - intWide, intAt + intWide]:
			if intNext >= 0 and intNext < intWide * intLong and bytSeen[intNext] == 0 and fltHeights[intNext] > 0.0:
				bytSeen[intNext] = 1
				intTodo.append(intNext)
	return intCount


func _draw(resIsland: IslandSettings, fltHeights: PackedFloat32Array, intWide: int, intLong: int, strPath: String) -> void:
	var imgMap: Image = Image.create_empty(intWide, intLong, false, Image.FORMAT_RGB8)
	for intV: int in intLong:
		for intU: int in intWide:
			var fltH: float = fltHeights[intV * intWide + intU]
			var fltLight: float = 1.0
			if intU > 0 and intV > 0:
				fltLight = clampf(1.0 + (fltH - fltHeights[(intV - 1) * intWide + intU - 1]) * 0.012, 0.5, 1.5)
			var colAt: Color = Color(0.2, 0.42, 0.5).lerp(Color(0.08, 0.2, 0.34), clampf(-fltH / 60.0, 0.0, 1.0))
			if fltH > 0.0:
				colAt = Color(0.42, 0.55, 0.26).lerp(Color(0.42, 0.33, 0.25), smoothstep(120.0, 260.0, fltH)).lerp(Color(0.8, 0.76, 0.7), smoothstep(300.0, 620.0, fltH)) * fltLight
			imgMap.set_pixel(intU, intV, colAt)
	for vc2Mark: Vector2 in [resIsland.vc2Bay, resIsland.vc2Peak]:
		imgMap.fill_rect(Rect2i(roundi((vc2Mark.x + IslandMap.FLT_HALF_X) / FLT_LOOK_STEP) - 2, roundi((vc2Mark.y + IslandMap.FLT_HALF_Z) / FLT_LOOK_STEP) - 2, 4, 4), Color.RED)
	print("[island_check]   picture %s: %s" % [strPath, error_string(imgMap.save_png(strPath))])


func _check_saving() -> void:
	print("[island_check] saved map")
	var strPath: String = IslandMap.path_for(INT_TEST_SEED)
	DirAccess.remove_absolute(strPath)
	var resFirst: IslandSettings = _settings(INT_TEST_SEED, true)
	await resFirst.prepare()
	_expect(not resFirst.bolMapWasSaved and FileAccess.file_exists(strPath), "made and saved the first time")
	var resSecond: IslandSettings = _settings(INT_TEST_SEED, true)
	await resSecond.prepare()
	_expect(resSecond.bolMapWasSaved, "loaded the second time")
	var fltWorst: float = 0.0
	var fltFromShape: float = 0.0
	var rngSpot: RandomNumberGenerator = RandomNumberGenerator.new()
	rngSpot.seed = 1
	for intSpot: int in 20000:
		var fltX: float = rngSpot.randf_range(-9000.0, 9000.0)
		var fltZ: float = rngSpot.randf_range(-22000.0, 22000.0)
		fltWorst = maxf(fltWorst, absf(resFirst.height(fltX, fltZ) - resSecond.height(fltX, fltZ)))
		fltFromShape = maxf(fltFromShape, absf(resSecond.natural_height(fltX, fltZ) - resSecond.shape_height(fltX, fltZ)))
	_expect(fltWorst == 0.0, "the same heights when loaded")
	_expect(fltFromShape < 3.0, "at most %.2f m from the exact shape, bumps included" % fltFromShape)
	var resOther: IslandSettings = _settings(INT_TEST_SEED, true)
	resOther.fltPeakHeight += 20.0
	await resOther.prepare()
	_expect(not resOther.bolMapWasSaved, "made again when a setting changes")
	var bytFile: PackedByteArray = FileAccess.get_file_as_bytes(strPath)
	bytFile[bytFile.size() >> 1] ^= 0xFF
	var objFile: FileAccess = FileAccess.open(strPath, FileAccess.WRITE)
	objFile.store_buffer(bytFile)
	objFile.close()
	var resDamaged: IslandSettings = _settings(INT_TEST_SEED, true)
	resDamaged.fltPeakHeight += 20.0
	await resDamaged.prepare()
	_expect(not resDamaged.bolMapWasSaved, "made again when the file is damaged")
	DirAccess.remove_absolute(strPath)
	DirAccess.remove_absolute(RoadNet.path_for(INT_TEST_SEED))
	# What the map saves: the time for a million heights, one thread.
	for bolMap: bool in [false, true]:
		var intStart: int = Time.get_ticks_msec()
		var _fltSum: float = 0.0
		for intSpot: int in 300000:
			var fltX: float = float(intSpot % 1000) * 8.0 - 4000.0
			var fltZ: float = float(intSpot) * 0.03 - 4500.0
			_fltSum += resSecond.height(fltX, fltZ) if bolMap else resSecond.shape_height(fltX, fltZ)
		print("[island_check]   %s: %.1f s for a million heights" % ["from the map" if bolMap else "worked out  ", float(Time.get_ticks_msec() - intStart) / 300.0])
