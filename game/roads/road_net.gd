class_name RoadNet
extends RefCounted
## Every public road on the island, the junctions they meet at, and the routes raced on them.
## Planned once by RoadPlanner, then saved in user://maps beside the island and loaded from there.
##
## Drop it in: IslandSettings.prepare() makes it; read it as IslandSettings.objRoads.
## The saved file holds a mark, a key (the island's and INT_VERSION), a checksum and the roads,
## compressed. With any other key, or if it is damaged, it is ignored and written again.

## Raise this when RoadPlanner gives different roads for the same island.
const INT_VERSION: int = 1
const INT_MARK: int = 0x4E525231 # "NRR1"
## Tarmac: metres from the middle to the edge.
const FLT_HALF_WIDTH: float = 3.75

# Rough racing limits, for lap times and the ride-along camera.
const FLT_TOP_SPEED: float = 82.0       # m/s, about 183 mph
const FLT_CORNERING: float = 12.0       # m/s2 sideways
const FLT_BRAKING: float = 9.5
const FLT_ACCELERATION: float = 7.5     # from rest, fading towards the top speed

## The routes: name, then road numbers in the order ridden (as listed in RoadPlanner.plan()),
## with a minus sign and one more (-1 is road 0) for a road ridden backwards.
const ARR_ROUTES: Array[Array] = [
	["Test lap", 6, 7, 1],
	["Full course", 0, 1, 2, 3, 4, 5],
	["Full course and southern hills", 0, 1, 2, 3, 4, -11, -10],
	["Northern plain lap", 2, 3, 11],
]

## {"name": String, "at": Vector3}, world positions.
var arrNodes: Array[Dictionary] = []
var arrRoads: Array[RoadLine] = []
var arrRoutes: Array[RoadRoute] = []
var objGround: RoadGround = RoadGround.new()
var objSides: RoadSides = RoadSides.new()
var objPlaces: RoadPlaces = RoadPlaces.new()
## The shape of every junction, one for each of arrNodes.
var arrJunctions: Array[RoadJunction] = []
var bolWasSaved: bool = false


static func path_for(intSeed: int) -> String:
	return IslandMap.STR_FOLDER.path_join("roads_%d.map" % intSeed)


## Loads or plans the roads. The island must have its map and its view already.
func fetch(resIsland: IslandSettings, bolSave: bool) -> void:
	var intKey: int = hash([resIsland.map_key(), INT_VERSION, RoadLine.FLT_STEP])
	var strPath: String = path_for(resIsland.seed)
	var intStart: int = Time.get_ticks_msec()
	bolWasSaved = bolSave and _load(strPath, intKey)
	if not bolWasSaved:
		var objPlanner: RoadPlanner = RoadPlanner.new()
		var intTask: int = WorkerThreadPool.add_task(objPlanner.plan.bind(resIsland), false, "Roads")
		var ndeTree: SceneTree = Engine.get_main_loop() as SceneTree
		while not WorkerThreadPool.is_task_completed(intTask):
			await ndeTree.process_frame
		WorkerThreadPool.wait_for_task_completion(intTask)
		arrNodes = objPlanner.arrNodes
		arrRoads = objPlanner.arrRoads
		if bolSave:
			_save(strPath, intKey)
	_make_routes()
	objGround.setup(arrRoads, arrNodes)
	objSides.setup(resIsland, arrRoads, arrNodes)
	arrJunctions.clear()
	for intNode: int in arrNodes.size():
		var objJunction: RoadJunction = RoadJunction.new()
		objJunction.setup(self, intNode)
		arrJunctions.append(objJunction)
	objPlaces.setup(resIsland, arrRoads, arrNodes, objSides, objGround)
	objSides.objPlaces = objPlaces
	print("[RoadNet] %s %d roads in %d ms" % ["loaded" if bolWasSaved else "planned", arrRoads.size(), Time.get_ticks_msec() - intStart])


## Which roads meet at a junction: {"road": number, "start": true if it begins there}.
func roads_at(intNode: int) -> Array[Dictionary]:
	var arrOut: Array[Dictionary] = []
	for intRoad: int in arrRoads.size():
		if arrRoads[intRoad].intFrom == intNode:
			arrOut.append({"road": intRoad, "start": true})
		if arrRoads[intRoad].intTo == intNode:
			arrOut.append({"road": intRoad, "start": false})
	return arrOut


## A spot this far (m) out of a junction along one of the roads from roads_at().
func out_of(dicEnd: Dictionary, fltOut: float) -> Vector3:
	var objRoad: RoadLine = arrRoads[int(dicEnd.road)]
	return objRoad.at(fltOut if bool(dicEnd.start) else objRoad.length() - fltOut)


## The junction whose tarmac or pavement could be here, or null.
func junction_near(fltX: float, fltZ: float) -> RoadJunction:
	for objJunction: RoadJunction in arrJunctions:
		if Vector2(objJunction.vc3At.x - fltX, objJunction.vc3At.z - fltZ).length_squared() < 900.0:
			return objJunction
	return null


