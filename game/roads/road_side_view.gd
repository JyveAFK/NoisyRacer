class_name RoadSideView
extends Node3D
## Shows what stands beside the roads (RoadSides) near the camera: pieces of FLT_PIECE metres are
## built on worker threads as it comes near, and dropped once it is well away. Also the trees planted
## along the road (RoadSideTrees), and the marker posts, which the bike can knock over.
##
## Drop it in: a Node3D with nodTerrain and a ShaderMaterial with
## game/shaders/road_side.gdshader. Call show_sides() once the island is prepared (Main does).

const FLT_PIECE: float = 100.0
const FLT_KEEP: float = 170.0                   # pieces are dropped this much further than fltNear (m)
const INT_AT_ONCE: int = 4                      # pieces being built at a time
const INT_A_FRAME: int = 2                      # finished pieces added in a frame
## Pieces are listed by squares this big (m).
const FLT_SQUARE: float = 500.0
## Things this near throw shadows. (The Sun's own distance limits it too.)
const FLT_SHADOWS: float = 260.0
## Of fltNear, what is left with all the streets of a town: there is more of everything, and houses hide it.
const FLT_STREETS: float = 0.6
## The writing on signs is shown up to here (m).
const FLT_WORDS: float = 220.0

@export var nodTerrain: NoiseTerrain
@export var matSides: ShaderMaterial
## The lamps of traffic lights, here and in StreetView.
var matLights: ShaderMaterial = ShaderMaterial.new()
## Pieces this near are built (m). They fade out just before it. Can be changed while running.
@export var fltNear: float = 880.0:
	set(fltNew):
		if fltNew == fltNear:
			return
		fltNear = fltNew
		_use_reach()

var _objNet: RoadNet = null
## Square -> [road, piece, road, piece...].
var _dicSquares: Dictionary = {}
## Vector2i(road, piece) -> the trees of the map file that are nearest to it: x, z and height of each, in centimetres.
var _dicTrees: Dictionary = {}
## Vector2i(road, piece) -> Node3D with its meshes, or null when there is nothing there.
var _dicShown: Dictionary = {}
## Vector2i(road, piece) -> the worker's task number.
var _dicBuilding: Dictionary = {}
## Finished by the workers: {"key", "mesh": Array, "middle": Vector3, "trees": RoadSideTrees, "words": what
## the signs say, see RoadPlaceMesh.arrWords}.
var _arrDone: Array[Dictionary] = []
var _mtxDone: Mutex = Mutex.new()
var _vc2iQueue: Array[Vector2i] = []
var _vc2Looked: Vector2 = Vector2(INF, INF)
var _mshPost: ArrayMesh
## What the traffic lights go by (s).
var _fltClock: float = 0.0
## The kerbs of every junction.
var _arrCorners: Array[MeshInstance3D] = []
## Vector3i(road, side, post) of those knocked over -> which way they fell, and the pieces they are on.
var _dicDown: Dictionary = {}


func _ready() -> void:
	matLights.shader = preload("res://game/shaders/traffic_lights.gdshader")
	matLights.set_shader_parameter("red_amber", RoadLights.FLT_RED_AMBER)
	matLights.set_shader_parameter("amber", RoadLights.FLT_AMBER)
	nodTerrain.origin_shifted.connect(_on_origin_shifted)
	set_process(false)


## How far off things are shown now (m).
func reach() -> float:
	return fltNear * (FLT_STREETS if _objNet != null and _objNet.bolStreets else 1.0)


func _use_reach() -> void:
	matSides.set_shader_parameter("fade", Vector2(reach() - 160.0, reach() - 20.0))
	matLights.set_shader_parameter("fade", Vector2(reach() - 160.0, reach() - 20.0))
	for nodCorners: MeshInstance3D in _arrCorners:
		nodCorners.visibility_range_end = reach()
		for nodLamps: Node in nodCorners.get_children():
			(nodLamps as MeshInstance3D).visibility_range_end = reach()
	_vc2Looked = Vector2(INF, INF) # Look again.


func _exit_tree() -> void:
	for vc2iKey: Vector2i in _dicBuilding:
		WorkerThreadPool.wait_for_task_completion(int(_dicBuilding[vc2iKey]))
	_dicBuilding.clear()


