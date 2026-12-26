class_name PlaceSettings
extends IslandSettings
## The land of a real place, from a map file (PlaceMap), in place of an island made from a seed. The
## heights are the real ones; woods and fields are still invented, by the seed. There are no roads yet.
## Past the edge of the map the ground sinks into the sea.
##
## Drop it in: PlaceSettings.make(resIsland, objPlace) gives settings for the NoiseTerrain with
## everything else (trees, detail) as it is in resIsland. Main does it when a place is chosen.

## Metres from the edge of the map to the sea bed.
const FLT_EDGE: float = 700.0
## Real low land is used right down to the beach: fields from this height above the sea (m).
const FLT_LOWEST_FIELD: float = 2.0

var objPlace: PlaceMap = null
var _intWide: int = 0
var _intLong: int = 0
var _fltStep: float = 1.0
var _fltLowest: float = 0.0
var _fltUnit: float = 1.0
var _fltHalfX: float = 0.0
var _fltHalfZ: float = 0.0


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


func land_name() -> String:
	return objPlace.strName


func _load_land() -> void:
	_intMap = objPlace.intHeights
	_intWide = objPlace.intWide
	_intLong = objPlace.intLong
	_fltStep = objPlace.fltStep
	_fltLowest = objPlace.fltLowest
	_fltUnit = objPlace.fltUnit
	_fltHalfX = objPlace.half_size().x
	_fltHalfZ = objPlace.half_size().y
	_bolMapReady = true
	objRoads = RoadNet.new() # Empty: nothing to ride on yet.
	map_progress.emit(1.0)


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
	var fltOut: float = Vector2(maxf(absf(fltX) - _fltHalfX, 0.0), maxf(absf(fltZ) - _fltHalfZ, 0.0)).length()
	return fltH if fltOut <= 0.0 else lerpf(fltH, minf(fltH, sea_level + FLT_SEA_BED), smoothstep(0.0, FLT_EDGE, fltOut))


func field_cover(fltX: float, fltZ: float, fltH: float, fltLevel: float) -> float:
	return 1.0 if fltH - sea_level > FLT_LOWEST_FIELD and fltLevel >= 0.955 and moisture(fltX, fltZ) <= 0.48 else 0.0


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
