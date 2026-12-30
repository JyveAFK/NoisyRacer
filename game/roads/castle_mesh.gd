class_name CastleMesh
extends LandmarkModels
## Builds a castle of the kind that Nottingham has: a square mansion of the 1670s on a rock, with 9 windows along its
## front and two wings behind, and the medieval gatehouse below it, two round towers with
## a paved place down to the street, and the long wall round the grounds.
## After Historic England's descriptions of both. Without a name, so that any map can use them.
##
## Drop it in: you don't; LandmarkView uses it. Where they stand is up to NoisyMapMaker (landmarks.py). The rock under the
## mansion is the land itself: PlaceSettings.crag() says where the ground's shader shows steep slopes as bare sandstone.

const COL_ASHLAR: Color = Color(0.64, 0.57, 0.45)
const COL_DRESSED: Color = Color(0.72, 0.66, 0.54)
const COL_FOOTING: Color = Color(0.5, 0.42, 0.31) # Nearly the rock's own colour.
const COL_SANDSTONE: Color = Color(0.63, 0.55, 0.43)
const COL_SLATE: Color = Color(0.33, 0.35, 0.38)
const COL_LEAD: Color = Color(0.5, 0.52, 0.54)
const COL_BRONZE: Color = Color(0.2, 0.27, 0.22)

## Half the mansion along its front, and from its middle to its front and to the back of its wings (m).
const VC2_MANSION: Vector2 = Vector2(36.0, 16.5)
## Where a wing begins, from the middle (m).
const FLT_WING: float = 15.0
## Its three storeys: the foot of the main one, that of the attic, the cornice, and the top of the balustrade (m).
const FLT_MAIN: float = 5.2
const FLT_ATTIC: float = 12.6
const FLT_CORNICE: float = 16.6
const FLT_TOP: float = 18.2
## How deep the walls go: it stands right at the edge of the rock (m).
const FLT_DOWN: float = 12.0

## The gatehouse: its towers' middles, and how thick and high they are (m).
const FLT_TOWERS: float = 5.7
const FLT_TOWER_WIDE: float = 4.4
const FLT_TOWER_HIGH: float = 9.6
## The paved place before it: where it begins and ends in front of the towers' middles, its left and right edge at the gate
## and at the street, in how many pieces, and how high its walls are (m).
const VC2_COURT: Vector2 = Vector2(2.0, 22.5)
const VC2_COURT_NEAR: Vector2 = Vector2(-3.7, 9.8)
const VC2_COURT_FAR: Vector2 = Vector2(-6.0, 11.0)
const INT_COURT_ROWS: int = 10
const FLT_COURT_WALL: float = 0.95

## The outer wall: how thick it is, how far it stands out over the land behind it, and in what pieces it follows that (m).
const FLT_WALL_THICK: float = 0.9
const FLT_WALL_OVER: float = 1.0
const FLT_WALL_STEP: float = 3.0

## Set these before landmark(): how high the land is at (x, z), and for an outer wall the way it goes and its round towers
## (x, z, and half as wide as they are), from vc3At.
var cbGround: Callable = Callable()
var vc2Line: PackedVector2Array = PackedVector2Array()
var vc3Towers: PackedVector3Array = PackedVector3Array()


func landmark(strKind: String, vc3At: Vector3, fltTurn: float) -> Array:
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP, fltTurn), Vector3.ZERO)
	vc3Middle = vc3At
	match ARR_KINDS.find(strKind):
		Sort.CASTLE_MANSION:
			_mansion(trnAt)
		Sort.CASTLE_GATEHOUSE:
			_gatehouse(trnAt)
		Sort.CASTLE_WALL:
			if vc2Line.size() < 2:
				return []
			_outer_wall()
		_:
			return super.landmark(strKind, vc3At, fltTurn)
	_colTint = Color.BLACK
	return _arrays()


# ---------------------------------------------------------------- the mansion

