extends SceneTree
## Checks that ground_colour() of the land's settings, which does several things at once to be quick, gives the very same
## numbers as moisture(), ground_extra() and field_cover() one by one, and prints how long both take. Looks all over the
## land and closely along its roads. Exits with code 1 if anything differs.
## godot --headless --path . -s tools/colour_check.gd [-- --place=FILE --free]

const INT_POINTS: int = 40000
const INT_SHOWN: int = 5

var _intBad: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--place="):
			nodMain.strPlacePath = strArg.trim_prefix("--place=")
		elif strArg == "--free":
			nodMain.bolFree = true
	root.add_child(nodMain)
	while nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	if not nodMain.strPlaceFault.is_empty():
		print("[colour_check]   FAIL %s" % nodMain.strPlaceFault)
		quit(1)
		return
	var resLand: IslandSettings = nodMain.nodTerrain.settings.thread_copy() as IslandSettings
	var resPlain: IslandSettings = nodMain.nodTerrain.settings.thread_copy() as IslandSettings
	var rndSpot: RandomNumberGenerator = RandomNumberGenerator.new()
	rndSpot.seed = 1
	var vc2Half: Vector2 = Vector2(IslandMap.FLT_HALF_X, IslandMap.FLT_HALF_Z)
	if resLand is PlaceSettings:
		vc2Half = (nodMain.nodTerrain.settings as PlaceSettings).objPlace.half_size()
	var arrRoads: Array[RoadLine] = nodMain.get_net().arrRoads
	var vc4Spots: PackedVector4Array = PackedVector4Array() # x, z, height, how level.
	for intPoint: int in INT_POINTS:
		var vc2At: Vector2 = Vector2(rndSpot.randf_range(-1.05, 1.05), rndSpot.randf_range(-1.05, 1.05)) * vc2Half
		if intPoint % 2 == 1 and not arrRoads.is_empty():
			var objRoad: RoadLine = arrRoads[rndSpot.randi_range(0, arrRoads.size() - 1)]
			var vc3On: Vector3 = objRoad.vc3Points[rndSpot.randi_range(0, objRoad.vc3Points.size() - 1)]
			vc2At = Vector2(vc3On.x, vc3On.z) + Vector2.from_angle(rndSpot.randf() * TAU) * rndSpot.randf_range(0.0, 30.0)
		vc4Spots.append(Vector4(vc2At.x, vc2At.y, resLand.height(vc2At.x, vc2At.y), rndSpot.randf_range(0.7, 1.0) if intPoint % 4 == 0 else 1.0))
	for bolFields: bool in [true, false]:
		var intStart: int = Time.get_ticks_usec()
		var colQuick: PackedColorArray = PackedColorArray()
		for vc4At: Vector4 in vc4Spots:
			colQuick.append(resLand.ground_colour(vc4At.x, vc4At.y, vc4At.z, vc4At.w, bolFields))
		var intQuick: int = Time.get_ticks_usec() - intStart
		intStart = Time.get_ticks_usec()
		var colPlain: PackedColorArray = PackedColorArray()
		for vc4At: Vector4 in vc4Spots:
			var fltMoist: float = resPlain.moisture(vc4At.x, vc4At.y)
			colPlain.append(Color(fltMoist, NoiseTerrain.forest_cover(resPlain, fltMoist, vc4At.z, vc4At.w), resPlain.ground_extra(vc4At.x, vc4At.y),
					resPlain.field_cover(vc4At.x, vc4At.y, vc4At.z, vc4At.w) if bolFields else 1.0))
		var intPlain: int = Time.get_ticks_usec() - intStart
		var intOff: int = 0
		var dicSeen: Dictionary[Color, bool] = {}
		for intPoint: int in colPlain.size():
			dicSeen[colPlain[intPoint]] = true
			if colPlain[intPoint] != colQuick[intPoint]:
				intOff += 1
				if intOff <= INT_SHOWN:
					print("[colour_check]        %s: %s, should be %s" % [vc4Spots[intPoint], colQuick[intPoint], colPlain[intPoint]])
		_intBad += intOff
		print("[colour_check]   %s %s, %s fields: %d of %d points differ (%d kinds of ground), %.1f instead of %.1f us each" % ["ok  " if intOff == 0 else "FAIL",
				resLand.land_name() if not resLand is PlaceSettings else nodMain.nodTerrain.settings.land_name(), "with" if bolFields else "without", intOff, INT_POINTS, dicSeen.size(),
				float(intQuick) / float(INT_POINTS), float(intPlain) / float(INT_POINTS)])
	nodMain.free()
	quit(1 if _intBad > 0 else 0)