## The turn from one way out of a junction to another: an arc touching both, fltOut from the middle,
## moved fltInside metres towards its own centre. The ends are level and straight there.
static func corner(vc3Node: Vector3, vc3A: Vector3, vc3B: Vector3, fltInside: float, intSteps: int = 12) -> PackedVector3Array:
	var vc3Arc: PackedVector3Array = PackedVector3Array()
	var vc2Node: Vector2 = Vector2(vc3Node.x, vc3Node.z)
	var vc2A: Vector2 = Vector2(vc3A.x, vc3A.z) - vc2Node
	var vc2B: Vector2 = Vector2(vc3B.x, vc3B.z) - vc2Node
	var fltBetween: float = vc2A.angle_to(vc2B)
	if absf(fltBetween) > deg_to_rad(177.0):
		return PackedVector3Array([vc3A, vc3Node, vc3B])
	var fltRadius: float = vc2A.length() * tan(absf(fltBetween) * 0.5)
	var vc2Middle: Vector2 = vc2A + vc2A.normalized().rotated(signf(fltBetween) * PI * 0.5) * fltRadius
	var vc2Start: Vector2 = (vc2A - vc2Middle) * ((fltRadius - fltInside) / fltRadius)
	var fltSweep: float = -signf(fltBetween) * (PI - absf(fltBetween))
	for intStep: int in intSteps + 1:
		var vc2At: Vector2 = vc2Node + vc2Middle + vc2Start.rotated(fltSweep * float(intStep) / float(intSteps))
		vc3Arc.append(Vector3(vc2At.x, vc3Node.y, vc2At.y))
	return vc3Arc


# --- Routes ---

func _make_routes() -> void:
	arrRoutes.clear()
	for arrPlan: Array in ARR_ROUTES:
		var objRoute: RoadRoute = RoadRoute.new()
		objRoute.strName = str(arrPlan[0])
		for intItem: int in range(1, arrPlan.size()):
			var intRoad: int = int(arrPlan[intItem])
			objRoute.intRoads.append(intRoad if intRoad >= 0 else -intRoad - 1)
			objRoute.bolForward.append(intRoad >= 0)
		_join(objRoute)
		_time(objRoute)
		arrRoutes.append(objRoute)


func _join(objRoute: RoadRoute) -> void:
	var vc3Line: PackedVector3Array = PackedVector3Array()
	var intCount: int = objRoute.intRoads.size()
	for intItem: int in intCount:
		var objRoad: RoadLine = arrRoads[objRoute.intRoads[intItem]]
		var bolForward: bool = objRoute.bolForward[intItem]
		var intSkip: int = ceili(RoadRoute.FLT_TURN / objRoad.fltStep)
		var intSize: int = objRoad.vc3Points.size()
		vc3Line.append(objRoad.at(RoadRoute.FLT_TURN if bolForward else objRoad.length() - RoadRoute.FLT_TURN))
		for intPoint: int in range(intSkip + 1, intSize - intSkip - 1):
			vc3Line.append(objRoad.vc3Points[intPoint if bolForward else intSize - 1 - intPoint])
		var vc3End: Vector3 = objRoad.at(objRoad.length() - RoadRoute.FLT_TURN if bolForward else RoadRoute.FLT_TURN)
		var intNext: int = (intItem + 1) % intCount
		var objNext: RoadLine = arrRoads[objRoute.intRoads[intNext]]
		var vc3Start: Vector3 = objNext.at(RoadRoute.FLT_TURN if objRoute.bolForward[intNext] else objNext.length() - RoadRoute.FLT_TURN)
		var vc3Node: Vector3 = arrNodes[objRoad.intTo if bolForward else objRoad.intFrom].at
		vc3Line.append_array(corner(vc3Node, vc3End, vc3Start, 0.0).slice(0, -1))
	# The same line, evenly spaced.
	vc3Line.append(vc3Line[0])
	var fltLong: float = 0.0
	for intPoint: int in range(1, vc3Line.size()):
		fltLong += vc3Line[intPoint].distance_to(vc3Line[intPoint - 1])
	var intSteps: int = floori(fltLong / RoadRoute.FLT_STEP)
	var fltEach: float = fltLong / float(intSteps)
	var fltDone: float = 0.0
	for intPoint: int in range(1, vc3Line.size()):
		var fltPart: float = vc3Line[intPoint].distance_to(vc3Line[intPoint - 1])
		while objRoute.vc3Points.size() < intSteps and fltDone + fltPart >= fltEach * float(objRoute.vc3Points.size()):
			objRoute.vc3Points.append(vc3Line[intPoint - 1].lerp(vc3Line[intPoint], (fltEach * float(objRoute.vc3Points.size()) - fltDone) / maxf(fltPart, 0.0001)))
		fltDone += fltPart


