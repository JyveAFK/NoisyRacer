class_name PlaceMap
extends RefCounted
## A map file of a real place (.nrmap), made with the separate tool JyveAFK/NoisyMapMaker, which says
## what is in one (its FORMAT.md). Only read here, never changed. None comes with the game: the player
## makes them, or gets them from a server (MapStore).
##
## Drop it in: put map files in user://places, or hand their bytes to add(). PlaceMap.files() lists them; open() reads
## one, and says in strFault what is wrong with it, if anything. PlaceSettings turns it into land.

const STR_FOLDER: String = "user://places"
const STR_ENDING: String = "nrmap"
## The version of the file this can read.
const INT_FORMAT: int = 1
## More points than this is no map of ours (or would not fit in memory).
const INT_MOST_POINTS: int = 40000000
## And more numbers than this each way for the sand don't fit in a picture.
const INT_MOST_SAND: int = 8192

## No more boats than this, and none shorter or longer (m).
const INT_MOST_WALL: int = 400 # Numbers in a castle's outer wall.
const INT_MOST_BOATS: int = 5000
const VC2_BOATS: Vector2 = Vector2(3.0, 150.0)

var strFault: String = ""
var strName: String = ""
## Such as "Cleethorpes, England": shown with the credits.
var strBasedOn: String = ""
## Where the middle of the map is (degrees north and east), or INF in a file that doesn't say.
var vc2Earth: Vector2 = Vector2.INF
var strWarning: String = ""
var arrCredits: Array[String] = []
## The look of the land: "" for a British one, or see CityLook.
var strLook: String = ""
## The grid of heights: rows from north to south, its middle at 0, 0. Each is fltLowest + number * fltUnit (m).
var intHeights: PackedInt32Array = PackedInt32Array()
## Buildings that have a model of their own (LandmarkMesh): {"kind": what the file calls it, "at": Vector2, "turn": radians}, and for a
## big bridge the sizes "long", "side", "deck" and "high" (see its FORMAT.md). One that the file has a model for has it as "model".
var arrLandmarks: Array[Dictionary] = []
## The file's own models by kind, of landmarks and of buildings: they take the place of the game's. Empty in most files.
var dicModels: Dictionary[String, MapModelMesh.Model] = {}
## What the file calls the kinds of its buildings, in the order of RealHouses.Kind.
var arrBuildingKinds: Array[String] = []
## Which of the buildings are pubs, churches and so on: {"name": String, "box": which of them has the sign}.
var arrPlaces: Array[Dictionary] = []
## Roads and railways on stilts that nobody rides on, for CityWorks to read. Empty in older files, and where there are none.
var arrViaducts: Array = []
## Trees by the roads: x, z and height in centimetres for each, by squares of 100 m.
var intTrees: PackedInt32Array = PackedInt32Array()
## Bus stops: {"name": String, "at": Vector2, "way": which way its buses go (radians from south to east), "shelter": bool}.
var arrStops: Array[Dictionary] = []
## Boats that lie in a harbour (BoatMesh): x, z, which way the bow looks (radians from south to east) and how long it is (m).
## Empty in older files, and where there are none.
var arrBoats: Array[Vector4] = []
## The railway, for RailNet to read. Empty in older files, and where there is none.
var dicRails: Dictionary = {}
## Docks and rivers inside the land, for PlaceWater to read. Empty in older files, and where there are none.
var arrWaters: Array = []
## The buildings, RealHouses.INT_EACH numbers for each box, or empty.
var intBuildings: PackedInt32Array = PackedInt32Array()
## Where there is sand: 0 to 255 every fltSandStep metres, rows from north to south. Empty without beaches.
var bytSand: PackedByteArray = PackedByteArray()
var intSandWide: int = 0
var intSandLong: int = 0
var fltSandStep: float = 0.0
## In a big city, where the ground is paved, in the same way: "wide", "long", "step" and "bytes". Empty in older files.
var dicPaved: Dictionary = {}
var intWide: int = 0
var intLong: int = 0
var fltStep: float = 0.0
var fltLowest: float = 0.0
var fltUnit: float = 0.0
var fltSea: float = 0.0
## Places to look from: {"name": String, "at": Vector2}. The first is the whole map.
var arrViews: Array[Dictionary] = []
## The roads and routes to ride (PlacePlanner reads them), or empty.
var dicCourse: Dictionary = {}
## Every street and small lane, for free riding (PlacePlanner.make_streets() reads them): what the file's streets.json
## says, and the points of all of them: x, height and z in millimetres. Empty in older files, or if not asked for.
var dicStreets: Dictionary = {}
var intStreets: PackedInt32Array = PackedInt32Array()
## The file has them, read or not.
var bolHasStreets: bool = false


