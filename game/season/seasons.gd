class_name Seasons
extends RefCounted
## The four seasons: where snow lies, the colours of the ground, fields, trees and roadsides, what falls from
## the sky and how long the days are. After SnowTrain's Seasons. The land and the roads never change with it, and
## snow never lies on a road: in winter the roads are wet instead (Weather).
##
## Summer is how the island is made: its colours are those in the shaders and main.tscn, so here it has none.
##
## Drop it in: nothing to add. Main calls dress() before the terrain starts; another season needs the island
## loaded again, as the pictures of the distant trees are made with it. Change the table below.

enum Season { SPRING, SUMMER, AUTUMN, WINTER }
## What can fall (Weather).
enum Falling { NOTHING, SNOW, RAIN, LEAVES, PETALS }

const ARR_NAMES: Array[String] = ["Spring", "Summer", "Autumn", "Winter"]

## For each season:
## - "snow": metres above the sea where it is white over, over how many metres it gets there, and the share of the
##   low ground with snow on it (0 to 1); all 0 for none;
## - "sunrise", "sunset": hours on the clock (only for the computer's clock), and "sun_height": how high the sun
##   climbs next to DayLight's table;
## - "fair", "fair_amount": what drifts down in good weather and how thickly, "wet": what falls in bad weather,
##   "wet_share": about how much of the time that is, "least_wet": the roads are never drier than this;
## - "ground", "sides", "fields": settings of island_terrain.gdshader, road_side.gdshader and the terrain's fields;
## - "leaves": the trees' leaves, one of these for each clump (none: as they are), and "floor", the ground under
##   the trees ("canopy": the woods from far off).
const ARR_SEASONS: Array[Dictionary] = [
	{ # Spring: bright new grass, blossom, showers, and the last snow on the tops.
		"snow": Vector3(520.0, 70.0, 0.0), "sunrise": 6.25, "sunset": 19.75, "sun_height": 0.9,
		"fair": Falling.PETALS, "fair_amount": 0.35, "wet": Falling.RAIN, "wet_share": 0.3, "least_wet": 0.0,
		"ground": {
			"pasture_pale_color": Color(0.5, 0.6, 0.22), "verge_color": Color(0.36, 0.48, 0.16),
			"moor_green_color": Color(0.36, 0.44, 0.16), "moor_grass_color": Color(0.5, 0.47, 0.25),
		},
		"sides": {
			"grass_color": Color(0.34, 0.48, 0.13), "long_grass_color": Color(0.46, 0.55, 0.2),
			"leaf_color": Color(0.17, 0.32, 0.07), "leaf_light_color": Color(0.36, 0.5, 0.13), "flowers": 2.5,
		},
		"fields": {
			"color_a": Color(0.3, 0.52, 0.12), "color_b": Color(0.48, 0.6, 0.2), "crop_color": Color(0.43, 0.33, 0.21),
			"hedge_color": Color(0.3, 0.46, 0.14),
		},
		"leaves": [Color(0.36, 0.52, 0.14), Color(0.45, 0.58, 0.18), Color(0.3, 0.46, 0.12), Color(0.4, 0.55, 0.16), Color(0.94, 0.8, 0.84)],
		"floor": Color(0.2, 0.28, 0.1), "canopy": Color(0.19, 0.3, 0.09),
	},
	{ # Summer.
		"snow": Vector3.ZERO, "sunrise": 5.25, "sunset": 20.67, "sun_height": 1.0,
		"fair": Falling.NOTHING, "fair_amount": 0.0, "wet": Falling.RAIN, "wet_share": 0.15, "least_wet": 0.0,
		"ground": {}, "sides": {}, "fields": {}, "leaves": [],
	},
	{ # Autumn: straw and bronze, gold trees, stubble, the first snow on the tops.
		"snow": Vector3(560.0, 60.0, 0.0), "sunrise": 7.25, "sunset": 18.25, "sun_height": 0.8,
		"fair": Falling.LEAVES, "fair_amount": 0.5, "wet": Falling.RAIN, "wet_share": 0.35, "least_wet": 0.0,
		"ground": {
			"pasture_pale_color": Color(0.5, 0.47, 0.22), "verge_color": Color(0.38, 0.37, 0.16),
			"moor_green_color": Color(0.36, 0.32, 0.14), "moor_grass_color": Color(0.55, 0.42, 0.2),
			"heather_color": Color(0.27, 0.17, 0.11), "heather_bloom_color": Color(0.36, 0.22, 0.13),
		},
		"sides": {
			"grass_color": Color(0.36, 0.37, 0.14), "long_grass_color": Color(0.55, 0.47, 0.22),
			"moor_grass_color": Color(0.6, 0.45, 0.22),
			"leaf_color": Color(0.26, 0.2, 0.06), "leaf_light_color": Color(0.5, 0.33, 0.1), "flowers": 0.3,
		},
		"fields": {
			"color_a": Color(0.33, 0.41, 0.14), "color_b": Color(0.48, 0.46, 0.2), "crop_color": Color(0.68, 0.56, 0.3),
			"hedge_color": Color(0.38, 0.29, 0.1),
		},
		"leaves": [Color(0.85, 0.56, 0.12), Color(0.75, 0.36, 0.1), Color(0.55, 0.22, 0.08), Color(0.9, 0.68, 0.2), Color(0.42, 0.4, 0.13)],
		"floor": Color(0.36, 0.24, 0.1), "canopy": Color(0.38, 0.24, 0.08),
	},
	{ # Winter: white hills, snow lying on the low ground and the verges, bare hedges, low sun, wet roads.
		"snow": Vector3(150.0, 110.0, 0.52), "sunrise": 8.4, "sunset": 16.0, "sun_height": 0.55,
		"fair": Falling.SNOW, "fair_amount": 0.12, "wet": Falling.SNOW, "wet_share": 0.4, "least_wet": 0.6,
		"ground": {
			"pasture_pale_color": Color(0.42, 0.43, 0.24), "verge_color": Color(0.33, 0.34, 0.18),
			"moor_green_color": Color(0.32, 0.31, 0.17), "moor_grass_color": Color(0.46, 0.38, 0.23),
			"heather_bloom_color": Color(0.26, 0.19, 0.16),
		},
		"sides": {
			"grass_color": Color(0.3, 0.34, 0.16), "long_grass_color": Color(0.47, 0.43, 0.26),
			"leaf_color": Color(0.17, 0.14, 0.1), "leaf_light_color": Color(0.3, 0.25, 0.17), "flowers": 0.0,
		},
		"fields": {
			"color_a": Color(0.31, 0.38, 0.19), "color_b": Color(0.42, 0.43, 0.24), "crop_color": Color(0.36, 0.28, 0.2),
			"hedge_color": Color(0.5, 0.5, 0.49),
		},
		"leaves": [Color(0.19, 0.15, 0.12), Color(0.24, 0.19, 0.15), Color(0.16, 0.13, 0.1)],
		"floor": Color(0.62, 0.66, 0.72), "canopy": Color(0.42, 0.42, 0.44),
	},
]
const COL_SNOW: Color = Color(0.93, 0.95, 0.98)