## As fast as each corner allows, then held back so there is room to brake and speed up. Twice
## round, so the start of the lap follows from its end.
func _time(objRoute: RoadRoute) -> void:
	var intCount: int = objRoute.vc3Points.size()
	var fltStep: float = RoadRoute.FLT_STEP
	objRoute.fltSpeeds.resize(intCount)
	for intPoint: int in intCount:
		var fltBend: float = absf(RoadPlanner.bend(objRoute.vc3Points[(intPoint - 3 + intCount) % intCount], objRoute.vc3Points[intPoint], objRoute.vc3Points[(intPoint + 3) % intCount]))
		objRoute.fltSpeeds[intPoint] = minf(sqrt(FLT_CORNERING / maxf(fltBend, 0.0001)), FLT_TOP_SPEED)
	for intRound: int in intCount * 2:
		var intPoint: int = intCount - 1 - intRound % intCount
		var fltNext: float = objRoute.fltSpeeds[(intPoint + 1) % intCount]
		objRoute.fltSpeeds[intPoint] = minf(objRoute.fltSpeeds[intPoint], sqrt(fltNext * fltNext + 2.0 * FLT_BRAKING * fltStep))
	for intRound: int in intCount * 2:
		var intPoint: int = intRound % intCount
		var intBefore: int = (intPoint - 1 + intCount) % intCount
		var fltBefore: float = objRoute.fltSpeeds[intBefore]
		var fltClimb: float = (objRoute.vc3Points[intPoint].y - objRoute.vc3Points[intBefore].y) / fltStep
		var fltShare: float = fltBefore / (FLT_TOP_SPEED * 1.08)
		var fltPush: float = FLT_ACCELERATION * (1.0 - fltShare * fltShare) - 9.8 * fltClimb
		objRoute.fltSpeeds[intPoint] = minf(objRoute.fltSpeeds[intPoint], sqrt(maxf(fltBefore * fltBefore + 2.0 * fltPush * fltStep, 25.0)))
	objRoute.fltLapTime = 0.0
	for fltSpeed: float in objRoute.fltSpeeds:
		objRoute.fltLapTime += fltStep / fltSpeed


# --- The saved file ---

func _load(strPath: String, intKey: int) -> bool:
	if not FileAccess.file_exists(strPath):
		return false
	var objFile: FileAccess = FileAccess.open(strPath, FileAccess.READ)
	if objFile == null or objFile.get_length() < 28:
		return false
	if objFile.get_32() != INT_MARK or objFile.get_64() != intKey:
		print("[RoadNet] %s is for another island or an older version: planning again" % strPath)
		return false
	var intCheck: int = objFile.get_64()
	var intSize: int = objFile.get_64()
	var bytPacked: PackedByteArray = objFile.get_buffer(objFile.get_length() - objFile.get_position())
	if hash(bytPacked) != intCheck:
		push_warning("[RoadNet] %s is damaged: planning again" % strPath)
		return false
	var varSaved: Variant = bytes_to_var(bytPacked.decompress(intSize, FileAccess.COMPRESSION_ZSTD))
	if not varSaved is Dictionary:
		return false
	var dicSaved: Dictionary = varSaved
	arrNodes.assign(dicSaved.nodes as Array)
	arrRoads.clear()
	for dicRoad: Dictionary in dicSaved.roads as Array:
		var objRoad: RoadLine = RoadLine.new()
		objRoad.strName = str(dicRoad.name)
		objRoad.intFrom = int(dicRoad.from)
		objRoad.intTo = int(dicRoad.to)
		objRoad.fltStep = float(dicRoad.step)
		objRoad.vc3Points = dicRoad.points
		objRoad.arrPieces.assign(dicRoad.pieces as Array)
		arrRoads.append(objRoad)
	return true


func _save(strPath: String, intKey: int) -> void:
	var arrOut: Array[Dictionary] = []
	for objRoad: RoadLine in arrRoads:
		arrOut.append({"name": objRoad.strName, "from": objRoad.intFrom, "to": objRoad.intTo, "step": objRoad.fltStep, "points": objRoad.vc3Points, "pieces": objRoad.arrPieces})
	var bytPlain: PackedByteArray = var_to_bytes({"nodes": arrNodes, "roads": arrOut})
	var bytPacked: PackedByteArray = bytPlain.compress(FileAccess.COMPRESSION_ZSTD)
	DirAccess.make_dir_recursive_absolute(IslandMap.STR_FOLDER)
	var strNew: String = strPath + ".new"
	var objFile: FileAccess = FileAccess.open(strNew, FileAccess.WRITE)
	if objFile == null:
		push_warning("[RoadNet] can't save the roads (%s)" % error_string(FileAccess.get_open_error()))
		return
	objFile.store_32(INT_MARK)
	objFile.store_64(intKey)
	objFile.store_64(hash(bytPacked))
	objFile.store_64(bytPlain.size())
	objFile.store_buffer(bytPacked)
	var errWrite: Error = objFile.get_error()
	objFile.close()
	if errWrite != OK or DirAccess.rename_absolute(strNew, strPath) != OK:
		push_warning("[RoadNet] can't save the roads to %s" % strPath)
		DirAccess.remove_absolute(strNew)
