class_name RoadIslandMesh
extends RoadPlaceMesh
## Builds what stands in the middle of a junction, on top of its kerbs: islands with bollards, and for a
## large roundabout the raised middle with its stone wall and planting, the wall round the outside, its
## street lamps and arrow boards. Where they are, and what a bike hits, is RoadJunction's.
##
## Drop it in: you don't; RoadSideView calls build_corners() for every junction.

const COL_YELLOW: Color = Color(0.95, 0.72, 0.08)
const COL_BLUE: Color = Color(0.03, 0.2, 0.6)
const FLT_ISLAND_HIGH: float = RoadSides.FLT_PATH_HIGH
## What the raised middle is made of, from the kerb in: see _outline().
const ARR_MADE_OF: Array[Stuff] = [Stuff.KERB, Stuff.KERB, Stuff.PAVING, Stuff.STONE, Stuff.STONE, Stuff.STONE, Stuff.GRASS, Stuff.GRASS, Stuff.GRASS]
const INT_ROUND: int = 40


func _islands(objJunction: RoadJunction) -> void:
	for intIsland: int in objJunction.arrIslands.size():
		_island(objJunction.arrIslands[intIsland])
	for dicReserve: Dictionary in objJunction.arrReserves:
		_reserve_here(dicReserve)
	if objJunction.intRound == RoadJunction.Round.LARGE:
		_middle(objJunction)
		for vc3Wall: PackedVector3Array in objJunction.arrWalls:
			_outer_wall(vc3Wall)
		for intEnd: int in objJunction.arrEnds.size():
			_board(objJunction, intEnd)
	_colTint = Color.BLACK


## The grass in the middle of a dual carriageway, up to the circle with a round end and a bollard there.
func _reserve_here(dicReserve: Dictionary) -> void:
	var vc3Lefts: PackedVector3Array = PackedVector3Array()
	var vc3Rights: PackedVector3Array = PackedVector3Array()
	var vc3Line: PackedVector3Array = dicReserve.line
	if bool(dicReserve.post):
		var vc3Way: Vector3 = (vc3Line[1] - vc3Line[0]).normalized()
		var vc3Side: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x)
		var fltHalf: float = (dicReserve.halves as PackedFloat32Array)[0]
		for intTurn: int in 6:
			var fltTurn: float = PI * 0.5 * float(intTurn) / 6.0
			var vc3Tip: Vector3 = vc3Line[0] - vc3Middle - vc3Way * cos(fltTurn) * fltHalf
			vc3Lefts.append(vc3Tip - vc3Side * sin(fltTurn) * fltHalf)
			vc3Rights.append(vc3Tip + vc3Side * sin(fltTurn) * fltHalf)
		_bollard(vc3Line[0] - vc3Middle, -vc3Way)
	for vc3At: Vector3 in RoadJunction.beside_reserve(dicReserve, -1.0, 0.0):
		vc3Lefts.append(vc3At - vc3Middle)
	for vc3At: Vector3 in RoadJunction.beside_reserve(dicReserve, 1.0, 0.0):
		vc3Rights.append(vc3At - vc3Middle)
	_kerbed_grass(vc3Lefts, vc3Rights, 0.0)