## Its long front looks along +z.
func _mansion(trnAt: Transform3D) -> void:
	var fltX: float = VC2_MANSION.x
	var fltZ: float = VC2_MANSION.y
	_storeys(trnAt, Rect2(-fltX, 0.0, fltX * 2.0, fltZ))
	for fltSide: float in [-1.0, 1.0]:
		_storeys(trnAt, Rect2(-fltX if fltSide < 0.0 else FLT_WING, -fltZ, fltX - FLT_WING, fltZ))
	# The middle five bays of the front stand out a little.
	_solid(trnAt, Vector3(-20.0, -0.4, fltZ - 1.0), Vector3(20.0, FLT_CORNICE, fltZ + 0.7), Stuff.RENDER, COL_ASHLAR)
	_solid(trnAt, Vector3(-20.4, FLT_CORNICE, fltZ - 1.0), Vector3(20.4, FLT_CORNICE + 0.6, fltZ + 1.5), Stuff.RENDER, COL_DRESSED)
	_solid(trnAt, Vector3(-20.2, FLT_MAIN - 0.45, fltZ - 1.0), Vector3(20.2, FLT_MAIN, fltZ + 1.05), Stuff.RENDER, COL_DRESSED)
	_balustrade(trnAt.translated_local(Vector3(0.0, 0.0, fltZ + 1.0)), 20.0)
	for intBay: int in 9:
		var fltAt: float = (float(intBay) - 4.0) * 8.0
		_bay(trnAt, fltAt, fltZ + (0.7 if absf(fltAt) < 20.0 else 0.0))
	for intColumn: int in 10: # Half-columns in the middle, flat ones at the sides.
		var fltAt: float = (float(intColumn) - 4.5) * 8.0
		if absf(fltAt) < 21.0:
			var fltHere: float = clampf(fltAt, -19.2, 19.2)
			_turned(trnAt.translated_local(Vector3(fltHere, 0.0, fltZ + 0.75)), PackedVector2Array([Vector2(0.75, FLT_MAIN), Vector2(0.6, FLT_MAIN + 0.5), Vector2(0.52, FLT_ATTIC - 1.0), Vector2(0.85, FLT_ATTIC - 0.1)]), 8, Stuff.RENDER, COL_DRESSED)
		else:
			_solid(trnAt, Vector3(fltAt - 0.6, FLT_MAIN, fltZ), Vector3(fltAt + 0.6, FLT_ATTIC, fltZ + 0.3), Stuff.RENDER, COL_DRESSED)
	# The ends have three windows, and so has the back of each wing.
	for fltSide: float in [-1.0, 1.0]:
		var trnEnd: Transform3D = _facing(trnAt, PI * 0.5 * fltSide)
		for intBay: int in 3:
			_bay(trnEnd, (float(intBay) - 1.0) * 10.4, fltX)
			_bay(_facing(trnAt, PI), fltSide * 25.5 + (float(intBay) - 1.0) * 6.4, fltZ)
	# In the yard between the wings a row of columns before the door.
	for intColumn: int in 8:
		_turned(trnAt.translated_local(Vector3((float(intColumn) - 3.5) * 3.8, 0.0, -4.4)), PackedVector2Array([Vector2(0.5, -FLT_DOWN), Vector2(0.5, 0.3), Vector2(0.4, 0.4), Vector2(0.36, 4.1), Vector2(0.55, 4.3)]), 8, Stuff.RENDER, COL_DRESSED)
	_solid(trnAt, Vector3(-FLT_WING, 4.3, -5.0), Vector3(FLT_WING, 5.2, 0.0), Stuff.RENDER, COL_DRESSED)
	for fltAt: float in [-9.6, 0.0, 9.6]:
		_window(_facing(trnAt, PI), Vector2(fltAt, FLT_MAIN + 1.5), Vector2(2.2, 4.2), 0.0)
		_window(_facing(trnAt, PI), Vector2(fltAt, FLT_ATTIC + 0.8), Vector2(1.9, 2.0), 0.0)
	# What is left of the duke on his horse, over the middle of the front.
	var trnHorse: Transform3D = trnAt.translated_local(Vector3(0.0, FLT_ATTIC - 0.2, fltZ + 1.1))
	_solid(trnHorse, Vector3(-1.5, 0.0, -0.5), Vector3(1.5, 0.35, 0.5), Stuff.RENDER, COL_DRESSED)
	_solid(trnHorse, Vector3(-1.1, 1.2, -0.3), Vector3(1.0, 2.0, 0.3), Stuff.RENDER, COL_BRONZE)
	for fltLeg: float in [-0.95, 0.75]:
		_solid(trnHorse, Vector3(fltLeg, 0.35, -0.25), Vector3(fltLeg + 0.2, 1.25, 0.25), Stuff.RENDER, COL_BRONZE)


