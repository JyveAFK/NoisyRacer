class_name RealHouses
extends RefCounted
## The buildings of a real place, as boxes from its map file (PlaceMap.intBuildings): where they are and
## what the bike hits. They stay a list of numbers, 20 bytes each; RealTownView makes houses of those
## near the player and takes them away again.
##
## Drop it in: you don't; PlaceSettings makes one if the map file has buildings, and RoadPlaces then
## invents none. Everything but setup() and clear_roads() can be called on any thread.

## From PUB on, and CHURCH, they have a look of their own: RoadKindMesh, and RoadCivicMesh from COLLEGE on, CityMesh from TOWER on. CANOPY is a
## roof over petrol pumps, on posts, and CARPARK flat ground.
enum Kind { HOUSE, GARAGE, FLATS, CARAVAN, SHOP, WORKS, CHURCH, PUBLIC, PUB, PETROL, CANOPY, SCHOOL, SUPERMARKET, HOTEL, STATION, LIBRARY, FIRE, POLICE, HOSPITAL,
	COLLEGE, TOWNHALL, TOWNHALL_CLASSIC, THEATRE, CINEMA, LEISURE, ICERINK, MUSEUM, MARKET, COURT, CREMATORIUM, BRICK_CHURCH, FASTFOOD, CARPARK, COTTAGE, GABLEHOUSE,
	TOWER, APARTMENTS, HALL }

## Whole numbers for each box; NoisyMapMaker's FORMAT.md says what they are.
const INT_EACH: int = 5
## The list is by squares this big (m), and those near a road by smaller ones.
const FLT_SQUARE: float = 100.0
const FLT_NEAR: float = 24.0
## Walls keep this far from the middle of a road of the usual width (m): behind its path and garden wall.
## Real ones that stand nearer are moved back, up to the second distance, or else left out.
const FLT_FROM_ROAD: float = 8.4
const FLT_MOST_MOVED: float = 5.0
## One placed by hand right against the path (is_close()) has its front here instead: behind a path 2 m wide, no garden
## wall. It is moved there along the way its front looks, forwards or back, up to the second distance.
const FLT_CLOSE_ROAD: float = 5.85
const FLT_MOST_CLOSER: float = 15.0
## Where it is built up is kept for squares this big (m).
const FLT_TOWN: float = 25.0
## The ground beside a house is looked at every so many metres, and its walls end at least this far below the lowest (m).
const FLT_LOOK_BESIDE: float = 10.0
const FLT_BURIED: float = 1.0
## Nothing of a landmark is further from its middle than this (m).
const FLT_LANDMARK: float = 165.0
## A roof over pumps no further than this from a petrol station's shop belongs to it, and a car park to a fast food place (m).
const FLT_CANOPY: float = 60.0
## Looked at in one go for clear_roads().
const INT_PART: int = 2000

const ARR_WALLS: Array[Color] = [Color(0.62, 0.36, 0.28), Color(0.56, 0.3, 0.22), Color(0.66, 0.4, 0.3), Color(0.6, 0.33, 0.24), Color(0.7, 0.5, 0.38), Color(0.93, 0.92, 0.88), Color(0.9, 0.86, 0.76), Color(0.83, 0.74, 0.6), Color(0.58, 0.32, 0.25)]
const ARR_ROOFS: Array[Color] = [Color(0.27, 0.28, 0.31), Color(0.33, 0.33, 0.35), Color(0.55, 0.25, 0.17), Color(0.5, 0.26, 0.18), Color(0.38, 0.27, 0.22), Color(0.42, 0.24, 0.18)]
const ARR_CARAVANS: Array[Color] = [Color(0.88, 0.87, 0.8), Color(0.82, 0.84, 0.78), Color(0.8, 0.77, 0.68), Color(0.93, 0.93, 0.91), Color(0.68, 0.74, 0.68)]
const ARR_WORKS: Array[Color] = [Color(0.6, 0.63, 0.66), Color(0.45, 0.53, 0.6), Color(0.68, 0.66, 0.6), Color(0.58, 0.35, 0.28), Color(0.5, 0.56, 0.5)]

