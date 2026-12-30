class_name RaceBarriers
extends Node3D
## Closes the public roads for race day: wherever the route passes a junction, every road it does
## not take gets a row of barriers across it. In a real place a yellow sign behind them points on along the route.
##
## Drop it in: a Node3D with nodTerrain and scnClosed set, one length of barrier to put side by side
## (game/roads/road_closed.tscn is a placeholder: its middle on the ground, facing along +z, FLT_LENGTH
## wide, with a solid body on layer 3 for the bike to hit. A child called Sign shows on every third one).
## scnDetour is such a sign (game/roads/detour_sign.tscn, another placeholder: standing on its origin, facing
## +z, with a child called Arrow that points up and is turned to the way to go). Call close_for() with the route.
## On a free ride no road is closed but those that leave the map (close_ends() puts barriers there), and in a big city's map
## those that no route uses, as they only end by themselves (close_stubs()).
##
## They stand along the edge of the route itself, across the whole mouth of every closed road.

## From the edge of the route's tarmac, so its line and the give way lines are clear of them (m).
const FLT_OUT: float = 1.6
## And never nearer to the middle of the route's line than this (m).
const FLT_CLEAR: float = 5.1
## The same away from large roundabouts, where the route's line may come close to a kerb.
const FLT_CLEAR_CORNER: float = 4.8
## Past the kerb at both ends, onto the pavement (m).
const FLT_MORE: float = 1.0
## Each length of barrier (m).
const FLT_LENGTH: float = 2.6
## They are drawn up to here (m).
const FLT_SEEN: float = 900.0
## And the words on their signs up to here (m).
const FLT_READ: float = 250.0
## The signs stand this far behind the barriers (m),
const FLT_BEHIND: float = 1.6
## and look at a rider who is this far before the junction (m).
const FLT_SEES: float = 45.0
## Less of a turn than this is straight on.
const FLT_STRAIGHT: float = deg_to_rad(25.0)

@export var nodTerrain: NoiseTerrain
@export var scnClosed: PackedScene
@export var scnDetour: PackedScene
## Whether to put the signs out; Main does so in a real place.
@export var bolDetours: bool = false


func _ready() -> void:
	nodTerrain.origin_shifted.connect(_on_origin_shifted)


## Takes them all in: every road is open.
func open_all() -> void:
	for nodOld: Node in get_children():
		nodOld.queue_free()


## Puts barriers and a sign across every road that goes on out of the map (an "end" with "closed"), a little before
## its end. Returns how many.
func close_ends(objNet: RoadNet) -> int:
	var intClosed: int = 0
	for objRoad: RoadLine in objNet.arrRoads:
		var fltStands: float = objNet.shut_at(objRoad)
		if is_inf(fltStands):
			continue
		var vc3At: Vector3 = objRoad.at(fltStands)
		var vc3On: Vector3 = objRoad.at(fltStands + 1.0) - objRoad.at(fltStands - 1.0)
		var vc2On: Vector2 = Vector2(vc3On.x, vc3On.z).normalized()
		var vc3Across: Vector3 = Vector3(-vc2On.y, 0.0, vc2On.x) * (objRoad.half(fltStands) + FLT_MORE)
		_put_out(PackedVector3Array([vc3At - vc3Across, vc3At + vc3Across]))
		# Its arrow points back the way the rider came.
		_put_sign({"at": vc3At + Vector3(vc2On.x, 0.0, vc2On.y) * FLT_BEHIND, "look": atan2(-vc2On.x, -vc2On.y), "turn": PI})
		intClosed += 1
	return intClosed


## Puts barriers across every road that is shut on a free ride too (RoadNet.is_shut()), at the junctions it leaves. Returns how many.
func close_stubs(objNet: RoadNet) -> int:
	var intShut: int = 0
	for intRoad: int in objNet.arrRoads.size():
		intShut += int(objNet.is_shut(intRoad))
	if intShut > 0:
		for objJunction: RoadJunction in objNet.arrJunctions:
			for vc3Line: PackedVector3Array in lines_for(objJunction, objNet.arrRoutes):
				_put_out(vc3Line)
	return intShut