## The trees made so far: season and preset -> mesh.
static var _dicTrees: Dictionary[Vector2i, Mesh] = {}


static func look(enmSeason: Season) -> Dictionary:
	return ARR_SEASONS[enmSeason]


## The season outside for a month (1 to 12), in the northern half of the world: spring from March, winter from
## December.
static func from_month(intMonth: int) -> Season:
	return posmod(floori(float(intMonth % 12) / 3.0) - 1, ARR_NAMES.size()) as Season


## The season outside now, by the computer's date.
static func from_date() -> Season:
	return from_month(int(Time.get_date_dict_from_system().month))


## Gives the terrain (before it starts) and the roadside the colours of a season.
static func dress(enmSeason: Season, nodTerrain: NoiseTerrain, matSides: ShaderMaterial, matRoad: ShaderMaterial = null) -> void:
	var dicSeason: Dictionary = look(enmSeason)
	_paint(nodTerrain.terrain_material, "ground", dicSeason)
	_paint(matSides, "sides", dicSeason)
	if matRoad != null and (dicSeason.sides as Dictionary).has("grass_color"): # In the middle of a dual carriageway.
		matRoad.set_shader_parameter("grass_color", dicSeason.sides.grass_color)
	RenderingServer.global_shader_parameter_set("snow_lie", dicSeason.snow)
	nodTerrain.terrain_material.set_shader_parameter("forest_color", dicSeason.get("canopy")) # (Null: the terrain reads it from the trees.)
	if dicSeason.has("floor"):
		nodTerrain.forest_floor_color = dicSeason.floor
	if nodTerrain.fields != null:
		nodTerrain.fields = nodTerrain.fields.duplicate() as NoiseTerrainFields
		for strName: String in dicSeason.fields:
			nodTerrain.fields.set(strName, dicSeason.fields[strName])
	if (dicSeason.leaves as Array).is_empty():
		return
	nodTerrain.tree_mesh = tree(enmSeason, nodTerrain.tree_preset, nodTerrain.tree_mesh)
	var arrMix: Array[NoiseTerrainTree] = []
	for resKind: NoiseTerrainTree in nodTerrain.tree_mix:
		var resNew: NoiseTerrainTree = resKind.duplicate() as NoiseTerrainTree
		resNew.mesh = tree(enmSeason, resKind.preset, resKind.mesh)
		arrMix.append(resNew)
	nodTerrain.tree_mix = arrMix