## Those with a model of their own are not among them, but are solid too: {"kind", "at": Vector2, "turn"}, and
## for a long wall "line" and "towers": see CastleMesh.walls(); "model" as in PlaceMap.
var arrLandmarks: Array[Dictionary] = []
## Kind -> the map file's own model for buildings of that kind.
var dicModels: Dictionary[int, MapModelMesh.Model] = {}
var intRows: PackedInt32Array = PackedInt32Array()
## The box that has the sign of a pub, church and so on -> its name (it may be empty). Roofs over petrol pumps too.
var dicNames: Dictionary[int, String] = {}
## Moved back from a road, and left out because of one.
var intMoved: int = 0
var intLeftOut: int = 0
## Square -> [first box, how many, ...].
var _dicSquares: Dictionary = {}
## Square of FLT_NEAR -> numbers of the boxes that reach into it, for those near a road.
var _dicNear: Dictionary = {}
## Square of FLT_NEAR -> the posts whose middle is in it: see set_posts().
var _dicPosts: Dictionary = {}


func setup(intBuildings: PackedInt32Array) -> void:
	intRows = intBuildings
	var vc2iLast: Vector2i = Vector2i.MAX
	var intRuns: PackedInt32Array = PackedInt32Array()
	for intBox: int in count():
		var vc2iSquare: Vector2i = square_of(middle(intBox))
		if vc2iSquare != vc2iLast:
			if vc2iLast != Vector2i.MAX:
				_dicSquares[vc2iLast] = intRuns
			intRuns = _dicSquares.get(vc2iSquare, PackedInt32Array())
			intRuns.append_array([intBox, 0])
			vc2iLast = vc2iSquare
		intRuns[intRuns.size() - 1] += 1
	if vc2iLast != Vector2i.MAX:
		_dicSquares[vc2iLast] = intRuns


## The models that the map file has for kinds of buildings, by the file's own names for the kinds. Not for those that are no
## single house.
func set_models(dicFrom: Dictionary[String, MapModelMesh.Model], arrKinds: Array[String]) -> void:
	dicModels.clear()
	for intKind: int in mini(arrKinds.size(), Kind.size()):
		if dicFrom.has(arrKinds[intKind]) and not intKind in [Kind.CANOPY, Kind.CARPARK] and not CityMesh.is_city(intKind as Kind):
			dicModels[intKind] = dicFrom[arrKinds[intKind]]


## Does the map file's own model stand here, in place of the game's? A wing stays as it is.
func has_model(intBox: int) -> bool:
	return dicModels.has(kind(intBox)) and not is_wing(intBox)


## Which boxes have a name to show: {"name", "box"} from the map file. Each petrol station's goes on
## the roof by it too. Fast food places have one made up by the game, which their car park's sign has as well.
func set_places(arrPlaces: Array[Dictionary]) -> void:
	dicNames.clear()
	for dicPlace: Dictionary in arrPlaces:
		if int(dicPlace.box) >= 0 and int(dicPlace.box) < count():
			dicNames[int(dicPlace.box)] = str(dicPlace.name)
	var intFood: int = 0
	var arrNamed: Array[int] = dicNames.keys()
	arrNamed.sort()
	for intBox: int in arrNamed:
		if not kind(intBox) in [Kind.PETROL, Kind.FASTFOOD]:
			continue
		if kind(intBox) == Kind.FASTFOOD:
			dicNames[intBox] = TownPlaces.ARR_FOOD[intFood % TownPlaces.ARR_FOOD.size()] # Neighbours have different ones.
			intFood += 1
		var intBeside: Kind = Kind.CANOPY if kind(intBox) == Kind.PETROL else Kind.CARPARK
		var vc2iHere: Vector2i = square_of(middle(intBox))
		for intU: int in range(vc2iHere.x - 1, vc2iHere.x + 2):
			for intV: int in range(vc2iHere.y - 1, vc2iHere.y + 2):
				for intRoof: int in boxes_in(Vector2i(intU, intV)):
					if kind(intRoof) == intBeside and not dicNames.has(intRoof) and middle(intRoof).distance_to(middle(intBox)) < FLT_CANOPY:
						dicNames[intRoof] = dicNames[intBox]


## Piers of viaducts, which are solid too: x, z and half as wide for each.
func set_posts(vc3Posts: PackedVector3Array) -> void:
	_dicPosts.clear()
	for vc3Post: Vector3 in vc3Posts:
		var vc2iSquare: Vector2i = Vector2i(floori(vc3Post.x / FLT_NEAR), floori(vc3Post.y / FLT_NEAR))
		var vc3Here: PackedVector3Array = _dicPosts.get(vc2iSquare, PackedVector3Array())
		vc3Here.append(vc3Post)
		_dicPosts[vc2iSquare] = vc3Here