## Is this place in Great Britain, Northern Ireland or on the Isle of Man? Roughly: a box round them, without the corners that
## are France or the Republic of Ireland.
func is_british() -> bool:
	if not vc2Earth.is_finite() or vc2Earth.x < 49.8 or vc2Earth.x > 61.0 or vc2Earth.y < -8.2 or vc2Earth.y > 1.8:
		return false
	return not (vc2Earth.x < 51.0 and vc2Earth.y > 1.3) and not (vc2Earth.x > 51.0 and vc2Earth.x < 54.0 and vc2Earth.y < -6.0)


## The names of the map files there are.
static func files() -> Array[String]:
	var arrFiles: Array[String] = []
	if DirAccess.dir_exists_absolute(STR_FOLDER):
		for strFile: String in DirAccess.get_files_at(STR_FOLDER):
			if strFile.get_extension().to_lower() == STR_ENDING:
				arrFiles.append(strFile)
	arrFiles.sort()
	return arrFiles


## How a file is called in a menu.
static func title_of(strFile: String) -> String:
	return strFile.get_basename().replace("-", " ").capitalize()


## What a file says about itself: name, where it is of, whose data it holds and so on. Empty if it is no map file.
## Quick, as it leaves the heights alone.
static func about(strPath: String) -> Dictionary:
	var zipFile: ZIPReader = ZIPReader.new()
	if zipFile.open(strPath) != OK or not zipFile.file_exists("map.json"):
		return {}
	var varAbout: Variant = JSON.parse_string(zipFile.read_file("map.json").get_string_from_utf8())
	return varAbout if varAbout is Dictionary else {}


## Keeps a file the player chose in a browser with the others, in place of one with the same name. Returns what it is
## called there, or "" if it is no map file or can't be kept; then nothing has changed.
static func add(strFrom: String, bytFile: PackedByteArray) -> String:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	# (Phones may give a file another ending.)
	var strBase: String = strFrom.get_file().get_basename().validate_filename()
	var strFile: String = "%s.%s" % [strBase if not strBase.is_empty() else "map", STR_ENDING]
	var strPart: String = STR_FOLDER.path_join(strFile + ".part")
	var objFile: FileAccess = FileAccess.open(strPart, FileAccess.WRITE)
	if objFile == null:
		return ""
	var bolGood: bool = objFile.store_buffer(bytFile)
	objFile.close()
	bolGood = bolGood and about(strPart).has("format") and DirAccess.rename_absolute(strPart, STR_FOLDER.path_join(strFile)) == OK
	if not bolGood:
		DirAccess.remove_absolute(strPart)
	keep(bolGood)
	return strFile if bolGood else ""


static func remove(strFile: String) -> void:
	DirAccess.remove_absolute(STR_FOLDER.path_join(strFile))
	keep()


## A browser has user:// in memory: this has it written to the browser's own storage now. After a new map also ask the browser
## not to clear that by itself when it runs short of room.
static func keep(bolNew: bool = false) -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.force_fs_sync()
	var objStorage: JavaScriptObject = JavaScriptBridge.get_interface("navigator").storage if bolNew else null
	if objStorage != null:
		objStorage.persist()


## bolStreets: with all its streets for free riding, if it has them. Files made before that was possible do not.
static func open(strPath: String, bolStreets: bool = false) -> PlaceMap:
	var objMap: PlaceMap = PlaceMap.new()
	objMap.strFault = objMap._read(strPath, bolStreets)
	return objMap