func show_sides(objNet: RoadNet) -> void:
	_objNet = objNet
	if CityLook.bolOn:
		matSides.set_shader_parameter("signs", load(CityLook.STR_SIGNS) as Texture2D)
	elif CityLook.bolBritish:
		matSides.set_shader_parameter("signs", load(CityLook.STR_SHOP_SIGNS) as Texture2D)
	matLights.set_shader_parameter("city", CityLook.bolOn)
	_use_reach()
	_mshPost = _make_post()
	for intRoad: int in objNet.arrRoads.size():
		var objRoad: RoadLine = objNet.arrRoads[intRoad]
		for intPiece: int in ceili(objRoad.length() / FLT_PIECE):
			var vc3At: Vector3 = objRoad.at((float(intPiece) + 0.5) * FLT_PIECE)
			var vc2iSquare: Vector2i = Vector2i(floori(vc3At.x / FLT_SQUARE), floori(vc3At.z / FLT_SQUARE))
			if not _dicSquares.has(vc2iSquare):
				_dicSquares[vc2iSquare] = PackedInt32Array()
			var intHere: PackedInt32Array = _dicSquares[vc2iSquare]
			intHere.append_array([intRoad, intPiece])
			_dicSquares[vc2iSquare] = intHere
	if nodTerrain.settings is PlaceSettings:
		_share_trees((nodTerrain.settings as PlaceSettings).objPlace.intTrees)
	for objJunction: RoadJunction in objNet.arrJunctions if not objNet.bolStreets else ([] as Array[RoadJunction]): # (StreetView has theirs.)
		_add_corners(objJunction)
	set_process(true)


## Gives every tree of a map file to the nearest piece of road, to come and go with it.
func _share_trees(intTrees: PackedInt32Array) -> void:
	for intItem: int in range(0, intTrees.size(), 3):
		var vc2At: Vector2 = Vector2(float(intTrees[intItem]), float(intTrees[intItem + 1])) * 0.01
		var vc2iSquare: Vector2i = Vector2i((vc2At / FLT_SQUARE).floor())
		var fltBest: float = INF
		var vc2iBest: Vector2i = Vector2i.ZERO
		for intSquare: int in 9:
			@warning_ignore("integer_division") # A row of three: rounding down is meant.
			var intHere: PackedInt32Array = _dicSquares.get(vc2iSquare + Vector2i(intSquare % 3 - 1, intSquare / 3 - 1), PackedInt32Array())
			for intPiece: int in range(0, intHere.size(), 2):
				var vc2iKey: Vector2i = Vector2i(intHere[intPiece], intHere[intPiece + 1])
				var fltFar: float = _middle(vc2iKey).distance_squared_to(vc2At)
				if fltFar < fltBest:
					fltBest = fltFar
					vc2iBest = vc2iKey
		if fltBest < INF:
			var intOf: PackedInt32Array = _dicTrees.get(vc2iBest, PackedInt32Array())
			intOf.append_array([intTrees[intItem], intTrees[intItem + 1], intTrees[intItem + 2]])
			_dicTrees[vc2iBest] = intOf


## The kerbs of a junction. They are few, so they stay, and are hidden far off.
func _add_corners(objJunction: RoadJunction) -> void:
	var arrMesh: Array = RoadIslandMesh.new().build_corners(objJunction)
	if arrMesh.is_empty(): # A racetrack has none.
		return
	var mshCorners: ArrayMesh = ArrayMesh.new()
	mshCorners.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh)
	var nodCorners: MeshInstance3D = MeshInstance3D.new()
	nodCorners.name = "Corners%d" % objJunction.intNode
	nodCorners.mesh = mshCorners
	nodCorners.material_override = matSides
	if objJunction.arrIslands.is_empty() and objJunction.objLights == null: # (Kerbs are too low for shadows.)
		nodCorners.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nodCorners.visibility_range_end = reach()
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	nodCorners.position = objJunction.vc3At - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
	add_child(nodCorners)
	_arrCorners.append(nodCorners)
	var arrLamps: Array = RoadIslandMesh.lamps(objJunction)
	if not arrLamps.is_empty():
		var mshLamps: ArrayMesh = ArrayMesh.new()
		mshLamps.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrLamps)
		var nodLamps: MeshInstance3D = MeshInstance3D.new()
		nodLamps.mesh = mshLamps
		nodLamps.material_override = matLights
		nodLamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodLamps.visibility_range_end = reach()
		nodCorners.add_child(nodLamps)


