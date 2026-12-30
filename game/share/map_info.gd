class_name MapInfo
extends RefCounted
## What a menu shows of a map without loading it: its name, a picture from above, its size and its routes. For a map file it is
## what the server said when it came (a .info file made by JyveAFK/NoisyMapMaker, whose FORMAT.md says what is in one), or else
## is worked out from the file once; for an island it is worked out when that island is made or loaded. All of it is kept in
## user://map_info, and made again if a file is lost or out of date.
##
## Drop it in: call the static functions. of_place() and of_island() give what is known now, empty if nothing is;
## make_place() and make_island() work it out on another thread. MapPicture draws one.

## Such a dictionary, always checked by read(): "title", "about", "news", "based_on", "made" (Strings), "wide" and "long" (m, of the
## picture), "land" (Vector2, the size to tell, m), "free" (every street is there to ride), "island" (there is only sea beyond the picture), "routes" ({"name", "miles", "line"
## (PackedVector2Array, metres from the middle)}) and "picture" (Texture2D or null).
const STR_FOLDER: String = "user://map_info"
## No more routes and points of one than this are shown.
const INT_MOST_ROUTES: int = 40
const INT_MOST_POINTS: int = 4000
## Points of a route this far apart (m) are plenty, and a picture this many pixels long.
const FLT_APART: float = 32.0
const INT_PICTURE: int = 640
## Sea shown round an island (m).
const FLT_ROUND: float = 700.0

const VC2_HALF: Vector2 = Vector2(IslandMap.FLT_HALF_X, IslandMap.FLT_HALF_Z)
## Of each style in LandStyle.
const ARR_ABOUT: Array[String] = [
	"A made-up island with a mountain, moorland, villages and a bay town.",
	"A made-up round lake among the hills, with villages by the water and up on the moor, and an island to ride to.",
	"A made-up long lake in a deep valley, with roads along the water and over the hills, a bridge at the narrows and an island to ride over.",
]

const COL_SEA: Color = Color(0.16, 0.33, 0.42)
const COL_SHALLOW: Color = Color(0.24, 0.46, 0.52)
const COL_BEACH: Color = Color(0.76, 0.7, 0.52)
const COL_LOW: Color = Color(0.36, 0.49, 0.27)
const COL_HIGH: Color = Color(0.5, 0.43, 0.32)

## What is being worked out now, so that nobody else begins on it too.
static var _dicBusy: Dictionary[String, bool] = {}


# ---------------------------------------------------------------- what is known

static func of_place(strFile: String) -> Dictionary:
	return _kept(strFile, _place_stamp(strFile), PlaceMap.title_of(strFile))


static func of_island(intSeed: int) -> Dictionary:
	var dicInfo: Dictionary = _kept(_island_key(intSeed), _island_stamp(intSeed), "")
	if not dicInfo.is_empty():
		dicInfo.title = IslandList.title_of(intSeed)
	return dicInfo


## The names of the routes of a seed, in the order that RoadNet has them, without loading anything.
static func names_of(intSeed: int) -> Array[String]:
	if LandStyle.is_lake(intSeed):
		return LakePlanner.lap_names(LandStyle.style_of(intSeed) == LandStyle.Style.LONG_LAKE)
	var arrOut: Array[String] = []
	for arrPlan: Array in RoadNet.ARR_ROUTES:
		arrOut.append(str(arrPlan[0]))
	return arrOut


## For an island nobody has made yet: only what is true of all of them.
static func bare_island(intSeed: int) -> Dictionary:
	var arrRoutes: Array[Dictionary] = []
	for strName: String in names_of(intSeed):
		arrRoutes.append({"name": strName, "miles": 0.0, "line": PackedVector2Array()})
	var dicInfo: Dictionary = read("", IslandList.title_of(intSeed))
	dicInfo.free = true
	dicInfo.routes = arrRoutes
	return dicInfo


## And for a map file that nothing is known of yet.
static func bare_place(strFile: String) -> Dictionary:
	return read("", PlaceMap.title_of(strFile))