func _read(strPath: String, bolStreets: bool) -> String:
	var zipFile: ZIPReader = ZIPReader.new()
	if zipFile.open(strPath) != OK:
		return "the file cannot be opened"
	if not zipFile.file_exists("map.json") or not zipFile.file_exists("heights"):
		return "it is not a map file"
	var varAbout: Variant = JSON.parse_string(zipFile.read_file("map.json").get_string_from_utf8())
	if not varAbout is Dictionary:
		return "it is damaged"
	var dicAbout: Dictionary = varAbout
	if int(_number(dicAbout, "format")) != INT_FORMAT:
		return "it was made by another version of the map tool"
	intWide = int(_number(dicAbout, "wide"))
	intLong = int(_number(dicAbout, "long"))
	fltStep = _number(dicAbout, "step")
	fltLowest = _number(dicAbout, "lowest")
	fltUnit = _number(dicAbout, "unit")
	fltSea = _number(dicAbout, "sea")
	if intWide < 2 or intLong < 2 or intWide > INT_MOST_POINTS or intLong > INT_MOST_POINTS or intWide * intLong > INT_MOST_POINTS or fltStep <= 0.0 or fltUnit <= 0.0:
		return "it is damaged"
	intHeights = zipFile.read_file("heights").to_int32_array()
	if intHeights.size() != intWide * intLong:
		return "it is damaged"
	if zipFile.file_exists("buildings"):
		intBuildings = zipFile.read_file("buildings").to_int32_array()
		if intBuildings.size() % RealHouses.INT_EACH != 0 or intBuildings.size() > INT_MOST_POINTS:
			return "it is damaged"
	if zipFile.file_exists("trees"):
		intTrees = zipFile.read_file("trees").to_int32_array()
		if intTrees.size() % 3 != 0 or intTrees.size() > INT_MOST_POINTS:
			return "it is damaged"
	if zipFile.file_exists("sand"):
		var dicSand: Dictionary = _spread(zipFile, dicAbout, "sand")
		if dicSand.is_empty():
			return "it is damaged"
		intSandWide = dicSand.wide
		intSandLong = dicSand.long
		fltSandStep = dicSand.step
		bytSand = dicSand.bytes
	if zipFile.file_exists("paved"):
		dicPaved = _spread(zipFile, dicAbout, "paved")
		if dicPaved.is_empty():
			return "it is damaged"
	strName = str(dicAbout.get("name", title_of(strPath.get_file())))
	strBasedOn = str(dicAbout.get("based_on", strName))
	strLook = str(dicAbout.get("look", ""))
	if dicAbout.has("lat") and dicAbout.has("lon"):
		vc2Earth = Vector2(_number(dicAbout, "lat"), _number(dicAbout, "lon"))
	strWarning = str(dicAbout.get("warning", ""))
	if dicAbout.get("credits") is Array:
		for varLine: Variant in dicAbout.credits:
			arrCredits.append(str(varLine))
	if dicAbout.get("views") is Array:
		for varView: Variant in dicAbout.views:
			if varView is Dictionary:
				arrViews.append({"name": str(varView.get("name", "")), "at": Vector2(_number(varView, "x"), _number(varView, "z"))})
	if dicAbout.get("building_kinds") is Array:
		for varKind: Variant in dicAbout.building_kinds:
			arrBuildingKinds.append(str(varKind))
	if zipFile.file_exists("models.json"):
		dicModels = MapModelMesh.read(JSON.parse_string(zipFile.read_file("models.json").get_string_from_utf8()), arrBuildingKinds)
	if dicAbout.get("landmarks") is Array:
		for varOne: Variant in dicAbout.landmarks:
			if varOne is Dictionary:
				arrLandmarks.append({"kind": str(varOne.get("kind", "")), "at": Vector2(_number(varOne, "x"), _number(varOne, "z")), "turn": _number(varOne, "turn"),
						"long": _number(varOne, "long"), "side": _number(varOne, "side"), "deck": _number(varOne, "deck"), "high": _number(varOne, "high")})
				if dicModels.has(str(arrLandmarks[-1].kind)):
					arrLandmarks[-1]["model"] = dicModels[str(arrLandmarks[-1].kind)]
				var fltLine: PackedFloat64Array = _numbers(varOne, "line") # A long wall's way, and its round towers.
				if fltLine.size() >= 4:
					var vc2Line: PackedVector2Array = PackedVector2Array()
					for intItem: int in range(0, fltLine.size() - 1, 2):
						vc2Line.append(Vector2(fltLine[intItem], fltLine[intItem + 1]))
					var vc3Towers: PackedVector3Array = PackedVector3Array()
					var fltTowers: PackedFloat64Array = _numbers(varOne, "towers")
					for intItem: int in range(0, fltTowers.size() - 2, 3):
						vc3Towers.append(Vector3(fltTowers[intItem], fltTowers[intItem + 1], clampf(fltTowers[intItem + 2], 1.0, 20.0)))
					arrLandmarks[-1].merge({"line": vc2Line, "towers": vc3Towers})
	if dicAbout.get("viaducts") is Array:
		arrViaducts = CityWorks.good(dicAbout.viaducts as Array)
	if dicAbout.get("places") is Array:
		for varOne: Variant in dicAbout.places:
			if varOne is Dictionary:
				arrPlaces.append({"name": str(varOne.get("name", "")), "box": int(_number(varOne, "box"))})
	if dicAbout.get("stops") is Array:
		for varOne: Variant in dicAbout.stops:
			if varOne is Dictionary:
				arrStops.append({"name": str(varOne.get("name", "")), "at": Vector2(_number(varOne, "x"), _number(varOne, "z")), "way": deg_to_rad(_number(varOne, "way")), "shelter": varOne.get("shelter") is bool and bool(varOne.shelter)})
	if dicAbout.get("boats") is Array:
		for varOne: Variant in (dicAbout.boats as Array).slice(0, INT_MOST_BOATS):
			if varOne is Dictionary and _number(varOne, "long") >= VC2_BOATS.x and _number(varOne, "long") <= VC2_BOATS.y:
				arrBoats.append(Vector4(_number(varOne, "x"), _number(varOne, "z"), _number(varOne, "turn"), _number(varOne, "long")))
	if dicAbout.get("rails") is Dictionary:
		dicRails = dicAbout.rails
	if dicAbout.get("waters") is Array:
		arrWaters = dicAbout.waters
	if dicAbout.has("course"):
		var strWrong: String = PlacePlanner.fault(dicAbout.course)
		if not strWrong.is_empty():
			return strWrong
		dicCourse = dicAbout.course
	bolHasStreets = zipFile.file_exists("streets.json") and zipFile.file_exists("streets")
	if bolStreets and bolHasStreets:
		var varStreets: Variant = JSON.parse_string(zipFile.read_file("streets.json").get_string_from_utf8())
		intStreets = zipFile.read_file("streets").to_int32_array()
		var strWrong: String = PlacePlanner.streets_fault(varStreets, intStreets.size())
		if not strWrong.is_empty():
			return strWrong
		dicStreets = varStreets
	if arrViews.is_empty():
		arrViews.append({"name": strName, "at": Vector2.ZERO})
	return ""