## Copies the clouds and the sun from the ground's material, and lights the street lamps.
func share_look(fltLamps: float) -> void:
	for strName: String in RoadView.ARR_SHARED:
		var varValue: Variant = nodTerrain.terrain_material.get_shader_parameter(strName)
		if varValue != null:
			matSides.set_shader_parameter(strName, varValue)
	matSides.set_shader_parameter("lamps_lit", fltLamps)


## Pieces still to come round the camera.
func is_building() -> bool:
	return _vc2Looked.x == INF or not _vc2iQueue.is_empty() or not _dicBuilding.is_empty()


func _on_origin_shifted(vc3Offset: Vector3) -> void:
	for vc2iKey: Vector2i in _dicShown:
		if _dicShown[vc2iKey] != null:
			(_dicShown[vc2iKey] as Node3D).position -= vc3Offset
	for nodCorners: MeshInstance3D in _arrCorners:
		nodCorners.position -= vc3Offset
	matSides.set_shader_parameter("world_origin", nodTerrain.get_origin())


func _process(fltDelta: float) -> void:
	_fltClock += fltDelta
	matLights.set_shader_parameter("clock", _fltClock)
	var nodSeen: Camera3D = get_viewport().get_camera_3d()
	if nodSeen == null:
		return
	var vc3At: Vector3 = nodTerrain.to_world(nodSeen.global_position)
	var vc2At: Vector2 = Vector2(vc3At.x, vc3At.z)
	if vc2At.distance_to(_vc2Looked) > 30.0:
		_vc2Looked = vc2At
		_choose(vc2At)
	_add_finished()
	while _dicBuilding.size() < INT_AT_ONCE and not _vc2iQueue.is_empty():
		var vc2iKey: Vector2i = _vc2iQueue.pop_front()
		_dicBuilding[vc2iKey] = WorkerThreadPool.add_task(_build.bind(vc2iKey), false, "Roadside")


func _middle(vc2iKey: Vector2i) -> Vector2:
	var vc3At: Vector3 = _objNet.arrRoads[vc2iKey.x].at((float(vc2iKey.y) + 0.5) * FLT_PIECE)
	return Vector2(vc3At.x, vc3At.z)


## What to build next, nearest first, and what to drop.
func _choose(vc2At: Vector2) -> void:
	for vc2iKey: Vector2i in _dicShown.keys():
		var fltFar: float = _middle(vc2iKey).distance_to(vc2At)
		if fltFar > reach() + FLT_KEEP:
			if _dicShown[vc2iKey] != null:
				(_dicShown[vc2iKey] as Node3D).queue_free()
			_dicShown.erase(vc2iKey)
		elif _dicShown[vc2iKey] != null:
			_set_shadows(_dicShown[vc2iKey] as Node3D, fltFar)
	_vc2iQueue.clear()
	var dicFar: Dictionary = {}
	var intReach: int = ceili(reach() / FLT_SQUARE)
	var vc2iHere: Vector2i = Vector2i(floori(vc2At.x / FLT_SQUARE), floori(vc2At.y / FLT_SQUARE))
	for intU: int in range(-intReach, intReach + 1):
		for intV: int in range(-intReach, intReach + 1):
			var intPieces: PackedInt32Array = _dicSquares.get(vc2iHere + Vector2i(intU, intV), PackedInt32Array())
			for intItem: int in range(0, intPieces.size(), 2):
				var vc2iKey: Vector2i = Vector2i(intPieces[intItem], intPieces[intItem + 1])
				var fltFar: float = _middle(vc2iKey).distance_to(vc2At)
				if fltFar < reach() and not _dicShown.has(vc2iKey) and not _dicBuilding.has(vc2iKey):
					dicFar[vc2iKey] = fltFar
					_vc2iQueue.append(vc2iKey)
	_vc2iQueue.sort_custom(func(vc2iA: Vector2i, vc2iB: Vector2i) -> bool: return float(dicFar[vc2iA]) < float(dicFar[vc2iB]))