func count() -> int:
	@warning_ignore("integer_division") # Whole boxes: PlaceMap has checked that there is no rest.
	return intRows.size() / INT_EACH


func middle(intBox: int) -> Vector2:
	return Vector2(float(intRows[intBox * INT_EACH]), float(intRows[intBox * INT_EACH + 1])) * 0.01


## Its front and its depth (m). Zero for one that is left out.
func size(intBox: int) -> Vector2:
	var intBoth: int = intRows[intBox * INT_EACH + 2]
	return Vector2(float(intBoth >> 16), float(intBoth & 0xffff)) * 0.01


## Up to its eaves, and from there to its ridge (m).
func high(intBox: int) -> Vector2:
	var intBoth: int = intRows[intBox * INT_EACH + 3]
	return Vector2(float(intBoth >> 16), float(intBoth & 0xffff)) * 0.01


## Which way its front looks: from south to east.
func turn(intBox: int) -> float:
	return float(intRows[intBox * INT_EACH + 4] >> 16) / 32767.0 * TAU


func kind(intBox: int) -> Kind:
	var intKind: int = intRows[intBox * INT_EACH + 4] & 0xff
	return (intKind if intKind < Kind.size() else Kind.HOUSE) as Kind # (From a newer map tool.)


func is_wing(intBox: int) -> bool:
	return (intRows[intBox * INT_EACH + 4] & 0x100) != 0


## Does it stand right against the path, without a garden?
func is_close(intBox: int) -> bool:
	return (intRows[intBox * INT_EACH + 4] & 0x200) != 0


## Does it stand on the roof of a street circuit's tunnel (TunnelMesh.FLT_TOP over the road), not on the ground?
func is_on_tunnel(intBox: int) -> bool:
	return (intRows[intBox * INT_EACH + 4] & 0x400) != 0


static func square_of(vc2At: Vector2) -> Vector2i:
	return Vector2i(floori(vc2At.x / FLT_SQUARE), floori(vc2At.y / FLT_SQUARE))


## All squares that have something in them.
func squares() -> Array:
	return _dicSquares.keys()


## The boxes whose middle is in this square, without those left out.
func boxes_in(vc2iSquare: Vector2i) -> PackedInt32Array:
	var intOut: PackedInt32Array = PackedInt32Array()
	var intRuns: PackedInt32Array = _dicSquares.get(vc2iSquare, PackedInt32Array())
	for intRun: int in range(0, intRuns.size(), 2):
		for intBox: int in range(intRuns[intRun], intRuns[intRun] + intRuns[intRun + 1]):
			if intRows[intBox * INT_EACH + 2] != 0:
				intOut.append(intBox)
	return intOut


# ---------------------------------------------------------------- the roads

## The game's roads are smoother and often wider than the real ones: moves what stands in their way. Looked at on
## worker threads, a few thousand boxes at a time.
func clear_roads(objGround: RoadGround) -> void:
	_dicNear.clear()
	intMoved = 0
	intLeftOut = 0
	var intParts: int = ceili(float(count()) / float(INT_PART))
	if intParts == 0:
		return
	var arrFound: Array[PackedFloat32Array] = []
	arrFound.resize(intParts)
	var mtxFound: Mutex = Mutex.new()
	var intGroup: int = WorkerThreadPool.add_group_task(func(intPart: int) -> void:
		# (With an object and a list of its own: threads that share one queue up for it.)
		var objPart: RealHouses = RealHouses.new()
		objPart.intRows = intRows.slice(intPart * INT_PART * INT_EACH, (intPart + 1) * INT_PART * INT_EACH)
		var fltFound: PackedFloat32Array = objPart._near_roads(objGround.thread_view())
		mtxFound.lock()
		arrFound[intPart] = fltFound
		mtxFound.unlock(), intParts, -1, false, "Houses by the roads")
	var ndeTree: SceneTree = Engine.get_main_loop() as SceneTree
	while not WorkerThreadPool.is_group_task_completed(intGroup):
		await ndeTree.process_frame
	WorkerThreadPool.wait_for_group_task_completion(intGroup)
	for intPart: int in intParts:
		var fltFound: PackedFloat32Array = arrFound[intPart]
		for intItem: int in range(0, fltFound.size(), 4):
			var intBox: int = intPart * INT_PART + int(fltFound[intItem])
			if fltFound[intItem + 1] == 0.0:
				intRows[intBox * INT_EACH + 2] = 0
				intLeftOut += 1
				continue
			var vc2Moved: Vector2 = Vector2(fltFound[intItem + 2], fltFound[intItem + 3])
			if vc2Moved != Vector2.ZERO:
				var vc2At: Vector2 = middle(intBox) + vc2Moved
				# (It stays in the list of its old square, a few metres off at most.)
				intRows[intBox * INT_EACH] = roundi(vc2At.x * 100.0)
				intRows[intBox * INT_EACH + 1] = roundi(vc2At.y * 100.0)
				intMoved += 1
			_list_near(intBox, middle(intBox), size(intBox))