## Walls with their bands, the balustrade on them and the low roof behind that. recFoot is seen from above.
func _storeys(trnAt: Transform3D, recFoot: Rect2) -> void:
	var trnHere: Transform3D = trnAt.translated_local(Vector3(recFoot.get_center().x, 0.0, recFoot.get_center().y))
	var vc2Half: Vector2 = recFoot.size * 0.5
	_solid(trnHere, Vector3(-vc2Half.x, 0.0, -vc2Half.y), Vector3(vc2Half.x, FLT_CORNICE, vc2Half.y), Stuff.RENDER, COL_ASHLAR)
	_solid(trnHere, Vector3(-vc2Half.x - 0.3, -FLT_DOWN, -vc2Half.y - 0.3), Vector3(vc2Half.x + 0.3, -0.4, vc2Half.y + 0.3), Stuff.RENDER, COL_FOOTING)
	for vc3Band: Vector3 in [Vector3(-0.4, 0.5, 0.35), Vector3(FLT_MAIN - 0.45, FLT_MAIN, 0.3), Vector3(FLT_ATTIC, FLT_ATTIC + 0.4, 0.4), Vector3(FLT_CORNICE, FLT_CORNICE + 0.6, 0.8)]: # From, to, and how far out.
		_solid(trnHere, Vector3(-vc2Half.x - vc3Band.z, vc3Band.x, -vc2Half.y - vc3Band.z), Vector3(vc2Half.x + vc3Band.z, vc3Band.y, vc2Half.y + vc3Band.z), Stuff.RENDER, COL_DRESSED)
	for intSide: int in 4:
		var bolEnd: bool = (intSide & 1) == 1
		_balustrade(_facing(trnHere, PI * 0.5 * float(intSide)).translated_local(Vector3(0.0, 0.0, vc2Half.x if bolEnd else vc2Half.y)), vc2Half.y if bolEnd else vc2Half.x)
	_colTint = COL_SLATE
	_block(trnHere, Vector3(0.0, FLT_CORNICE + 0.6, 0.0), Vector3(vc2Half.x - 1.4, 2.6, vc2Half.y - 1.4), Vector3(vc2Half.x - 6.0, 0.0, vc2Half.y - 6.0), Stuff.RENDER)
	_solid(trnHere, Vector3(-vc2Half.x + 6.4, FLT_CORNICE + 3.0, -vc2Half.y + 6.4), Vector3(vc2Half.x - 6.4, FLT_CORNICE + 3.5, vc2Half.y - 6.4), Stuff.RENDER, COL_LEAD) # The skylight.


