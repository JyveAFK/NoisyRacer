class_name PlaceSettings
extends IslandSettings
## The land of a real place, from a map file (PlaceMap), in place of an island made from a seed. The
## heights and beaches are the real ones, and so are the roads if the file has a route (PlacePlanner) and its
## buildings (RealHouses), or for free riding every street there is (PlaceMap.dicStreets); woods and fields are still invented, by the seed, but not where it is built up.
## Past the edge of the map the ground sinks into the sea.
##
## Drop it in: PlaceSettings.make(resIsland, objPlace) gives settings for the NoiseTerrain with
## everything else (trees, detail) as it is in resIsland. Main does it when a place is chosen.

## Metres from the edge of the map to the sea bed.
const FLT_EDGE: float = 700.0
## Real low land is used right down to the beach: fields from this height above the sea (m).
const FLT_LOWEST_FIELD: float = 2.0
## How far it is to the sea is kept for squares this big (m), and counted no further than the second.
const FLT_SEA_SQUARE: float = 40.0
const FLT_FAR_FROM_SEA: float = 4000.0
## Trees and hedges stay this far from a dock or river (m).
const FLT_NO_TREES_WATER: float = 6.0

## The lowest and highest the sea can be (m from the middle), where there are beaches. Cleethorpes has a little lower and up to
## 2 m higher, but the water is one flat sheet: above 1 m it would stand in the fields behind the sea wall, and on roads.
const VC2_TIDE: Vector2 = Vector2(-2.5, 1.0)
## Out at sea the heights are only a survey's patches of flat water. Under a beach's end they go down this much (m), or
## low tide would show them as slabs.
const FLT_UNDER_TIDE: float = 4.0
## How far round a castle steep ground is bare rock (m).
const FLT_CRAG: float = 120.0

var objPlace: PlaceMap = null
var _intWide: int = 0
var _intLong: int = 0
var _fltStep: float = 1.0
var _fltLowest: float = 0.0
var _fltUnit: float = 1.0
var _fltHalfX: float = 0.0
var _fltHalfZ: float = 0.0
## Metres to the sea from every square, and how many squares there are from west to east and north to south.
var _intToSea: PackedInt32Array = PackedInt32Array()
var _intSeaWide: int = 0
var _intSeaLong: int = 0
## How built up it is, for squares of RealHouses.FLT_TOWN: see RealHouses.town_grid().
var _objHouses: RealHouses = null
var _intTown: PackedInt32Array = PackedInt32Array()
var _intTownWide: int = 0
var _intTownLong: int = 0
## Where there is sand: see PlaceMap.
var _bytSand: PackedByteArray = PackedByteArray()
var _intSandWide: int = 0
var _intSandLong: int = 0
var _fltSandStep: float = 1.0
var _bolTide: bool = false
## Its docks and rivers, or null.
var _objWater: PlaceWater = null