## The boxes that stand by a road, on a worker thread: for each its number, whether there is room for it (1 or 0),
## and how far it is to be moved for that (x, z).
func _near_roads(objGround: RoadGround) -> PackedFloat32Array:
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	for intBox: int in count():
		var vc2At: Vector2 = middle(intBox)
		var vc2Size: Vector2 = size(intBox)
		if vc2Size == Vector2.ZERO or is_on_tunnel(intBox): # (The road goes through below it.)
			continue
		var fltPieces: PackedFloat32Array = objGround.close_to(vc2At.x, vc2At.y, vc2Size.length() * 0.5 + FLT_FROM_ROAD + (FLT_MOST_CLOSER if is_close(intBox) else FLT_MOST_MOVED) + 1.0)
		if fltPieces.is_empty():
			if objGround.distance(vc2At.x, vc2At.y) < RoadGround.FLT_REACH: # Out of the way, whichever way it is turned.
				fltOut.append_array([float(intBox), 1.0, 0.0, 0.0])
			continue
		var fltLeast: float = FLT_CLOSE_ROAD if is_close(intBox) else FLT_FROM_ROAD
		var vc2Start: Vector2 = _to_path(intBox, fltPieces) if is_close(intBox) else Vector2.ZERO
		var vc2Moved: Vector2 = vc2Start
		var bolClear: bool = false
		for intTry: int in 4:
			var vc3Near: Vector3 = _nearest(intBox, vc2At + vc2Moved, fltPieces)
			if vc3Near.z >= fltLeast - 0.02:
				bolClear = true
				break
			# Straight away from the road, by what is missing.
			var vc2Away: Vector2 = Vector2(RoadGround.distance_to(fltPieces, vc3Near.x + 0.5, vc3Near.y) - RoadGround.distance_to(fltPieces, vc3Near.x - 0.5, vc3Near.y),
					RoadGround.distance_to(fltPieces, vc3Near.x, vc3Near.y + 0.5) - RoadGround.distance_to(fltPieces, vc3Near.x, vc3Near.y - 0.5)).normalized()
			vc2Moved += vc2Away * (fltLeast + 0.1 - vc3Near.z)
			if vc2Away == Vector2.ZERO or vc2Moved.distance_to(vc2Start) > FLT_MOST_MOVED:
				break
		fltOut.append_array([float(intBox), 1.0 if bolClear else 0.0, vc2Moved.x, vc2Moved.y])
	return fltOut


## How far one right against the path is to be moved for that (x, z); not at all if no road is near enough in front of it.
func _to_path(intBox: int, fltPieces: PackedFloat32Array) -> Vector2:
	var vc2Front: Vector2 = Vector2(sin(turn(intBox)), cos(turn(intBox)))
	var fltOut: float = 0.0
	for intTry: int in 6: # (More than once: the road may bend, or not be straight in front.)
		var fltMissing: float = _nearest(intBox, middle(intBox) + vc2Front * fltOut, fltPieces).z - FLT_CLOSE_ROAD
		fltOut += fltMissing
		if absf(fltMissing) < 0.02:
			break
	return vc2Front * fltOut if absf(fltOut) <= FLT_MOST_CLOSER else Vector2.ZERO