## Puts the barriers out for this route, and takes the last ones in. Returns how many roads closed.
func close_for(objNet: RoadNet, objRoute: RoadRoute) -> int:
	open_all()
	for objJunction: RoadJunction in objNet.arrJunctions:
		for vc3Line: PackedVector3Array in lines(objJunction, objRoute):
			_put_out(vc3Line)
	if bolDetours:
		for dicSign: Dictionary in detours(objNet, objRoute):
			_put_sign(dicSign)
	return closed_ends(objNet, objRoute).size()


## A row of barriers along a line, facing left of it.
func _put_out(vc3Line: PackedVector3Array) -> void:
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	var fltLong: float = RoadPaint.length(vc3Line)
	var intCount: int = ceili(fltLong / FLT_LENGTH)
	for intOne: int in intCount:
		var fltAt: float = (float(intOne) + 0.5) * fltLong / float(intCount)
		var vc3Along: Vector3 = RoadPaint.along(vc3Line, fltAt + 0.5) - RoadPaint.along(vc3Line, fltAt - 0.5)
		var nodClosed: Node3D = scnClosed.instantiate() as Node3D
		nodClosed.position = RoadPaint.along(vc3Line, fltAt) - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
		nodClosed.rotation.y = atan2(-vc3Along.z, vc3Along.x)
		var nodSign: Node3D = nodClosed.get_node_or_null("Sign") as Node3D
		if nodSign != null:
			nodSign.visible = intOne % 3 == 1
		_add_seen(nodClosed)


## One sign, as detours() describes them.
func _put_sign(dicSign: Dictionary) -> void:
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	var nodDetour: Node3D = scnDetour.instantiate() as Node3D
	nodDetour.position = (dicSign.at as Vector3) - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
	nodDetour.rotation.y = float(dicSign.look)
	(nodDetour.get_node("Arrow") as Node3D).rotation.z = -float(dicSign.turn)
	_add_seen(nodDetour)


func _add_seen(nodNew: Node3D) -> void:
	for nodPart: Node in nodNew.find_children("*", "GeometryInstance3D", true, false):
		(nodPart as GeometryInstance3D).visibility_range_end = FLT_READ if nodPart is Label3D else FLT_SEEN
	add_child(nodNew)


## Where barriers stand at a junction: lines from kerb to kerb, with the route on their left.
static func lines(objJunction: RoadJunction, objRoute: RoadRoute) -> Array[PackedVector3Array]:
	return lines_for(objJunction, [objRoute])