## Puts back what other seasons changed, as materials outlive the scene, and then sets this one's.
static func _paint(matOn: ShaderMaterial, strPart: String, dicSeason: Dictionary) -> void:
	for dicOther: Dictionary in ARR_SEASONS:
		for strName: String in dicOther[strPart]:
			matOn.set_shader_parameter(strName, dicSeason[strPart].get(strName))


## One of the terrain's built-in trees in a season's leaves. Your own model stays as it is.
static func tree(enmSeason: Season, intPreset: NoiseTerrain.TreePreset, mshOwn: Mesh) -> Mesh:
	if mshOwn != null:
		return mshOwn
	var vc2iKey: Vector2i = Vector2i(enmSeason, intPreset)
	if not _dicTrees.has(vc2iKey):
		_dicTrees[vc2iKey] = recolour(ImpostorTestTrees.preset(intPreset), look(enmSeason).leaves as Array, (look(enmSeason).snow as Vector3).z > 0.0)
	return _dicTrees[vc2iKey]


## A copy with its green parts in these colours, each clump one of them, and with snow on top of them if wanted.
static func recolour(mshFrom: Mesh, arrLeaves: Array, bolSnow: bool) -> ArrayMesh:
	var mshNew: ArrayMesh = ArrayMesh.new()
	for intSurface: int in mshFrom.get_surface_count():
		var arrMesh: Array = mshFrom.surface_get_arrays(intSurface)
		var colAll: PackedColorArray = arrMesh[Mesh.ARRAY_COLOR]
		var vc3Normals: PackedVector3Array = arrMesh[Mesh.ARRAY_NORMAL]
		for intAt: int in colAll.size():
			var colWas: Color = colAll[intAt]
			var bolLeaf: bool = colWas.g > colWas.r
			if bolLeaf: # A clump is one colour all over, so that picks for it.
				var fltPick: float = fposmod((colWas.r * 7.0 + colWas.g * 13.0 + colWas.b * 29.0) * 31.7, 1.0)
				colAll[intAt] = arrLeaves[mini(floori(fltPick * float(arrLeaves.size())), arrLeaves.size() - 1)]
			if bolSnow and vc3Normals[intAt].y > (0.25 if bolLeaf else 0.7):
				colAll[intAt] = COL_SNOW
		arrMesh[Mesh.ARRAY_COLOR] = colAll
		mshNew.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh)
		mshNew.surface_set_material(intSurface, mshFrom.surface_get_material(intSurface))
	return mshNew