## A pierced parapet along +x and -x of the middle, fltHalf each way: posts, dark gaps between them, and a rail on top.
func _balustrade(trnAt: Transform3D, fltHalf: float) -> void:
	var fltFoot: float = FLT_CORNICE + 0.6
	_solid(trnAt, Vector3(-fltHalf, fltFoot, -0.3), Vector3(fltHalf, FLT_TOP - 0.25, -0.12), Stuff.RENDER, COL_ASHLAR.darkened(0.4))
	_solid(trnAt, Vector3(-fltHalf - 0.1, FLT_TOP - 0.25, -0.5), Vector3(fltHalf + 0.1, FLT_TOP, 0.05), Stuff.RENDER, COL_DRESSED)
	var intPosts: int = maxi(roundi(fltHalf / 2.0), 2)
	for intPost: int in intPosts + 1:
		var fltAt: float = (float(intPost) / float(intPosts) * 2.0 - 1.0) * (fltHalf - 0.35)
		_solid(trnAt, Vector3(fltAt - 0.35, fltFoot, -0.45), Vector3(fltAt + 0.35, FLT_TOP - 0.2, 0.0), Stuff.RENDER, COL_DRESSED)


## The three windows over each other at fltAt along a wall that is fltWall in front (+z).
func _bay(trnAt: Transform3D, fltAt: float, fltWall: float) -> void:
	_window(trnAt, Vector2(fltAt, 1.3), Vector2(1.8, 2.4), fltWall)
	_window(trnAt, Vector2(fltAt, FLT_MAIN + 1.3), Vector2(2.2, 4.1), fltWall)
	_solid(trnAt, Vector3(fltAt - 1.6, FLT_MAIN + 5.75, fltWall), Vector3(fltAt + 1.6, FLT_MAIN + 6.1, fltWall + 0.5), Stuff.RENDER, COL_DRESSED)
	_window(trnAt, Vector2(fltAt, FLT_ATTIC + 1.0), Vector2(1.9, 1.9), fltWall)


## A window with a stone cross in it. vc2At is the middle of its foot.
func _window(trnAt: Transform3D, vc2At: Vector2, vc2Size: Vector2, fltWall: float) -> void:
	var fltHalf: float = vc2Size.x * 0.5
	_solid(trnAt, Vector3(vc2At.x - fltHalf - 0.3, vc2At.y - 0.3, fltWall - 0.3), Vector3(vc2At.x + fltHalf + 0.3, vc2At.y + vc2Size.y + 0.3, fltWall + 0.14), Stuff.RENDER, COL_DRESSED)
	_solid(trnAt, Vector3(vc2At.x - fltHalf, vc2At.y, fltWall - 0.3), Vector3(vc2At.x + fltHalf, vc2At.y + vc2Size.y, fltWall + 0.2), Stuff.RENDER, COL_WINDOW)
	_solid(trnAt, Vector3(vc2At.x - 0.1, vc2At.y, fltWall), Vector3(vc2At.x + 0.1, vc2At.y + vc2Size.y, fltWall + 0.27), Stuff.RENDER, COL_DRESSED)
	if vc2Size.y > 3.0:
		_solid(trnAt, Vector3(vc2At.x - fltHalf, vc2At.y + vc2Size.y * 0.62, fltWall), Vector3(vc2At.x + fltHalf, vc2At.y + vc2Size.y * 0.62 + 0.2, fltWall + 0.27), Stuff.RENDER, COL_DRESSED)


# ---------------------------------------------------------------- the gatehouse

