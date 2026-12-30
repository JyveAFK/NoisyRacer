class_name CastleMesh
extends LandmarkModels
## Builds a castle of the kind that Nottingham has: a square mansion of the 1670s on a rock, with 9 windows along its
## front and two wings behind, and the medieval gatehouse below it, two round towers with a bridge to the street.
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

## The gatehouse: its towers' middles, how thick and high they are, and how long the bridge is (m).
const FLT_TOWERS: float = 5.7
const FLT_TOWER_WIDE: float = 4.4
const FLT_TOWER_HIGH: float = 9.6
const FLT_BRIDGE: float = 10.0


func landmark(strKind: String, vc3At: Vector3, fltTurn: float) -> Array:
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP, fltTurn), Vector3.ZERO)
	vc3Middle = vc3At
	match ARR_KINDS.find(strKind):
		Sort.CASTLE_MANSION:
			_mansion(trnAt)
		Sort.CASTLE_GATEHOUSE:
			_gatehouse(trnAt)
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

## Two round towers with a pointed gate between them, rooms behind, and the bridge out to the street (+z).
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
	# The bridge: the way over it, its walls, and the arch that carries it.
	var fltEnd: float = 2.4 + FLT_BRIDGE
	_solid(trnAt, Vector3(-2.6, -FLT_DOWN, 2.0), Vector3(2.6, 0.12, fltEnd), Stuff.RENDER, COL_FOOTING)
	_solid(trnAt, Vector3(-2.1, 0.1, 2.0), Vector3(2.1, 0.16, fltEnd), Stuff.PAVING, Color.BLACK)
	for fltSide: float in [-1.0, 1.0]:
		var fltA: float = minf(2.1 * fltSide, 2.65 * fltSide)
		_solid(trnAt, Vector3(fltA, -FLT_DOWN, 3.4), Vector3(fltA + 0.55, 1.15, fltEnd), Stuff.RENDER, COL_SANDSTONE)
		_solid(trnAt, Vector3(fltA - 0.08, 1.15, 3.4), Vector3(fltA + 0.63, 1.32, fltEnd), Stuff.RENDER, COL_DRESSED)
		_solid(trnAt, Vector3(fltA - 0.2, -FLT_DOWN, fltEnd - 0.5), Vector3(fltA + 0.75, 1.9, fltEnd + 0.45), Stuff.RENDER, COL_DRESSED) # The posts at its end.
		_pointed(_facing(trnAt, PI * 0.5 * fltSide).translated_local(Vector3(-7.4 * fltSide, -4.2, 0.0)), 2.6, 3.6, 2.6, 2.72, COL_DARK)
	for intStep: int in 14: # Steps down to the street, as far as the ground lets them show.
		var fltStep: float = -0.28 * float(intStep + 1)
		_solid(trnAt, Vector3(-2.1, -FLT_DOWN, fltEnd + 0.36 * float(intStep)), Vector3(2.1, fltStep, fltEnd + 0.36 * float(intStep + 1)), Stuff.RENDER, COL_DRESSED if (intStep & 1) == 0 else COL_ASHLAR)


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