## The spot on a box's outline that is nearest to a road: its x and z, and how far that is.
func _nearest(intBox: int, vc2At: Vector2, fltPieces: PackedFloat32Array) -> Vector3:
	var vc2Half: Vector2 = size(intBox) * 0.5
	var trnBox: Transform2D = Transform2D(-turn(intBox), vc2At)
	var vc3Best: Vector3 = Vector3(vc2At.x, vc2At.y, INF)
	var intAcross: int = maxi(ceili(vc2Half.x / 5.0), 1) * 2
	var intDown: int = maxi(ceili(vc2Half.y / 5.0), 1) * 2
	for intU: int in intAcross + 1:
		for intV: int in intDown + 1:
			var vc2Spot: Vector2 = trnBox * Vector2(vc2Half.x * (2.0 * float(intU) / float(intAcross) - 1.0), vc2Half.y * (2.0 * float(intV) / float(intDown) - 1.0))
			var fltFar: float = RoadGround.distance_to(fltPieces, vc2Spot.x, vc2Spot.y)
			if fltFar < vc3Best.z:
				vc3Best = Vector3(vc2Spot.x, vc2Spot.y, fltFar)
	return vc3Best


func _list_near(intBox: int, vc2At: Vector2, vc2Size: Vector2) -> void:
	var fltTurn: float = turn(intBox)
	var fltC: float = absf(cos(fltTurn)) * 0.5
	var fltS: float = absf(sin(fltTurn)) * 0.5
	var vc2Reach: Vector2 = Vector2(fltC * vc2Size.x + fltS * vc2Size.y, fltS * vc2Size.x + fltC * vc2Size.y) + Vector2.ONE
	for intU: int in range(floori((vc2At.x - vc2Reach.x) / FLT_NEAR), floori((vc2At.x + vc2Reach.x) / FLT_NEAR) + 1):
		for intV: int in range(floori((vc2At.y - vc2Reach.y) / FLT_NEAR), floori((vc2At.y + vc2Reach.y) / FLT_NEAR) + 1):
			var intHere: PackedInt32Array = _dicNear.get(Vector2i(intU, intV), PackedInt32Array())
			intHere.append(intBox)
			_dicNear[Vector2i(intU, intV)] = intHere


func _near(fltX: float, fltZ: float) -> PackedInt32Array:
	return _dicNear.get(Vector2i(floori(fltX / FLT_NEAR), floori(fltZ / FLT_NEAR)), PackedInt32Array())


## A place as the box sees it: metres to the right of its middle (seen from behind it), and out to its front.
func _inside(intBox: int, fltX: float, fltZ: float) -> Vector2:
	return (Vector2(fltX, fltZ) - middle(intBox)).rotated(turn(intBox))


## Beside a road: is a building within this many metres (up to FLT_NEAR)?
func is_near(fltX: float, fltZ: float, fltMetres: float) -> bool:
	for intSquare: int in 9:
		@warning_ignore("integer_division") # A row of three: rounding down is meant.
		var vc2Beside: Vector2 = Vector2(float(intSquare % 3 - 1), float(intSquare / 3 - 1)) * fltMetres
		for intBox: int in _near(fltX + vc2Beside.x, fltZ + vc2Beside.y):
			var vc2Off: Vector2 = _inside(intBox, fltX, fltZ).abs() - size(intBox) * 0.5
			if vc2Off.max(Vector2.ZERO).length() < fltMetres:
				return true
	return false


## Is there a landmark's wall this near to a place on the map?
func by_landmark(fltX: float, fltZ: float, fltMetres: float) -> bool:
	for dicOne: Dictionary in arrLandmarks:
		var vc2Off: Vector2 = Vector2(fltX, fltZ) - (dicOne.at as Vector2)
		if vc2Off.length() > FLT_LANDMARK + fltMetres:
			continue
		vc2Off = vc2Off.rotated(float(dicOne.turn))
		for recSolid: Rect2 in LandmarkMesh.solids_of(dicOne):
			if recSolid.grow(fltMetres).has_point(vc2Off):
				return true
	return false