## Two round towers with a pointed gate between them, rooms behind, and the paved place before it (+z).
func _gatehouse(trnAt: Transform3D) -> void:
	for fltSide: float in [-1.0, 1.0]:
		var trnTower: Transform3D = trnAt.translated_local(Vector3(FLT_TOWERS * fltSide, 0.0, 0.0))
		_turned(trnTower, PackedVector2Array([Vector2(FLT_TOWER_WIDE + 0.7, -FLT_DOWN), Vector2(FLT_TOWER_WIDE + 0.15, 0.6), Vector2(FLT_TOWER_WIDE, 0.8), Vector2(FLT_TOWER_WIDE - 0.05, FLT_TOWER_HIGH - 1.2), Vector2(FLT_TOWER_WIDE + 0.2, FLT_TOWER_HIGH - 1.1),
				Vector2(FLT_TOWER_WIDE + 0.2, FLT_TOWER_HIGH - 0.8), Vector2(FLT_TOWER_WIDE, FLT_TOWER_HIGH - 0.7), Vector2(FLT_TOWER_WIDE, FLT_TOWER_HIGH + 0.4), Vector2(FLT_TOWER_WIDE - 0.5, FLT_TOWER_HIGH + 0.4), Vector2(FLT_TOWER_WIDE - 0.5, FLT_TOWER_HIGH - 0.3), Vector2(0.1, FLT_TOWER_HIGH + 0.2)]), 16, Stuff.RENDER, COL_SANDSTONE)
		for fltTurn: float in [-0.35, 0.65]:
			_window(_facing(trnTower, fltTurn * fltSide), Vector2(0.0, 5.2), Vector2(1.3, 1.9), FLT_TOWER_WIDE - 0.12)
		_window(_facing(trnTower, 0.1 * fltSide), Vector2(0.0, 1.9), Vector2(0.5, 1.5), FLT_TOWER_WIDE - 0.1)
		# The old wall goes on from it a little way.
		_solid(trnAt, Vector3(minf(9.0 * fltSide, 19.0 * fltSide), -FLT_DOWN, -3.4), Vector3(maxf(9.0 * fltSide, 19.0 * fltSide), 4.4, -1.8), Stuff.RENDER, COL_FOOTING.lightened(0.1))
	# The front between the towers, with the arms over the gate.
	_solid(trnAt, Vector3(-3.0, -FLT_DOWN, -4.0), Vector3(3.0, FLT_TOWER_HIGH - 0.6, 2.4), Stuff.RENDER, COL_SANDSTONE.lightened(0.05))
	_solid(trnAt, Vector3(-3.0, FLT_TOWER_HIGH - 0.6, 1.9), Vector3(3.0, FLT_TOWER_HIGH + 0.4, 2.5), Stuff.RENDER, COL_SANDSTONE)
	_pointed(trnAt, 2.1, 5.2, 2.4, 2.52, COL_DRESSED)
	_pointed(trnAt, 1.7, 4.8, 2.4, 2.58, COL_DARK)
	_solid(trnAt, Vector3(-0.75, 6.1, 2.3), Vector3(0.75, 7.9, 2.55), Stuff.RENDER, COL_DRESSED)
	_solid(trnAt, Vector3(-0.5, 6.4, 2.3), Vector3(0.5, 7.6, 2.62), Stuff.RENDER, Color(0.1, 0.32, 0.16))
	# The rooms behind, under a roof of stone slates, with their chimneys.
	_solid(trnAt, Vector3(-9.2, -FLT_DOWN, -8.0), Vector3(9.2, 7.6, 0.0), Stuff.RENDER, COL_SANDSTONE)
	_colTint = COL_SANDSTONE.darkened(0.35)
	_block(trnAt, Vector3(0.0, 7.6, -4.4), Vector3(9.5, 3.6, 4.0), Vector3(6.4, 0.0, 0.1), Stuff.RENDER)
	for fltAt: float in [-6.6, 0.8, 6.6]:
		_turned(trnAt.translated_local(Vector3(fltAt, 0.0, -5.2)), PackedVector2Array([Vector2(0.65, 7.0), Vector2(0.6, 12.4), Vector2(0.8, 12.5), Vector2(0.8, 12.9), Vector2(0.1, 13.0)]), 8, Stuff.RENDER, COL_ASHLAR)
	var trnBack: Transform3D = _facing(trnAt, PI)
	_pointed(trnBack, 1.7, 4.6, 8.0, 8.12, COL_DARK)
	for fltAt: float in [-6.4, 5.0]:
		_window(trnBack, Vector2(fltAt, 1.6), Vector2(1.5, 1.8), 8.0)
		_window(trnBack, Vector2(fltAt, 4.8), Vector2(1.5, 1.8), 8.0)
	_forecourt(trnAt)


