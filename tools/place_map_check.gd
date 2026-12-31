extends SceneTree
## Map files of real places: reads good and bad ones, then picks one on the title card as a player
## would, flies over it, and goes back to the island. Then the same land with roads and a route, to ride.
## godot --headless --path . -s tools/place_map_check.gd [-- --file=PATH --out=FOLDER]
## Makes a small map of its own in user://places, and removes it at the end. --file uses that map file
## instead. --out saves pictures (needs a display). The player's own settings file is put back.

const STR_FILE: String = "place-map-check.nrmap"
const INT_WIDE: int = 501
const INT_LONG: int = 401
const FLT_STEP: float = 5.0
const INT_WIDE_SAND: int = 251
const INT_LONG_SAND: int = 201
const FLT_STEP_SAND: float = 10.0
## As a map file has the great bridge: its span, the sides beyond the towers, the road and the towers above the sea (m).
const DIC_BRIDGE: Dictionary = {"turn": 0.4, "long": 570.0, "side": 114.0, "deck": 52.0, "high": 126.0}

var _intBad: int = 0
var _strOut: String = ""


func _init() -> void:
	_run()


func _run() -> void:
	GameSettings.bolUnlockAll = true # Every vehicle, whatever was earned: tools/campaign_check.gd looks after that.
	var strFrom: String = ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--file="):
			strFrom = strArg.trim_prefix("--file=")
		elif strArg.begins_with("--out="):
			_strOut = strArg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_strOut)
	var bolHad: bool = FileAccess.file_exists(GameSettings.STR_PATH)
	var bytHad: PackedByteArray = FileAccess.get_file_as_bytes(GameSettings.STR_PATH) if bolHad else PackedByteArray()
	if bolHad:
		DirAccess.remove_absolute(GameSettings.STR_PATH)
	DirAccess.make_dir_recursive_absolute(PlaceMap.STR_FOLDER)
	var strPath: String = PlaceMap.STR_FOLDER.path_join(STR_FILE)
	_check_bad(strPath)
	_check_water(strPath)
	if strFrom.is_empty():
		_write(strPath, _about(), _heights())
	else:
		DirAccess.copy_absolute(strFrom, strPath)
	await _check_game(strPath, strFrom.is_empty())
	if strFrom.is_empty():
		await _check_ride(strPath)
		await _check_over(strPath)
	await _check_crossing(strPath)
	await _check_track(strPath)
	DirAccess.remove_absolute(strPath)
	if bolHad:
		var objFile: FileAccess = FileAccess.open(GameSettings.STR_PATH, FileAccess.WRITE)
		objFile.store_buffer(bytHad)
		objFile.close()
	elif FileAccess.file_exists(GameSettings.STR_PATH):
		DirAccess.remove_absolute(GameSettings.STR_PATH)
	print("[place_map_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[place_map_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _about() -> Dictionary:
	return {
		"format": PlaceMap.INT_FORMAT, "name": "Testing", "based_on": "Nowhere, England", "warning": "Not for redistribution.", "credits": ["Nobody"],
		"wide": INT_WIDE, "long": INT_LONG, "step": FLT_STEP, "lowest": -100.0, "unit": 1.0 / 64.0, "sea": 0.0,
		"views": [{"name": "All of it", "x": 0.0, "z": 0.0}, {"name": "A corner", "x": 300.0, "z": -200.0}],
	}


## Land climbing from 2 m in the west to 52 m in the east.
static func _slope(intX: int) -> float:
	return 2.0 + float(intX) * 0.1


func _heights() -> PackedInt32Array:
	var intHeights: PackedInt32Array = PackedInt32Array()
	for intZ: int in INT_LONG:
		for intX: int in INT_WIDE:
			intHeights.append(roundi((_slope(intX) + 100.0) * 64.0))
	return intHeights


func _write(strPath: String, dicAbout: Dictionary, intHeights: PackedInt32Array, intBuildings: PackedInt32Array = PackedInt32Array(), bytSand: PackedByteArray = PackedByteArray(), bytPaved: PackedByteArray = PackedByteArray(), varModels: Variant = null) -> void:
	var zipFile: ZIPPacker = ZIPPacker.new()
	zipFile.open(strPath)
	zipFile.start_file("map.json")
	zipFile.write_file(JSON.stringify(dicAbout).to_utf8_buffer())
	zipFile.close_file()
	zipFile.start_file("heights")
	zipFile.write_file(intHeights.to_byte_array())
	zipFile.close_file()
	if not intBuildings.is_empty():
		zipFile.start_file("buildings")
		zipFile.write_file(intBuildings.to_byte_array())
		zipFile.close_file()
	if not bytSand.is_empty():
		zipFile.start_file("sand")
		zipFile.write_file(bytSand)
		zipFile.close_file()
	if not bytPaved.is_empty():
		zipFile.start_file("paved")
		zipFile.write_file(bytPaved)
		zipFile.close_file()
	if varModels != null:
		zipFile.start_file("models.json")
		zipFile.write_file(JSON.stringify(varModels).to_utf8_buffer())
		zipFile.close_file()
	zipFile.close()


## A beach along the west of the land, a tenth of it wide.
static func _sand() -> PackedByteArray:
	var bytOut: PackedByteArray = PackedByteArray()
	for intZ: int in INT_LONG_SAND:
		for intX: int in INT_WIDE_SAND:
			bytOut.append(255 if intX < INT_WIDE_SAND * 0.1 else 0)
	return bytOut


## A petrol station with its roof, a pub, and names of boxes that are not there.
func _check_places(strPath: String) -> void:
	var intSize: int = 1000 << 16 | 800 # (cm)
	var intHigh: int = 540 << 16
	var intBoxes: PackedInt32Array = PackedInt32Array([1000, 1000, intSize, intHigh, RealHouses.Kind.PETROL, 1000, 3000, intSize, intHigh, RealHouses.Kind.CANOPY, 4000, 1000, intSize, intHigh, RealHouses.Kind.PUB])
	var dicAbout: Dictionary = _about()
	dicAbout["places"] = [{"kind": "petrol", "name": "Fuel", "box": 0}, {"kind": "pub", "name": "The Test", "box": 2}, {"name": "Nowhere", "box": 7}, 3]
	_write(strPath, dicAbout, _heights(), intBoxes)
	var objMap: PlaceMap = PlaceMap.open(strPath)
	var objReal: RealHouses = RealHouses.new()
	objReal.setup(objMap.intBuildings)
	objReal.set_places(objMap.arrPlaces)
	_expect(objReal.dicNames == {0: "Fuel", 1: "Fuel", 2: "The Test"}, "pubs and petrol stations have their names, and the roof over the pumps has its shop's")
	var objPub: RoadPlaces.House = objReal.house(2, func(_fltX: float, _fltZ: float) -> float: return 0.0)
	_expect(objPub.intKind == RealHouses.Kind.PUB and objPub.bolMain and objPub.strName == "The Test", "the pub is one, with its sign")
	_expect(objPub.fltFoot == RoadPlaces.FLT_FOOT, "on level ground its walls end where all do")
	var objSteep: RoadPlaces.House = objReal.house(2, func(fltX: float, _fltZ: float) -> float: return fltX * 2.0)
	_expect(objSteep.trnAt.origin.y - objSteep.fltFoot < (objSteep.trnAt.origin.x - 5.0) * 2.0, "and on a steep bank they go down to the lowest ground")
	_check_food()
	_check_landmarks()
	_check_models(strPath)


## A fast food place gets a name of the game's own, its car park the same, and only the cars in that are solid.
func _check_food() -> void:
	var intSize: int = 2400 << 16 | 1680 # (cm)
	var objReal: RealHouses = RealHouses.new()
	objReal.setup(PackedInt32Array([1000, 1000, 1800 << 16 | 1100, 420 << 16, RealHouses.Kind.FASTFOOD, 1000, 3000, intSize, 20 << 16, RealHouses.Kind.CARPARK]))
	objReal.set_places([{"name": "", "box": 0}] as Array[Dictionary])
	_expect(TownPlaces.ARR_FOOD.has(objReal.dicNames.get(0, "")) and objReal.dicNames.get(0) == objReal.dicNames.get(1), "a fast food place has an invented name, and its car park has it too")
	var vc2Size: Vector2 = objReal.size(1)
	var intCars: PackedInt32Array = RoadCivicMesh.cars(vc2Size, objReal.dice(1))
	var arrBays: Array[Rect2] = RoadCivicMesh.bays(vc2Size)
	var intWrong: int = 0
	for intBay: int in arrBays.size():
		if objReal._hits_car(1, arrBays[intBay].get_center(), 0.3) != (intCars[intBay] >= 0):
			intWrong += 1
	_expect(arrBays.size() == 16 and intWrong == 0 and not objReal._hits_car(1, Vector2.ZERO, 0.3), "%d parking bays, solid where a car stands" % arrBays.size())


## Every landmark that the game knows has a model and something solid, and one can ride onto the pitch between the stands.
func _check_landmarks() -> void:
	var bolGood: bool = true
	for strKind: String in LandmarkMesh.ARR_KINDS:
		if strKind == LandmarkMesh.ARR_KINDS[LandmarkMesh.Sort.SUSPENSION_BRIDGE]: # (Made to measure, and only to look at.)
			bolGood = bolGood and not CityWorks.new().suspension_bridge(DIC_BRIDGE, Vector3.ZERO).is_empty()
			continue
		if strKind == LandmarkMesh.ARR_KINDS[LandmarkMesh.Sort.CASTLE_WALL]: # (As long as the map file says.)
			bolGood = bolGood and WestminsterMesh.new().landmark(strKind, Vector3.ZERO, 0.0).is_empty()
			continue
		bolGood = bolGood and not WestminsterMesh.new().landmark(strKind, Vector3.ZERO, 0.4).is_empty() and not LandmarkMesh.solids(strKind).is_empty()
		for recSolid: Rect2 in LandmarkMesh.solids(strKind):
			for vc2Corner: Vector2 in [recSolid.position, recSolid.end, Vector2(recSolid.position.x, recSolid.end.y), Vector2(recSolid.end.x, recSolid.position.y)]:
				bolGood = bolGood and vc2Corner.length() < RealHouses.FLT_LANDMARK
	_expect(bolGood, "all %d landmarks have a model, and those within reach are solid" % LandmarkMesh.ARR_KINDS.size())
	var fltGate: float = 0.0
	for vc3Corner: Vector3 in WestminsterMesh.new().landmark("castle_gatehouse", Vector3.ZERO, 0.0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		fltGate = maxf(fltGate, Vector2(vc3Corner.x, vc3Corner.z).length())
	_expect(fltGate < 45.0, "the castle's gatehouse has its own yard and not the palace's (%.0f m out)" % fltGate)
	var objWall: WestminsterMesh = WestminsterMesh.new()
	objWall.vc2Line = PackedVector2Array([Vector2(-60.0, 0.0), Vector2(0.0, 0.0), Vector2(60.0, 40.0)])
	objWall.vc3Towers = PackedVector3Array([Vector3(0.0, 0.0, 5.0)])
	objWall.cbGround = func(_fltX: float, fltZ: float) -> float: return -5.0 if fltZ < 0.0 else 0.0
	_expect(not objWall.landmark("castle_wall", Vector3.ZERO, 0.0).is_empty(), "a castle's outer wall goes the way it is told")
	var objCastle: RealHouses = RealHouses.new()
	objCastle.arrLandmarks.append({"kind": "castle_wall", "at": Vector2.ZERO, "turn": 0.0, "line": PackedVector2Array([Vector2(-200.0, 0.0), Vector2(200.0, 0.0)]), "towers": PackedVector3Array([Vector3(0.0, 0.0, 5.0)])})
	_expect(objCastle.hit(Vector3(150.0, 0.0, -3.0), Vector3(150.0, 0.0, -0.5), 0.0, 0.3).is_equal_approx(Vector2(0.0, -1.0)) and objCastle.hit(Vector3(150.0, 0.0, 3.0), Vector3(150.0, 0.0, -3.0), 0.0, 0.3).is_equal_approx(Vector2(0.0, 1.0))
			and objCastle.hit(Vector3(0.0, 0.0, 8.0), Vector3(0.0, 0.0, 5.0), 0.0, 0.3) != Vector2.ZERO and objCastle.hit(Vector3(150.0, 0.0, 6.0), Vector3(150.0, 0.0, 5.0), 0.0, 0.3) == Vector2.ZERO, "and is solid from both sides, with its tower")
	_expect(WestminsterMesh.new().landmark("lighthouse", Vector3.ZERO, 0.0).is_empty(), "one that is not known is left out")
	var objReal: RealHouses = RealHouses.new()
	objReal.arrLandmarks.append({"kind": "football_ground", "at": Vector2(100.0, 50.0), "turn": PI * 0.5})
	var cbHit: Callable = func(fltX: float, fltZ: float) -> Vector2: # Seen from its middle, unturned.
		var vc2At: Vector2 = Vector2(100.0, 50.0) + Vector2(fltX, fltZ).rotated(-PI * 0.5)
		return objReal.hit(Vector3(vc2At.x, 0.0, vc2At.y), Vector3(vc2At.x, 0.0, vc2At.y), 0.0, 0.3)
	_expect(cbHit.call(0.0, 0.0) == Vector2.ZERO and cbHit.call(-45.0, 50.0) == Vector2.ZERO and (cbHit.call(0.0, 40.0) as Vector2).is_equal_approx(Vector2(0.0, -1.0).rotated(-PI * 0.5)), "stands are solid, the pitch and the way to it are not")
	objReal.arrLandmarks = [{"kind": "admiralty_arch", "at": Vector2(100.0, 50.0), "turn": PI * 0.5}]
	var bolOpen: bool = true
	for intStep: int in 41:
		for fltAcross: float in [-7.7, -4.2, 0.0, 4.2, 7.7]:
			bolOpen = bolOpen and cbHit.call(fltAcross, -10.0 + 0.4 * float(intStep)) == Vector2.ZERO
	_expect(bolOpen and cbHit.call(5.5, 0.0) != Vector2.ZERO and cbHit.call(-5.5, 0.0) != Vector2.ZERO, "one can ride through Admiralty Arch, but not through its piers")


## The map file's own models: in place of the game's, for a kind that the game hasn't got, and for a kind of building.
func _check_models(strPath: String) -> void:
	var dicBlock: Dictionary = {"shape": "block", "color": "#c04020", "at": [0, -2, 0], "size": [10, 8, 6]}
	var dicRoof: Dictionary = {"shape": "block", "of": "tiles", "color": "#404040", "at": [0, 6, 0], "size": [10, 3, 6], "top": [10, 0]}
	var dicLight: Dictionary = {"shapes": [dicBlock, dicRoof, {"shape": "block", "of": "windows", "color": "#ffffff", "windows": [4, 2], "size": [8, 5, 4]}, {"shape": "round", "of": "stone", "outline": [[3, 0], [2, 20], [0, 22]], "sides": 8},
			{"shape": "faces", "color": "#00ff00", "points": [0, 0, 0, 1, 0, 0, 1, 1, 0, 0, 1, 0], "faces": [[0, 1, 2, 3]]}], "solid": [[20, 0, 4, 10]]}
	var dicAbout: Dictionary = _about()
	dicAbout["landmarks"] = [{"kind": "lighthouse", "x": 100.0, "z": 50.0, "turn": PI * 0.5}, {"kind": "castle_gatehouse", "x": -300.0, "z": 0.0, "turn": 0.0}, {"kind": "windmill", "x": -100.0, "z": 50.0, "turn": 0.0}, {"kind": "castle_wall", "x": 0.0, "z": 0.0, "turn": 0.0}]
	dicAbout["building_kinds"] = ["house", "garage", "flats", "caravan", "shop", "works", "church", "public", "pub", "petrol", "canopy"]
	var intSize: int = 2000 << 16 | 1200 # (cm)
	var intBoxes: PackedInt32Array = PackedInt32Array([1000, 1000, intSize, 600 << 16 | 300, RealHouses.Kind.PUB, 2500, 1000, intSize, 600 << 16 | 300, RealHouses.Kind.PUB + 256, 4000, 1000, intSize, 600 << 16, RealHouses.Kind.CANOPY])
	var dicPub: Dictionary = {"shapes": [dicBlock, dicRoof]}
	_write(strPath, dicAbout, _heights(), intBoxes, PackedByteArray(), PackedByteArray(), {"lighthouse": dicLight, "castle_gatehouse": dicPub, "castle_wall": dicPub, "windmill": {"shapes": "none"}, "pub": dicPub, "canopy": dicPub})
	var objMap: PlaceMap = PlaceMap.open(strPath)
	_expect(objMap.strFault.is_empty() and objMap.arrLandmarks.map(func(dicOne: Dictionary) -> bool: return dicOne.has("model")) == [true, true, false, false], "a map's own models take the place of the game's, but for a bad one and what is made to measure")
	var objReal: RealHouses = RealHouses.new()
	objReal.setup(objMap.intBuildings)
	objReal.set_models(objMap.dicModels, objMap.arrBuildingKinds)
	objReal.arrLandmarks = objMap.arrLandmarks
	# Turned by 90 degrees, what is 20 m to its right is north of it.
	_expect(objReal.hit(Vector3(101.0, 0.0, 29.0), Vector3(101.0, 0.0, 29.0), 0.0, 0.3) != Vector2.ZERO and objReal.hit(Vector3(120.0, 0.0, 50.0), Vector3(120.0, 0.0, 50.0), 0.0, 0.3) == Vector2.ZERO, "and are solid where they say")
	_expect(CastleMesh.walls(objMap.arrLandmarks[1]).is_empty() and LandmarkMesh.solids_of(objMap.arrLandmarks[1]).is_empty() and not LandmarkMesh.solids_of(objMap.arrLandmarks[2]).is_empty(), "nothing is left of what the game's was solid with")
	_expect(objReal.has_model(0) and not objReal.has_model(1) and not objReal.has_model(2), "a pub has the map's model, its wing and a roof over pumps have not")
	var objPub: RoadPlaces.House = objReal.house(0, func(_fltX: float, _fltZ: float) -> float: return 0.0)
	var arrPub: Array = MapModelMesh.new().buildings([objPub] as Array[RoadPlaces.House], objReal.dicModels, Vector3.ZERO)
	var boxPub: AABB = AABB((arrPub[Mesh.ARRAY_VERTEX] as PackedVector3Array)[0], Vector3.ZERO)
	for vc3Corner: Vector3 in arrPub[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		boxPub = boxPub.expand(vc3Corner)
	_expect(boxPub.position.is_equal_approx(Vector3(0.0, 0.12 - 2.0, 4.0)) and boxPub.end.is_equal_approx(Vector3(20.0, 9.12, 16.0)), "and it is as wide, deep and high as the pub")
	# Every face looks out: away from the middle of its block, and clockwise as Godot has it.
	var arrVertices: PackedVector3Array = arrPub[Mesh.ARRAY_VERTEX]
	var arrNormals: PackedVector3Array = arrPub[Mesh.ARRAY_NORMAL]
	var bolOut: bool = arrVertices.size() == 60 # (12 triangles, and 8 of the roof: its ridge has no top, its ends one each.)
	for intVertex: int in range(0, arrVertices.size(), 3):
		var vc3Turned: Vector3 = (arrVertices[intVertex + 2] - arrVertices[intVertex]).cross(arrVertices[intVertex + 1] - arrVertices[intVertex])
		var vc3Middle: Vector3 = Vector3(10.0, 2.0 if intVertex < 36 else 7.0, 10.0)
		bolOut = bolOut and vc3Turned.dot(arrNormals[intVertex]) > 0.0 and (arrVertices[intVertex] - vc3Middle).dot(arrNormals[intVertex]) > 0.0
	_expect(bolOut, "with every face looking out")
	var arrLight: Array = MapModelMesh.new().landmark(objMap.arrLandmarks[0].model as MapModelMesh.Model, Vector3.ZERO, 0.0)
	_expect(not arrLight.is_empty() and (arrLight[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == (arrLight[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size(), "round shapes, windows and faces are built")
	# What the map tool would not write: the game's own model stays.
	for dicWrong: Dictionary in [{"shape": "script"}, {"of": "gold"}, {"color": "red"}, {"size": [1, 2]}, {"size": [1, "2", 3]}, {"size": [900, 1, 1]}, {"at": [0, 1e30, 0]}, {"turn": []}, {"of": "windows"}, {"of": "windows", "windows": [1, 1e9]}, {"shape": "round", "outline": [[1, 0], [-1, 5]]},
			{"shape": "round", "outline": [[1, 0], [1, 5]], "sides": 1e9}, {"shape": "faces", "points": [0, 0, 0, 1, 0, 0, 0, 1, 0], "faces": [[0, 1, 3]]}, {"shape": "faces", "points": [0, 0, 0], "faces": [[0, 1e300, -5]]}, {"shape": "faces", "points": {}, "faces": 7}]:
		_expect(MapModelMesh.read({"windmill": {"shapes": [dicBlock.merged(dicWrong, true)]}}, []).is_empty(), "a model with %s is left out" % dicWrong)
	var arrMany: Array = []
	arrMany.resize(51)
	arrMany.fill(dicBlock)
	_expect(MapModelMesh.read({"pub": {"shapes": arrMany}}, ["pub"]).is_empty() and MapModelMesh.read({"mast": {"shapes": arrMany}}, ["pub"]).has("mast"), "one for a kind of building has to be simple")
	_expect(MapModelMesh.read({"mast": {"shapes": [dicBlock], "solid": [[159, 0, 9, 1]]}}, []).is_empty() and MapModelMesh.read([1], []).is_empty() and MapModelMesh.read(null, []).is_empty(), "and nothing is solid too far out")


## A dock with an island in it and one side that is a bank, drawn either way round, among nonsense.
func _check_water(strPath: String) -> void:
	for bolTurn: bool in [false, true]:
		var arrOuter: Array = [100.0, -50.0, 200.0, -50.0, 200.0, 50.0, 100.0, 50.0]
		var arrQuay: Array = [1, 0, 1, 1] # (The bank is in the east.)
		if bolTurn:
			arrOuter = [100.0, 50.0, 200.0, 50.0, 200.0, -50.0, 100.0, -50.0]
		var dicAbout: Dictionary = _about()
		dicAbout["waters"] = [3, {"level": 5.0}, {"level": 28.0, "rings": [{"line": [0.0, 1.0, 2.0], "quay": [1, 1, 1]}]},
			{"name": "Dock", "level": 28.0, "rings": [{"line": arrOuter, "quay": arrQuay}, {"line": [140.0, -10.0, 160.0, -10.0, 160.0, 10.0, 140.0, 10.0], "quay": [1, 1, 1, 1]}]}]
		_write(strPath, dicAbout, _heights())
		var objMap: PlaceMap = PlaceMap.open(strPath)
		var resPlace: PlaceSettings = PlaceSettings.make(IslandSettings.new(), objMap)
		resPlace._load_land()
		var objWater: PlaceWater = resPlace.real_water()
		_expect(objMap.strFault.is_empty() and objWater.arrWaters.size() == 1, "a dock is read, and nonsense left out")
		if objWater.arrWaters.size() != 1:
			continue
		_expect(resPlace.water_level(120.0, 0.0) == 28.0 and resPlace.water_level(150.0, 0.0) == 0.0 and resPlace.water_level(90.0, 0.0) == 0.0, "there is water in it, not on its island or beside it")
		_expect(resPlace.height(120.0, 0.0) == 26.0 and resPlace.height(170.0, -30.0) == 26.0, "it has a bed")
		_expect(absf(resPlace.height(80.0, 0.0) - _slope(0) - 1330.0 / FLT_STEP * 0.1) < 0.02, "the land away from it is as it was")
		_expect(resPlace.ride_height(99.5, 0.0) > 28.7 and resPlace.ride_height(97.0, 0.0) > 28.7 and resPlace.ride_height(100.5, 0.0) == 26.0, "one rides on the quay as far as its edge")
		_expect(resPlace.height(150.0, 0.0) > 28.6, "the island is dry")
		var fltBank: float = resPlace.height(200.0, 0.0)
		_expect(fltBank > 26.5 and fltBank < 28.0 and resPlace.height(204.0, 0.0) > 28.3, "a bank slopes into it")
		var resCopy: IslandSettings = resPlace.thread_copy() as IslandSettings
		_expect(resCopy.height(99.0, 20.0) == resPlace.height(99.0, 20.0) and resCopy.by_water(97.0, 0.0, 6.0) and not resCopy.by_water(90.0, 0.0, 6.0), "threads see the same")
		var objMesh: WaterMesh = WaterMesh.new()
		var vc3Top: PackedVector3Array = objMesh.surface(objWater.arrWaters[0])[Mesh.ARRAY_VERTEX]
		var bolUp: bool = true
		var fltArea: float = 0.0
		for intAt: int in range(0, vc3Top.size(), 3):
			var fltUp: float = (vc3Top[intAt + 1] - vc3Top[intAt]).cross(vc3Top[intAt + 2] - vc3Top[intAt]).y
			bolUp = bolUp and fltUp < 0.0 and vc3Top[intAt].y == 28.0
			fltArea -= fltUp * 0.5
		_expect(bolUp and fltArea > 10000.0 and fltArea < 10300.0, "its surface looks up and covers it")
		_expect(WaterView.room(Vector2(100.0, 0.0), Vector2.LEFT, objWater, null) == PlaceWater.FLT_QUAY and not WaterMesh.new().quays(objWater.arrWaters[0], WaterView.room.bind(objWater, null)).is_empty(), "it has quay walls")
		_check_barge(objWater)


## A pub in a dock is a barge, on the water and with its right side to the quay; one beside it is a pub.
func _check_barge(objWater: PlaceWater) -> void:
	for intTurn: int in 4: # The same box, whichever way its front looks.
		var intSize: int = (500 << 16 | 2700) if (intTurn & 1) == 0 else (2700 << 16 | 500) # (cm)
		var intPub: int = intTurn * 8192 << 16 | RealHouses.Kind.PUB
		var objReal: RealHouses = RealHouses.new()
		objReal.setup(PackedInt32Array([10500, 0, intSize, 560 << 16, intPub, 9000, 0, intSize, 560 << 16, intPub]))
		objReal.set_places([{"name": "The Test Inn", "box": 0}, {"name": "The Dry", "box": 1}] as Array[Dictionary])
		var cbGround: Callable = func(_fltX: float, _fltZ: float) -> float: return 28.0
		var objBarge: RoadPlaces.House = objReal.house(0, cbGround)
		var objDry: RoadPlaces.House = objReal.house(1, cbGround)
		BargeMesh.launch(objBarge, objWater)
		BargeMesh.launch(objDry, objWater)
		_expect(objBarge.bolAfloat and not objDry.bolAfloat, "a pub in the dock floats, one beside it does not")
		_expect(is_equal_approx(objBarge.trnAt.origin.y, 28.0) and (objBarge.trnAt.basis * Vector3.LEFT).distance_to(Vector3.LEFT) < 0.001 and absf(objBarge.vc2Quay.x - 2.5) < 0.02, "it lies on the water with its right side to the quay")
		var objMesh: BargeMesh = BargeMesh.new()
		_expect(not objMesh.shells([objBarge] as Array[RoadPlaces.House], objBarge.trnAt.origin).is_empty() and not objMesh.trimmings([objBarge] as Array[RoadPlaces.House], objBarge.trnAt.origin).is_empty() and objMesh.arrWords.size() == 1 and str(objMesh.arrWords[0].text) == "THE TEST", "it has a hull and its name")


## What "Add a map file" on the maps card does with a file in the web version (the browser's own part needs a browser), and the title card
## with it.
func _check_added(nodMain: Main, strPath: String) -> void:
	var ctlTitle: TitleMenu = nodMain._ctlMenu as TitleMenu
	var nodMaps: MapsMenu = ctlTitle._nodMaps
	var bytMap: PackedByteArray = FileAccess.get_file_as_bytes(strPath)
	var arrBefore: Array[String] = PlaceMap.files()
	ctlTitle._btnMaps.pressed.emit()
	nodMaps.add_file("holiday.jpg", "nonsense".to_utf8_buffer())
	_expect(PlaceMap.files() == arrBefore and nodMaps._objPicked.strFile == STR_FILE and nodMaps._lblState.text.begins_with("holiday.jpg is not") and not FileAccess.file_exists("user://places/holiday.nrmap.part"), "a file that is no map is not kept, and the card says so")
	nodMaps.add_file("place-map-check-2.zip", bytMap)
	_expect(nodMaps._objPicked.strFile == "place-map-check-2.nrmap" and PlaceMap.files().size() == arrBefore.size() + 1 and GameSettings.strPlace == STR_FILE, "a map is kept, with the usual ending, and picked, but not used yet")
	while not nodMaps._objPicked.bolKnown:
		await process_frame
	nodMaps._on_main()
	_expect(GameSettings.strPlace == "place-map-check-2.nrmap" and nodMain.needs_loading() and ctlTitle._pnlCard.visible and ctlTitle._lblStart.text == "Loads %s first, then starts by itself" % ctlTitle._lblMap.text and not ctlTitle._btnRide.disabled, "then it is, and Start will load it: %s" % ctlTitle._lblStart.text)
	ctlTitle._use_map("", GameSettings.intSeed, -1)
	_expect(nodMain.needs_loading() and ctlTitle._btnRide.text == "Ride" and ctlTitle._lblStart.text.contains("%s first" % IslandList.title_of(GameSettings.intSeed)), "or the island again (%s)" % ctlTitle._lblStart.text)
	nodMaps.open("place-map-check-2.nrmap", 0)
	nodMaps._remove()
	nodMaps._remove()
	nodMaps.close()
	_expect(PlaceMap.files() == arrBefore, "it can be removed")
	OS.delay_msec(1100) # (A file's time is in whole seconds.)
	nodMaps.add_file(STR_FILE, bytMap)
	ctlTitle._use_map(STR_FILE, 0, -1)
	_expect(PlaceMap.files() == arrBefore and FileAccess.get_file_as_bytes(strPath) == bytMap and nodMain.needs_loading() and not ctlTitle._btnRide.disabled, "a new file of the same name as the loaded one can be loaded")


func _check_bad(strPath: String) -> void:
	_expect(not PlaceMap.open("user://places/not-there.nrmap").strFault.is_empty(), "a file that is not there is refused")
	var intFew: PackedInt32Array = PackedInt32Array([1, 2, 3])
	_write(strPath, _about(), intFew)
	_expect(not PlaceMap.open(strPath).strFault.is_empty(), "too few heights are refused")
	for arrWrong: Array in [["format", 99], ["wide", 1.0e18], ["wide", "many"], ["step", 0], ["unit", -1]]:
		var dicAbout: Dictionary = _about()
		dicAbout[arrWrong[0]] = arrWrong[1]
		_write(strPath, dicAbout, _heights())
		_expect(not PlaceMap.open(strPath).strFault.is_empty(), "%s of %s is refused" % arrWrong)
	_write(strPath, _about(), _heights(), PackedInt32Array([1, 2, 3]))
	_expect(not PlaceMap.open(strPath).strFault.is_empty(), "half a building is refused")
	var dicBeach: Dictionary = _about().merged({"sand": {"wide": INT_WIDE_SAND, "long": INT_LONG_SAND, "step": FLT_STEP_SAND}})
	for arrWrong: Array in [[_about(), _sand()], [dicBeach, PackedByteArray([1, 2])], [dicBeach.merged({"sand": {"wide": 1.0e18, "long": 0}}, true), _sand()]]:
		_write(strPath, arrWrong[0] as Dictionary, _heights(), PackedInt32Array(), arrWrong[1] as PackedByteArray)
		_expect(not PlaceMap.open(strPath).strFault.is_empty(), "sand that isn't as big as it says is refused")
	_write(strPath, dicBeach, _heights(), PackedInt32Array(), _sand())
	var resPlace: PlaceSettings = PlaceSettings.make(IslandSettings.new(), PlaceMap.open(strPath))
	resPlace._load_land()
	_expect(resPlace.sand(-1200.0, 0.0) == 1.0 and resPlace.sand(0.0, 0.0) == 0.0 and resPlace.sand(-9000.0, 0.0) == 0.0 and resPlace.field_cover(-1200.0, 0.0, 30.0, 1.0) == 0.0, "a beach is sand, where the file says, without fields")
	_check_tide(strPath, dicBeach)
	for varWrong: Variant in ["wide", [1.0, 2.0], -1.0] as Array[Variant]:
		var dicAbout: Dictionary = _about()
		var dicCourse: Dictionary = _course()
		var arrApart: Array = []
		arrApart.resize(floori(float((dicCourse.roads[0].line as Array).size()) / 3.0))
		arrApart.fill(varWrong)
		dicCourse.roads[0]["apart"] = arrApart if varWrong is float else varWrong
		dicAbout["course"] = dicCourse
		_write(strPath, dicAbout, _heights())
		_expect(not PlaceMap.open(strPath).strFault.is_empty(), "a dual carriageway %s apart is refused" % [varWrong])
	for arrLanes: Array in [[[2, 1, "LA|R"], true], [[0, 2, ""], true], [[2, 1, "L"], false], [[4, 1, ""], false], [[2, "one", ""], false], [[1, 1, "X"], false], [[2, 1], false], ["two", false]]:
		var dicAbout: Dictionary = _about()
		var dicCourse: Dictionary = _course()
		dicCourse.roads[0]["lanes_to"] = arrLanes[0]
		dicAbout["course"] = dicCourse
		_write(strPath, dicAbout, _heights())
		_expect(PlaceMap.open(strPath).strFault.is_empty() == bool(arrLanes[1]), "lanes %s are %s" % [arrLanes[0], "read" if bool(arrLanes[1]) else "refused"])
	for strParts: String in ["bridges", "tunnels"]:
		_check_parts(strPath, strParts)
	_check_places(strPath)
	# How big a road is and where one gives way: what is no number, or not true, is as if it were missing.
	for arrPriority: Array in [[{}, [-1, -1], [false, false]], [{"rank_from": 1, "rank_to": 3, "gives_to": true}, [1, 3], [false, true]], [{"rank_from": "big", "gives_from": 1, "gives_to": []}, [-1, -1], [false, false]]]:
		var dicAbout: Dictionary = _about()
		var dicCourse: Dictionary = _course()
		(dicCourse.roads[0] as Dictionary).merge(arrPriority[0], true)
		dicAbout["course"] = dicCourse
		_write(strPath, dicAbout, _heights())
		var objPlanner: PlacePlanner = PlacePlanner.make(PlaceMap.open(strPath).dicCourse)
		objPlanner.plan(null)
		var intLast: int = objPlanner.arrRoads.rfind_custom(func(objRoad: RoadLine) -> bool: return objRoad.intWhole == 0)
		var arrRanks: Array = [objPlanner.arrRoads[0].intRanks[0], objPlanner.arrRoads[intLast].intRanks[1]]
		var arrGives: Array = [objPlanner.arrRoads[0].bolGives[0], objPlanner.arrRoads[intLast].bolGives[1]]
		_expect(arrRanks == arrPriority[1] and arrGives == arrPriority[2], "priority %s is read" % [arrPriority[0]])
	# Roads that lead nowhere, and other nonsense.
	for arrWrong: Array in [["routes", [{"name": "Gap", "roads": [0, 1]}]], ["routes", [{"name": "Far", "roads": [0, 7]}]], ["routes", [{"name": "Lost", "roads": [0, -2], "start": [1.0, "here"]}]], ["nodes", [{"name": "One"}]], ["roads", "none"],
			["nodes", [_node(-500.0, {}), _node(500.0, {"trunk": 9, "side": 1, "point": 3})]], ["nodes", [_node(-500.0, {}), _node(500.0, {"round": "square"})]]]:
		var dicAbout: Dictionary = _about()
		var dicCourse: Dictionary = _course()
		dicCourse[arrWrong[0]] = arrWrong[1]
		dicAbout["course"] = dicCourse
		_write(strPath, dicAbout, _heights())
		_expect(not PlaceMap.open(strPath).strFault.is_empty(), "%s of %s are refused" % arrWrong)


## Where a road is on a bridge or in a tunnel: from and to.
func _check_parts(strPath: String, strParts: String) -> void:
	for arrParts: Array in [[[[100.0, 160.0]], true], [[], true], [[[160.0, 100.0]], false], [[[100.0]], false], [["here"], false], [7, false]]:
		var dicAbout: Dictionary = _about()
		var dicCourse: Dictionary = _course()
		dicCourse.roads[0][strParts] = arrParts[0]
		dicAbout["course"] = dicCourse
		dicAbout["landmarks"] = [{"kind": "dock_tower", "name": "Tower", "x": 5.0, "z": 6.0, "turn": 0.5}, 3]
		_write(strPath, dicAbout, _heights())
		var objWith: PlaceMap = PlaceMap.open(strPath)
		_expect(objWith.strFault.is_empty() == bool(arrParts[1]), "%s %s are %s" % [strParts, arrParts[0], "read" if bool(arrParts[1]) else "refused"])
		_expect(not bool(arrParts[1]) or (objWith.arrLandmarks.size() == 1 and objWith.arrLandmarks[0].at == Vector2(5.0, 6.0)), "and the one landmark")


## The sea moves and the land doesn't, only where there is a beach and no big city.
func _check_tide(strPath: String, dicBeach: Dictionary) -> void:
	var intFlat: PackedInt32Array = PackedInt32Array()
	intFlat.resize(INT_WIDE * INT_LONG)
	intFlat.fill(98 * 64) # 2 m under the middle of the tide.
	_write(strPath, dicBeach, intFlat, PackedInt32Array(), _sand())
	var resPlace: PlaceSettings = PlaceSettings.make(IslandSettings.new(), PlaceMap.open(strPath))
	resPlace._load_land()
	_expect(resPlace.has_tide() and resPlace.height(-1200.0, 0.0) == -2.0 and resPlace.height(0.0, 0.0) == -2.0 - PlaceSettings.FLT_UNDER_TIDE, "low tide bares the beach, not the survey's sea")
	resPlace.tide = PlaceSettings.VC2_TIDE.x
	_expect(resPlace.water_level(-1200.0, 0.0) == PlaceSettings.VC2_TIDE.x and resPlace.height(-1200.0, 0.0) == -2.0 and (resPlace.thread_copy() as IslandSettings).water_level(0.0, 0.0) == PlaceSettings.VC2_TIDE.x, "the water goes down and the land stays")
	var fltLeast: float = INF
	var fltMost: float = -INF
	for intTry: int in 500:
		var fltTide: float = PlaceSettings.any_tide()
		fltLeast = minf(fltLeast, fltTide)
		fltMost = maxf(fltMost, fltTide)
	_expect(fltLeast >= PlaceSettings.VC2_TIDE.x and fltLeast < -2.2 and fltMost <= PlaceSettings.VC2_TIDE.y and fltMost > 0.7, "tides from %.1f to %.1f m" % [fltLeast, fltMost])
	_write(strPath, dicBeach.merged({"look": "tokyo"}), intFlat, PackedInt32Array(), _sand())
	_expect(not PlaceSettings.make(IslandSettings.new(), PlaceMap.open(strPath)).has_tide(), "none in a big city")
	_write(strPath, _about(), intFlat)
	_expect(not PlaceSettings.make(IslandSettings.new(), PlaceMap.open(strPath)).has_tide(), "nor without a beach")


## A road that loops round and passes over itself: at that spot a rider is on the level that is nearer in height.
func _check_over(strPath: String) -> void:
	var dicRoad: Dictionary = _road("Loop road", 0, 1, PackedVector2Array([Vector2(-500.0, 0.0), Vector2(-400.0, -100.0), Vector2(-300.0, -140.0), Vector2(150.0, -140.0), Vector2(250.0, -240.0), Vector2(150.0, -340.0), Vector2(50.0, -240.0), Vector2(50.0, -60.0), Vector2(150.0, 0.0), Vector2(350.0, -60.0), Vector2(400.0, -100.0), Vector2(500.0, 0.0)]))
	var arrLine: Array = dicRoad.line
	var intLevels: Array[int] = [-1, -1] # Its points at the crossing: below, and above.
	for intPart: int in range(0, arrLine.size(), 3):
		if Vector2(float(arrLine[intPart]), float(arrLine[intPart + 2])).distance_to(Vector2(50.0, -140.0)) < 2.5:
			@warning_ignore("integer_division")
			intLevels[0 if intLevels[0] < 0 else 1] = intPart / 3 # (No rest: three numbers for each point.)
	var fltHigh: float = float(intLevels[1]) * float(dicRoad.step)
	for intPart: int in range(1, arrLine.size(), 3):
		@warning_ignore("integer_division")
		var fltAlong: float = float(intPart / 3) * float(dicRoad.step) # Rounding down is meant: the height is the second of three.
		arrLine[intPart] = 30.0 + 15.0 * clampf(1.0 - (absf(fltAlong - fltHigh) - 20.0) / 200.0, 0.0, 1.0)
	dicRoad["bridges"] = [[fltHigh - 180.0, fltHigh + 180.0]]
	var dicAbout: Dictionary = _about()
	dicAbout["course"] = {"nodes": [_node(-500.0, {}), _node(500.0, {})], "roads": [dicRoad, _course().roads[1]], "routes": [{"name": "Over and under", "roads": [0, -2]}]}
	_write(strPath, dicAbout, _heights())
	var objPlace: PlaceMap = PlaceMap.open(strPath)
	_expect(objPlace.strFault.is_empty(), "a road that crosses over itself is read")
	var resPlace: PlaceSettings = PlaceSettings.make((load("res://game/island/island.tres") as IslandSettings).duplicate() as IslandSettings, objPlace)
	await resPlace.prepare()
	var objRoad: RoadLine = RoadNet.whole(resPlace.objRoads.arrRoads, 0)
	for intLevel: int in 2:
		var fltAlong: float = float(intLevels[intLevel]) * objRoad.fltStep
		var bolRight: bool = true
		for fltOff: float in [-12.0, -6.0, 0.0, 6.0, 12.0]:
			var objSpot: RoadSides.Spot = RoadSides.Spot.new() # (A new one each time: a rider stays on the level they came along.)
			bolRight = bolRight and resPlace.objRoads.objSides.find(objRoad.at(fltAlong + fltOff) + Vector3.UP * 0.5, objSpot) and absf(objSpot.fltAlong - fltAlong - fltOff) < 3.0
		_expect(bolRight, "a rider on the %s level is taken to be there" % ["lower", "upper"][intLevel])
	var vc3Low: Vector3 = objRoad.at(float(intLevels[0]) * objRoad.fltStep)
	_expect(resPlace.height(vc3Low.x, vc3Low.z) < vc3Low.y + 0.01, "the land stays below the lower one")
	var arrNone: Array[Dictionary] = []
	_expect(not LandmarkView.pier_fits(objRoad.at(fltHigh), 5.0, resPlace.objRoads, arrNone) and LandmarkView.pier_fits(objRoad.at(fltHigh + 60.0), 5.0, resPlace.objRoads, arrNone), "no pier of the upper one stands on the lower one")


## A big city's famous crossing: which junction it is, where buildings have great screens, and its bars on the tarmac. And
## where the ground is paved.
func _check_crossing(strPath: String) -> void:
	var dicCourse: Dictionary = _course()
	dicCourse.nodes[2].merge({"lights": true, "scramble": true}, true)
	var dicAbout: Dictionary = _about().merged({"look": "tokyo", "course": dicCourse, "paved": {"wide": INT_WIDE_SAND, "long": INT_LONG_SAND, "step": FLT_STEP_SAND}})
	for intTry: int in 2:
		_write(strPath, dicAbout, _heights(), PackedInt32Array(), PackedByteArray(), _sand() if intTry == 0 else PackedByteArray([1, 2]))
		_expect(PlaceMap.open(strPath).strFault.is_empty() == (intTry == 0) and (intTry > 0 or PlaceMap.open(strPath).dicPaved.bytes == _sand()), "paved ground is %s" % ["read", "refused if it doesn't fit"][intTry])
	_write(strPath, dicAbout, _heights())
	var resPlace: PlaceSettings = PlaceSettings.make((load("res://game/island/island.tres") as IslandSettings).duplicate() as IslandSettings, PlaceMap.open(strPath))
	await resPlace.prepare()
	var vc3At: Vector3 = resPlace.objRoads.arrNodes[2].at
	_expect(CityLook.has_screens(vc3At + Vector3(60.0, 0.0, 0.0)) and not CityLook.has_screens(vc3At + Vector3(300.0, 0.0, 0.0)), "the famous crossing has its screens round it")
	for objJunction: RoadJunction in resPlace.objRoads.arrJunctions:
		if objJunction.intNode == 2:
			var intWith: int = (RoadPaint.new().build(objJunction, resPlace.objRoads)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			objJunction.dicNode.erase("scramble")
			var intWithout: int = (RoadPaint.new().build(objJunction, resPlace.objRoads)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			_expect(intWith > intWithout + 60, "and bars from corner to corner")
	CityLook.use(IslandSettings.new())
	_expect(not CityLook.bolOn and not CityLook.has_screens(vc3At), "and none of it anywhere else")


## A racetrack: one loop of two roads, without junctions, that is as wide as the file says. Riders use that width, there is
## room for the pits, and the paint has no middle line.
func _check_track(strPath: String) -> void:
	for arrWide: Array in [[12.0, true], [9, true], [7.0, false], [40.0, false], ["wide", false]]:
		_write(strPath, _about().merged({"course": _loop(arrWide[0])}), _heights())
		_expect(PlaceMap.open(strPath).strFault.is_empty() == bool(arrWide[1]), "a racetrack %s m wide is %s" % [arrWide[0], "read" if bool(arrWide[1]) else "refused"])
	_write(strPath, _about().merged({"course": _loop(12.0)}), _heights())
	var resPlace: PlaceSettings = PlaceSettings.make((load("res://game/island/island.tres") as IslandSettings).duplicate() as IslandSettings, PlaceMap.open(strPath))
	await resPlace.prepare()
	var objNet: RoadNet = resPlace.objRoads
	var objRoute: RoadRoute = objNet.arrRoutes[0]
	var bolWide: bool = true
	var bolKind: bool = true
	for intRoad: int in objNet.arrRoads.size():
		var objRoad: RoadLine = objNet.arrRoads[intRoad]
		for intAt: int in floori(objRoad.length() / 10.0):
			var fltAt: float = float(intAt) * 10.0
			var bolBay: bool = objRoute.objPit != null and objRoute.objPit.objRoad == objRoad and fltAt > objRoute.objPit.fltFrom - 5.0 and fltAt < objRoute.objPit.fltTo + 5.0
			bolWide = bolWide and (bolBay or is_equal_approx(objRoad.half(fltAt), 6.0))
			bolKind = bolKind and objNet.objSides.kind_at(intRoad, fltAt) == RoadSides.Kind.TRACK
	_expect(bolWide, "it is that wide all the way round")
	_expect(bolKind, "and nothing of a public road stands beside it")
	_expect(is_equal_approx(objRoute.fltMost, 6.0 - RoadRoute.FLT_FROM_EDGE) and Array(objRoute.fltRight).max() > RoadRoute.FLT_MOST, "riders use all of it")
	_expect(objRoute.objPit != null and not objRoute.objPit.is_lane(), "it has a pit bay")
	_check_beside_track(objNet)
	_write(strPath, _about().merged({"course": _loop(12.0, "here")}), _heights())
	_expect(not PlaceMap.open(strPath).strFault.is_empty(), "a pit lane that is nowhere is refused")
	_write(strPath, _about().merged({"course": _loop(12.0, [300.0, -120.0])}), _heights())
	var resPits: PlaceSettings = PlaceSettings.make((load("res://game/island/island.tres") as IslandSettings).duplicate() as IslandSettings, PlaceMap.open(strPath))
	await resPits.prepare()
	_check_pit_lane(resPits.objRoads)
	await _check_banked(strPath, objNet)
	await _check_street(strPath)
	await _check_british(strPath)
	for objJunction: RoadJunction in objNet.arrJunctions:
		var bolWas: bool = objJunction.bolTrack
		var intPlain: int = _painted(objJunction, objNet)
		objJunction.bolTrack = false
		_expect(bolWas and intPlain < _painted(objJunction, objNet), "its two roads join without a middle line")
		objJunction.bolTrack = bolWas


## Kerbs, run-off and barriers, on the loop of _loop(), which turns right all the way.
func _check_beside_track(objNet: RoadNet) -> void:
	var objRoad: RoadLine = objNet.arrRoads[0]
	var fltBend: float = objRoad.length() * 0.5
	_expect(objRoad.gravel(-1.0, fltBend) > 4.0 and objRoad.gravel(1.0, fltBend) == 0.0 and objRoad.gravel(-1.0, 150.0) == 0.0, "run-off outside the bend, %.1f m wide, and nowhere else" % objRoad.gravel(-1.0, fltBend))
	_expect(objRoad.kerb(1.0, fltBend) == TrackSides.FLT_KERB_WIDE and objRoad.kerb(-1.0, fltBend) == 0.0 and objRoad.kerb(-1.0, objRoad.length() - 500.0 + 8.0) > 0.0 and objRoad.kerb(1.0, 150.0) == 0.0, "a kerb inside the bend, and outside on the way out")
	_expect(RoadBike._off_paved(objRoad, 6.5, fltBend) < 0.0 and RoadBike._off_paved(objRoad, -6.5, fltBend) > 0.0, "which is ridden like the road")
	var bolHeld: bool = true
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	for objEach: RoadLine in objNet.arrRoads:
		for intAt: int in floori(objEach.length() / 10.0) + 1:
			var fltAt: float = float(intAt) * 10.0
			var vc2Right: Vector2 = RoadSides._right(objEach, fltAt)
			for fltSide: float in [-1.0, 1.0]:
				var cbOut: Callable = func(fltOut: float) -> Vector3: return objEach.at(fltAt) + Vector3(vc2Right.x, 0.0, vc2Right.y) * fltSide * (objEach.edge(fltSide, fltAt) + fltOut)
				objSpot.intRoad = -1
				objNet.objSides.find(cbOut.call(1.0), objSpot)
				bolHeld = bolHeld and objNet.objSides.hit(objSpot, cbOut.call(1.9), cbOut.call(2.5), 0.0).dot(vc2Right * fltSide) < -0.9
	_expect(bolHeld, "a barrier holds riders in all the way round, over the joins too")


func _check_pit_lane(objNet: RoadNet) -> void:
	var objRoute: RoadRoute = objNet.arrRoutes[0]
	var objPit: PitBay = objRoute.objPit
	_expect(objPit != null and objPit.is_lane() and objPit.place(objPit.fltLong * 0.5, 0.0).origin.distance_to(Vector3(300.0, 30.0, -126.0)) < 30.0, "the map says where the pit lane is")
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	var vc2Out: Vector2 = Vector2(0.0, -1.0)
	var arrHits: Array[Vector2] = []
	for vc2Go: Vector2 in [Vector2(0.4, 1.0), Vector2(2.4, 1.8), Vector2(3.0, 4.0)]: # From the track, from the lane, along it.
		var vc3From: Vector3 = objPit.place(objPit.fltLong * 0.5, vc2Go.x).origin
		objNet.objSides.find(vc3From, objSpot)
		arrHits.append(objNet.objSides.hit(objSpot, vc3From, objPit.place(objPit.fltLong * 0.5, vc2Go.y).origin, 0.0))
	_expect(arrHits[0].dot(vc2Out) < -0.9 and arrHits[1].dot(vc2Out) > 0.9 and arrHits[2] == Vector2.ZERO, "a wall is between it and the track, from both sides")
	objNet.objSides.find(objPit.place(objPit.arrBoxes[0], objPit.fltBoxOut).origin, objSpot)
	var bolIn: bool = objPit.is_in(objSpot)
	objNet.objSides.find(objPit.place(objPit.arrBoxes[0], -1.0).origin, objSpot)
	_expect(bolIn and not objPit.is_in(objSpot), "the boxes are in it, and the track is not")


## One of the two bends banked: the road tilts there, everything beside it goes up with it, and riders go round it faster.
func _check_banked(strPath: String, objFlat: RoadNet) -> void:
	_write(strPath, _about().merged({"course": _loop(12.0, null, [["here", 0.0]])}), _heights())
	_expect(not PlaceMap.open(strPath).strFault.is_empty(), "a banked bend that is nowhere is refused")
	_write(strPath, _about().merged({"course": _loop(12.0, null, [[620.0, 0.0]])}), _heights())
	var resPlace: PlaceSettings = PlaceSettings.make((load("res://game/island/island.tres") as IslandSettings).duplicate() as IslandSettings, PlaceMap.open(strPath))
	await resPlace.prepare()
	var objNet: RoadNet = resPlace.objRoads
	var objRoad: RoadLine = objNet.arrRoads[0]
	var fltBend: float = objRoad.length() * 0.5
	_expect(objRoad.vc2Banks.size() == 1 and objNet.arrRoads[1].fltBank.is_empty() and objRoad.bank(150.0) == 0.0, "one bend is banked, and nothing else")
	var fltHigh: Array = [-20.0, -6.0, 0.0, 6.0, 20.0].map(func(fltAcross: float) -> float: return snappedf(objRoad.at(fltBend).y + objRoad.rise(fltAcross, fltBend) - 30.0, 0.01))
	_expect(str(fltHigh) == str([TrackSides.FLT_BANK_HIGH, TrackSides.FLT_BANK_HIGH, TrackSides.FLT_BANK_HIGH * 0.5, 0.0, 0.0]), "its outer edge is higher than the inner one, and it is level beyond both: %s" % [fltHigh])
	var fltLeast: float = INF # How far the ground is below the tarmac, at least; it is drawn in squares of 2.7 m.
	var fltAt: float = objRoad.vc2Banks[0].x - 20.0
	while fltAt < objRoad.vc2Banks[0].y + 20.0:
		var vc2Right: Vector2 = RoadSides._right(objRoad, fltAt)
		for intAcross: int in range(-6, 7):
			var vc3On: Vector3 = objRoad.at(fltAt) + Vector3(vc2Right.x, 0.0, vc2Right.y) * float(intAcross)
			for vc2Way: Vector2 in [Vector2(1.9, 0.0), Vector2(0.0, 1.9), Vector2(1.35, 1.35), Vector2(1.35, -1.35)]:
				var fltGround: float = (resPlace.height(vc3On.x + vc2Way.x, vc3On.z + vc2Way.y) + resPlace.height(vc3On.x - vc2Way.x, vc3On.z - vc2Way.y)) * 0.5
				fltLeast = minf(fltLeast, vc3On.y + objRoad.rise(float(intAcross), fltAt) - fltGround)
		fltAt += 3.0
	_expect(fltLeast > 0.03, "the ground stays below the tarmac (%.2f m)" % fltLeast)
	var objRoute: RoadRoute = objNet.arrRoutes[0]
	var fltTilts: Array = Array(objRoute.fltBank)
	_expect(fltTilts.max() > 0.15 and fltTilts.min() >= 0.0, "riders know that it falls to their right there")
	_expect(objRoute.fltLapTime < objFlat.arrRoutes[0].fltLapTime - 0.2, "and go round it faster (%.1f s a lap, not %.1f)" % [objRoute.fltLapTime, objFlat.arrRoutes[0].fltLapTime])
	var nodBike: MotorbikeController = MotorbikeController.new()
	var fltFlat: float = nodBike.most_lean(1.0)
	nodBike.fltCamber = 0.2
	_expect(nodBike.most_lean(1.0) > fltFlat and nodBike.most_lean(-1.0) < fltFlat and nodBike.side_pull() > 1.9, "a bike can lean further into a banked bend, and less the other way")
	nodBike.free()


## The loop through a town by the Mediterranean: barriers close by, no run-off, a tunnel with a house on it, and boats.
func _check_street(strPath: String) -> void:
	var dicCourse: Dictionary = _loop(10.0)
	for dicRoad: Dictionary in dicCourse.roads:
		dicRoad["street"] = true
	dicCourse.roads[0]["tunnels"] = [[200.0, 350.0]]
	var arrBoats: Array = [{"x": 10.0, "z": 700.0, "turn": 1.5, "long": 12.0}, {"x": 20.0, "z": 700.0, "turn": 1.5, "long": 30.0}, {"x": 0.0, "z": 0.0, "long": 1.0e9}, {"x": 1.0}, "none"]
	var arrOnTop: Array[int] = _box(275.0, -120.0, 18.0, 19.0)
	arrOnTop[4] = 0x400 + RealHouses.Kind.APARTMENTS
	_write(strPath, _about().merged({"course": dicCourse, "look": CityLook.STR_RIVIERA, "boats": arrBoats}), _heights(), PackedInt32Array(arrOnTop + _box(-200.0, -138.0, 10.0, 10.0)))
	var objPlace: PlaceMap = PlaceMap.open(strPath)
	_expect(objPlace.arrBoats.size() == 2 and BoatMesh.places(objPlace.arrBoats, true, Vector3.ZERO, 0.0).size() + BoatMesh.places(objPlace.arrBoats, false, Vector3.ZERO, 0.0).size() == 2, "the boats that make sense are there")
	var resPlace: PlaceSettings = PlaceSettings.make((load("res://game/island/island.tres") as IslandSettings).duplicate() as IslandSettings, objPlace)
	await resPlace.prepare()
	_expect(CityLook.bolRiviera and CityLook.bolCity and not CityLook.bolOn, "the town has the look it asks for")
	var objNet: RoadNet = resPlace.objRoads
	var objRoad: RoadLine = objNet.arrRoads[0]
	var bolHeld: bool = true
	var bolPlain: bool = true
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	for objEach: RoadLine in objNet.arrRoads:
		for intAt: int in floori(objEach.length() / 10.0):
			var fltAt: float = float(intAt) * 10.0 + 5.0 # (Not where one barrier ends and the next begins.)
			var vc2Right: Vector2 = RoadSides._right(objEach, fltAt)
			for fltSide: float in [-1.0, 1.0]:
				bolPlain = bolPlain and objEach.gravel(fltSide, fltAt) == 0.0
				if objEach.in_tunnel(fltAt):
					continue
				var vc3Out: Vector3 = Vector3(vc2Right.x, 0.0, vc2Right.y) * fltSide
				var vc3Edge: Vector3 = objEach.at(fltAt) + vc3Out * objEach.edge(fltSide, fltAt)
				objNet.objSides.find(vc3Edge, objSpot)
				bolHeld = bolHeld and objNet.objSides.hit(objSpot, vc3Edge, vc3Edge + vc3Out * 1.2, 0.0).dot(vc2Right * fltSide) < -0.9
	_expect(bolHeld, "in a town the barriers are close beside the track, all the way round")
	_expect(bolPlain and objNet.arrRoutes[0].bolWalled, "without run-off, and computer riders know it")
	var vc3In: Vector3 = objRoad.at(275.0)
	var vc3Side: Vector3 = Vector3(0.0, 2.0, objRoad.half(275.0) - 0.2)
	_expect(objNet.is_covered(vc3In + vc3Side) and objNet.is_covered(vc3In - vc3Side * Vector3(1.0, -1.0, 1.0)), "its tunnel is as wide as the track")
	var objMesh: TunnelMesh = TunnelMesh.new()
	var fltTop: float = -INF
	for vc3Corner: Vector3 in objMesh.outside(objRoad, objRoad.vc2Tunnels[0], resPlace.natural_height, resPlace.height)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		fltTop = maxf(fltTop, vc3Corner.y + objMesh.vc3Middle.y - 30.0)
	_expect(fltTop < TunnelMesh.FLT_TOP + 1.0, "with a flat roof (%.1f m over the road)" % fltTop)
	var objReal: RealHouses = objNet.objPlaces.objReal
	var fltFoot: float = objReal.house(0, resPlace.height).trnAt.origin.y - RoadPlaces.FLT_FOOT - 30.0
	_expect(objReal.is_on_tunnel(0) and not objReal.is_on_tunnel(1) and objReal.middle(0).is_equal_approx(Vector2(275.0, -120.0)) and absf(fltFoot - TunnelMesh.FLT_TOP) < 0.6, "a house stands on it (%.1f m over the road)" % fltFoot)
	_expect(objReal.hit(vc3In + Vector3(-12.0, 0.0, 0.0), vc3In, 0.0, 0.35) == Vector2.ZERO, "and is not in the way below")
	CityLook.use(IslandSettings.new())
	_expect(not CityLook.bolCity and not CityLook.bolRiviera, "and other land has not got that look")


## A red telephone box round the corner of a side street, on a British map only, and the look of the middle of London.
func _check_british(strPath: String) -> void:
	var dicCourse: Dictionary = _course()
	for intLook: int in (dicCourse.roads[2].beside as Array).size():
		dicCourse.roads[2].beside[intLook] = "terraces"
	for dicOne: Dictionary in [{"lat": 53.5, "lon": -0.3, "want": 1}, {"lat": 48.85, "lon": 2.35, "want": 0}, {"lat": 53.35, "lon": -6.26, "want": 0}, {"want": 0}, {"lat": 53.5, "lon": -0.3, "look": CityLook.STR_LOOK, "want": 0}, {"lat": 51.5, "lon": -0.13, "look": CityLook.STR_BRITISH, "want": 1}]:
		var strWhere: String = "%s, %s" % [dicOne.get("lat", "nowhere"), dicOne.get("look", "no look")]
		var arrTall: Array[int] = _box(-150.0, -175.0, 20.0, 12.0)
		arrTall[3] = 5000 << 16
		arrTall[4] = RealHouses.Kind.TOWER
		var arrLow: Array[int] = _box(-100.0, -175.0, 20.0, 12.0)
		arrLow[3] = 1800 << 16
		arrLow[4] = RealHouses.Kind.TOWER
		var arrOld: Array[int] = _box(-50.0, -175.0, 12.0, 12.0)
		arrOld[3] = 9600 << 16
		arrOld[4] = RealHouses.Kind.APARTMENTS
		var bolLondon: bool = str(dicOne.get("look", "")) == CityLook.STR_BRITISH
		var strBefore: String = str(dicCourse.roads[0].name)
		if bolLondon:
			dicCourse.roads[0].name = CityLook.ARR_RED[0]
		_write(strPath, _about().merged({"course": dicCourse}).merged(dicOne), _heights(), PackedInt32Array(arrTall + arrLow + arrOld))
		dicCourse.roads[0].name = strBefore
		var resPlace: PlaceSettings = PlaceSettings.make((load("res://game/island/island.tres") as IslandSettings).duplicate() as IslandSettings, PlaceMap.open(strPath))
		await resPlace.prepare()
		var objNet: RoadNet = resPlace.objRoads
		var arrBoxes: Array[RoadPlaces.Place] = []
		for objPlace: RoadPlaces.Place in objNet.objPlaces.arrPlaces:
			if objPlace.intSort == RoadPlaces.Sort.PHONE_BOX:
				arrBoxes.append(objPlace)
		_expect(arrBoxes.size() == int(dicOne.want), "%d telephone boxes (%s)" % [arrBoxes.size(), strWhere])
		if arrBoxes.size() == 1:
			var objBox: RoadPlaces.Place = arrBoxes[0]
			var objRoad: RoadLine = objNet.arrRoads[objBox.intRoad]
			var fltIn: float = objBox.fltAlong - RoadNet.turn_of(objNet.arrNodes[objRoad.intFrom])
			_expect(objRoad.strName == "Side lane" and fltIn > 2.0 and fltIn < 6.0 and objBox.fltSide > 0.0 and objBox.fltOut > 0.3, "%.1f m down the side street, off the tarmac" % fltIn)
			var vc3Way: Vector3 = RoadPlaces.way(objRoad, objBox.fltAlong)
			var vc3In: Vector3 = objRoad.at(objBox.fltAlong) + Vector3(-vc3Way.z, 0.0, vc3Way.x) * objBox.fltSide * (objRoad.edge(objBox.fltSide, objBox.fltAlong) + objBox.fltOut + objBox.vc3Size.z * 0.5)
			var objSpot: RoadSides.Spot = RoadSides.Spot.new()
			objNet.objSides.find(vc3In, objSpot)
			_expect(objNet.objPlaces.blocked(objSpot, vc3In, vc3In, 0.0, 0.35) != Vector2.ZERO, "and solid")
		if str(dicOne.get("look", "")) == CityLook.STR_BRITISH:
			_expect(CityLook.bolBritish and CityLook.bolCity and not CityLook.bolOn and not CityLook.bolRiviera, "the city has the British look")
			var objReal: RealHouses = objNet.objPlaces.objReal
			var objTall: RoadPlaces.House = objReal.house(0, resPlace.height)
			var objLow: RoadPlaces.House = objReal.house(1, resPlace.height)
			_expect(CityMesh.stuff(objTall.intKind, false) == RoadSideMesh.Stuff.TOWER and CityMesh.stuff(objLow.intKind, true) == RoadSideMesh.Stuff.SASH and CityMesh.stuff(objReal.house(2, resPlace.height).intKind, false) == RoadSideMesh.Stuff.SASH, "with glass only on high modern ones")
			_check_red_road(objNet, resPlace)
			_check_fronts(objLow)
			_expect(CityMesh.sashes(20.0, 18.0) == Vector2(7.0, 5.0) and CityMesh.sashes(0.5, 1.0) == Vector2.ONE, "and whole windows on the rest")
			_expect(objNet.objSides.kind_at(0, 400.0) == RoadSides.Kind.TOWN, "all of it is a town")
	CityLook.use(IslandSettings.new())
	_expect(not CityLook.bolBritish and not CityLook.bolCity, "and other land has not got that look")


## The Mall: a red surface, flags to hit on both sides, and trees in rows.
func _check_red_road(objNet: RoadNet, resPlace: PlaceSettings) -> void:
	var objRoad: RoadLine = objNet.arrRoads[0]
	var intSides: Vector2i = Vector2i.ZERO
	for objPlace: RoadPlaces.Place in objNet.objPlaces.arrPlaces:
		if objPlace.intSort == RoadPlaces.Sort.FLAG:
			_expect(CityLook.is_red(objNet.arrRoads[objPlace.intRoad].strName) and objPlace.vc3Size.x > 0.0, "a flag by the red road alone, solid")
			intSides += Vector2i.RIGHT if objPlace.fltSide < 0.0 else Vector2i.DOWN
	_expect(intSides.x > 2 and intSides.y > 2, "%s flags on its two sides" % intSides)
	for intRoad: int in [0, 2]:
		var bytBuiltUp: PackedByteArray = RoadView.built_up(objNet, intRoad)
		var bytMiddles: PackedByteArray = PackedByteArray()
		bytMiddles.resize(bytBuiltUp.size())
		var arrStrip: Array = RoadView.strip(objNet.arrRoads[intRoad], 0, 20, bytBuiltUp, bytMiddles, 0.0, 60.0, Vector3.ZERO)
		var fltBlue: float = (arrStrip[Mesh.ARRAY_COLOR] as PackedColorArray)[0].b
		_expect((absf(fltBlue - 0.5) < 0.35) == (intRoad == 0), "%s is %s" % [objNet.arrRoads[intRoad].strName, "red" if intRoad == 0 else "not red"])
	var objTrees: RoadSideTrees = RoadSideTrees.new()
	objTrees.plant(objNet, resPlace, 0, 100.0, 300.0)
	_expect((objTrees.arrPlaces[RoadSideTrees.Sort.BROAD] as Array).size() > 40, "%d trees along 200 m of it" % (objTrees.arrPlaces[RoadSideTrees.Sort.BROAD] as Array).size())
	_expect(objRoad.strName == CityLook.ARR_RED[0], "and it has its name")


## What the shader reads from a colour is still there once it is in a mesh, and all kinds of fronts are used.
func _check_fronts(objLow: RoadPlaces.House) -> void:
	var intMany: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	for intDice: int in range(0, 0x10000, 97):
		var colWall: Color = CityLook.british_wall(intDice, intDice * 7 & 0xffff, Vector2(12.0, 16.0))
		intMany[CityLook.front(colWall)] += 1
		intMany[3] += int(CityLook.has_slates(colWall))
	_expect(intMany[0] > 50 and intMany[1] > 50 and intMany[2] > 50 and intMany[3] > 200, "fronts of stone, stucco and brick, and slate roofs: %s" % intMany)
	_expect(not CityLook.has_slates(CityLook.british_wall(5, 5, Vector2(4.0, 16.0))) and not CityLook.has_slates(CityLook.british_wall(5, 5, Vector2(12.0, 50.0))), "but no slates on narrow or very high ones")
	for intStyle: int in 3:
		objLow.colWall = Color8(200, 180 | 1, 160 | intStyle)
		objLow.intShown = 0
		var arrShell: Array = BritishMesh.new().shells([objLow] as Array[RoadPlaces.House], Vector3.ZERO)
		var colFirst: Color = (arrShell[Mesh.ARRAY_COLOR] as PackedColorArray)[0]
		_expect(CityLook.front(Color(colFirst.g, colFirst.b, colFirst.a)) == intStyle and CityLook.has_slates(Color(colFirst.g, colFirst.b, colFirst.a)), "front %d is still known in its mesh" % intStyle)
		var fltTop: float = -INF
		for vc3Corner: Vector3 in arrShell[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			fltTop = maxf(fltTop, vc3Corner.y - objLow.trnAt.origin.y)
		_expect(fltTop >= objLow.vc3Size.y and fltTop < objLow.vc3Size.y + 2.5, "its roof is %.1f m up, its height %.1f" % [fltTop, objLow.vc3Size.y])
	CityLook.dicShops = {}
	var intDoors: int = (BritishMesh.new().trimmings([objLow] as Array[RoadPlaces.House], Vector3.ZERO)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var vc3Front: Vector3 = CityMesh.side(objLow, 0).origin
	CityLook.dicShops[Vector2i((Vector2(vc3Front.x, vc3Front.z) / CityLook.FLT_SHOP_SQUARE).floor())] = true
	objLow.intDice = 1 << 7
	var intShops: int = (BritishMesh.new().trimmings([objLow] as Array[RoadPlaces.House], Vector3.ZERO)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	_expect(intDoors > 0 and intShops > 0 and intDoors != intShops, "front doors, and shops in a street that has them")


static func _painted(objJunction: RoadJunction, objNet: RoadNet) -> int:
	var arrMesh: Array = RoadPaint.new().build(objJunction, objNet)
	return (arrMesh[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if not arrMesh.is_empty() else 0


## A racetrack of two straights and two half circles, ridden one way round, with a pit lane there if it is told where.
static func _loop(varWide: Variant, varPit: Variant = null, varBanked: Variant = null) -> Dictionary:
	var arrRoads: Array[Dictionary] = []
	for fltSide: float in [1.0, -1.0]:
		var vc2Corners: PackedVector2Array = PackedVector2Array([Vector2(0.0, -120.0 * fltSide)])
		for intTurn: int in range(-90, 91, 2):
			vc2Corners.append((Vector2(500.0, 0.0) + Vector2.from_angle(deg_to_rad(float(intTurn))) * 120.0) * fltSide)
		vc2Corners.append(Vector2(0.0, 120.0 * fltSide))
		arrRoads.append(_road("Loop", 0 if fltSide > 0.0 else 1, 1 if fltSide > 0.0 else 0, vc2Corners).merged({"track": true, "width": varWide}))
	return {
		"nodes": [{"name": "North", "x": 0.0, "y": 30.0, "z": -120.0, "turn": 26.0}, {"name": "South", "x": 0.0, "y": 30.0, "z": 120.0, "turn": 26.0}],
		"roads": arrRoads, "routes": [{"name": "Loop", "roads": [0, 1], "start": [100.0, -120.0]}.merged({"pit": varPit} if varPit != null else {}).merged({"banked": varBanked} if varBanked != null else {})],
	}


static func _node(fltX: float, dicMore: Dictionary) -> Dictionary:
	return {"name": "Corner", "x": fltX, "y": 30.0, "z": 0.0, "turn": 26.0}.merged(dicMore)


## Two corners, with a road north and a road south between them, and a lane off the northern one.
func _course() -> Dictionary:
	var arrRoads: Array[Dictionary] = []
	for fltSide: float in [-1.0, 1.0]:
		var vc2Corners: PackedVector2Array = PackedVector2Array([Vector2(-500.0, 0.0), Vector2(-400.0, 100.0 * fltSide), Vector2(-300.0, 140.0 * fltSide), Vector2(300.0, 140.0 * fltSide), Vector2(400.0, 100.0 * fltSide), Vector2(500.0, 0.0)])
		arrRoads.append(_road("North road" if fltSide < 0.0 else "South road", 0, 1, vc2Corners))
	@warning_ignore("integer_division")
	var intMiddle: int = (arrRoads[0].line as Array).size() / 6 # Half the points, of three numbers each. Rounding down is meant.
	var fltAt: float = float(arrRoads[0].line[intMiddle * 3])
	arrRoads.append(_road("Side lane", 2, 3, PackedVector2Array([Vector2(fltAt, -140.0), Vector2(fltAt, -260.0)])))
	return {
		"nodes": [_node(-500.0, {}), _node(500.0, {}), {"name": "Turning", "x": fltAt, "y": 30.0, "z": -140.0, "turn": 14.0, "trunk": 0, "side": -1, "point": intMiddle}, {"name": "End", "x": fltAt, "y": 30.0, "z": -260.0, "end": true}],
		"roads": arrRoads, "routes": [{"name": "Round the houses", "roads": [0, -2]}, {"name": "The other way", "roads": [1, -1], "start": [200.0, 140.0]}, {"name": "round the [houses]", "roads": [0, -2]}],
	}


static func _road(strName: String, intFrom: int, intTo: int, vc2Corners: PackedVector2Array) -> Dictionary:
	var vc2Points: PackedVector2Array = RoadPlanner._resample(vc2Corners, 4.0)
	var arrLine: Array = []
	for vc2Point: Vector2 in vc2Points:
		arrLine.append_array([vc2Point.x, 30.0, vc2Point.y])
	return {"name": strName, "from": intFrom, "to": intTo, "step": RoadPlanner._long(vc2Points) / float(vc2Points.size() - 1), "line": arrLine, "beside": ["houses", "houses", "houses", "houses", "terraces", "terraces", "terraces", "open"]}


## As a player would: the title card says Ride, and a ride is filed under the place's own name.
func _check_ride(strPath: String) -> void:
	var strWas: String = RideStats.strFolder
	RideStats.strFolder = "user://place-map-check"
	var dicAbout: Dictionary = _about()
	dicAbout["course"] = _course()
	dicAbout.course.roads[1]["tunnels"] = [[420.0, 600.0]]
	DirAccess.remove_absolute(strPath)
	# Bus stops: two beside the north road, one of a road that goes another way, and one far from any.
	dicAbout["stops"] = [{"name": "Test Lane", "x": -120.0, "z": -145.0, "way": 90.0, "shelter": true}, {"name": "Test Lane", "x": -80.0, "z": -135.0, "way": 270.0, "shelter": false}, {"name": "Across", "x": 60.0, "z": -145.0, "way": 0.0, "shelter": false}, {"name": "Far", "x": 0.0, "z": 0.0, "way": 90.0}, 3]
	# A railway over both roads, that ends south of them at a platform, a bit of a garden railway, and nonsense.
	dicAbout["rails"] = {
		"lines": [{"line": [-200.0, -390.0, -200.0, 0.0, -200.0, 390.0]}, {"line": [-250.0, 120.0, -250.0, 160.0], "narrow": true}, {"line": [1.0, "here"]}, 3],
		"buffers": [{"x": -200.0, "z": 390.0, "way": 0.0}], "platforms": [{"name": "Test Halt", "ref": "1", "outline": [-198.3, 200.0, -194.0, 200.0, -194.0, 320.0, -198.3, 320.0]}, {"outline": [1.0, 2.0]}],
		"sheds": [{"x": -200.0, "z": 230.0, "wide": 40.0, "deep": 16.0, "turn": 90.0, "high": 6.0}, "none"],
	}
	# One house too near the north road, one right on it, one far off, and a cottage that belongs right against the path.
	var arrCottage: Array[int] = _box(-50.0, -158.0, 5.0, 8.0)
	arrCottage[4] = 0x200 + RealHouses.Kind.COTTAGE
	_write(strPath, dicAbout, _heights(), PackedInt32Array(_box(-150.0, -150.0, 8.0, 8.0) + _box(100.0, -140.0, 20.0, 20.0) + _box(-900.0, 700.0, 9.0, 7.0) + arrCottage))
	GameSettings.strPlace = STR_FILE
	reload_current_scene()
	await process_frame
	var nodMain: Main = await _loaded()
	_expect(nodMain.get_place() != null and nodMain.has_routes() and nodMain.nodStart.visible, "the same land with roads has a route and a start line")
	if not nodMain.has_routes():
		return
	var ctlTitle: TitleMenu = nodMain._ctlMenu as TitleMenu
	_expect(ctlTitle._btnRide.text == "Ride" and not ctlTitle._btnRide.disabled and ctlTitle._optRoute.text.begins_with("Round the houses, ") and ctlTitle._lblRoute.text.contains("miles") and ctlTitle._lblStart.text.begins_with("Already"), "the title card offers to ride it")
	await _picture("ride_title")
	var objNet: RoadNet = nodMain.get_net()
	_expect(objNet.objSides.kind_at(0, 100.0) == RoadSides.Kind.ESTATE and objNet.objSides.kind_at(0, 250.0) == RoadSides.Kind.TOWN, "what stands beside the road is as the file says")
	_expect(nodMain.nodBarriers.get_child_count() > 0, "the lane is closed off")
	_expect(RaceBarriers.detours(objNet, objNet.arrRoutes[0]).size() == 1 and RaceBarriers.detours(objNet, objNet.arrRoutes[0])[0].turn == 0.0, "with a sign that says to ride straight on")
	_expect(ctlTitle._optRoute.item_count == 3 and ctlTitle._optRoute.get_item_text(2).begins_with("round the houses 2, "), "every route of the file is there to pick, each with a name of its own")
	ctlTitle._on_route(1)
	var objRoute: RoadRoute = objNet.arrRoutes[1]
	_expect(nodMain.intRoute == 1 and GameSettings.strPlaceRoute == "The other way" and nodMain.wanted_route() == 1, "another one can be picked, and is kept by its name")
	_expect(Vector2(objRoute.at(0.0).x, objRoute.at(0.0).z).distance_to(Vector2(200.0, 140.0)) < 4.0, "it starts where the file says")
	ctlTitle._on_route(0)
	await _check_houses(nodMain)
	_check_tunnel(objNet, nodMain.nodTerrain.settings as PlaceSettings)
	ctlTitle.ride_pressed.emit()
	await _ready_again(nodMain)
	_expect(nodMain.nodBike.objRoute != null, "the bike is on it")
	nodMain.nodStats._bolChanged = true
	nodMain.pause()
	await process_frame
	_expect(FileAccess.file_exists(RideStats.strFolder.path_join("island_place_testing.cfg")), "its numbers are kept apart from the island's")
	(nodMain._ctlMenu as PauseMenu).title_pressed.emit()
	await _ready_again(nodMain)
	for strFile: String in DirAccess.get_files_at(RideStats.strFolder):
		DirAccess.remove_absolute(RideStats.strFolder.path_join(strFile))
	DirAccess.remove_absolute(RideStats.strFolder)
	RideStats.strFolder = strWas


## The south road's tunnel: a roof over the road, walls beside it, and the land cut down to it.
func _check_tunnel(objNet: RoadNet, resPlace: PlaceSettings) -> void:
	var objRoad: RoadLine = RoadNet.whole(objNet.arrRoads, 1)
	_expect(objRoad.vc2Tunnels.size() == 1 and objRoad.in_tunnel(500.0) and not objRoad.in_tunnel(400.0), "the south road has its tunnel")
	var vc3In: Vector3 = objRoad.at(500.0)
	_expect(objNet.is_covered(vc3In + Vector3.UP * 2.0) and not objNet.is_covered(vc3In + Vector3.UP * 9.0) and not objNet.is_covered(objRoad.at(390.0) + Vector3.UP * 2.0), "one is under its roof there, not on top of it or before it")
	_expect(resPlace.height(vc3In.x, vc3In.z) < vc3In.y, "the road is clear of the land")
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	var bolWalls: bool = objNet.objSides.find(vc3In, objSpot)
	for fltSide: float in [-1.0, 1.0]:
		var vc3Side: Vector3 = Vector3(objSpot.vc2Right.x, 0.0, objSpot.vc2Right.y) * fltSide
		bolWalls = bolWalls and objNet.objSides.hit(objSpot, vc3In + vc3Side * 3.0, vc3In + vc3Side * 5.0, 0.5) != Vector2.ZERO
	_expect(bolWalls, "with a wall on both sides")
	var objMesh: TunnelMesh = TunnelMesh.new()
	var arrInside: Array = objMesh.inside(objRoad, objRoad.vc2Tunnels[0])
	var fltLow: float = INF # The lowest part over the road's middle, and whether anything stands in the way at the mouths.
	for vc3Corner: Vector3 in arrInside[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		var vc3Here: Vector3 = vc3Corner + objMesh.vc3Middle
		if absf(vc3Here.z - 140.0) < 2.0:
			fltLow = minf(fltLow, vc3Here.y - 30.0)
	_expect(fltLow > 4.0, "and %.1f m of room over the road, all the way through" % fltLow)


## A house in the map file's own numbers, looking south.
static func _box(fltX: float, fltZ: float, fltWide: float, fltDeep: float) -> Array[int]:
	return [roundi(fltX * 100.0), roundi(fltZ * 100.0), (roundi(fltWide * 100.0) << 16) + roundi(fltDeep * 100.0), (520 << 16) + 250, 0]


## Bus stops stand on the left of their buses, and only beside their own road.
func _check_stops(objNet: RoadNet) -> void:
	var arrStops: Array[RoadPlaces.Place] = []
	var arrShelters: Array[RoadPlaces.Place] = []
	for objPlace: RoadPlaces.Place in objNet.objPlaces.arrPlaces:
		if objPlace.intSort == RoadPlaces.Sort.STOP:
			arrStops.append(objPlace)
		elif objPlace.intSort == RoadPlaces.Sort.SHELTER:
			arrShelters.append(objPlace)
	_expect(arrStops.size() == 2 and arrShelters.size() == 1, "two bus stops, one with a shelter, and none where their road isn't")
	if arrStops.size() != 2 or arrShelters.size() != 1:
		return
	var bolLeft: bool = arrStops[0].fltSide == -float(arrStops[0].intFacing) and arrStops[1].fltSide == -float(arrStops[1].intFacing)
	_expect(bolLeft and arrStops[0].intFacing == -arrStops[1].intFacing and arrStops[0].strText == "Test Lane", "one each way, on the left, with its name")
	var objRoad: RoadLine = objNet.arrRoads[arrShelters[0].intRoad]
	var vc3Way: Vector3 = RoadPlaces.way(objRoad, arrShelters[0].fltAlong)
	var vc3In: Vector3 = objRoad.at(arrShelters[0].fltAlong) + Vector3(-vc3Way.z, 0.0, vc3Way.x) * arrShelters[0].fltSide * (objRoad.edge(arrShelters[0].fltSide, arrShelters[0].fltAlong) + 1.3)
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	objNet.objSides.find(vc3In, objSpot)
	_expect(vc3In.z < -140.0 and objNet.objPlaces.blocked(objSpot, vc3In, vc3In, 0.0, 0.35) != Vector2.ZERO, "the shelter is solid")


## The railway lies on the ground, crosses the roads on the level with nothing in its way, and has lights there.
func _check_rails(objNet: RoadNet, resPlace: PlaceSettings) -> void:
	var objRails: RailNet = objNet.objRails
	_expect(objRails != null and objRails.arrTracks.size() == 2 and objRails.arrPlatforms.size() == 1 and objRails.arrSheds.size() == 1 and objRails.arrBuffers.size() == 1, "the railway is read, without the nonsense")
	if objRails == null or objRails.arrTracks.size() != 2:
		return
	var intFull: int = 0
	var bolFree: bool = true
	for objCrossing: RailNet.Crossing in objRails.arrCrossings:
		intFull += 0 if objCrossing.bolNarrow else 1
		for objRun: RoadSides.Run in objNet.objSides.arrRuns:
			if objRun.intRoad == objCrossing.intRoad and objRun.fltFrom < objCrossing.fltTo and objRun.fltTo > objCrossing.fltFrom:
				bolFree = false
	_expect(objRails.arrCrossings.size() == 3 and intFull == 2, "it crosses both roads, and the garden railway one")
	_expect(bolFree, "no wall, hedge or path stands in its way")
	var intSorts: Array[int] = [0, 0]
	var bolLeft: bool = true
	for objPlace: RoadPlaces.Place in objNet.objPlaces.arrPlaces:
		if objPlace.intSort == RoadPlaces.Sort.CROSSING:
			intSorts[0] += 1
			bolLeft = bolLeft and objPlace.fltSide == -float(objPlace.intFacing)
		elif objPlace.intSort == RoadPlaces.Sort.BOARDS:
			intSorts[1] += 1
	_expect(intSorts == [4, 6] and bolLeft, "with lights each way on the left, none for the garden railway")
	objRails.settle(resPlace)
	var objTrack: RailNet.Track = objRails.arrTracks[0]
	var fltWorst: float = 0.0
	var intIn: int = 0
	var intAtRoad: int = 0
	for intPoint: int in objTrack.vc2Points.size():
		var vc2At: Vector2 = objTrack.vc2Points[intPoint]
		if is_nan(objTrack.fltRoads[intPoint]):
			intIn += 1 if objTrack.fltBeds[intPoint] < resPlace.height(vc2At.x, vc2At.y) else 0
		else:
			intAtRoad += 1
			fltWorst = maxf(fltWorst, absf(objTrack.fltBeds[intPoint] + RailNet.FLT_RAIL - 30.0))
	_expect(intIn == 0 and intAtRoad >= 6 and fltWorst < 0.05, "it lies on the ground, and level with the roads")
	_expect(resPlace.town(-200.0, 300.0) > 0.9 and objRails.distance(-203.0, 5.0) < 3.4 and objRails.distance(-150.0, 5.0) == RailNet.FLT_SQUARE, "no woods on it")
	var objMesh: RailMesh = RailMesh.new()
	objMesh.platform(objRails.arrPlatforms[0], func(vc2At: Vector2) -> float: return objRails.bed(vc2At) + RailMesh.FLT_PLATFORM, objRails)
	_expect(not objMesh.arrays().is_empty() and not objMesh.arrWords.is_empty() and str(objMesh.arrWords[0].text) == "Test Halt", "the platform has the station's name on it")


## The buildings of the file stand clear of the road, are solid, and are only there while the player is near.
func _check_houses(nodMain: Main) -> void:
	var objNet: RoadNet = nodMain.get_net()
	var objReal: RealHouses = objNet.objPlaces.objReal
	_expect(objReal != null and objReal.count() == 4 and objNet.objPlaces.arrHouses.is_empty(), "the file's buildings are there, and no invented ones")
	if objReal == null:
		return
	_expect(objReal.intMoved == 2 and objReal.intLeftOut == 1, "one is moved back from the road, one left out")
	_expect(objReal.size(1) == Vector2.ZERO and objReal.boxes_in(Vector2i(1, -2)).is_empty(), "the one on the road is gone")
	var vc2Cottage: Vector2 = objReal.middle(3)
	var fltFront: float = objNet.objGround.distance(vc2Cottage.x, vc2Cottage.y + 4.0)
	_expect(absf(fltFront - RealHouses.FLT_CLOSE_ROAD) < 0.1 and absf(vc2Cottage.x + 50.0) < 0.1, "the cottage has come forward to the path")
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	_expect(objNet.objSides.find(Vector3(vc2Cottage.x, 0.0, vc2Cottage.y + 4.0), objSpot) and objNet.objSides.part_at(objSpot, signf(objSpot.fltAcross), RoadSides.Part.WALL) == null, "with no garden wall before it")
	_expect(objReal.house(3, func(_fltX: float, _fltZ: float) -> float: return 0.0).intKind == RealHouses.Kind.COTTAGE, "and it is one")
	_check_stops(objNet)
	_check_rails(objNet, nodMain.nodTerrain.settings as PlaceSettings)
	var vc2At: Vector2 = objReal.middle(0)
	_expect(vc2At.y < -151.0 and objNet.objGround.distance(vc2At.x, vc2At.y + 4.0) >= RealHouses.FLT_FROM_ROAD - 0.05, "the other is behind the garden wall")
	var vc3Front: Vector3 = Vector3(vc2At.x, 30.0, vc2At.y + 4.2)
	_expect(objReal.hit(vc3Front + Vector3(0.0, 0.0, 1.0), vc3Front, 0.0, 0.35).is_equal_approx(Vector2(0.0, 1.0)), "riding into its front pushes back to the road")
	_expect(objReal.hit(Vector3(vc2At.x - 5.0, 30.0, vc2At.y), Vector3(vc2At.x - 4.1, 30.0, vc2At.y), 0.0, 0.35).is_equal_approx(Vector2(-1.0, 0.0)), "and into its side, sideways")
	_expect(objReal.hit(vc3Front + Vector3(0.0, 0.0, 2.0), vc3Front + Vector3(0.0, 0.0, 1.0), 0.0, 0.35) == Vector2.ZERO and objReal.hit(vc3Front, vc3Front, 6.0, 0.35) == Vector2.ZERO, "but not past it or over it")
	_expect(objReal.is_near(vc2At.x, vc2At.y + 6.0, 3.0) and not objReal.is_near(vc2At.x, vc2At.y + 9.0, 3.0), "trees keep off it")
	var resPlace: PlaceSettings = nodMain.nodTerrain.settings as PlaceSettings
	_expect(resPlace.town(vc2At.x, vc2At.y) > 0.9 and resPlace.town(-300.0, -700.0) == 0.0 and resPlace.moisture(vc2At.x, vc2At.y) < 0.35, "no woods or fields where it is built up")
	# A camera of our own, near the house and then away from it.
	var nodReal: RealTownView = nodMain.nodTowns.get_node("Real") as RealTownView
	var nodEye: Camera3D = Camera3D.new()
	nodMain.add_child(nodEye)
	var nodBefore: Camera3D = root.get_camera_3d()
	nodEye.make_current()
	for vc3Step: Vector3 in [Vector3(0.0, 40.0, -100.0), Vector3(1240.0, 60.0, -900.0)]:
		var vc2Origin: Vector2 = nodMain.nodTerrain.get_origin()
		nodEye.global_position = vc3Step - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
		await process_frame
		await process_frame
		while nodMain.nodTowns.is_building():
			await process_frame
		if vc3Step.x == 0.0:
			_expect(nodReal._dicShown.has(Vector3i(floori(vc2At.x / RealTownView.FLT_NEAR_SQUARE), -1, 0)), "whole houses near the camera")
		else:
			_expect(nodReal.count_shown().x == 0 and nodReal.count_shown().y > 0, "from afar only blocks, the houses are freed")
		var nodRails: RailView = nodMain.nodTowns.get_node("Rails") as RailView
		_expect(nodRails.count_shown().x > 0 and (nodRails.count_shown().y > 0) == (vc3Step.x == 0.0), "the railway is there, with its sleepers only from close by")
	nodBefore.make_current()
	nodEye.queue_free()


func _check_game(strPath: String, bolOwn: bool) -> void:
	GameSettings.setup()
	GameSettings.strPlace = STR_FILE
	GameSettings.save_settings()
	GameSettings.strPlace = ""
	GameSettings.load_settings()
	_expect(GameSettings.strPlace == STR_FILE, "the chosen map is saved and loaded")
	change_scene_to_file("res://game/main.tscn")
	var nodMain: Main = await _loaded()
	var objPlace: PlaceMap = nodMain.get_place()
	_expect(objPlace != null and nodMain.strPlaceFault.is_empty() and nodMain.has_routes() != bolOwn, "the place is loaded, %s" % ("without roads" if bolOwn else "with its route"))
	if objPlace == null:
		return
	var resLand: NoiseTerrainSettings = nodMain.nodTerrain.settings
	if bolOwn:
		_expect(absf(resLand.height(0.0, 0.0) - _slope(250)) < 0.05 and absf(resLand.height(-622.5, 333.0) - (_slope(125) + 0.05)) < 0.05, "its heights are right")
	else:
		_check_same(objPlace, resLand)
	var vc2Half: Vector2 = objPlace.half_size()
	_expect(resLand.height(vc2Half.x + 900.0, 0.0) <= IslandSettings.FLT_SEA_BED + 0.1 and resLand.height(0.0, -vc2Half.y - 9000.0) <= IslandSettings.FLT_SEA_BED + 0.1, "sea beyond its edges")
	_expect(nodMain.nodStart.visible != bolOwn and nodMain._ctlMenu is TitleMenu, "the title card is up, and a start line only if there is a route")
	await process_frame
	var ctlTitle: TitleMenu = nodMain._ctlMenu as TitleMenu
	_expect(Rect2(Vector2.ZERO, ctlTitle.size).encloses(ctlTitle._pnlCard.get_global_rect()), "which fits on the screen (%s)" % ctlTitle._pnlCard.get_global_rect())
	await _picture("title")
	nodMain.look_round()
	await _ready_again(nodMain)
	for intKey: Key in ([KEY_B, KEY_R, KEY_N, KEY_M, KEY_F, KEY_2] if bolOwn else [KEY_2]) as Array[Key]:
		var evKey: InputEventKey = InputEventKey.new()
		evKey.physical_keycode = intKey
		evKey.pressed = true
		Input.parse_input_event(evKey)
		await process_frame
	_expect(nodMain.nodBike.objRoute == null and nodMain.nodRide.objRoute == null, "the riding keys do nothing")
	if bolOwn:
		_expect(not nodMain.nodMap._ctlYou.visible and not nodMain.nodMap._ctlArrow.visible, "the route map stays empty")
	var vc3At: Vector3 = nodMain.nodTerrain.to_world(nodMain.nodCamera.global_position)
	var vc2View: Vector2 = objPlace.arrViews[1].at if objPlace.arrViews.size() > 1 else Vector2.ZERO
	_expect(Vector2(vc3At.x, vc3At.z).distance_to(vc2View) < 600.0, "2 goes to its second viewpoint")
	for intView: int in objPlace.arrViews.size() if not _strOut.is_empty() else 0:
		nodMain.nodCamera.go_to_view(intView)
		nodMain.nodLoading.cover()
		await _ready_again(nodMain)
		await _picture("view_%d" % (intView + 1))
	nodMain.pause()
	await process_frame
	_expect(nodMain._ctlMenu is PauseMenu and nodMain.nodStats._bolReady != bolOwn, "it can be paused, with ride numbers only if there is a route")
	await _picture("pause")
	(nodMain._ctlMenu as PauseMenu).title_pressed.emit()
	await _ready_again(nodMain)
	_expect(nodMain._ctlMenu is TitleMenu and not nodMain.needs_loading(), "and back to the title")
	await _check_added(nodMain, strPath)
	# A damaged file: the island comes instead, and the card says why.
	DirAccess.remove_absolute(strPath)
	FileAccess.open(strPath, FileAccess.WRITE).store_string("nonsense")
	reload_current_scene()
	await process_frame
	nodMain = await _loaded()
	_expect(nodMain.get_place() == null and not nodMain.strPlaceFault.is_empty() and nodMain.has_routes(), "a damaged file gives the island")
	var ctlFault: TitleMenu = nodMain._ctlMenu as TitleMenu
	_expect(ctlFault._btnRide.disabled and ctlFault._lblStart.text.contains(nodMain.strPlaceFault), "and the card says why: %s" % ctlFault._lblStart.text)
	await _picture("damaged")
	GameSettings.strPlace = ""
	_expect(nodMain.needs_loading(), "choosing the island again loads it")
	reload_current_scene()
	await process_frame
	nodMain = await _loaded()
	_expect(nodMain.get_place() == null and nodMain.has_routes() and nodMain.nodStart.visible, "and the island is back, with its roads")
	await _picture("island")


## Every so often a height of the file against the land's.
func _check_same(objPlace: PlaceMap, resLand: NoiseTerrainSettings) -> void:
	var fltWorst: float = 0.0
	var vc2Half: Vector2 = objPlace.half_size()
	for intAt: int in range(0, objPlace.intHeights.size(), 997):
		var intX: int = intAt % objPlace.intWide
		@warning_ignore("integer_division") # The row: rounding down is meant.
		var intZ: int = intAt / objPlace.intWide
		var fltFile: float = objPlace.fltLowest + float(objPlace.intHeights[intAt]) * objPlace.fltUnit
		fltWorst = maxf(fltWorst, absf((resLand as IslandSettings).natural_height(float(intX) * objPlace.fltStep - vc2Half.x, float(intZ) * objPlace.fltStep - vc2Half.y) - fltFile))
	_expect(fltWorst < 0.02, "its heights are right (worst %.3f m)" % fltWorst)


func _loaded() -> Main:
	root.disable_3d = true # Nothing to draw behind the loading screen: much quicker without a graphics card.
	while current_scene == null or (current_scene as Main).nodLoading.is_covering() or (current_scene as Main)._ctlMenu == null:
		await process_frame
	root.disable_3d = false
	return current_scene as Main


func _ready_again(nodMain: Main) -> void:
	await process_frame
	root.disable_3d = true
	while nodMain.nodLoading.is_covering():
		await process_frame
	root.disable_3d = false


func _picture(strName: String) -> void:
	if _strOut.is_empty():
		return
	var nodMain: Main = current_scene as Main
	root.disable_3d = true
	while nodMain.nodTerrain.is_loading():
		await process_frame
	root.disable_3d = false
	nodMain.nodLoading.visible = false # (It would still be fading.)
	for intFrame: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_strOut.path_join(strName + ".png"))