## What a bike going from one place to another beside a road runs into: which way is out of it, or zero.
## fltUp is its height over the road, fltBike half its width.
func hit(vc3From: Vector3, vc3To: Vector3, fltUp: float, fltBike: float) -> Vector2:
	for intBox: int in _near(vc3To.x, vc3To.z):
		if (fltUp > high(intBox).x and kind(intBox) != Kind.CARPARK) or kind(intBox) == Kind.CANOPY: # (One can ride under it.)
			continue
		if kind(intBox) == Kind.CARPARK:
			if _hits_car(intBox, _inside(intBox, vc3To.x, vc3To.z), fltBike):
				return Vector2(vc3From.x - vc3To.x, vc3From.z - vc3To.z).normalized()
			continue
		var vc2Half: Vector2 = size(intBox) * 0.5 + Vector2(fltBike, fltBike)
		var vc2To: Vector2 = _inside(intBox, vc3To.x, vc3To.z)
		var vc2From: Vector2 = _inside(intBox, vc3From.x, vc3From.z)
		var recSolid: Rect2 = Rect2(-vc2Half, vc2Half * 2.0)
		if not recSolid.has_point(vc2To) and not RoadPlaces._crosses(recSolid, vc2From, vc2To):
			continue
		# Out through the side it came in by.
		var vc2Out: Vector2 = Vector2(signf(vc2From.x), 0.0) if absf(vc2From.x) - vc2Half.x > absf(vc2From.y) - vc2Half.y else Vector2(0.0, signf(vc2From.y))
		return vc2Out.rotated(-turn(intBox))
	for intSquare: int in 9 if not _dicPosts.is_empty() else 0:
		@warning_ignore("integer_division") # A row of three: rounding down is meant.
		var vc2iSquare: Vector2i = Vector2i(floori(vc3To.x / FLT_NEAR), floori(vc3To.z / FLT_NEAR)) + Vector2i(intSquare % 3 - 1, intSquare / 3 - 1)
		for vc3Post: Vector3 in _dicPosts.get(vc2iSquare, PackedVector3Array()) as PackedVector3Array:
			var vc2Post: Vector2 = Vector2(vc3Post.x, vc3Post.y)
			var vc2A: Vector2 = Vector2(vc3From.x, vc3From.z)
			if Geometry2D.get_closest_point_to_segment(vc2Post, vc2A, Vector2(vc3To.x, vc3To.z)).distance_to(vc2Post) < vc3Post.z + fltBike:
				return (vc2A - vc2Post).normalized()
	for dicOne: Dictionary in arrLandmarks:
		var vc2Off: Vector2 = Vector2(vc3To.x, vc3To.z) - (dicOne.at as Vector2)
		if vc2Off.length_squared() > FLT_LANDMARK * FLT_LANDMARK and not dicOne.has("line"): # (A wall can be longer.)
			continue
		var vc2Wall: Vector2 = _hits_wall(dicOne, Vector2(vc3From.x, vc3From.z), Vector2(vc3To.x, vc3To.z), fltBike)
		if vc2Wall != Vector2.ZERO:
			return vc2Wall
		vc2Off = vc2Off.rotated(float(dicOne.turn))
		for recSolid: Rect2 in LandmarkMesh.solids_of(dicOne):
			if recSolid.grow(fltBike).has_point(vc2Off):
				# Out through the nearest side.
				var vc2In: Vector2 = vc2Off - recSolid.get_center()
				var vc2Deep: Vector2 = recSolid.size * 0.5 - vc2In.abs()
				var vc2Side: Vector2 = Vector2(signf(vc2In.x), 0.0) if vc2Deep.x < vc2Deep.y else Vector2(0.0, signf(vc2In.y))
				return vc2Side.rotated(-float(dicOne.turn))
	return Vector2.ZERO


## The same for the long walls of a castle and the round towers along them.
func _hits_wall(dicOne: Dictionary, vc2From: Vector2, vc2To: Vector2, fltBike: float) -> Vector2:
	var vc2Walls: PackedVector2Array = CastleMesh.walls(dicOne)
	for intWall: int in range(0, vc2Walls.size(), 2):
		var vc2Near: Vector2 = Geometry2D.get_closest_point_to_segment(vc2To, vc2Walls[intWall], vc2Walls[intWall + 1])
		if vc2Near.distance_to(vc2To) < CastleMesh.FLT_WALL_THICK * 0.5 + fltBike or Geometry2D.segment_intersects_segment(vc2From, vc2To, vc2Walls[intWall], vc2Walls[intWall + 1]) != null:
			var vc2Out: Vector2 = (vc2Walls[intWall + 1] - vc2Walls[intWall]).normalized().orthogonal()
			return vc2Out if vc2Out.dot(vc2From - vc2Walls[intWall]) > 0.0 else -vc2Out
	for vc3Tower: Vector3 in dicOne.get("towers", PackedVector3Array()) as PackedVector3Array:
		var vc2Tower: Vector2 = Vector2(vc3Tower.x, vc3Tower.y)
		if vc2Tower.distance_to(vc2To) < vc3Tower.z + fltBike:
			return (vc2From - vc2Tower).normalized()
	return Vector2.ZERO