## The paved place before the gate: level at first, then down to the street with the ground, wider there, with a low
## wall on both sides. Off its sides the land may be lower: the walls go down to it.
func _forecourt(trnAt: Transform3D) -> void:
	var arrRows: Array[Vector3] = [] # Its left and right edge, and how high it is.
	var fltUp: float = INF
	for intRow: int in INT_COURT_ROWS + 1:
		var fltShare: float = float(intRow) / float(INT_COURT_ROWS)
		var fltOut: float = lerpf(VC2_COURT.x, VC2_COURT.y, fltShare)
		var fltHere: float = -INF
		for fltAcross: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			fltHere = maxf(fltHere, _ground(trnAt, Vector2(fltAcross * VC2_COURT_NEAR.y, fltOut)))
			fltHere = maxf(fltHere, _ground(trnAt, Vector2(fltAcross * VC2_COURT_NEAR.y, fltOut - 2.0))) # (The land is drawn in coarser pieces.)
		fltUp = minf(fltUp, maxf(fltHere, -FLT_DOWN) + 0.12)
		arrRows.append(Vector3(lerpf(VC2_COURT_NEAR.x, VC2_COURT_FAR.x, fltShare), lerpf(VC2_COURT_NEAR.y, VC2_COURT_FAR.y, fltShare), fltUp))
	for intRow: int in INT_COURT_ROWS:
		var fltA: float = lerpf(VC2_COURT.x, VC2_COURT.y, float(intRow) / float(INT_COURT_ROWS))
		var fltB: float = lerpf(VC2_COURT.x, VC2_COURT.y, float(intRow + 1) / float(INT_COURT_ROWS))
		var vc3A: Vector3 = arrRows[intRow]
		var vc3B: Vector3 = arrRows[intRow + 1]
		_colTint = Color.BLACK
		_quad(trnAt * Vector3(vc3A.x, vc3A.z, fltA), trnAt * Vector3(vc3A.y, vc3A.z, fltA), trnAt * Vector3(vc3B.y, vc3B.z, fltB), trnAt * Vector3(vc3B.x, vc3B.z, fltB), Vector2(vc3A.x, fltA), Vector2(vc3A.y, fltB), Stuff.PAVING, false, Vector3.ZERO, Vector3.UP)
		for bolRight: bool in [false, true]:
			var vc3From: Vector3 = trnAt * Vector3(vc3A.y if bolRight else vc3A.x, vc3A.z, fltA)
			var vc3To: Vector3 = trnAt * Vector3(vc3B.y if bolRight else vc3B.x, vc3B.z, fltB)
			_wall_piece(vc3From + Vector3.UP * FLT_COURT_WALL, vc3To + Vector3.UP * FLT_COURT_WALL, vc3From.y - FLT_DOWN * 0.6, vc3To.y - FLT_DOWN * 0.6, 0.45, float(intRow) * (fltB - fltA))


# ---------------------------------------------------------------- the outer wall