## On a worker thread.
func _build(vc2iKey: Vector2i) -> void:
	var objSides: RoadSides = _objNet.objSides
	var arrRuns: Array[RoadSides.Run] = []
	for intRun: int in objSides.runs_in(vc2iKey.x, vc2iKey.y):
		arrRuns.append(objSides.arrRuns[intRun])
	var objMesh: RoadPlaceMesh = CityMesh.new()
	for intPlace: int in _objNet.objPlaces.places_in(vc2iKey.x, vc2iKey.y):
		objMesh.arrPlaces.append(_objNet.objPlaces.arrPlaces[intPlace])
	var fltFrom: float = float(vc2iKey.y) * FLT_PIECE
	var arrMesh: Array = objMesh.build(_objNet.arrRoads[vc2iKey.x], arrRuns, fltFrom, fltFrom + FLT_PIECE)
	var objTrees: RoadSideTrees = RoadSideTrees.new()
	objTrees.plant(_objNet, nodTerrain.settings as IslandSettings, vc2iKey.x, fltFrom, minf(fltFrom + FLT_PIECE, _objNet.arrRoads[vc2iKey.x].length()))
	if _dicTrees.has(vc2iKey):
		objTrees.plant_known(_objNet, nodTerrain.settings as IslandSettings, _dicTrees[vc2iKey] as PackedInt32Array)
	_mtxDone.lock()
	_arrDone.append({"key": vc2iKey, "mesh": arrMesh, "middle": objMesh.vc3Middle, "trees": objTrees, "words": objMesh.arrWords})
	_mtxDone.unlock()


func _add_finished() -> void:
	for intOne: int in INT_A_FRAME:
		_mtxDone.lock()
		var dicDone: Dictionary = {} if _arrDone.is_empty() else _arrDone.pop_front() as Dictionary
		_mtxDone.unlock()
		if dicDone.is_empty():
			return
		var vc2iKey: Vector2i = dicDone.key
		WorkerThreadPool.wait_for_task_completion(int(_dicBuilding[vc2iKey]))
		_dicBuilding.erase(vc2iKey)
		_dicShown[vc2iKey] = _add_piece(vc2iKey, dicDone.mesh as Array, dicDone.middle as Vector3, dicDone.trees as RoadSideTrees, dicDone.words as Array[Dictionary])


func _add_piece(vc2iKey: Vector2i, arrMesh: Array, vc3Middle: Vector3, objTrees: RoadSideTrees, arrWords: Array[Dictionary]) -> Node3D:
	var nodPosts: MultiMeshInstance3D = _add_posts(vc2iKey, vc3Middle)
	var nodTrees: Node3D = _add_trees(objTrees, vc3Middle)
	if arrMesh.is_empty() and nodPosts == null and nodTrees == null:
		return null
	var nodPiece: Node3D = Node3D.new()
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	nodPiece.position = vc3Middle - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
	if nodPosts != null:
		nodPiece.add_child(nodPosts)
	if nodTrees != null:
		nodPiece.add_child(nodTrees)
	if not arrMesh.is_empty():
		var mshPiece: ArrayMesh = ArrayMesh.new()
		mshPiece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh)
		var nodMesh: MeshInstance3D = MeshInstance3D.new()
		nodMesh.mesh = mshPiece
		nodMesh.material_override = matSides
		nodPiece.add_child(nodMesh)
	for dicWords: Dictionary in arrWords:
		nodPiece.add_child(make_words(dicWords))
	add_child(nodPiece)
	_set_shadows(nodPiece, _middle(vc2iKey).distance_to(_vc2Looked))
	return nodPiece