## Is there a parked car here? vc2At is from the middle of a car park.
func _hits_car(intBox: int, vc2At: Vector2, fltBike: float) -> bool:
	if vc2At.abs().max(size(intBox) * 0.5) != size(intBox) * 0.5:
		return false
	var arrBays: Array[Rect2] = RoadCivicMesh.bays(size(intBox))
	var intCars: PackedInt32Array = RoadCivicMesh.cars(size(intBox), dice(intBox))
	for intBay: int in arrBays.size():
		if intCars[intBay] >= 0 and arrBays[intBay].grow_individual(-0.4, -0.4, -0.4, -0.4).grow(fltBike).has_point(vc2At):
			return true
	return false


# ---------------------------------------------------------------- the town

## How built up it is: whole numbers of a hundredth, for squares of FLT_TOWN metres from this corner on.
## 100 where there are buildings and right beside them, less one square further out.
func town_grid(vc2Corner: Vector2, intWide: int, intLong: int) -> PackedInt32Array:
	var intGrid: PackedInt32Array = PackedInt32Array()
	intGrid.resize(intWide * intLong)
	for intBox: int in count():
		var vc2At: Vector2 = (middle(intBox) - vc2Corner) / FLT_TOWN
		var intReach: int = floori(maxf(size(intBox).x, size(intBox).y) * 0.5 / FLT_TOWN)
		for intV: int in range(maxi(floori(vc2At.y) - intReach, 0), mini(floori(vc2At.y) + intReach + 1, intLong)):
			for intU: int in range(maxi(floori(vc2At.x) - intReach, 0), mini(floori(vc2At.x) + intReach + 1, intWide)):
				intGrid[intV * intWide + intU] = 100
	for intLess: int in [0, 50]:
		var intBefore: PackedInt32Array = intGrid.duplicate()
		for intV: int in range(1, intLong - 1):
			for intU: int in range(1, intWide - 1):
				var intAt: int = intV * intWide + intU
				if intBefore[intAt] == 100:
					continue
				for intBeside: int in [intAt - 1, intAt + 1, intAt - intWide, intAt + intWide, intAt - intWide - 1, intAt - intWide + 1, intAt + intWide - 1, intAt + intWide + 1]:
					if intBefore[intBeside] == 100:
						intGrid[intAt] = 100 - intLess
						break
	return intGrid


# ---------------------------------------------------------------- how they look

## A number of its own for each box, for whatever is made up about it.
func dice(intBox: int) -> int:
	return hash(Vector2i(middle(intBox).round())) & 0xffff


## The lowest ground along the long walls of a house, or fltLowest if that is lower: it is that of the corners.
static func _lowest_beside(trnAt: Transform3D, vc2Size: Vector2, fltLowest: float, cbGround: Callable) -> float:
	for intSide: int in 4:
		var bolFront: bool = (intSide & 1) == 0
		var fltLong: float = vc2Size.x if bolFront else vc2Size.y
		var fltOut: float = (vc2Size.y if bolFront else vc2Size.x) * (0.5 if intSide < 2 else -0.5)
		var intParts: int = ceili(fltLong / FLT_LOOK_BESIDE)
		for intPart: int in range(1, intParts):
			var fltAlong: float = (float(intPart) / float(intParts) - 0.5) * fltLong
			var vc3Here: Vector3 = trnAt * (Vector3(fltAlong, 0.0, fltOut) if bolFront else Vector3(fltOut, 0.0, fltAlong))
			fltLowest = minf(fltLowest, float(cbGround.call(vc3Here.x, vc3Here.z)))
	return fltLowest