## The long wall round the grounds, along vc2Line, with a round tower at each of vc3Towers. The land is higher on one
## side: it holds that up, and is a little higher still.
func _outer_wall() -> void:
	var vc2Points: PackedVector2Array = PackedVector2Array()
	for intPoint: int in vc2Line.size() - 1:
		var intMany: int = maxi(ceili(vc2Line[intPoint].distance_to(vc2Line[intPoint + 1]) / FLT_WALL_STEP), 1)
		for intStep: int in intMany:
			vc2Points.append(vc2Line[intPoint].lerp(vc2Line[intPoint + 1], float(intStep) / float(intMany)))
	vc2Points.append(vc2Line[-1])
	var trnFlat: Transform3D = Transform3D.IDENTITY
	var fltBeside: PackedFloat32Array = PackedFloat32Array()
	var fltFoot: PackedFloat32Array = PackedFloat32Array()
	for intPoint: int in vc2Points.size():
		var vc2Side: Vector2 = (vc2Points[mini(intPoint + 1, vc2Points.size() - 1)] - vc2Points[maxi(intPoint - 1, 0)]).normalized().orthogonal()
		var fltHighest: float = -INF
		var fltLowest: float = INF
		for fltOff: float in [-6.0, -4.0, -2.0, 0.0, 2.0, 4.0, 6.0]:
			var fltHere: float = _ground(trnFlat, vc2Points[intPoint] + vc2Side * fltOff)
			fltHighest = maxf(fltHighest, fltHere)
			fltLowest = minf(fltLowest, fltHere)
		fltBeside.append(fltHighest)
		fltFoot.append(fltLowest - 1.0)
	var fltTop: PackedFloat32Array = PackedFloat32Array()
	for intPoint: int in vc2Points.size(): # Even, not up and down with every bump.
		var fltSum: float = 0.0
		for intNear: int in range(-3, 4):
			fltSum += fltBeside[clampi(intPoint + intNear, 0, fltBeside.size() - 1)]
		fltTop.append(maxf(fltSum / 7.0, fltFoot[intPoint] + 2.0) + FLT_WALL_OVER)
	var fltAlong: float = 0.0
	for intPoint: int in vc2Points.size() - 1:
		var vc2A: Vector2 = vc2Points[intPoint]
		var vc2B: Vector2 = vc2Points[intPoint + 1]
		_wall_piece(Vector3(vc2A.x, fltTop[intPoint], vc2A.y), Vector3(vc2B.x, fltTop[intPoint + 1], vc2B.y), fltFoot[intPoint], fltFoot[intPoint + 1], FLT_WALL_THICK, fltAlong)
		fltAlong += vc2A.distance_to(vc2B)
	for vc3Tower: Vector3 in vc3Towers:
		var vc2At: Vector2 = Vector2(vc3Tower.x, vc3Tower.y)
		var fltLow: float = INF
		var fltHigh: float = -INF
		for intPoint: int in vc2Points.size():
			if vc2Points[intPoint].distance_to(vc2At) < vc3Tower.z + FLT_WALL_STEP:
				fltLow = minf(fltLow, fltFoot[intPoint])
				fltHigh = maxf(fltHigh, fltTop[intPoint])
		if fltLow > fltHigh: # Away from the wall.
			continue
		var fltWide: float = vc3Tower.z
		_turned(Transform3D(Basis.IDENTITY, Vector3(vc2At.x, 0.0, vc2At.y)), PackedVector2Array([Vector2(fltWide + 0.6, fltLow), Vector2(fltWide + 0.1, fltLow + 2.5), Vector2(fltWide, fltHigh - 0.4)]), 16, Stuff.STONE, Color.BLACK)
		_turned(Transform3D(Basis.IDENTITY, Vector3(vc2At.x, 0.0, vc2At.y)), PackedVector2Array([Vector2(fltWide + 0.2, fltHigh - 0.4), Vector2(fltWide + 0.2, fltHigh + 0.5), Vector2(fltWide - 0.5, fltHigh + 0.5), Vector2(fltWide - 0.5, fltHigh - 0.6), Vector2(0.1, fltHigh - 0.6)]), 16, Stuff.RENDER, COL_FOOTING)