static func make(resIsland: IslandSettings, objFrom: PlaceMap) -> PlaceSettings:
	var resPlace: PlaceSettings = PlaceSettings.new()
	for dicProperty: Dictionary in resIsland.get_property_list():
		var intUsage: int = int(dicProperty.usage)
		if (intUsage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (intUsage & PROPERTY_USAGE_STORAGE) != 0:
			resPlace.set(str(dicProperty.name), resIsland.get(str(dicProperty.name)))
	resPlace.objPlace = objFrom
	resPlace.sea_level = objFrom.fltSea
	resPlace.fltBeachTop = 1.5
	return resPlace


## Somewhere between VC2_TIDE's two. As with a real sea, more often near the ends than half-way.
static func any_tide() -> float:
	return lerpf(VC2_TIDE.x, VC2_TIDE.y, 0.5 + 0.5 * sin(randf() * TAU))


## There is one where there are beaches to see it on. (A big city's quays are made for a sea that stays where it is.)
func has_tide() -> bool:
	return not objPlace.bytSand.is_empty() and objPlace.strLook.is_empty()


func land_name() -> String:
	return objPlace.strName


func title() -> String:
	return objPlace.strName


func file_key() -> String:
	return key_of(objPlace.strName)


## The same for a place of this name, without loading it.
static func key_of(strPlace: String) -> String:
	return "place_" + strPlace.to_snake_case().validate_filename()


func _load_land() -> void:
	CityLook.use(self)
	_intMap = objPlace.intHeights
	_intWide = objPlace.intWide
	_intLong = objPlace.intLong
	_fltStep = objPlace.fltStep
	_fltLowest = objPlace.fltLowest
	_fltUnit = objPlace.fltUnit
	_fltHalfX = objPlace.half_size().x
	_fltHalfZ = objPlace.half_size().y
	_bytSand = objPlace.bytSand
	_intSandWide = objPlace.intSandWide
	_intSandLong = objPlace.intSandLong
	_fltSandStep = objPlace.fltSandStep
	_bolTide = has_tide()
	_bolMapReady = true
	_find_sea()
	_find_town()
	if not objPlace.arrWaters.is_empty():
		_objWater = PlaceWater.new()
		_objWater.setup(objPlace.arrWaters, objPlace.half_size(), sea_level)
	vc2View = Vector2.INF # No viewpoint of the island's.
	var objNet: RoadNet = RoadNet.new() # Empty without a route: nothing to ride on.
	if not objPlace.dicStreets.is_empty():
		await objNet.fetch(self, false, PlacePlanner.make_streets(objPlace.dicStreets, objPlace.intStreets))
		objPlace.dicStreets = {} # They are in the net now, and big.
		objPlace.intStreets = PackedInt32Array()
		_objGround = objNet.objGround
	elif not objPlace.dicCourse.is_empty():
		await objNet.fetch(self, false, PlacePlanner.make(objPlace.dicCourse))
		_objGround = objNet.objGround
	if _objWater != null:
		_objWater.settle(func(fltX: float, fltZ: float) -> float: return super._noise_height(fltX, fltZ))
	objRoads = objNet
	map_progress.emit(1.0)


func thread_copy() -> NoiseTerrainSettings:
	var resCopy: PlaceSettings = super.thread_copy() as PlaceSettings
	if _objWater != null:
		resCopy._objWater = _objWater.thread_view()
	return resCopy


func real_water() -> PlaceWater:
	return _objWater


## The land with the roads cut in, and with its docks and rivers.
func _noise_height(fltX: float, fltZ: float) -> float:
	var fltLand: float = super._noise_height(fltX, fltZ)
	if _objWater == null:
		return fltLand
	var vc4Here: Vector4 = _objWater.find(fltX, fltZ)
	if vc4Here.x == -INF:
		return fltLand
	var fltRoad: float = _objGround.held(fltX, fltZ) if _objGround != null else 0.0 # A road stays, if need be on a dam.
	return fltLand if fltRoad >= 1.0 else lerpf(_objWater.shape(vc4Here, fltLand), fltLand, fltRoad)


func water_level(fltX: float, fltZ: float) -> float:
	if _objWater == null:
		return sea_level + tide
	var vc4Here: Vector4 = _objWater.find(fltX, fltZ)
	return vc4Here.y if vc4Here.x > 0.0 else sea_level + tide


## (The ground itself comes down behind a quay wall, below what is seen.)
func ride_height(fltX: float, fltZ: float) -> float:
	var fltLand: float = height(fltX, fltZ)
	if _objWater == null:
		return fltLand
	var vc4Here: Vector4 = _objWater.find(fltX, fltZ)
	return maxf(fltLand, vc4Here.z) if vc4Here.w > 0.5 and vc4Here.x <= 0.0 and vc4Here.x > -PlaceWater.FLT_DROP else fltLand


func by_water(fltX: float, fltZ: float, fltMetres: float) -> bool:
	return _objWater != null and _objWater.find(fltX, fltZ).x > -fltMetres


## As in IslandSettings, but with this map's own size.
func natural_height(fltX: float, fltZ: float) -> float:
	var fltU: float = clampf((fltX + _fltHalfX) / _fltStep, 0.0, float(_intWide - 1))
	var fltV: float = clampf((fltZ + _fltHalfZ) / _fltStep, 0.0, float(_intLong - 1))
	var intU: int = mini(floori(fltU), _intWide - 2)
	var intV: int = mini(floori(fltV), _intLong - 2)
	fltU -= float(intU)
	fltV -= float(intV)
	var intAt: int = intV * _intWide + intU
	var fltTop: float = float(_intMap[intAt]) * (1.0 - fltU) + float(_intMap[intAt + 1]) * fltU
	intAt += _intWide
	var fltBottom: float = float(_intMap[intAt]) * (1.0 - fltU) + float(_intMap[intAt + 1]) * fltU
	var fltH: float = (fltTop * (1.0 - fltV) + fltBottom * fltV) * _fltUnit + _fltLowest
	if fltH < sea_level - 0.8 and _bolTide:
		fltH -= FLT_UNDER_TIDE * smoothstep(0.8, 1.4, sea_level - fltH) * (1.0 - sand(fltX, fltZ))
	var fltOut: float = Vector2(maxf(absf(fltX) - _fltHalfX, 0.0), maxf(absf(fltZ) - _fltHalfZ, 0.0)).length()
	return fltH if fltOut <= 0.0 else lerpf(fltH, minf(fltH, sea_level + FLT_SEA_BED), smoothstep(0.0, FLT_EDGE, fltOut))


## Metres to the sea; 0 in it. (IslandSettings has the invented coast.)
func inland(fltX: float, fltZ: float) -> float:
	var intU: int = clampi(floori((fltX + _fltHalfX) / FLT_SEA_SQUARE), 0, _intSeaWide - 1)
	var intV: int = clampi(floori((fltZ + _fltHalfZ) / FLT_SEA_SQUARE), 0, _intSeaLong - 1)
	return float(_intToSea[intV * _intSeaWide + intU])


## Fills in _intToSea: how far the nearest square at sea level is, passed on from square to square, once
## from the north-west and once back.
func _find_sea() -> void:
	_intSeaWide = ceili(_fltHalfX * 2.0 / FLT_SEA_SQUARE)
	_intSeaLong = ceili(_fltHalfZ * 2.0 / FLT_SEA_SQUARE)
	_intToSea.resize(_intSeaWide * _intSeaLong)
	for intAt: int in _intToSea.size():
		@warning_ignore("integer_division") # The row: rounding down is meant.
		var intV: int = intAt / _intSeaWide
		var fltH: float = natural_height((float(intAt % _intSeaWide) + 0.5) * FLT_SEA_SQUARE - _fltHalfX, (float(intV) + 0.5) * FLT_SEA_SQUARE - _fltHalfZ)
		_intToSea[intAt] = 0 if fltH <= sea_level + 0.1 else roundi(FLT_FAR_FROM_SEA)
	for intWay: int in [1, -1]:
		for intStep: int in _intToSea.size():
			var intAt: int = intStep if intWay > 0 else _intToSea.size() - 1 - intStep
			var intU: int = intAt % _intSeaWide
			@warning_ignore("integer_division") # The row: rounding down is meant.
			var intV: int = intAt / _intSeaWide
			for vc2iFrom: Vector2i in [Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]:
				var intFromU: int = intU + vc2iFrom.x * intWay
				var intFromV: int = intV + vc2iFrom.y * intWay
				if intFromU >= 0 and intFromU < _intSeaWide and intFromV >= 0 and intFromV < _intSeaLong:
					_intToSea[intAt] = mini(_intToSea[intAt], _intToSea[intFromV * _intSeaWide + intFromU] + roundi(FLT_SEA_SQUARE * Vector2(vc2iFrom).length()))


## A square on to the next: how built up it is here, 0 to 1.
func town(fltX: float, fltZ: float) -> float:
	if _intTown.is_empty():
		return 0.0
	var fltU: float = (fltX + _fltHalfX) / RealHouses.FLT_TOWN - 0.5
	var fltV: float = (fltZ + _fltHalfZ) / RealHouses.FLT_TOWN - 0.5
	var intU: int = floori(fltU)
	var intV: int = floori(fltV)
	if intU < 0 or intV < 0 or intU >= _intTownWide - 1 or intV >= _intTownLong - 1:
		return 0.0
	fltU -= float(intU)
	fltV -= float(intV)
	var intAt: int = intV * _intTownWide + intU
	return (lerpf(float(_intTown[intAt]), float(_intTown[intAt + 1]), fltU) * (1.0 - fltV) + lerpf(float(_intTown[intAt + _intTownWide]), float(_intTown[intAt + _intTownWide + 1]), fltU) * fltV) * 0.01


func _find_town() -> void:
	if objPlace.intBuildings.is_empty() and objPlace.dicRails.is_empty():
		return
	_intTownWide = ceili(_fltHalfX * 2.0 / RealHouses.FLT_TOWN)
	_intTownLong = ceili(_fltHalfZ * 2.0 / RealHouses.FLT_TOWN)
	_intTown.resize(_intTownWide * _intTownLong)
	if not objPlace.intBuildings.is_empty():
		_objHouses = RealHouses.new()
		_objHouses.setup(objPlace.intBuildings)
		_objHouses.arrLandmarks = objPlace.arrLandmarks
		_objHouses.set_models(objPlace.dicModels, objPlace.arrBuildingKinds)
		_objHouses.set_places(objPlace.arrPlaces)
		_objHouses.set_posts(CityWorks.posts(objPlace.arrViaducts))
		_intTown = _objHouses.town_grid(Vector2(-_fltHalfX, -_fltHalfZ), _intTownWide, _intTownLong)
	_clear_rails()


## No invented woods or corn on a railway: along it the land is as in the town.
func _clear_rails() -> void:
	if objPlace.dicRails.is_empty():
		return
	var objRails: RailNet = RailNet.new()
	objRails.setup(objPlace.dicRails)
	for objTrack: RailNet.Track in objRails.arrTracks:
		for vc2Point: Vector2 in objTrack.vc2Points:
			for vc2Beside: Vector2 in [Vector2(-9.0, -9.0), Vector2(9.0, -9.0), Vector2(9.0, 9.0), Vector2(-9.0, 9.0)]:
				var vc2iAt: Vector2i = Vector2i(((vc2Point + vc2Beside + Vector2(_fltHalfX, _fltHalfZ)) / RealHouses.FLT_TOWN).floor())
				if vc2iAt.x >= 0 and vc2iAt.y >= 0 and vc2iAt.x < _intTownWide and vc2iAt.y < _intTownLong:
					_intTown[vc2iAt.y * _intTownWide + vc2iAt.x] = 100


func real_houses() -> RealHouses:
	return _objHouses


func real_stops() -> Array[Dictionary]:
	return objPlace.arrStops


func has_phone_boxes() -> bool:
	return not CityLook.bolOn and not CityLook.bolRiviera and objPlace.is_british()


func real_rails() -> Dictionary:
	return objPlace.dicRails


## How sandy the ground is here, 0 to 1.
func sand(fltX: float, fltZ: float) -> float:
	if _bytSand.is_empty():
		return 0.0
	var fltU: float = (fltX + _fltHalfX) / _fltSandStep
	var fltV: float = (fltZ + _fltHalfZ) / _fltSandStep
	var intU: int = floori(fltU)
	var intV: int = floori(fltV)
	if intU < 0 or intV < 0 or intU >= _intSandWide - 1 or intV >= _intSandLong - 1:
		return 0.0
	fltU -= float(intU)
	fltV -= float(intV)
	var intAt: int = intV * _intSandWide + intU
	return lerpf(lerpf(float(_bytSand[intAt]), float(_bytSand[intAt + 1]), fltU), lerpf(float(_bytSand[intAt + _intSandWide]), float(_bytSand[intAt + _intSandWide + 1]), fltU), fltV) / 255.0


## Gives the ground's shader the same as a picture, with where that begins (x, z) and how big it is (m), and where a big
## city is paved.
func show_sand(matGround: ShaderMaterial) -> void:
	if not objPlace.bytSand.is_empty():
		_show(matGround, "sand", objPlace.bytSand, Vector2i(objPlace.intSandWide, objPlace.intSandLong), objPlace.fltSandStep)
	if not objPlace.dicPaved.is_empty():
		_show(matGround, "paved", objPlace.dicPaved.bytes, Vector2i(int(objPlace.dicPaved.wide), int(objPlace.dicPaved.long)), float(objPlace.dicPaved.step))
	matGround.set_shader_parameter("crag_place", crag())


## The rock that a castle stands on: its middle (x, z) and how far round it steep ground is bare sandstone (m), 0
## without one, and which way the castle's front looks: the bank below that has grass.
func crag() -> Vector4:
	for dicOne: Dictionary in objPlace.arrLandmarks:
		if str(dicOne.kind) == LandmarkMesh.ARR_KINDS[LandmarkMesh.Sort.CASTLE_MANSION]:
			var vc2At: Vector2 = dicOne.at
			return Vector4(vc2At.x, vc2At.y, FLT_CRAG, float(dicOne.turn))
	return Vector4.ZERO


func _show(matGround: ShaderMaterial, strWhat: String, bytShares: PackedByteArray, vc2iMany: Vector2i, fltEvery: float) -> void:
	matGround.set_shader_parameter(strWhat + "_map", ImageTexture.create_from_image(Image.create_from_data(vc2iMany.x, vc2iMany.y, false, Image.FORMAT_R8, bytShares)))
	# (The middle of its first pixel is on the corner of the map.)
	var vc2Size: Vector2 = Vector2(vc2iMany) * fltEvery
	var vc2From: Vector2 = -objPlace.half_size() - Vector2.ONE * fltEvery * 0.5
	matGround.set_shader_parameter(strWhat + "_place", Vector4(vc2From.x, vc2From.y, vc2Size.x, vc2Size.y))


## The invented woods stay out of the real town, and off the beach.
func moisture(fltX: float, fltZ: float) -> float:
	if CityLook.bolCity: # A big city's trees are all in its map file.
		return 0.3
	return 0.3 if by_water(fltX, fltZ, FLT_NO_TREES_WATER) else lerpf(super.moisture(fltX, fltZ), 0.3, maxf(town(fltX, fltZ), sand(fltX, fltZ)))


## Gardens and greens in the town: the grass of the roads' verges, not fields of corn.
func ground_extra(fltX: float, fltZ: float) -> float:
	return 1.0 if CityLook.bolCity else maxf(super.ground_extra(fltX, fltZ), smoothstep(0.1, 0.5, town(fltX, fltZ)))


func field_cover(fltX: float, fltZ: float, fltH: float, fltLevel: float) -> float:
	if CityLook.bolCity:
		return 0.0
	if fltH - sea_level <= FLT_LOWEST_FIELD or fltLevel < 0.955 or town(fltX, fltZ) > 0.2 or sand(fltX, fltZ) > 0.05 or by_water(fltX, fltZ, FLT_NO_TREES_WATER) or moisture(fltX, fltZ) > 0.48:
		return 0.0
	return 0.0 if _objGround != null and _objGround.distance(fltX, fltZ) < FLT_NO_HEDGES else 1.0


## As in IslandSettings: the three above at once.
func ground_colour(fltX: float, fltZ: float, fltH: float, fltLevel: float, bolFields: bool) -> Color:
	if CityLook.bolCity:
		return Color(0.3, 0.0, 1.0, 0.0 if bolFields else 1.0)
	var fltTown: float = town(fltX, fltZ)
	var fltSand: float = sand(fltX, fltZ)
	var bolWet: bool = by_water(fltX, fltZ, FLT_NO_TREES_WATER)
	var fltMoist: float = 0.3 if bolWet else lerpf(super.moisture(fltX, fltZ), 0.3, maxf(fltTown, fltSand))
	var fltRoad: float = _objGround.distance(fltX, fltZ) if _objGround != null else INF
	var fltFarmed: float = 1.0
	if bolFields and (fltH - sea_level <= FLT_LOWEST_FIELD or fltLevel < 0.955 or fltTown > 0.2 or fltSand > 0.05 or bolWet or fltMoist > 0.48 or fltRoad < FLT_NO_HEDGES):
		fltFarmed = 0.0
	return Color(fltMoist, NoiseTerrain.forest_cover(self, fltMoist, fltH, fltLevel),
			maxf(smoothstep(15.0, 7.0, fltRoad) if fltRoad < 15.0 else 0.0, smoothstep(0.1, 0.5, fltTown)), fltFarmed)


## The whole map from the south, then the places named in the file, each from a little way off.
func viewpoints() -> Array[Dictionary]:
	var vc2Half: Vector2 = objPlace.half_size()
	var arrOut: Array[Dictionary] = [
		{"name": objPlace.strName, "at": Vector2(0.0, vc2Half.y * 1.15), "up": vc2Half.y * 0.55, "to": Vector2.ZERO, "down": 27.0},
	]
	for intView: int in range(1, objPlace.arrViews.size()):
		var vc2To: Vector2 = objPlace.arrViews[intView].at
		arrOut.append({"name": objPlace.arrViews[intView].name, "at": vc2To + Vector2(0.0, 420.0), "up": 130.0, "to": vc2To, "down": 16.0})
	return arrOut