static func _kept(strKey: String, strStamp: String, strElse: String) -> Dictionary:
	var strPath: String = _path(strKey)
	if not FileAccess.file_exists(strPath):
		return {}
	var strText: String = FileAccess.get_file_as_string(strPath)
	var intLine: int = strText.find("\n")
	return read(strText.substr(intLine + 1), strElse) if intLine > 0 and strText.left(intLine) == strStamp else {}


## Keeps what the server said of this map file, now that it is here.
static func keep(strFile: String, strJson: String) -> void:
	if read(strJson, "").routes.is_empty(): # It says nothing much: the file itself will tell.
		forget(strFile)
	else:
		_write(strFile, _place_stamp(strFile), strJson)


static func forget(strKey: String) -> void:
	if FileAccess.file_exists(_path(strKey)):
		DirAccess.remove_absolute(_path(strKey))


static func forget_island(intSeed: int) -> void:
	forget(_island_key(intSeed))


static func _path(strKey: String) -> String:
	return STR_FOLDER.path_join(strKey + ".info")


## Which version of the file it was worked out from. The first line of what is kept.
static func _place_stamp(strFile: String) -> String:
	var strPath: String = PlaceMap.STR_FOLDER.path_join(strFile)
	return "%d %d" % [FileAccess.get_modified_time(strPath), FileAccess.get_size(strPath)] if FileAccess.file_exists(strPath) else "gone"


static func _island_key(intSeed: int) -> String:
	return "island_%d" % intSeed


static func _island_stamp(intSeed: int) -> String:
	var strStamp: String = "%d %d %d" % [IslandSettings.INT_VERSION, RoadNet.INT_VERSION, RoadNet.INT_FAULTS_VERSION]
	return strStamp + " %d" % LakeSettings.INT_LAKE_VERSION if LandStyle.is_lake(intSeed) else strStamp


static func _write(strKey: String, strStamp: String, strJson: String) -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	var objFile: FileAccess = FileAccess.open(_path(strKey), FileAccess.WRITE)
	if objFile != null:
		objFile.store_string(strStamp + "\n" + strJson)
		objFile.close()


# ---------------------------------------------------------------- reading one

## Takes only what makes sense. strElse is its title if it has none.
static func read(strJson: String, strElse: String) -> Dictionary:
	var objJson: JSON = JSON.new() # (Unlike parse_string() it is quiet about nonsense.)
	var dicInfo: Dictionary = objJson.data if objJson.parse(strJson) == OK and objJson.data is Dictionary else {}
	var arrRoutes: Array[Dictionary] = []
	var strNames: PackedStringArray = PackedStringArray()
	if dicInfo.get("routes") is Array:
		for varRoute: Variant in (dicInfo.routes as Array).slice(0, INT_MOST_ROUTES):
			if varRoute is Dictionary:
				# (As they are called once the map is loaded.)
				var strRoute: String = PlacePlanner.route_name(_text(varRoute, "name", 80), strNames)
				strNames.append(strRoute.to_lower())
				arrRoutes.append({"name": strRoute, "miles": _number(varRoute, "miles"), "line": _line((varRoute as Dictionary).get("line"))})
	var strTitle: String = _text(dicInfo, "name", 80)
	var vc2Size: Vector2 = Vector2(_number(dicInfo, "wide"), _number(dicInfo, "long"))
	var vc2Land: Vector2 = Vector2(_number(dicInfo, "land_wide"), _number(dicInfo, "land_long"))
	return {
		"title": strTitle if not strTitle.is_empty() else strElse, "about": _text(dicInfo, "about", 600), "news": _text(dicInfo, "news", 300),
		"based_on": _text(dicInfo, "based_on", 120), "made": _text(dicInfo, "made", 20), "wide": vc2Size.x, "long": vc2Size.y,
		"land": vc2Land if vc2Land.x > 0.0 and vc2Land.y > 0.0 else vc2Size, "free": dicInfo.get("free") is bool and bool(dicInfo.free),
		"island": dicInfo.get("island") is bool and bool(dicInfo.island),
		"routes": arrRoutes, "picture": _picture(dicInfo.get("picture")),
	}