## The same with the roads of all these routes left open.
static func lines_for(objJunction: RoadJunction, arrRoutes: Array[RoadRoute]) -> Array[PackedVector3Array]:
	var arrLines: Array[PackedVector3Array] = []
	var intUsed: PackedInt32Array = PackedInt32Array()
	for intEnd: int in objJunction.arrEnds.size():
		var intRoad: int = objJunction.arrEnds[intEnd].road
		if arrRoutes.any(func(objRoute: RoadRoute) -> bool: return objRoute.uses(intRoad)):
			intUsed.append(intEnd)
	if intUsed.size() < 2: # (More than two where the route crosses its own way.)
		return arrLines
	var vc2Mouths: PackedVector2Array = objJunction.outline(FLT_MORE)
	if objJunction.intRound == RoadJunction.Round.LARGE:
		var vc2Near: PackedVector2Array = PackedVector2Array()
		for objRoute: RoadRoute in arrRoutes:
			for vc3Point: Vector3 in objRoute.vc3Points:
				if absf(vc3Point.x - objJunction.vc3At.x) < objJunction.fltTurn and absf(vc3Point.z - objJunction.vc3At.z) < objJunction.fltTurn:
					vc2Near.append(Vector2(vc3Point.x, vc3Point.z))
		# Along the circle, across each way out.
		for intEnd: int in objJunction.arrEnds.size():
			if intUsed.has(intEnd):
				continue
			var vc3Across: PackedVector3Array = PackedVector3Array()
			for intStep: int in range(-60, 61):
				var vc2Way: Vector2 = objJunction.way_out(intEnd).rotated(deg_to_rad(float(intStep) * 0.75)) * (objJunction.fltSize + FLT_OUT)
				var vc3Here: Vector3 = objJunction.vc3At + Vector3(vc2Way.x, 0.0, vc2Way.y)
				# Not onto the way out beside it, where that is the one the route takes.
				var bolInWay: bool = false
				for vc2Ridden: Vector2 in vc2Near:
					bolInWay = bolInWay or vc2Ridden.distance_squared_to(Vector2(vc3Here.x, vc3Here.z)) < FLT_CLEAR * FLT_CLEAR
				if not bolInWay and RoadJunction.is_in(Vector2(vc3Here.x, vc3Here.z), vc2Mouths):
					vc3Across.append(vc3Here)
			arrLines.append(vc3Across)
		return arrLines
	for intSide: int in intUsed.size():
		var vc3Now: PackedVector3Array = PackedVector3Array()
		for vc3At: Vector3 in objJunction.edge(intUsed[intSide], intUsed[(intSide + 1) % intUsed.size()], FLT_OUT, 120):
			if RoadJunction.is_in(Vector2(vc3At.x, vc3At.z), vc2Mouths):
				vc3Now.append(vc3At)
			else:
				if RoadPaint.length(vc3Now) > 3.0:
					arrLines.append(vc3Now)
				vc3Now = PackedVector3Array()
		if RoadPaint.length(vc3Now) > 3.0:
			arrLines.append(vc3Now)
	for vc3Line: PackedVector3Array in arrLines:
		_keep_off(vc3Line, objJunction, arrRoutes)
	return arrLines


## Moves the part of a row of barriers that is too near the line of a route away from it.
static func _keep_off(vc3Line: PackedVector3Array, objJunction: RoadJunction, arrRoutes: Array[RoadRoute]) -> void:
	var fltReach: float = objJunction.fltTurn + 20.0
	var vc2Near: PackedVector2Array = PackedVector2Array() # Two for each piece of the line.
	for objRoute: RoadRoute in arrRoutes:
		for intPoint: int in objRoute.vc3Points.size():
			var vc3Point: Vector3 = objRoute.vc3Points[intPoint]
			if absf(vc3Point.x - objJunction.vc3At.x) < fltReach and absf(vc3Point.z - objJunction.vc3At.z) < fltReach:
				var vc3Next: Vector3 = objRoute.vc3Points[objRoute.on(intPoint + 1)]
				vc2Near.append_array([Vector2(vc3Point.x, vc3Point.z), Vector2(vc3Next.x, vc3Next.z)])
	for intPoint: int in vc3Line.size():
		var vc2At: Vector2 = Vector2(vc3Line[intPoint].x, vc3Line[intPoint].z)
		var vc2Off: Vector2 = Vector2.ZERO
		for intPiece: int in range(0, vc2Near.size(), 2):
			var vc2Ridden: Vector2 = Geometry2D.get_closest_point_to_segment(vc2At, vc2Near[intPiece], vc2Near[intPiece + 1])
			if vc2At.distance_to(vc2Ridden) < FLT_CLEAR_CORNER and (vc2Off == Vector2.ZERO or vc2At.distance_to(vc2Ridden) < vc2Off.length()):
				vc2Off = vc2At - vc2Ridden
		if vc2Off != Vector2.ZERO:
			var vc2Moved: Vector2 = vc2Off.normalized() * (FLT_CLEAR_CORNER - vc2Off.length())
			vc3Line[intPoint] += Vector3(vc2Moved.x, 0.0, vc2Moved.y)