func _set_shadows(nodPiece: Node3D, fltFar: float) -> void:
	var intShadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if fltFar < FLT_SHADOWS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for nodPart: Node in nodPiece.get_children():
		if nodPart is Label3D:
			(nodPart as Label3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		if nodPart is GeometryInstance3D:
			(nodPart as GeometryInstance3D).cast_shadow = intShadow
			continue
		for nodModels: Node in nodPart.find_children("Shady*", "GeometryInstance3D", true, false):
			(nodModels as GeometryInstance3D).cast_shadow = intShadow


## The writing on a sign, made to fit its board.
static func make_words(dicWords: Dictionary) -> Label3D:
	var lblWords: Label3D = Label3D.new()
	lblWords.name = "Words"
	lblWords.text = str(dicWords.text)
	lblWords.font_size = 72
	lblWords.outline_size = 0
	lblWords.modulate = dicWords.colour
	lblWords.shaded = true
	lblWords.double_sided = false
	lblWords.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	lblWords.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	lblWords.visibility_range_end = FLT_WORDS
	lblWords.transform = dicWords.at
	var vc2Size: Vector2 = ThemeDB.fallback_font.get_string_size(lblWords.text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, lblWords.font_size)
	lblWords.pixel_size = minf(float(dicWords.wide) / vc2Size.x, float(dicWords.high) / (vc2Size.y * 0.72))
	return lblWords


## The trees along one piece of road, or null without any.
func _add_trees(objTrees: RoadSideTrees, vc3Middle: Vector3) -> Node3D:
	var nodTrees: Node3D = null
	for intTree: int in mini(objTrees.arrPlaces.size(), nodTerrain.get_tree_kinds()):
		var arrHere: Array[Transform3D] = []
		for trnTree: Transform3D in objTrees.arrPlaces[intTree]:
			arrHere.append(trnTree.translated(-vc3Middle))
		var nodKind: Node3D = nodTerrain.plant_trees(intTree, arrHere, objTrees.arrRanks[intTree])
		if nodKind == null:
			continue
		if nodTrees == null:
			nodTrees = Node3D.new()
			nodTrees.name = "Trees"
		nodTrees.add_child(nodKind)
		for nodLook: Node in nodKind.get_children(): # The cards, then the models. New trees fade in.
			(nodLook as GeometryInstance3D).set_instance_shader_parameter("fresh_rank", 0.0)
			(nodLook as GeometryInstance3D).set_instance_shader_parameter("fresh_time", nodTerrain.get_tree_clock())
			if (nodLook as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				nodLook.name = "Shady"
	return nodTrees


# ---------------------------------------------------------------- marker posts

## Where a post stands, in world positions, turned to face along the road.
func _post(objRun: RoadSides.Run, intPost: int) -> Transform3D:
	var objRoad: RoadLine = _objNet.arrRoads[objRun.intRoad]
	var fltAlong: float = RoadSides.post_place(intPost)
	var vc3At: Vector3 = objRoad.at(fltAlong)
	var vc3Way: Vector3 = objRoad.at(fltAlong + 2.0) - objRoad.at(fltAlong - 2.0)
	vc3Way = Vector3(vc3Way.x, 0.0, vc3Way.z).normalized()
	var trnPost: Transform3D = Transform3D(Basis.looking_at(vc3Way), vc3At + Vector3(-vc3Way.z, 0.0, vc3Way.x) * objRun.fltSide * (objRoad.edge(objRun.fltSide, fltAlong) + objRun.fltOut + objRun.fltWide * 0.5) - Vector3(0.0, 0.12, 0.0))
	var vc3iKey: Vector3i = Vector3i(objRun.intRoad, int(objRun.fltSide), intPost)
	if _dicDown.has(vc3iKey):
		var vc3Fall: Vector3 = _dicDown[vc3iKey]
		trnPost.basis = Basis(Vector3.UP.cross(vc3Fall).normalized(), deg_to_rad(82.0)) * trnPost.basis
	return trnPost


func _posts_in(vc2iKey: Vector2i) -> Array[Array]:
	var arrPosts: Array[Array] = []
	for intRun: int in _objNet.objSides.runs_in(vc2iKey.x, vc2iKey.y):
		var objRun: RoadSides.Run = _objNet.objSides.arrRuns[intRun]
		if objRun.intPart != RoadSides.Part.POSTS:
			continue
		for intPost: int in range(ceili(float(vc2iKey.y) * FLT_PIECE / RoadSides.FLT_POST_EVERY - 0.5), ceili(float(vc2iKey.y + 1) * FLT_PIECE / RoadSides.FLT_POST_EVERY - 0.5)):
			if RoadSides.post_place(intPost) > maxf(objRun.fltFrom, 0.0) and RoadSides.post_place(intPost) < _objNet.arrRoads[vc2iKey.x].length() and RoadSides.post_place(intPost) < objRun.fltTo:
				arrPosts.append([objRun, intPost])
	return arrPosts


func _add_posts(vc2iKey: Vector2i, vc3Middle: Vector3) -> MultiMeshInstance3D:
	var arrPosts: Array[Array] = _posts_in(vc2iKey)
	if arrPosts.is_empty():
		return null
	var mltPosts: MultiMesh = MultiMesh.new()
	mltPosts.transform_format = MultiMesh.TRANSFORM_3D
	mltPosts.mesh = _mshPost
	mltPosts.instance_count = arrPosts.size()
	var nodPosts: MultiMeshInstance3D = MultiMeshInstance3D.new()
	nodPosts.name = "Posts"
	nodPosts.multimesh = mltPosts
	_stand_posts(nodPosts, arrPosts, vc3Middle)
	return nodPosts


func _stand_posts(nodPosts: MultiMeshInstance3D, arrPosts: Array[Array], vc3Middle: Vector3) -> void:
	for intOne: int in arrPosts.size():
		var trnPost: Transform3D = _post(arrPosts[intOne][0] as RoadSides.Run, int(arrPosts[intOne][1]))
		trnPost.origin -= vc3Middle
		nodPosts.multimesh.set_instance_transform(intOne, trnPost)


## Knocks a post over, falling this way.
func knock_over(intRoad: int, fltSide: float, intPost: int, vc3Way: Vector3) -> void:
	_dicDown[Vector3i(intRoad, int(fltSide), intPost)] = vc3Way
	_stand_again(Vector2i(intRoad, floori(RoadSides.post_place(intPost) / FLT_PIECE)))


func is_down(intRoad: int, fltSide: float, intPost: int) -> bool:
	return _dicDown.has(Vector3i(intRoad, int(fltSide), intPost))


## Puts every post back up, for a new start.
func stand_up() -> void:
	var arrDown: Array = _dicDown.keys()
	_dicDown.clear()
	for vc3iKey: Vector3i in arrDown:
		_stand_again(Vector2i(vc3iKey.x, floori(RoadSides.post_place(vc3iKey.z) / FLT_PIECE)))


func _stand_again(vc2iKey: Vector2i) -> void:
	var nodPiece: Node3D = _dicShown.get(vc2iKey) as Node3D
	if nodPiece != null and nodPiece.has_node("Posts"):
		var vc2Origin: Vector2 = nodTerrain.get_origin()
		_stand_posts(nodPiece.get_node("Posts") as MultiMeshInstance3D, _posts_in(vc2iKey), (nodPiece.position + Vector3(vc2Origin.x, 0.0, vc2Origin.y)).round())


## White, with a black band and a red reflector towards whoever is coming, either way.
## One marker post, with its materials.
func post_mesh() -> ArrayMesh:
	return _mshPost


static func _make_post() -> ArrayMesh:
	var mshPost: ArrayMesh = ArrayMesh.new()
	for arrPart: Array in [
		[Vector3(0.13, 1.12, 0.08), 0.56, Color(0.9, 0.9, 0.87), false],
		[Vector3(0.136, 0.24, 0.086), 0.88, Color(0.04, 0.04, 0.045), false],
		[Vector3(0.08, 0.16, 0.1), 0.88, Color(0.75, 0.03, 0.02), true],
	]:
		var mshBox: BoxMesh = BoxMesh.new()
		mshBox.size = arrPart[0]
		var stoPart: SurfaceTool = SurfaceTool.new()
		stoPart.append_from(mshBox, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, float(arrPart[1]), 0.0)))
		stoPart.commit(mshPost)
		var matPart: StandardMaterial3D = StandardMaterial3D.new()
		matPart.albedo_color = arrPart[2]
		matPart.roughness = 0.6
		if bool(arrPart[3]):
			matPart.roughness = 0.2
			matPart.emission_enabled = true
			matPart.emission = Color(0.5, 0.01, 0.01)
			matPart.emission_energy_multiplier = 0.6
		mshPost.surface_set_material(mshPost.get_surface_count() - 1, matPart)
	return mshPost