static func _text(dicFrom: Dictionary, strKey: String, intMost: int) -> String:
	return (dicFrom[strKey] as String).strip_edges().left(intMost) if dicFrom.get(strKey) is String else ""


static func _number(dicFrom: Dictionary, strKey: String) -> float:
	return maxf(float(dicFrom[strKey]), 0.0) if dicFrom.get(strKey) is float and is_finite(float(dicFrom[strKey])) else 0.0


static func _line(varLine: Variant) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	if varLine is Array:
		var arrLine: Array = varLine
		for intAt: int in range(0, mini(arrLine.size() - 1, INT_MOST_POINTS * 2), 2):
			if arrLine[intAt] is float and arrLine[intAt + 1] is float:
				vc2Out.append(Vector2(float(arrLine[intAt]), float(arrLine[intAt + 1])))
	return vc2Out


## A JPG, or a PNG.
static func _picture(varData: Variant) -> Texture2D:
	if not varData is String or (varData as String).is_empty():
		return null
	var bytData: PackedByteArray = Marshalls.base64_to_raw(varData as String)
	if bytData.size() < 8:
		return null
	var imgLand: Image = Image.new()
	var errRead: Error = ERR_FILE_UNRECOGNIZED
	if bytData[0] == 0xFF and bytData[1] == 0xD8:
		errRead = imgLand.load_jpg_from_buffer(bytData)
	elif bytData[0] == 0x89 and bytData[1] == 0x50:
		errRead = imgLand.load_png_from_buffer(bytData)
	if errRead != OK:
		return null
	imgLand.generate_mipmaps() # (It is also shown very small.)
	return ImageTexture.create_from_image(imgLand)


# ---------------------------------------------------------------- its words

## "17 by 49 km".
static func size_text(dicInfo: Dictionary) -> String:
	var vc2Land: Vector2 = (dicInfo.land as Vector2) / 1000.0
	return "" if vc2Land.x <= 0.0 else "%.0f by %.0f km" % [vc2Land.x, vc2Land.y] if minf(vc2Land.x, vc2Land.y) >= 9.5 else "%.1f by %.1f km" % [vc2Land.x, vc2Land.y]


static func count_text(dicInfo: Dictionary) -> String:
	var intCount: int = (dicInfo.routes as Array).size()
	return "no routes" if intCount == 0 else "1 route" if intCount == 1 else "%d routes" % intCount


## "8 routes, 8.2 to 55.9 miles".
static func routes_text(dicInfo: Dictionary) -> String:
	var fltLeast: float = INF
	var fltMost: float = 0.0
	for dicRoute: Dictionary in dicInfo.routes:
		fltLeast = minf(fltLeast, float(dicRoute.miles))
		fltMost = maxf(fltMost, float(dicRoute.miles))
	if fltMost <= 0.0:
		return count_text(dicInfo)
	return "%s, %.1f miles" % [count_text(dicInfo), fltMost] if (dicInfo.routes as Array).size() == 1 else "%s, %.1f to %.1f miles" % [count_text(dicInfo), fltLeast, fltMost]


# ---------------------------------------------------------------- making one

## Works out what is not known yet of this map file and keeps it. Gives back the same as of_place().
static func make_place(strFile: String) -> Dictionary:
	await _until_free(strFile)
	var dicInfo: Dictionary = of_place(strFile)
	if not dicInfo.is_empty():
		return dicInfo
	_dicBusy[strFile] = true
	await _on_thread(_make_place.bind(strFile, _place_stamp(strFile)))
	_dicBusy.erase(strFile)
	return of_place(strFile)