## A kerb with rounded ends, paved on top.
func _island(dicIsland: Dictionary) -> void:
	var vc3A: Vector3 = dicIsland.a as Vector3 - vc3Middle
	var vc3B: Vector3 = dicIsland.b as Vector3 - vc3Middle
	var fltHalf: float = float(dicIsland.half)
	var vc3Way: Vector3 = (vc3B - vc3A).normalized()
	var vc3Side: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x)
	var vc3Outer: PackedVector3Array = PackedVector3Array()
	for intTurn: int in 12: # Half round one end, then half round the other.
		var fltTurn: float = PI * float(intTurn % 6) / 5.0
		var fltEnd: float = 1.0 if intTurn < 6 else -1.0
		vc3Outer.append((vc3B if intTurn < 6 else vc3A) + (vc3Side * cos(fltTurn) + vc3Way * sin(fltTurn)) * fltHalf * fltEnd)
	var vc3Centre: Vector3 = (vc3A + vc3B) * 0.5
	var vc3Up: Vector3 = Vector3(0.0, FLT_ISLAND_HIGH, 0.0)
	var vc3Down: Vector3 = Vector3(0.0, -0.05, 0.0)
	var fltAlong: float = 0.0
	for intPoint: int in vc3Outer.size():
		var vc3P: Vector3 = vc3Outer[intPoint]
		var vc3Q: Vector3 = vc3Outer[(intPoint + 1) % vc3Outer.size()]
		var fltLong: float = vc3P.distance_to(vc3Q)
		var vc3InP: Vector3 = vc3P.lerp(_nearest(vc3P, vc3A, vc3B), 0.3)
		var vc3InQ: Vector3 = vc3Q.lerp(_nearest(vc3Q, vc3A, vc3B), 0.3)
		_colTint = Color.BLACK
		_quad(vc3P + vc3Down, vc3Q + vc3Down, vc3Q + vc3Up, vc3P + vc3Up, Vector2(fltAlong, 0.0), Vector2(fltAlong + fltLong, 0.15), Stuff.KERB, false, Vector3.ZERO, (vc3P + vc3Q) * 0.5 - _nearest(vc3P, vc3A, vc3B))
		_quad(vc3P + vc3Up, vc3Q + vc3Up, vc3InQ + vc3Up, vc3InP + vc3Up, Vector2(fltAlong, 0.15), Vector2(fltAlong + fltLong, 0.3), Stuff.KERB, false, Vector3.UP, Vector3.UP)
		_quad(vc3InP + vc3Up, vc3InQ + vc3Up, vc3Centre + vc3Up, vc3Centre + vc3Up, Vector2(fltAlong, 0.3), Vector2(fltAlong + fltLong, 0.8), Stuff.PATH, false, Vector3.UP, Vector3.UP)
		fltAlong += fltLong
	_bollard(vc3A, -vc3Way)
	_bollard(vc3B, vc3Way)


static func _nearest(vc3At: Vector3, vc3A: Vector3, vc3B: Vector3) -> Vector3:
	return Geometry3D.get_closest_point_to_segment(vc3At, vc3A, vc3B)


## White and yellow, with the blue plate that says keep left towards those who come from vc3Out.
func _bollard(vc3At: Vector3, vc3Out: Vector3) -> void:
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP.cross(vc3Out), Vector3.UP, vc3Out), vc3At + Vector3(0.0, FLT_ISLAND_HIGH, 0.0))
	_block(trnAt, Vector3(0.0, 0.17, 0.0), Vector3(0.34, 0.34, 0.24), Stuff.RENDER, COL_BLACK)
	_block(trnAt, Vector3(0.0, 0.62, 0.0), Vector3(0.32, 0.58, 0.2), Stuff.RENDER, COL_BOARD)
	_block(trnAt, Vector3(0.0, 0.98, 0.0), Vector3(0.32, 0.14, 0.2), Stuff.RENDER, COL_YELLOW)
	_disc(trnAt, Vector3(0.0, 0.66, 0.112), 0.145, COL_BLUE)
	# The arrow points down to the left as one comes up to it.
	var trnArrow: Transform3D = trnAt.translated_local(Vector3(0.0, 0.66, 0.12)) * Transform3D(Basis(Vector3.BACK, deg_to_rad(45.0)), Vector3.ZERO)
	_block(trnArrow, Vector3(0.02, 0.0, 0.0), Vector3(0.15, 0.03, 0.006), Stuff.RENDER, COL_BOARD)
	_block(trnArrow, Vector3(-0.07, 0.0, 0.0), Vector3(0.03, 0.1, 0.006), Stuff.RENDER, COL_BOARD)


