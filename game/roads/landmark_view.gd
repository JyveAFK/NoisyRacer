class_name LandmarkView
extends Node3D
## Shows what a real place is known by from far off, always there: the bridges and tunnels (TunnelMesh) of its roads and its landmarks
## (LandmarkMesh), the boats in its harbour (BoatMesh) and a big city's viaducts (CityWorks). There are few enough of them to be made at the start.
##
## Drop it in: TownView adds one. It needs nodTerrain and nodSides set, then show_all().

## Drawn whole up to the first distance and gone by the second (m).
const VC2_FADE: Vector2 = Vector2(9000.0, 11000.0)
const VC2_FADE_BRIDGE: Vector2 = Vector2(2200.0, 2600.0)

var nodTerrain: NoiseTerrain
var nodSides: RoadSideView

var _matFar: ShaderMaterial = null
var _matBridge: ShaderMaterial = null


func _ready() -> void:
	nodTerrain.origin_shifted.connect(func(vc3Offset: Vector3) -> void:
		for nodOne: Node in get_children():
			(nodOne as Node3D).position -= vc3Offset
		share_look())


## Returns how many bridges and landmarks there are.
func show_all(objNet: RoadNet, arrLandmarks: Array[Dictionary]) -> Vector2i:
	_matFar = nodSides.matSides.duplicate() as ShaderMaterial
	_matBridge = nodSides.matSides.duplicate() as ShaderMaterial
	share_look()
	var vc2iCount: Vector2i = Vector2i.ZERO
	for objRoad: RoadLine in objNet.arrRoads:
		for vc2Bridge: Vector2 in objRoad.vc2Bridges:
			for vc2Piece: Vector2 in LandmarkMesh.pieces(vc2Bridge):
				var objMesh: LandmarkMesh = LandmarkMesh.new()
				var arrMesh: Array = objMesh.bridge(objRoad, vc2Bridge, vc2Piece, nodTerrain.settings.height, pier_fits.bind(objNet, arrLandmarks))
				_add(arrMesh, objMesh.vc3Middle, _matBridge, VC2_FADE_BRIDGE.y + 200.0 + vc2Piece.y - vc2Piece.x)
			vc2iCount.x += 1
		for vc2Tunnel: Vector2 in objRoad.vc2Tunnels:
			var resLand: IslandSettings = nodTerrain.settings as IslandSettings
			var objInside: TunnelMesh = TunnelMesh.new()
			var arrInside: Array = objInside.inside(objRoad, vc2Tunnel)
			_add(arrInside, objInside.vc3Middle, _matBridge, VC2_FADE_BRIDGE.y + 200.0 + vc2Tunnel.y - vc2Tunnel.x)
			var objHill: TunnelMesh = TunnelMesh.new()
			var arrHill: Array = objHill.outside(objRoad, vc2Tunnel, resLand.natural_height, resLand.height)
			_add(arrHill, objHill.vc3Middle, _matBridge, VC2_FADE_BRIDGE.y + 200.0 + vc2Tunnel.y - vc2Tunnel.x)
	for dicOne: Dictionary in arrLandmarks:
		var vc2At: Vector2 = dicOne.at
		if str(dicOne.kind) == LandmarkMesh.ARR_KINDS[LandmarkMesh.Sort.SUSPENSION_BRIDGE]:
			var vc3Sea: Vector3 = Vector3(vc2At.x, nodTerrain.settings.sea_level, vc2At.y)
			_add(CityWorks.new().suspension_bridge(dicOne, vc3Sea), vc3Sea, _matFar, VC2_FADE.y + 200.0)
			vc2iCount.y += 1
			continue
		if dicOne.has("model"): # The map file's own, in place of the game's.
			var objOwn: MapModelMesh = MapModelMesh.new()
			_add(objOwn.landmark(dicOne.model as MapModelMesh.Model, Vector3(vc2At.x, _foot(dicOne), vc2At.y), float(dicOne.turn)), objOwn.vc3Middle, _matFar, VC2_FADE.y + 200.0)
			vc2iCount.y += 1
			continue
		var objMesh: WestminsterMesh = WestminsterMesh.new()
		objMesh.cbGround = nodTerrain.settings.height
		for vc2Point: Vector2 in dicOne.get("line", PackedVector2Array()) as PackedVector2Array:
			objMesh.vc2Line.append(vc2Point - vc2At)
		for vc3Tower: Vector3 in dicOne.get("towers", PackedVector3Array()) as PackedVector3Array:
			objMesh.vc3Towers.append(vc3Tower - Vector3(vc2At.x, vc2At.y, 0.0))
		var arrMesh: Array = objMesh.landmark(str(dicOne.kind), Vector3(vc2At.x, _foot(dicOne), vc2At.y), float(dicOne.turn))
		if arrMesh.is_empty(): # A newer map file's: this game doesn't know it.
			continue
		_add(arrMesh, objMesh.vc3Middle, _matFar, VC2_FADE.y + 200.0)
		vc2iCount.y += 1
	return vc2iCount