## How much of the ground is of some kind, a number from 0 to 255 every few metres: its size and those numbers, or empty if
## they don't fit together.
static func _spread(zipFile: ZIPReader, dicAbout: Dictionary, strEntry: String) -> Dictionary:
	var dicSize: Dictionary = dicAbout[strEntry] if dicAbout.get(strEntry) is Dictionary else {}
	var dicOut: Dictionary = {"wide": int(_number(dicSize, "wide")), "long": int(_number(dicSize, "long")), "step": _number(dicSize, "step"), "bytes": zipFile.read_file(strEntry)}
	if int(dicOut.wide) < 2 or int(dicOut.long) < 2 or int(dicOut.wide) > INT_MOST_SAND or int(dicOut.long) > INT_MOST_SAND or float(dicOut.step) <= 0.0:
		return {}
	return dicOut if (dicOut.bytes as PackedByteArray).size() == int(dicOut.wide) * int(dicOut.long) else {}


static func _number(dicFrom: Dictionary, strKey: String) -> float:
	var varValue: Variant = dicFrom.get(strKey, 0.0)
	return float(varValue) if (varValue is float or varValue is int) and is_finite(float(varValue)) else 0.0


## A list of numbers, as far as there are only numbers in it, and no more than a wall has.
static func _numbers(dicFrom: Dictionary, strKey: String) -> PackedFloat64Array:
	var fltOut: PackedFloat64Array = PackedFloat64Array()
	if dicFrom.get(strKey) is Array:
		for varOne: Variant in (dicFrom[strKey] as Array).slice(0, INT_MOST_WALL):
			if not (varOne is float or varOne is int) or not is_finite(float(varOne)):
				break
			fltOut.append(float(varOne))
	return fltOut


## Half the map's width and length (m).
func half_size() -> Vector2:
	return Vector2(float(intWide - 1), float(intLong - 1)) * fltStep * 0.5