## The middle's outline from the kerb in: how far out and how high (m).
static func _outline(objJunction: RoadJunction) -> Array[Vector2]:
	var fltWall: float = objJunction.fltWall
	var fltInside: float = fltWall - 0.47
	return [Vector2(objJunction.fltMiddle, -0.1), Vector2(objJunction.fltMiddle - 0.02, 0.12), Vector2(objJunction.fltMiddle - 0.35, 0.13),
			Vector2(fltWall, RoadJunction.FLT_PAVING_HIGH), Vector2(fltWall - 0.03, RoadJunction.FLT_WALL_HIGH), Vector2(fltWall - 0.45, RoadJunction.FLT_WALL_HIGH),
			Vector2(fltInside, 0.85), Vector2(fltInside * 0.6, 1.25), Vector2(fltInside * 0.27, 1.45), Vector2(0.0, 1.5)]


func _middle(objJunction: RoadJunction) -> void:
	var arrMiddle: Array[Vector2] = _outline(objJunction)
	for intTurn: int in INT_ROUND:
		var vc3P: Vector3 = _round(intTurn)
		var vc3Q: Vector3 = _round(intTurn + 1)
		var fltDone: float = 0.0
		for intStrip: int in ARR_MADE_OF.size():
			var vc2A: Vector2 = arrMiddle[intStrip]
			var vc2B: Vector2 = arrMiddle[intStrip + 1]
			var vc3Out: Vector3 = (vc3P + vc3Q) * (vc2B.y - vc2A.y) + Vector3.UP * 2.0 * (vc2A.x - vc2B.x)
			var fltLong: float = TAU * maxf(vc2A.x, 4.0) / float(INT_ROUND)
			_colTint = Color.WHITE if intStrip < 2 and (intTurn & 1) == 0 else Color.BLACK
			_quad(vc3P * vc2A.x + Vector3(0.0, vc2A.y, 0.0), vc3Q * vc2A.x + Vector3(0.0, vc2A.y, 0.0), vc3Q * vc2B.x + Vector3(0.0, vc2B.y, 0.0), vc3P * vc2B.x + Vector3(0.0, vc2B.y, 0.0),
					Vector2(float(intTurn) * fltLong, fltDone), Vector2(float(intTurn + 1) * fltLong, fltDone + vc2A.distance_to(vc2B)), ARR_MADE_OF[intStrip], false, Vector3.UP if ARR_MADE_OF[intStrip] == Stuff.GRASS else Vector3.ZERO, vc3Out)
			fltDone += vc2A.distance_to(vc2B)
	_colTint = Color.BLACK
	for intBush: int in 9:
		var intAt: int = objJunction.intNode * 97 + intBush
		_bush(_round(0).rotated(Vector3.UP, (float(intBush) + _chance(intAt, 1)) * TAU / 9.0) * objJunction.fltWall * (0.38 + 0.42 * _chance(intAt, 2)) + Vector3(0.0, 1.15, 0.0), 0.5 + 0.5 * _chance(intAt, 3), intAt)


static func _round(intTurn: int) -> Vector3:
	return Vector3(cos(TAU * float(intTurn) / float(INT_ROUND)), 0.0, sin(TAU * float(intTurn) / float(INT_ROUND)))