## The boats of a harbour. Returns how many there are.
func show_boats(arrBoats: Array[Vector4]) -> int:
	if arrBoats.is_empty():
		return 0
	var intCount: int = 0
	var vc3Middle: Vector3 = Vector3(roundf(arrBoats[0].x), 0.0, roundf(arrBoats[0].y))
	for bolSails: bool in [false, true]:
		var arrPlaces: Array[Transform3D] = BoatMesh.places(arrBoats, bolSails, vc3Middle, nodTerrain.settings.sea_level)
		if arrPlaces.is_empty():
			continue
		var mshBoat: ArrayMesh = ArrayMesh.new()
		mshBoat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoatMesh.new().sailing() if bolSails else BoatMesh.new().motor())
		var mshBoats: MultiMesh = MultiMesh.new()
		mshBoats.transform_format = MultiMesh.TRANSFORM_3D
		mshBoats.mesh = mshBoat
		mshBoats.instance_count = arrPlaces.size()
		for intBoat: int in arrPlaces.size():
			mshBoats.set_instance_transform(intBoat, arrPlaces[intBoat])
		var nodBoats: MultiMeshInstance3D = MultiMeshInstance3D.new()
		nodBoats.multimesh = mshBoats
		nodBoats.material_override = _matBridge
		_put(nodBoats, vc3Middle, VC2_FADE_BRIDGE.y + 2000.0)
		intCount += arrPlaces.size()
	return intCount


## May a pier of a road's bridge stand below this place on it? Not on another road (or the same one, further on) that goes
## through below, nor where the great bridge carries it. fltHalf is how far its columns reach to each side.
static func pier_fits(vc3At: Vector3, fltHalf: float, objNet: RoadNet, arrLandmarks: Array[Dictionary]) -> bool:
	for dicOne: Dictionary in arrLandmarks:
		if str(dicOne.kind) == LandmarkMesh.ARR_KINDS[LandmarkMesh.Sort.SUSPENSION_BRIDGE] and (dicOne.at as Vector2).distance_to(Vector2(vc3At.x, vc3At.z)) < float(dicOne.long) * 0.5 + float(dicOne.side):
			return false
	for objRoad: RoadLine in objNet.arrRoads:
		var intPoint: int = 0
		while intPoint < objRoad.vc3Points.size():
			var vc3Here: Vector3 = objRoad.vc3Points[intPoint]
			var fltFar: float = Vector2(vc3Here.x - vc3At.x, vc3Here.z - vc3At.z).length()
			if vc3Here.y < vc3At.y - RoadGround.FLT_BELOW * 2.0 and fltFar < 40.0:
				if fltFar < fltHalf + objRoad.half(float(intPoint) * objRoad.fltStep) + LandmarkMesh.FLT_PIER_CLEAR + objRoad.fltStep:
					return false
			intPoint += maxi(2, floori((fltFar - 40.0) / objRoad.fltStep)) # (It can't come near any sooner.)
	return true