## One box as a house to draw, standing on land that cbGround(x, z) knows the height of. The same every time.
func house(intBox: int, cbGround: Callable) -> RoadPlaces.House:
	var vc2At: Vector2 = middle(intBox)
	var vc2Size: Vector2 = size(intBox)
	var vc2High: Vector2 = high(intBox)
	var objHouse: RoadPlaces.House = RoadPlaces.House.new()
	var bssAt: Basis = Basis(Vector3.UP, turn(intBox))
	# Its floor is level with the highest ground at its corners; its walls go down to the rest.
	var fltMiddle: float = float(cbGround.call(vc2At.x, vc2At.y))
	var fltFloor: float = fltMiddle
	var fltLowest: float = fltMiddle
	for vc2Corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		var vc3Corner: Vector3 = bssAt * Vector3(vc2Size.x * vc2Corner.x, 0.0, vc2Size.y * vc2Corner.y)
		var fltHere: float = float(cbGround.call(vc2At.x + vc3Corner.x, vc2At.y + vc3Corner.z))
		fltFloor = maxf(fltFloor, fltHere)
		fltLowest = minf(fltLowest, fltHere)
	fltFloor = minf(fltFloor, fltMiddle + 2.0)
	if CityLook.bolRiviera: # On a steep hill it is in the ground at the back, so that its walls reach the ground in front.
		fltFloor = minf(fltFloor, fltLowest + RoadPlaces.FLT_FOOT - 0.4)
	objHouse.trnAt = Transform3D(bssAt, Vector3(vc2At.x, fltFloor + 0.12, vc2At.y))
	if is_on_tunnel(intBox): # Its walls end just inside the roof.
		objHouse.trnAt.origin.y = fltMiddle + RoadGround.FLT_UNDER + TunnelMesh.FLT_TOP + RoadPlaces.FLT_FOOT - 0.5
	else:
		objHouse.fltFoot = maxf(RoadPlaces.FLT_FOOT, objHouse.trnAt.origin.y - _lowest_beside(objHouse.trnAt, vc2Size, fltLowest, cbGround) + FLT_BURIED)
	objHouse.vc3Size = Vector3(vc2Size.x, vc2High.x, vc2Size.y)
	objHouse.fltRoof = vc2High.y
	objHouse.intDice = dice(intBox)
	objHouse.intStoreys = maxi(roundi(vc2High.x / 2.75), 1)
	objHouse.intWindows = maxi(roundi(vc2Size.x / 2.7), 1)
	# Neighbours often look alike: some of a street's houses have the street's colours.
	var intStreet: int = hash(Vector2i((vc2At / 45.0).floor())) & 0xffff
	var intOwn: int = objHouse.intDice >> 3
	objHouse.colWall = ARR_WALLS[(intStreet if (intOwn & 3) != 0 else intOwn) % ARR_WALLS.size()]
	objHouse.colRoof = ARR_ROOFS[((intStreet >> 4) if (intOwn & 12) != 0 else intOwn) % ARR_ROOFS.size()]
	if CityLook.bolRiviera:
		objHouse.colWall = CityLook.wall(kind(intBox), intOwn)
		objHouse.colRoof = CityLook.ARR_TILES[(intOwn >> 4) % CityLook.ARR_TILES.size()]
	match kind(intBox):
		Kind.HOUSE when CityLook.bolRiviera: # (Bay windows and porches are British.)
			pass
		Kind.HOUSE:
			objHouse.bolBay = vc2Size.x < 7.0 and objHouse.intWindows >= 2 and (intStreet & 1) == 0
			objHouse.bolPorch = not objHouse.bolBay and (intOwn & 1) == 0
		Kind.GARAGE:
			objHouse.intStoreys = 0
		Kind.CARAVAN:
			objHouse.colWall = ARR_CARAVANS[intOwn % ARR_CARAVANS.size()]
			objHouse.colRoof = Color(0.62, 0.63, 0.62)
		Kind.WORKS:
			objHouse.intStoreys = 0
			objHouse.colWall = ARR_WORKS[intOwn % ARR_WORKS.size()]
			objHouse.colRoof = Color(0.45, 0.47, 0.5)
	if objHouse.fltRoof == 0.0:
		objHouse.colRoof = Color(0.3, 0.3, 0.31)
	objHouse.intKind = kind(intBox)
	objHouse.bolMain = dicNames.has(intBox) or objHouse.intKind in [Kind.COTTAGE, Kind.GABLEHOUSE]
	objHouse.strName = dicNames.get(intBox, "")
	if CityMesh.is_city(objHouse.intKind):
		var intMain: int = intBox
		if CityLook.bolBritish: # All parts of a building are of the same stone.
			while intMain > 0 and is_wing(intMain):
				intMain -= 1
			objHouse.intDice = dice(intMain)
		CityMesh.dress(objHouse, hash(Vector2i((middle(intMain) / CityLook.FLT_ALIKE).floor())) & 0xffff)
	elif RoadKindMesh.is_special(objHouse.intKind):
		RoadKindMesh.dress(objHouse)
	return objHouse