## Stone, along the back of the pavement, with a street lamp half way.
func _outer_wall(vc3Wall: PackedVector3Array) -> void:
	_colTint = Color.BLACK
	var fltDone: float = 0.0
	var vc3Rows: Array[PackedVector3Array] = []
	for intPoint: int in vc3Wall.size():
		var vc3Way: Vector3 = (vc3Wall[mini(intPoint + 1, vc3Wall.size() - 1)] - vc3Wall[maxi(intPoint - 1, 0)]).normalized()
		var vc3Side: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x) * RoadJunction.FLT_OUTER_THICK * 0.5
		var vc3At: Vector3 = vc3Wall[intPoint] - vc3Middle
		var vc3Up: Vector3 = Vector3(0.0, RoadJunction.FLT_WALL_HIGH, 0.0)
		vc3Rows.append(PackedVector3Array([vc3At - vc3Side + Vector3(0.0, -0.6, 0.0), vc3At - vc3Side + vc3Up, vc3At + vc3Side + vc3Up, vc3At + vc3Side + Vector3(0.0, -0.6, 0.0)]))
	for intPoint: int in vc3Rows.size() - 1:
		var fltLong: float = vc3Wall[intPoint].distance_to(vc3Wall[intPoint + 1])
		var vc3Side: Vector3 = vc3Rows[intPoint][2] - vc3Rows[intPoint][1]
		for intFace: int in 3:
			_quad(vc3Rows[intPoint][intFace], vc3Rows[intPoint + 1][intFace], vc3Rows[intPoint + 1][intFace + 1], vc3Rows[intPoint][intFace + 1],
					Vector2(fltDone, [0.0, 1.75, 2.2][intFace]), Vector2(fltDone + fltLong, [1.75, 2.2, 3.95][intFace]), Stuff.STONE, false, Vector3.ZERO, [-vc3Side, Vector3.UP, vc3Side][intFace])
		fltDone += fltLong
	for intRow: int in [0, vc3Rows.size() - 1]: # Its two ends.
		var vc3Row: PackedVector3Array = vc3Rows[intRow]
		var vc3Out: Vector3 = vc3Rows[0][0] - vc3Rows[1][0] if intRow == 0 else vc3Rows[-1][0] - vc3Rows[-2][0]
		_quad(vc3Row[0], vc3Row[3], vc3Row[2], vc3Row[1], Vector2.ZERO, Vector2(RoadJunction.FLT_OUTER_THICK, 1.75), Stuff.STONE, false, Vector3.ZERO, vc3Out)
	if fltDone > 14.0:
		var vc3Lamp: Vector3 = RoadPaint.along(vc3Wall, fltDone * 0.5) - vc3Middle
		var vc3In: Vector3 = (-vc3Lamp * Vector3(1.0, 0.0, 1.0)).normalized()
		var trnLamp: Transform3D = Transform3D(Basis(Vector3.UP.cross(vc3In), Vector3.UP, vc3In), vc3Lamp + vc3In * 0.45)
		_block(trnLamp, Vector3(0.0, 3.5, 0.0), Vector3(0.14, 7.2, 0.14), Stuff.METAL, Color.BLACK)
		_block(trnLamp, Vector3(0.0, 7.05, 1.0), Vector3(0.08, 0.08, 2.0), Stuff.METAL, Color.BLACK)
		_block(trnLamp, Vector3(0.0, 6.95, 1.9), Vector3(0.24, 0.1, 0.7), Stuff.LAMP, Color.BLACK)


## The black board with white arrows that everyone who comes in from this road looks at: go left.
func _board(objJunction: RoadJunction, intEnd: int) -> void:
	var vc2Out: Vector2 = objJunction.way_out(intEnd).rotated(0.16)
	var vc3Out: Vector3 = Vector3(vc2Out.x, 0.0, vc2Out.y)
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP.cross(vc3Out), Vector3.UP, vc3Out), vc3Out * (objJunction.fltWall - 1.0))
	for fltLeg: float in [-0.7, 0.7]:
		_block(trnAt, Vector3(fltLeg, 1.3, -0.06), Vector3(0.09, 1.3, 0.09), Stuff.RENDER, COL_POLE)
	_block(trnAt, Vector3(0.0, 1.75, 0.0), Vector3(2.1, 0.74, 0.05), Stuff.RENDER, COL_BLACK)
	_quad(trnAt * Vector3(-1.0, 1.43, 0.032), trnAt * Vector3(1.0, 1.43, 0.032), trnAt * Vector3(1.0, 2.07, 0.032), trnAt * Vector3(-1.0, 2.07, 0.032),
			Vector2(1.5, 0.0), Vector2(-1.5, 1.0), Stuff.ARROWS, false, Vector3.ZERO, trnAt.basis.z)