## A straight piece of a rough stone wall between two places on its top, down to these heights, with flat stones on it.
func _wall_piece(vc3A: Vector3, vc3B: Vector3, fltFootA: float, fltFootB: float, fltThick: float, fltAlong: float) -> void:
	var vc3Side: Vector3 = (vc3B - vc3A).cross(Vector3.UP).normalized() * fltThick * 0.5
	var fltLong: float = Vector2(vc3B.x - vc3A.x, vc3B.z - vc3A.z).length()
	_colTint = Color.BLACK
	for fltSide: float in [-1.0, 1.0]:
		var vc3Out: Vector3 = vc3Side * fltSide
		_quad(Vector3(vc3A.x, fltFootA, vc3A.z) + vc3Out, Vector3(vc3B.x, fltFootB, vc3B.z) + vc3Out, vc3B + vc3Out, vc3A + vc3Out, Vector2(fltAlong, fltFootA), Vector2(fltAlong + fltLong, vc3A.y), Stuff.STONE, false, Vector3.ZERO, vc3Out)
	_colTint = COL_FOOTING
	var vc3Lip: Vector3 = vc3Side + vc3Side.normalized() * 0.08
	var vc3Up: Vector3 = Vector3.UP * 0.22
	for fltSide: float in [-1.0, 1.0]:
		_quad(vc3A + vc3Lip * fltSide, vc3B + vc3Lip * fltSide, vc3B + vc3Lip * fltSide + vc3Up, vc3A + vc3Lip * fltSide + vc3Up, Vector2(fltAlong, 0.0), Vector2(fltAlong + fltLong, 0.22), Stuff.RENDER, false, Vector3.ZERO, vc3Lip * fltSide)
	_quad(vc3A - vc3Lip + vc3Up, vc3B - vc3Lip + vc3Up, vc3B + vc3Lip + vc3Up, vc3A + vc3Lip + vc3Up, Vector2(fltAlong, 0.0), Vector2(fltAlong + fltLong, fltThick), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)


## How high the land is at this place of the model, from its foot. As high as the foot where nobody has said.
func _ground(trnAt: Transform3D, vc2At: Vector2) -> float:
	if not cbGround.is_valid():
		return 0.0
	var vc3There: Vector3 = trnAt * Vector3(vc2At.x, 0.0, vc2At.y) + vc3Middle
	return float(cbGround.call(vc3There.x, vc3There.z)) - vc3Middle.y


## The walls of a landmark that a bike can't go through, seen from above: from, to, from, to... dicOne is from PlaceMap.arrLandmarks.
static func walls(dicOne: Dictionary) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	if dicOne.has("model"): # The map's own has only what it says itself.
		return vc2Out
	match ARR_KINDS.find(str(dicOne.kind)):
		Sort.CASTLE_GATEHOUSE:
			for vc2Edge: Vector2 in [Vector2(VC2_COURT_NEAR.x, VC2_COURT_FAR.x), Vector2(VC2_COURT_NEAR.y, VC2_COURT_FAR.y)]:
				for vc2End: Vector2 in [Vector2(vc2Edge.x, VC2_COURT.x), Vector2(vc2Edge.y, VC2_COURT.y)]:
					vc2Out.append((dicOne.at as Vector2) + vc2End.rotated(-float(dicOne.turn)))
		Sort.CASTLE_WALL:
			var vc2Way: PackedVector2Array = dicOne.get("line", PackedVector2Array())
			for intPoint: int in vc2Way.size() - 1:
				vc2Out.append_array([vc2Way[intPoint], vc2Way[intPoint + 1]])
	return vc2Out


## A doorway or arch with a pointed head: half as wide as fltHalf, fltHigh to its point, from fltWall out to fltOut (+z).
func _pointed(trnAt: Transform3D, fltHalf: float, fltHigh: float, fltWall: float, fltOut: float, colTint: Color) -> void:
	var fltSpring: float = fltHigh - fltHalf * 1.3
	_solid(trnAt, Vector3(-fltHalf, 0.0, fltWall - 0.2), Vector3(fltHalf, fltSpring, fltOut), Stuff.RENDER, colTint)
	_colTint = colTint
	var fltMiddle: float = (fltWall - 0.2 + fltOut) * 0.5
	var fltDeep: float = (fltOut - fltWall + 0.2) * 0.5
	var vc2Last: Vector2 = Vector2(fltHalf, fltSpring)
	for vc2Next: Vector2 in [Vector2(fltHalf * 0.86, fltSpring + fltHalf * 0.6), Vector2(fltHalf * 0.5, fltSpring + fltHalf * 1.02), Vector2(0.02, fltHigh)]:
		_block(trnAt, Vector3(0.0, vc2Last.y, fltMiddle), Vector3(vc2Last.x, vc2Next.y - vc2Last.y, fltDeep), Vector3(vc2Next.x, 0.0, fltDeep), Stuff.RENDER)
		vc2Last = vc2Next