## The same for an island whose land and roads are there.
static func make_island(resIsland: IslandSettings) -> Dictionary:
	var strKey: String = _island_key(resIsland.seed)
	await _until_free(strKey)
	var dicInfo: Dictionary = of_island(resIsland.seed)
	if not dicInfo.is_empty() or resIsland.objRoads == null:
		return dicInfo
	_dicBusy[strKey] = true
	var arrLines: Array[Dictionary] = []
	for objRoute: RoadRoute in resIsland.objRoads.arrRoutes:
		arrLines.append({"name": objRoute.strName, "miles": objRoute.length() / RouteMap.FLT_MILE, "points": objRoute.vc3Points})
	await _on_thread(_make_island.bind(resIsland.seed, resIsland.land_heights(), resIsland.sea_level, arrLines, (resIsland as LakeSettings).recLake if resIsland is LakeSettings else Rect2()))
	_dicBusy.erase(strKey)
	return of_island(resIsland.seed)


static func _until_free(strKey: String) -> void:
	while _dicBusy.has(strKey):
		await (Engine.get_main_loop() as SceneTree).process_frame


static func _on_thread(cbWork: Callable) -> void:
	var intTask: int = WorkerThreadPool.add_task(cbWork, false, "Map info")
	while not WorkerThreadPool.is_task_completed(intTask):
		await (Engine.get_main_loop() as SceneTree).process_frame
	WorkerThreadPool.wait_for_task_completion(intTask)


## Runs on a worker thread. A file that is no good gets a name and nothing else, so that nobody tries again.
static func _make_place(strFile: String, strStamp: String) -> void:
	var dicOut: Dictionary = {}
	var zipFile: ZIPReader = ZIPReader.new()
	if zipFile.open(PlaceMap.STR_FOLDER.path_join(strFile)) == OK and zipFile.file_exists("map.json"):
		var varAbout: Variant = JSON.parse_string(zipFile.read_file("map.json").get_string_from_utf8())
		var dicAbout: Dictionary = varAbout if varAbout is Dictionary else {}
		var intWide: int = int(_number(dicAbout, "wide"))
		var intLong: int = int(_number(dicAbout, "long"))
		var fltStep: float = _number(dicAbout, "step")
		for strKey: String in ["name", "about", "based_on"]:
			dicOut[strKey] = _text(dicAbout, strKey, 600)
		dicOut["free"] = zipFile.file_exists("streets.json") and zipFile.file_exists("streets")
		dicOut["wide"] = float(intWide - 1) * fltStep
		dicOut["long"] = float(intLong - 1) * fltStep
		if dicAbout.has("course") and PlacePlanner.fault(dicAbout.course).is_empty():
			dicOut["routes"] = _course_routes(dicAbout.course)
		if intWide > 1 and intLong > 1 and intWide <= PlaceMap.INT_MOST_POINTS and intLong <= PlaceMap.INT_MOST_POINTS and intWide * intLong <= PlaceMap.INT_MOST_POINTS and fltStep > 0.0 and zipFile.file_exists("heights"):
			var intHeights: PackedInt32Array = zipFile.read_file("heights").to_int32_array()
			var fltUnit: float = _number(dicAbout, "unit")
			if intHeights.size() == intWide * intLong and fltUnit > 0.0:
				# (Below 0 is fine for these two, which _number() does not let through.)
				var fltLowest: float = float(dicAbout.lowest) if dicAbout.get("lowest") is float else 0.0
				var fltSea: float = float(dicAbout.sea) if dicAbout.get("sea") is float else 0.0
				dicOut["picture"] = _to_text(_draw(intHeights, intWide, Rect2i(0, 0, intWide, intLong), fltStep, fltUnit, (fltSea - fltLowest) / fltUnit, 0.0)) # (Real land may be low far inland.)
	_write(strFile, strStamp, JSON.stringify(dicOut))