## Expressways and railways on piers, made on worker threads while the loading screen waits.
func show_viaducts(arrViaducts: Array) -> void:
	var dicSquares: Dictionary = CityWorks.squares(arrViaducts)
	var arrKeys: Array = dicSquares.keys()
	if arrKeys.is_empty():
		return
	var arrMeshes: Array[Array] = []
	arrMeshes.resize(arrKeys.size())
	var mtxDone: Mutex = Mutex.new()
	var intGroup: int = WorkerThreadPool.add_group_task(func(intKey: int) -> void:
		var resLand: NoiseTerrainSettings = nodTerrain.settings.thread_copy()
		var arrMesh: Array = CityWorks.new().viaducts(arrViaducts, dicSquares[arrKeys[intKey]] as PackedInt32Array, _middle_of(arrKeys[intKey] as Vector2i), func(fltX: float, fltZ: float) -> float: return resLand.height(fltX, fltZ))
		mtxDone.lock()
		arrMeshes[intKey] = arrMesh
		mtxDone.unlock(), arrKeys.size(), -1, false, "Viaducts")
	WorkerThreadPool.wait_for_group_task_completion(intGroup)
	for intKey: int in arrKeys.size():
		_add(arrMeshes[intKey], _middle_of(arrKeys[intKey] as Vector2i), _matBridge, VC2_FADE_BRIDGE.y + CityWorks.FLT_SQUARE)


static func _middle_of(vc2iSquare: Vector2i) -> Vector3:
	return Vector3((float(vc2iSquare.x) + 0.5) * CityWorks.FLT_SQUARE, 0.0, (float(vc2iSquare.y) + 0.5) * CityWorks.FLT_SQUARE)


## How high the ground under a landmark is: the highest at the corners of what is solid of it, and never below the sea.
func _foot(dicOne: Dictionary) -> float:
	var vc2At: Vector2 = dicOne.at
	var fltMiddle: float = nodTerrain.settings.height(vc2At.x, vc2At.y)
	var fltFoot: float = fltMiddle
	for recSolid: Rect2 in LandmarkMesh.solids_of(dicOne):
		for vc2Corner: Vector2 in [recSolid.position, Vector2(recSolid.end.x, recSolid.position.y), recSolid.end, Vector2(recSolid.position.x, recSolid.end.y)]:
			var vc2There: Vector2 = vc2At + vc2Corner.rotated(-float(dicOne.turn))
			fltFoot = maxf(fltFoot, nodTerrain.settings.height(vc2There.x, vc2There.y))
	return maxf(minf(fltFoot, fltMiddle + 2.0), nodTerrain.settings.sea_level)


func _add(arrMesh: Array, vc3Middle: Vector3, matLook: ShaderMaterial, fltSeen: float) -> void:
	var mshOne: ArrayMesh = ArrayMesh.new()
	mshOne.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh)
	var nodOne: MeshInstance3D = MeshInstance3D.new()
	nodOne.mesh = mshOne
	nodOne.material_override = matLook
	_put(nodOne, vc3Middle, fltSeen)


func _put(nodOne: GeometryInstance3D, vc3Middle: Vector3, fltSeen: float) -> void:
	nodOne.visibility_range_end = fltSeen
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	nodOne.position = vc3Middle - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
	add_child(nodOne)


## The same look as the roadside, after that has changed.
func share_look() -> void:
	for matOne: ShaderMaterial in [_matFar, _matBridge]:
		if matOne == null:
			continue
		for dicSetting: Dictionary in nodSides.matSides.shader.get_shader_uniform_list():
			var varValue: Variant = nodSides.matSides.get_shader_parameter(str(dicSetting.name))
			if varValue != null:
				matOne.set_shader_parameter(str(dicSetting.name), varValue)
		matOne.set_shader_parameter("fade", VC2_FADE if matOne == _matFar else VC2_FADE_BRIDGE)
		matOne.set_shader_parameter("world_origin", nodTerrain.get_origin())