## Every sign for riders of this route: "at", where it stands (world position), "look", the turn that makes it
## face them, and "turn", the way to go as they see it: 0 straight on, a quarter turn right or left (below 0).
static func detours(objNet: RoadNet, objRoute: RoadRoute) -> Array[Dictionary]:
	var arrOut: Array[Dictionary] = []
	var intCount: int = objRoute.intRoads.size()
	for objJunction: RoadJunction in objNet.arrJunctions:
		var arrLines: Array[PackedVector3Array] = lines(objJunction, objRoute)
		var intDone: PackedInt32Array = PackedInt32Array()
		for intItem: int in intCount if not arrLines.is_empty() else 0:
			var intInto: int = objJunction.which_end(objRoute.intRoads[intItem], not objRoute.bolForward[intItem])
			var intOut: int = objJunction.which_end(objRoute.intRoads[(intItem + 1) % intCount], objRoute.bolForward[(intItem + 1) % intCount])
			if intInto < 0 or intOut < 0:
				continue
			for intEnd: int in objJunction.arrEnds.size():
				if intDone.has(intEnd) or objRoute.uses(int(objJunction.arrEnds[intEnd].road)):
					continue
				var bolRound: bool = objJunction.intRound == RoadJunction.Round.LARGE
				if bolRound and objJunction.between(intInto, intEnd) > objJunction.between(intInto, intOut):
					continue # Never gets that far round.
				var vc2Way: Vector2 = objJunction.way_out(intEnd)
				var vc2At: Vector2 = _behind(objJunction, vc2Way, arrLines)
				if not vc2At.is_finite():
					continue
				intDone.append(intEnd)
				var vc2Rider: Vector2 = objJunction.way_out(intInto) * FLT_SEES
				var fltTurn: float = (-objJunction.way_out(intInto)).angle_to(objJunction.way_out(intOut))
				if bolRound: # Seen from the ring, a little before this way out, and on round to the right.
					vc2Rider = vc2Way.rotated(-0.7) * objJunction.fltSize * 0.8
					fltTurn = 1.0
				arrOut.append({
					"at": objJunction.vc3At + Vector3(vc2At.x, 0.0, vc2At.y), "look": atan2(vc2Rider.x - vc2At.x, vc2Rider.y - vc2At.y),
					"turn": 0.0 if absf(fltTurn) < FLT_STRAIGHT else signf(fltTurn) * PI * 0.5,
				})
	return arrOut


## A spot just behind the barriers across a closed road, by the middle of that road (from the middle of the junction),
## or INF if there are none.
static func _behind(objJunction: RoadJunction, vc2Way: Vector2, arrLines: Array[PackedVector3Array]) -> Vector2:
	var vc2Found: Vector2 = Vector2.INF
	var fltNearest: float = 3.0
	for vc3Line: PackedVector3Array in arrLines:
		for intPoint: int in vc3Line.size() - 1:
			var vc2At: Vector2 = Vector2(vc3Line[intPoint].x - objJunction.vc3At.x, vc3Line[intPoint].z - objJunction.vc3At.z)
			# (The route may cut the corner on the far side of the junction's middle.)
			if vc2At.dot(vc2Way) > -objJunction.fltTurn * 0.6 and absf(vc2At.cross(vc2Way)) < fltNearest:
				fltNearest = absf(vc2At.cross(vc2Way))
				var vc3Along: Vector3 = vc3Line[intPoint + 1] - vc3Line[intPoint]
				vc2Found = vc2At + Vector2(vc3Along.z, -vc3Along.x).normalized() * FLT_BEHIND
	return vc2Found


## The ends of roads (as RoadNet.roads_at() gives them) that this route goes past but not along.
static func closed_ends(objNet: RoadNet, objRoute: RoadRoute) -> Array[Dictionary]:
	var arrClosed: Array[Dictionary] = []
	for intNode: int in objNet.arrNodes.size():
		var arrEnds: Array[Dictionary] = objNet.roads_at(intNode)
		if not arrEnds.any(func(dicEnd: Dictionary) -> bool: return objRoute.uses(int(dicEnd.road))):
			continue
		for dicEnd: Dictionary in arrEnds:
			if not objRoute.uses(int(dicEnd.road)):
				arrClosed.append(dicEnd)
	return arrClosed


func _on_origin_shifted(vc3Offset: Vector3) -> void:
	for nodClosed: Node in get_children():
		(nodClosed as Node3D).position -= vc3Offset