static func _course_routes(dicCourse: Dictionary) -> Array[Dictionary]:
	var arrOut: Array[Dictionary] = []
	for dicRoute: Dictionary in dicCourse.routes as Array:
		var vc2Line: PackedVector2Array = PackedVector2Array()
		var fltLong: float = 0.0
		for varRoad: Variant in dicRoute.roads as Array:
			var intRoad: int = int(varRoad)
			var arrLine: Array = dicCourse.roads[intRoad if intRoad >= 0 else -intRoad - 1].line
			var vc2Road: PackedVector2Array = PackedVector2Array()
			for intAt: int in range(0, arrLine.size(), 3):
				vc2Road.append(Vector2(float(arrLine[intAt]), float(arrLine[intAt + 2])))
			if intRoad < 0:
				vc2Road.reverse()
			vc2Line.append_array(vc2Road)
		for intAt: int in vc2Line.size():
			fltLong += vc2Line[intAt].distance_to(vc2Line[(intAt + 1) % vc2Line.size()])
		arrOut.append({"name": str(dicRoute.name), "miles": snappedf(fltLong / RouteMap.FLT_MILE, 0.1), "line": _thin(vc2Line)})
	return arrOut


## Runs on a worker thread.
static func _make_island(intSeed: int, intHeights: PackedInt32Array, fltSea: float, arrLines: Array[Dictionary], recLake: Rect2) -> void:
	var arrRoutes: Array[Dictionary] = []
	for dicLine: Dictionary in arrLines:
		var vc2Line: PackedVector2Array = PackedVector2Array()
		for vc3Point: Vector3 in dicLine.points as PackedVector3Array:
			vc2Line.append(Vector2(vc3Point.x, vc3Point.z))
		arrRoutes.append({"name": dicLine.name, "miles": snappedf(float(dicLine.miles), 0.01), "line": _thin(vc2Line)})
	var fltSeaAt: float = (fltSea - IslandMap.FLT_LOWEST) / IslandMap.FLT_UNIT
	# How far the land reaches, looked at every few points.
	var vc2iFrom: Vector2i = Vector2i(IslandMap.INT_WIDE, IslandMap.INT_LONG)
	var vc2iTo: Vector2i = Vector2i.ZERO
	if recLake.has_area(): # The other way round: how far the lake does, and the roads round it.
		vc2iFrom = Vector2i(((recLake.position + VC2_HALF) / IslandMap.FLT_STEP).floor())
		vc2iTo = Vector2i(((recLake.end + VC2_HALF) / IslandMap.FLT_STEP).ceil())
		for dicRoute: Dictionary in arrRoutes:
			for intAt: int in range(0, (dicRoute.line as Array[int]).size(), 2):
				var vc2iAt: Vector2i = Vector2i(((Vector2(float(dicRoute.line[intAt]), float(dicRoute.line[intAt + 1])) + VC2_HALF) / IslandMap.FLT_STEP).floor())
				vc2iFrom = vc2iFrom.min(vc2iAt)
				vc2iTo = vc2iTo.max(vc2iAt)
	for intV: int in range(0, IslandMap.INT_LONG if not recLake.has_area() else 0, 8):
		for intU: int in range(0, IslandMap.INT_WIDE, 8):
			if float(intHeights[intV * IslandMap.INT_WIDE + intU]) > fltSeaAt:
				vc2iFrom = Vector2i(mini(vc2iFrom.x, intU), mini(vc2iFrom.y, intV))
				vc2iTo = Vector2i(maxi(vc2iTo.x, intU), maxi(vc2iTo.y, intV))
	var vc2iAll: Vector2i = Vector2i(IslandMap.INT_WIDE, IslandMap.INT_LONG)
	# The picture keeps the island's middle in its own.
	var vc2iRound: Vector2i = Vector2i.ONE * int(FLT_ROUND / IslandMap.FLT_STEP)
	var vc2iOff: Vector2i = (vc2iFrom.min(vc2iAll - Vector2i.ONE - vc2iTo) - vc2iRound).max(Vector2i.ZERO)
	var reciPart: Rect2i = Rect2i(vc2iOff, vc2iAll - vc2iOff * 2)
	var vc2Land: Vector2 = Vector2(vc2iTo - vc2iFrom) * IslandMap.FLT_STEP if not recLake.has_area() else recLake.size
	var vc2Size: Vector2 = Vector2(reciPart.size - Vector2i.ONE) * IslandMap.FLT_STEP
	_write(_island_key(intSeed), _island_stamp(intSeed), JSON.stringify({
		"name": "", "about": ARR_ABOUT[LandStyle.style_of(intSeed)], "wide": vc2Size.x, "long": vc2Size.y,
		"land_wide": vc2Land.x, "land_long": vc2Land.y, "free": true, "island": not recLake.has_area(), "routes": arrRoutes,
		"picture": _to_text(_draw(intHeights, IslandMap.INT_WIDE, reciPart, IslandMap.FLT_STEP, IslandMap.FLT_UNIT, fltSeaAt, 3.0)),
	}))


static func _thin(vc2Line: PackedVector2Array) -> Array[int]:
	var arrOut: Array[int] = []
	var vc2Last: Vector2 = Vector2.INF
	for vc2Point: Vector2 in vc2Line:
		if vc2Last == Vector2.INF or vc2Point.distance_to(vc2Last) >= FLT_APART:
			vc2Last = vc2Point
			arrOut.append_array([roundi(vc2Point.x), roundi(vc2Point.y)])
	if arrOut.size() >= 4: # Round to the start again.
		arrOut.append_array([arrOut[0], arrOut[1]])
	return arrOut


## This part of a grid of heights from above, lit from the north-west. fltSeaAt is the sea's height as the grid counts; land less than
## fltBeach above it (m) is sand.
static func _draw(intHeights: PackedInt32Array, intWide: int, reciPart: Rect2i, fltStep: float, fltUnit: float, fltSeaAt: float, fltBeach: float) -> Image:
	var intSkip: int = maxi(ceili(float(maxi(reciPart.size.x, reciPart.size.y)) / float(INT_PICTURE)), 1)
	@warning_ignore("integer_division") # Whole pixels: rounding down is meant.
	var vc2iSize: Vector2i = (reciPart.size / intSkip).max(Vector2i.ONE)
	var bytOut: PackedByteArray = PackedByteArray()
	bytOut.resize(vc2iSize.x * vc2iSize.y * 3)
	var fltApart: float = fltStep * float(intSkip)
	var intTo: int = 0
	for intV: int in vc2iSize.y:
		var intRow: int = (reciPart.position.y + intV * intSkip) * intWide + reciPart.position.x
		var intAbove: int = intRow - intSkip * intWide if intV > 0 else intRow
		for intU: int in vc2iSize.x:
			var intAt: int = intRow + intU * intSkip
			var fltHigh: float = (float(intHeights[intAt]) - fltSeaAt) * fltUnit
			var colHere: Color = COL_SEA.lerp(COL_SHALLOW, clampf(1.0 + fltHigh / 25.0, 0.0, 1.0))
			if fltHigh > 0.0:
				var fltWest: float = float(intHeights[intAt] - intHeights[intAt - intSkip if intU > 0 else intAt]) * fltUnit / fltApart
				var fltNorth: float = float(intHeights[intAt] - intHeights[intAbove + intU * intSkip]) * fltUnit / fltApart
				colHere = COL_BEACH if fltHigh < fltBeach else COL_LOW.lerp(COL_HIGH, clampf(fltHigh / 420.0, 0.0, 1.0))
				colHere = colHere * clampf(1.0 + (fltWest + fltNorth) * 1.6, 0.5, 1.5)
			bytOut[intTo] = clampi(roundi(colHere.r * 255.0), 0, 255)
			bytOut[intTo + 1] = clampi(roundi(colHere.g * 255.0), 0, 255)
			bytOut[intTo + 2] = clampi(roundi(colHere.b * 255.0), 0, 255)
			intTo += 3
	return Image.create_from_data(vc2iSize.x, vc2iSize.y, false, Image.FORMAT_RGB8, bytOut)


static func _to_text(imgLand: Image) -> String:
	var bytData: PackedByteArray = imgLand.save_jpg_to_buffer(0.85)
	return Marshalls.raw_to_base64(bytData if not bytData.is_empty() else imgLand.save_png_to_buffer())
