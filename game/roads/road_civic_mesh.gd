class_name RoadCivicMesh
extends RoadKindMesh
## Builds the bigger buildings of a town: colleges, town halls, theatres, cinemas, leisure centres, ice rinks, museums, markets,
## courts, crematoria, fast food places with their car parks, and two old houses that stand right against the path. Modelled on those of Grimsby and
## Cleethorpes, but made to fit any size, so that every map can use them. Colours and sizes are in RoadKindMesh.dress().
##
## Drop it in: you don't; RoadSideView, TownView and RealTownView use it for all houses. For another kind see RoadKindMesh.

const COL_STONEWORK: Color = Color(0.84, 0.79, 0.68)
const COL_CURTAIN: Color = Color(0.5, 0.53, 0.54) # Glass with lace behind it.
const COL_LEAD: Color = Color(0.25, 0.29, 0.31)
const COL_LINES: Color = Color(0.88, 0.88, 0.86)
## Bands of fast food places. Invented, and like no real chain's.
const ARR_FOOD: Array[Color] = [Color(0.04, 0.42, 0.45), Color(0.83, 0.33, 0.12), Color(0.1, 0.2, 0.42)]
## A parking bay, and the lane between two rows (m).
const VC2_BAY: Vector2 = Vector2(2.6, 5.0)
const FLT_LANE: float = 6.0
## Flat parts of an arched roof.
const INT_ARCH: int = 10


func _shell(objHouse: RoadPlaces.House) -> void:
	if objHouse.intKind < RealHouses.Kind.COLLEGE:
		super._shell(objHouse)
		return
	var trnAt: Transform3D = _in_mesh(objHouse.trnAt)
	if objHouse.intKind == RealHouses.Kind.CARPARK:
		_block(trnAt, Vector3(0.0, -0.95, 0.0), Vector3(objHouse.vc3Size.x, 2.0, objHouse.vc3Size.z), Stuff.PATH, Color.BLACK)
		_block(trnAt, Vector3(0.0, -0.95, (objHouse.vc3Size.z + objHouse.fltPaved) * 0.5), Vector3(8.0, 1.99, objHouse.fltPaved), Stuff.PATH, Color.BLACK) # The way in.
		return
	_walls_and_roof(objHouse)
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var fltHigh: float = objHouse.vc3Size.y
	var fltTop: float = fltHigh + objHouse.fltRoof
	if objHouse.intKind in [RealHouses.Kind.TOWNHALL, RealHouses.Kind.TOWNHALL_CLASSIC, RealHouses.Kind.MARKET]:
		_ledge(objHouse, trnAt, fltHigh - 0.2, 0.5, COL_STONEWORK)
	if objHouse.intKind == RealHouses.Kind.ICERINK: # Deep and dark, over white walls.
		_ledge(objHouse, trnAt, fltHigh - 0.6, 1.9, COL_BLACK)
	if not objHouse.bolMain:
		return
	match objHouse.intKind:
		RealHouses.Kind.COTTAGE:
			_cottage_front(objHouse, trnAt)
		RealHouses.Kind.GABLEHOUSE:
			_gable_front(objHouse, trnAt)
		RealHouses.Kind.COLLEGE:
			# A tall glass hall in the middle of the front.
			var fltHall: float = clampf(objHouse.vc3Size.x * 0.18, 5.0, 12.0)
			_block(trnAt, Vector3(0.0, (fltHigh + 1.4) * 0.5, vc3Half.z), Vector3(fltHall, fltHigh + 1.4, 3.0), Stuff.RENDER, COL_GLASS)
			_block(trnAt, Vector3(0.0, fltHigh + 1.5, vc3Half.z + 0.4), Vector3(fltHall + 1.6, 0.35, 4.6), Stuff.RENDER, COL_BOARD)
		RealHouses.Kind.TOWNHALL:
			_cupola(trnAt.translated_local(Vector3(0.0, fltTop - 0.4, 0.0)))
			for fltEnd: float in [-1.0, 1.0]:
				_block(trnAt, Vector3((vc3Half.x - 0.5) * fltEnd, fltTop + 0.3, 0.0), Vector3(0.9, 3.4, 2.2), Stuff.BRICK, COL_BRICK)
			_porch(trnAt, vc3Half.z, fltHigh)
		RealHouses.Kind.TOWNHALL_CLASSIC:
			_pavilions(objHouse, trnAt)
		RealHouses.Kind.THEATRE:
			# The front is nearly all glass, with a roof over the doors.
			_block(trnAt, Vector3(0.0, (fltHigh - 0.6) * 0.5, vc3Half.z), Vector3(objHouse.vc3Size.x * 0.76, fltHigh - 0.6, 0.3), Stuff.RENDER, COL_GLASS)
			_block(trnAt, Vector3(0.0, 3.4, vc3Half.z + 1.8), Vector3(minf(objHouse.vc3Size.x * 0.34, 12.0), 0.35, 3.6), Stuff.RENDER, COL_BOARD)
		RealHouses.Kind.CINEMA:
			_block(trnAt, Vector3(0.0, 2.2, vc3Half.z + 0.8), Vector3(minf(objHouse.vc3Size.x * 0.5, 18.0), 4.4, 1.8), Stuff.RENDER, COL_GLASS)
			_block(trnAt, Vector3(0.0, 4.7, vc3Half.z + 1.6), Vector3(minf(objHouse.vc3Size.x * 0.56, 20.0), 0.7, 3.6), Stuff.RENDER, Color(0.6, 0.08, 0.12))
			_block(trnAt, Vector3(minf(vc3Half.x * 0.7, 13.0), fltHigh * 0.5 + 1.5, vc3Half.z + 0.5), Vector3(2.2, fltHigh + 3.0, 1.2), Stuff.RENDER, Color(0.6, 0.08, 0.12))
		RealHouses.Kind.LEISURE:
			var fltPane: float = minf(fltHigh * 0.62, 6.0)
			_block(trnAt, Vector3(-vc3Half.x * 0.3, fltPane * 0.5, vc3Half.z), Vector3(objHouse.vc3Size.x * 0.6, fltPane, 0.2), Stuff.RENDER, COL_GLASS)
		RealHouses.Kind.MUSEUM:
			_gables(objHouse, trnAt)
		RealHouses.Kind.MARKET:
			# The long lantern that lets light in.
			_block(trnAt, Vector3(0.0, fltTop + 0.6, 0.0), Vector3(objHouse.vc3Size.x * 0.7, 1.7, minf(objHouse.vc3Size.z * 0.3, 9.0)), Stuff.RENDER, COL_GLASS)
			_block(trnAt, Vector3(0.0, fltTop + 1.6, 0.0), Vector3(objHouse.vc3Size.x * 0.72, 0.3, minf(objHouse.vc3Size.z * 0.34, 10.0)), Stuff.RENDER, COL_LEAD)
		RealHouses.Kind.COURT:
			_block(trnAt, Vector3(0.0, (fltHigh + 1.6) * 0.5, vc3Half.z + 0.4), Vector3(9.0, fltHigh + 1.6, 1.4), Stuff.RENDER, COL_STONEWORK)
			_block(trnAt, Vector3(0.0, fltHigh * 0.42, vc3Half.z + 0.6), Vector3(5.6, fltHigh * 0.84, 1.4), Stuff.RENDER, COL_GLASS)
		RealHouses.Kind.CREMATORIUM:
			_block(trnAt, Vector3(vc3Half.x * 0.5, fltTop + 2.0, -vc3Half.z * 0.5), Vector3(1.8, fltHigh + 5.0, 1.8), Stuff.BRICK, COL_BRICK)
			_block(trnAt, Vector3(0.0, 3.3, vc3Half.z + 2.6), Vector3(7.0, 0.4, 5.2), Stuff.RENDER, COL_BOARD)
			for fltEnd: float in [-3.2, 3.2]:
				_block(trnAt, Vector3(fltEnd, 1.6, vc3Half.z + 4.8), Vector3(0.45, 3.2, 0.45), Stuff.BRICK, COL_BRICK)
		RealHouses.Kind.FASTFOOD:
			_food(objHouse, trnAt)


## The plain body: like a house under a ridge, else flat.
func _walls_and_roof(objHouse: RoadPlaces.House) -> void:
	if objHouse.intKind == RealHouses.Kind.BRICK_CHURCH:
		super._shell(objHouse)
	elif objHouse.intKind == RealHouses.Kind.THEATRE and objHouse.fltRoof > 0.0:
		_arched_hall(objHouse, _in_mesh(objHouse.trnAt))
	elif objHouse.fltRoof > 0.0:
		_plain(objHouse)
	else:
		_flat_roofed(objHouse, _in_mesh(objHouse.trnAt))


## A hall under one wide arch of a roof, which spans the shorter way.
func _arched_hall(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	_flat_roofed(objHouse, trnAt)
	var bolAlong: bool = objHouse.vc3Size.x > objHouse.vc3Size.z
	var trnArch: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, PI * 0.5 if bolAlong else 0.0), Vector3.ZERO)
	var fltHalf: float = minf(objHouse.vc3Size.x, objHouse.vc3Size.z) * 0.5 + 0.5
	var fltLong: float = maxf(objHouse.vc3Size.x, objHouse.vc3Size.z) * 0.5 + 0.8
	var vc3Mid: Vector3 = trnArch * Vector3(0.0, objHouse.vc3Size.y, 0.0)
	for intPart: int in INT_ARCH:
		var fltA: float = float(intPart) / float(INT_ARCH) * 2.0 - 1.0
		var fltB: float = float(intPart + 1) / float(INT_ARCH) * 2.0 - 1.0
		var vc3A: Vector3 = Vector3(fltA * fltHalf, objHouse.vc3Size.y + objHouse.fltRoof * (1.0 - fltA * fltA) + 0.4, 0.0)
		var vc3B: Vector3 = Vector3(fltB * fltHalf, objHouse.vc3Size.y + objHouse.fltRoof * (1.0 - fltB * fltB) + 0.4, 0.0)
		var vc3Long: Vector3 = Vector3(0.0, 0.0, fltLong)
		_colTint = objHouse.colRoof
		_quad(trnArch * (vc3A + vc3Long), trnArch * (vc3B + vc3Long), trnArch * (vc3B - vc3Long), trnArch * (vc3A - vc3Long), Vector2.ZERO, Vector2(vc3A.distance_to(vc3B), fltLong * 2.0), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
		for fltEnd: float in [-1.0, 1.0]:
			_colTint = COL_GLASS if (fltEnd > 0.0 and not bolAlong) else objHouse.colWall
			var vc3End: Vector3 = Vector3(0.0, 0.0, (fltLong - 0.75) * fltEnd)
			_quad(vc3Mid + trnArch.basis * vc3End, vc3Mid + trnArch.basis * vc3End, trnArch * (vc3B + vc3End), trnArch * (vc3A + vc3End), Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnArch.basis.z * fltEnd)


# ---------------------------------------------------------------- old houses right against the path

## A low cottage: one window up and one down, the door at its right end, a black foot and a brick chimney at its left one,
## so that several side by side make a row.
func _cottage_front(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var fltHigh: float = objHouse.vc3Size.y
	var fltDown: float = -vc3Half.x * 0.22
	_sash(trnAt, Vector2(fltDown, 0.85), Vector2(1.15, 1.35), vc3Half.z, COL_FRAME, 0.05)
	_sash(trnAt, Vector2(fltDown + vc3Half.x * 0.12, fltHigh - 1.45), Vector2(1.0, 1.1), vc3Half.z, COL_FRAME, 0.05)
	_old_door(trnAt, vc3Half.x - 0.8, vc3Half.z, COL_FRAME)
	_block(trnAt, Vector3(0.0, -0.35, vc3Half.z + 0.01), Vector3(objHouse.vc3Size.x - 0.02, 1.3, 0.08), Stuff.RENDER, COL_BLACK)
	_block(trnAt, Vector3(-vc3Half.x + 0.08, fltHigh * 0.5, vc3Half.z + 0.05), Vector3(0.1, fltHigh, 0.1), Stuff.RENDER, COL_BLACK) # The rainwater pipe.
	_chimney(trnAt, Vector3(-vc3Half.x + 0.5, fltHigh + objHouse.fltRoof, 0.0))


## A tall house with its gable to the street: a black shop front with small panes, the house's own door beside it, and
## windows in black frames up to the attic.
func _gable_front(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var trnFront: Transform3D = _to_street(trnAt)
	var fltWide: float = objHouse.vc3Size.z
	var fltOut: float = objHouse.vc3Size.x * 0.5
	var fltHigh: float = objHouse.vc3Size.y
	for fltAt: float in [-0.27, 0.14]:
		_sash(trnFront, Vector2(fltWide * fltAt, fltHigh * 0.52), Vector2(1.1, 1.5), fltOut, COL_BLACK, 0.16)
	_sash(trnFront, Vector2(-fltWide * 0.05, fltHigh - 0.75), Vector2(1.05, minf(1.4, objHouse.fltRoof * 0.6)), fltOut, COL_BLACK, 0.16)
	_old_door(trnFront, -fltWide * 0.39, fltOut, COL_BLACK)
	# The shop front: its board, a post at either end, a white panel, and the window.
	var fltBoard: float = fltHigh * 0.45
	var fltLeft: float = -fltWide * 0.27
	var fltRight: float = fltWide * 0.46
	_block(trnFront, Vector3((fltLeft + fltRight) * 0.5, fltBoard, fltOut + 0.12), Vector3(fltRight - fltLeft + 0.3, 0.42, 0.36), Stuff.RENDER, COL_BLACK)
	_block(trnFront, Vector3((fltLeft + fltRight) * 0.5, fltBoard + 0.25, fltOut + 0.2), Vector3(fltRight - fltLeft + 0.5, 0.1, 0.6), Stuff.RENDER, COL_BLACK)
	for fltPost: float in [fltLeft, fltRight]:
		_block(trnFront, Vector3(fltPost, fltBoard * 0.5 - 0.5, fltOut + 0.06), Vector3(0.28, fltBoard + 1.0, 0.24), Stuff.RENDER, COL_BLACK)
	var fltFrom: float = lerpf(fltLeft, fltRight, 0.38)
	var fltMiddle: float = (fltFrom + fltRight) * 0.5
	_block(trnFront, Vector3(fltMiddle, fltBoard * 0.5 - 0.5, fltOut + 0.04), Vector3(fltRight - fltFrom, fltBoard + 1.0, 0.16), Stuff.RENDER, COL_BLACK)
	_block(trnFront, Vector3(fltMiddle, fltBoard * 0.55, fltOut + 0.06), Vector3(fltRight - fltFrom - 0.4, fltBoard * 0.66, 0.16), Stuff.RENDER, COL_CURTAIN)


## A window that slides up, in a frame this wide of its own colour. vc2At is the middle of its sill.
func _sash(trnAt: Transform3D, vc2At: Vector2, vc2Size: Vector2, fltOut: float, colFrame: Color, fltFrame: float) -> void:
	var vc3Pane: Vector3 = Vector3(vc2At.x, vc2At.y + vc2Size.y * 0.5, fltOut)
	_block(trnAt, vc3Pane, Vector3(vc2Size.x + fltFrame * 2.0, vc2Size.y + fltFrame * 2.0, 0.08), Stuff.RENDER, colFrame)
	_block(trnAt, vc3Pane, Vector3(vc2Size.x, vc2Size.y, 0.12), Stuff.RENDER, COL_CURTAIN)
	_block(trnAt, Vector3(vc2At.x, vc2At.y - fltFrame - 0.05, fltOut + 0.05), Vector3(vc2Size.x + fltFrame * 2.0 + 0.16, 0.1, 0.24), Stuff.RENDER, COL_BLACK)


## A black front door with a step. (Fronts go on down below the floor, as the path may be lower.) Its frame stands out
## further than the black band along a cottage's wall (5 cm), as two faces at the same depth flicker.
func _old_door(trnAt: Transform3D, fltAt: float, fltOut: float, colFrame: Color) -> void:
	_block(trnAt, Vector3(fltAt, 1.08, fltOut), Vector3(1.14, 2.28, 0.18), Stuff.RENDER, colFrame)
	_block(trnAt, Vector3(fltAt, 1.02, fltOut + 0.01), Vector3(0.88, 2.08, 0.24), Stuff.RENDER, COL_BLACK)
	_block(trnAt, Vector3(fltAt, -0.47, fltOut + 0.1), Vector3(1.2, 0.94, 0.36), Stuff.KERB, Color.BLACK)


## A brick chimney with two pots, on a ridge.
func _chimney(trnAt: Transform3D, vc3Foot: Vector3) -> void:
	_block(trnAt, vc3Foot + Vector3(0.0, 0.35, 0.0), Vector3(0.75, 1.9, 1.0), Stuff.BRICK, COL_BRICK)
	_block(trnAt, vc3Foot + Vector3(0.0, 1.25, 0.0), Vector3(0.9, 0.16, 1.15), Stuff.BRICK, COL_BRICK)
	for fltPot: float in [-0.25, 0.25]:
		_block(trnAt, vc3Foot + Vector3(0.0, 1.55, fltPot), Vector3(0.28, 0.5, 0.28), Stuff.RENDER, Color(0.62, 0.3, 0.2))


## The frame of a house whose ridge goes from front to back (dress() has turned that), looking out of its front again.
static func _to_street(trnAt: Transform3D) -> Transform3D:
	return trnAt * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO)


## The thin bars between a window's panes.
func _bars(trnAt: Transform3D, vc2At: Vector2, vc2Size: Vector2, fltOut: float, vc2iPanes: Vector2i, colBar: Color) -> void:
	for intBar: int in range(1, vc2iPanes.x):
		_block(trnAt, Vector3(vc2At.x + (float(intBar) / float(vc2iPanes.x) - 0.5) * vc2Size.x, vc2At.y + vc2Size.y * 0.5, fltOut), Vector3(0.05, vc2Size.y, 0.05), Stuff.RENDER, colBar)
	for intBar: int in range(1, vc2iPanes.y):
		_block(trnAt, Vector3(vc2At.x, vc2At.y + vc2Size.y * float(intBar) / float(vc2iPanes.y), fltOut), Vector3(vc2Size.x, 0.05 if intBar * 2 != vc2iPanes.y else 0.08, 0.05), Stuff.RENDER, colBar)


## The bars of an old house's windows, where _cottage_front() and _gable_front() put those.
func _old_trimmings(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var fltHigh: float = objHouse.vc3Size.y
	if objHouse.intKind == RealHouses.Kind.COTTAGE:
		if not objHouse.strName.is_empty(): # An old inn has its name painted on the wall.
			_words(objHouse.strName, trnAt, Vector3(0.0, objHouse.vc3Size.y - 1.85, objHouse.vc3Size.z * 0.5 + 0.06), objHouse.vc3Size.x - 0.5, 0.42, COL_BLACK)
		var vc3Half: Vector3 = objHouse.vc3Size * 0.5
		var fltDown: float = -vc3Half.x * 0.22
		_bars(trnAt, Vector2(fltDown, 0.85), Vector2(1.15, 1.35), vc3Half.z + 0.08, Vector2i(3, 4), COL_FRAME)
		_bars(trnAt, Vector2(fltDown + vc3Half.x * 0.12, fltHigh - 1.45), Vector2(1.0, 1.1), vc3Half.z + 0.08, Vector2i(3, 4), COL_FRAME)
		return
	var trnFront: Transform3D = _to_street(trnAt)
	var fltWide: float = objHouse.vc3Size.z
	var fltOut: float = objHouse.vc3Size.x * 0.5
	for fltAt: float in [-0.27, 0.14]:
		_bars(trnFront, Vector2(fltWide * fltAt, fltHigh * 0.52), Vector2(1.1, 1.5), fltOut + 0.08, Vector2i(2, 2), COL_FRAME)
	_bars(trnFront, Vector2(-fltWide * 0.05, fltHigh - 0.75), Vector2(1.05, minf(1.4, objHouse.fltRoof * 0.6)), fltOut + 0.08, Vector2i(2, 2), COL_FRAME)
	var fltBoard: float = fltHigh * 0.45
	var fltFrom: float = lerpf(-fltWide * 0.27, fltWide * 0.46, 0.38)
	var fltTo: float = fltWide * 0.46
	_bars(trnFront, Vector2((fltFrom + fltTo) * 0.5, fltBoard * 0.22), Vector2(fltTo - fltFrom - 0.4, fltBoard * 0.66), fltOut + 0.16, Vector2i(4, 4), COL_BLACK)


# ---------------------------------------------------------------- parts of the bigger ones

## A band of stone or metal all round, fltUp to its middle.
func _ledge(objHouse: RoadPlaces.House, trnAt: Transform3D, fltUp: float, fltThick: float, colBand: Color) -> void:
	for fltFace: float in [-1.0, 1.0]:
		_block(trnAt, Vector3(0.0, fltUp, objHouse.vc3Size.z * 0.5 * fltFace), Vector3(objHouse.vc3Size.x + 0.3, fltThick, 0.3), Stuff.RENDER, colBand)
		_block(trnAt, Vector3(objHouse.vc3Size.x * 0.5 * fltFace, fltUp, 0.0), Vector3(0.3, fltThick, objHouse.vc3Size.z + 0.3), Stuff.RENDER, colBand)


## The little lead tower on a town hall's ridge.
func _cupola(trnAt: Transform3D) -> void:
	_block(trnAt, Vector3(0.0, 0.8, 0.0), Vector3(2.4, 2.0, 2.4), Stuff.RENDER, COL_LEAD)
	for vc2Post: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		_block(trnAt, Vector3(vc2Post.x * 0.8, 2.8, vc2Post.y * 0.8), Vector3(0.3, 2.0, 0.3), Stuff.RENDER, COL_STONEWORK)
	_block(trnAt, Vector3(0.0, 3.9, 0.0), Vector3(2.3, 0.3, 2.3), Stuff.RENDER, COL_LEAD)
	_turned(trnAt, PackedVector2Array([Vector2(1.05, 4.0), Vector2(1.0, 4.7), Vector2(0.65, 5.3), Vector2(0.12, 5.6), Vector2(0.06, 6.9)]), 8, Stuff.RENDER, COL_LEAD)


## A stone porch with a balcony, and over that a window between columns under a pointed gable.
func _porch(trnAt: Transform3D, fltFront: float, fltHigh: float) -> void:
	var fltFloor: float = fltHigh * 0.5
	_block(trnAt, Vector3(0.0, fltFloor * 0.5, fltFront + 1.0), Vector3(5.4, fltFloor, 2.2), Stuff.RENDER, COL_STONEWORK)
	_rounded(trnAt, Vector2(0.0, 0.1), Vector2(2.2, fltFloor - 0.9), fltFront + 2.1)
	_block(trnAt, Vector3(0.0, fltFloor + 0.5, fltFront + 1.95), Vector3(5.5, 1.0, 0.3), Stuff.RENDER, COL_STONEWORK)
	for fltAcross: float in [-2.3, -1.6, 1.6, 2.3]:
		_block(trnAt, Vector3(fltAcross, fltFloor * 1.5, fltFront + 0.35), Vector3(0.45, fltFloor, 0.5), Stuff.RENDER, COL_STONEWORK)
	_block(trnAt, Vector3(0.0, fltFloor * 1.5, fltFront + 0.05), Vector3(1.9, fltFloor * 0.62, 0.2), Stuff.RENDER, COL_GLASS)
	_gable(trnAt, Vector3(0.0, fltHigh - 0.1, fltFront + 0.35), 6.0, 1.7, COL_STONEWORK)


## A pointed gable, with some depth. vc3Foot is the middle of its foot.
func _gable(trnAt: Transform3D, vc3Foot: Vector3, fltWide: float, fltHigh: float, colGable: Color) -> void:
	_colTint = colGable
	var vc3Half: Vector3 = Vector3(fltWide * 0.5, 0.0, 0.0)
	var vc3Tip: Vector3 = vc3Foot + Vector3(0.0, fltHigh, 0.0)
	var vc3Out: Vector3 = Vector3(0.0, 0.0, 0.4)
	_quad(trnAt * (vc3Foot - vc3Half + vc3Out), trnAt * (vc3Foot + vc3Half + vc3Out), trnAt * (vc3Tip + vc3Out), trnAt * (vc3Tip + vc3Out), Vector2.ZERO, Vector2(fltWide, fltHigh), Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z)
	for fltSide: float in [-1.0, 1.0]:
		_quad(trnAt * (vc3Foot + vc3Half * fltSide - vc3Out), trnAt * (vc3Foot + vc3Half * fltSide + vc3Out), trnAt * (vc3Tip + vc3Out), trnAt * (vc3Tip - vc3Out), Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis * Vector3(fltHigh * fltSide, fltWide * 0.5, 0.0))


## An Italian front of pale stone: tall round-headed windows in a row, a porch on columns, and a steep roof at either end.
func _pavilions(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var fltHigh: float = objHouse.vc3Size.y
	var fltEnd: float = minf(vc3Half.x * 0.26, 7.0)
	for fltSide: float in [-1.0, 1.0]:
		var trnEnd: Transform3D = trnAt.translated_local(Vector3((vc3Half.x - fltEnd * 0.5) * fltSide, 0.0, 0.0))
		_block(trnEnd, Vector3(0.0, fltHigh * 0.5, vc3Half.z), Vector3(fltEnd, fltHigh, 0.9), Stuff.RENDER, objHouse.colWall)
		for fltUp: float in [fltHigh * 0.2, fltHigh * 0.6]:
			_block(trnEnd, Vector3(0.0, fltUp + 0.9, vc3Half.z + 0.42), Vector3(1.3, 2.4, 0.12), Stuff.RENDER, COL_GLASS)
		# Its roof goes up to a short ridge from front to back.
		var fltFoot: float = fltHigh + 0.7
		var fltTop: float = fltFoot + 5.2
		var vc3A: Array[Vector3] = [Vector3(-fltEnd * 0.5, fltFoot, vc3Half.z), Vector3(fltEnd * 0.5, fltFoot, vc3Half.z), Vector3(fltEnd * 0.5, fltFoot, -vc3Half.z), Vector3(-fltEnd * 0.5, fltFoot, -vc3Half.z)]
		var vc3Front: Vector3 = Vector3(0.0, fltTop, vc3Half.z * 0.55)
		var vc3Back: Vector3 = Vector3(0.0, fltTop, -vc3Half.z * 0.55)
		_colTint = RoadPlaces.COL_SLATE
		_quad(trnEnd * vc3A[0], trnEnd * vc3A[1], trnEnd * vc3Front, trnEnd * vc3Front, Vector2.ZERO, Vector2(fltEnd, 6.0), Stuff.ROOF, false, Vector3.ZERO, trnAt.basis.z)
		_quad(trnEnd * vc3A[2], trnEnd * vc3A[3], trnEnd * vc3Back, trnEnd * vc3Back, Vector2.ZERO, Vector2(fltEnd, 6.0), Stuff.ROOF, false, Vector3.ZERO, -trnAt.basis.z)
		_quad(trnEnd * vc3A[1], trnEnd * vc3A[2], trnEnd * vc3Back, trnEnd * vc3Front, Vector2.ZERO, Vector2(vc3Half.z * 2.0, 6.0), Stuff.ROOF, false, Vector3.ZERO, trnAt.basis.x)
		_quad(trnEnd * vc3A[3], trnEnd * vc3A[0], trnEnd * vc3Front, trnEnd * vc3Back, Vector2.ZERO, Vector2(vc3Half.z * 2.0, 6.0), Stuff.ROOF, false, Vector3.ZERO, -trnAt.basis.x)
	var fltMiddle: float = vc3Half.x - fltEnd
	var intWindows: int = maxi(roundi(fltMiddle * 2.0 / 3.4), 3)
	for intWindow: int in intWindows:
		var fltX: float = ((float(intWindow) + 0.5) / float(intWindows) - 0.5) * fltMiddle * 2.0
		_rounded(trnAt, Vector2(fltX, fltHigh * 0.47), Vector2(1.5, fltHigh * 0.36), vc3Half.z)
		if absf(fltX) > 5.6:
			_rounded(trnAt, Vector2(fltX, 0.9), Vector2(1.3, fltHigh * 0.28), vc3Half.z)
	_block(trnAt, Vector3(0.0, fltHigh * 0.43, vc3Half.z), Vector3(vc3Half.x * 2.0, 0.35, 0.5), Stuff.RENDER, COL_STONEWORK)
	_block(trnAt, Vector3(0.0, fltHigh + 0.45, vc3Half.z), Vector3(vc3Half.x * 2.0, 0.9, 0.35), Stuff.RENDER, COL_STONEWORK) # The balustrade.
	for fltAcross: float in [-4.6, -4.0, -1.8, 1.8, 4.0, 4.6]:
		_block(trnAt, Vector3(fltAcross, fltHigh * 0.19, vc3Half.z + 2.4), Vector3(0.42, fltHigh * 0.38, 0.42), Stuff.RENDER, COL_STONEWORK)
	_block(trnAt, Vector3(0.0, fltHigh * 0.38 + 0.25, vc3Half.z + 1.4), Vector3(10.4, 0.5, 2.8), Stuff.RENDER, COL_STONEWORK)
	_block(trnAt, Vector3(0.0, fltHigh * 0.38 + 0.9, vc3Half.z + 2.6), Vector3(10.4, 0.8, 0.25), Stuff.RENDER, COL_STONEWORK)


## A tall dark window with a round top on the wall fltOut in front (+z). vc2At is the middle of its foot.
func _rounded(trnAt: Transform3D, vc2At: Vector2, vc2Size: Vector2, fltOut: float) -> void:
	for intLayer: int in 2: # A pale frame, and the glass in it.
		var fltHalf: float = vc2Size.x * 0.5 + (0.18 if intLayer == 0 else 0.0)
		var fltSpring: float = vc2At.y + vc2Size.y - vc2Size.x * 0.5
		var fltZ: float = fltOut + 0.03 + 0.03 * float(intLayer)
		var fltFoot: float = vc2At.y - (0.18 if intLayer == 0 else 0.0)
		_colTint = COL_STONEWORK if intLayer == 0 else COL_GLASS
		_quad(trnAt * Vector3(vc2At.x - fltHalf, fltFoot, fltZ), trnAt * Vector3(vc2At.x + fltHalf, fltFoot, fltZ), trnAt * Vector3(vc2At.x + fltHalf, fltSpring, fltZ), trnAt * Vector3(vc2At.x - fltHalf, fltSpring, fltZ), Vector2.ZERO, vc2Size, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z)
		var vc3Centre: Vector3 = trnAt * Vector3(vc2At.x, fltSpring, fltZ)
		for intPart: int in range(0, 8, 2):
			var vc3Corners: Array[Vector3] = []
			for intStep: int in 3:
				var fltTurn: float = PI * float(intPart + intStep) / 8.0
				vc3Corners.append(trnAt * Vector3(vc2At.x + cos(fltTurn) * fltHalf, fltSpring + sin(fltTurn) * fltHalf, fltZ))
			_quad(vc3Centre, vc3Corners[0], vc3Corners[1], vc3Corners[2], Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z)


## A row of warehouse gables along the front.
func _gables(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var intGables: int = clampi(roundi(objHouse.vc3Size.x / 9.0), 1, 4)
	var fltEach: float = objHouse.vc3Size.x / float(intGables)
	for intGable: int in intGables:
		var fltX: float = (float(intGable) + 0.5) * fltEach - objHouse.vc3Size.x * 0.5
		_gable(trnAt, Vector3(fltX, objHouse.vc3Size.y - 0.05, objHouse.vc3Size.z * 0.5 - 0.3), fltEach, fltEach * 0.42, COL_BRICK)
		_disc(trnAt, Vector3(fltX, objHouse.vc3Size.y + fltEach * 0.13, objHouse.vc3Size.z * 0.5 + 0.14), fltEach * 0.08, COL_GLASS)


## Glass on three sides under a deep band of colour, with a hatch for those who stay in their cars.
func _food(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var vc3Size: Vector3 = objHouse.vc3Size
	var colBand: Color = food_colour(objHouse)
	_block(trnAt, Vector3(0.0, 1.5, vc3Size.z * 0.12), Vector3(vc3Size.x + 0.16, 2.5, vc3Size.z * 0.76 + 0.16), Stuff.RENDER, COL_GLASS)
	_block(trnAt, Vector3(0.0, vc3Size.y - 0.25, 0.0), Vector3(vc3Size.x + 0.7, 1.3, vc3Size.z + 0.7), Stuff.RENDER, colBand)
	_block(trnAt, Vector3(-vc3Size.x * 0.28, vc3Size.y * 0.5 + 0.9, vc3Size.z * 0.5), Vector3(3.6, vc3Size.y + 1.8, 0.9), Stuff.RENDER, objHouse.colWall)
	_block(trnAt, Vector3(vc3Size.x * 0.5 + 0.3, 1.7, -vc3Size.z * 0.2), Vector3(0.8, 1.5, 1.8), Stuff.RENDER, objHouse.colWall)
	_block(trnAt, Vector3(vc3Size.x * 0.5 + 0.4, 1.8, -vc3Size.z * 0.2), Vector3(0.7, 0.9, 1.3), Stuff.RENDER, COL_GLASS)


static func food_colour(objHouse: RoadPlaces.House) -> Color:
	return ARR_FOOD[maxi(TownPlaces.ARR_FOOD.find(objHouse.strName), 0) % ARR_FOOD.size()]


# ---------------------------------------------------------------- doors, signs and names

func _trimmings(objHouse: RoadPlaces.House) -> void:
	if objHouse.intKind < RealHouses.Kind.COLLEGE:
		super._trimmings(objHouse)
		return
	var trnAt: Transform3D = _in_mesh(objHouse.trnAt)
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var fltHigh: float = objHouse.vc3Size.y
	match objHouse.intKind:
		RealHouses.Kind.CARPARK:
			_bays(objHouse, trnAt)
			return
		RealHouses.Kind.BRICK_CHURCH:
			_church_front(objHouse, trnAt)
			return
	if not objHouse.bolMain:
		return
	match objHouse.intKind:
		RealHouses.Kind.COTTAGE, RealHouses.Kind.GABLEHOUSE:
			_old_trimmings(objHouse, trnAt)
		RealHouses.Kind.COLLEGE:
			_door(trnAt, vc3Half.z + 1.5, 3.0, COL_GLASS)
			_block(trnAt, Vector3(0.0, 3.5, vc3Half.z + 1.6), Vector3(9.0, 0.9, 0.2), Stuff.RENDER, COL_BLUE)
			_words(_name(objHouse, "College"), trnAt, Vector3(0.0, 3.5, vc3Half.z + 1.74), 8.4, 0.55, COL_WORDS)
		RealHouses.Kind.TOWNHALL:
			_words(_name(objHouse, "Town Hall"), trnAt, Vector3(0.0, fltHigh * 0.5 - 0.35, vc3Half.z + 2.14), 5.0, 0.42, COL_BLACK)
		RealHouses.Kind.TOWNHALL_CLASSIC:
			_door(trnAt, vc3Half.z, 2.6, Color(0.24, 0.14, 0.09))
			_words(_name(objHouse, "Town Hall"), trnAt, Vector3(0.0, fltHigh * 0.38 + 0.25, vc3Half.z + 2.84), 9.0, 0.36, COL_BLACK)
		RealHouses.Kind.THEATRE:
			_door(trnAt, vc3Half.z + 0.1, 4.4, COL_GLASS)
			var intPanes: int = maxi(roundi(objHouse.vc3Size.x * 0.76 / 3.0), 2)
			for intPane: int in intPanes + 1:
				_block(trnAt, Vector3((float(intPane) / float(intPanes) - 0.5) * objHouse.vc3Size.x * 0.76, (fltHigh - 0.6) * 0.5, vc3Half.z + 0.18), Vector3(0.12, fltHigh - 0.6, 0.1), Stuff.RENDER, COL_FRAME)
			_words(_name(objHouse, "Theatre"), trnAt, Vector3(0.0, fltHigh * 0.68, vc3Half.z + 0.3), minf(objHouse.vc3Size.x * 0.6, 18.0), 1.2, COL_WORDS)
		RealHouses.Kind.ICERINK:
			_door(trnAt, vc3Half.z, 3.6, COL_GLASS)
			_words(_name(objHouse, "Ice Rink"), trnAt, Vector3(0.0, fltHigh - 0.6, vc3Half.z + 0.2), minf(objHouse.vc3Size.x * 0.7, 14.0), 1.0, COL_WORDS)
		RealHouses.Kind.CINEMA:
			_door(trnAt, vc3Half.z + 1.7, 4.4, COL_GLASS)
			_words(_name(objHouse, "Cinema"), trnAt, Vector3(0.0, 5.75, vc3Half.z + 1.0), 11.0, 1.0, COL_WORDS)
			for intLetter: int in 6: # Down the tall sign.
				_words("CINEMA"[intLetter], trnAt, Vector3(minf(vc3Half.x * 0.7, 13.0), fltHigh + 2.0 - float(intLetter) * 1.3, vc3Half.z + 1.12), 1.6, 1.0, COL_GOLD)
		RealHouses.Kind.LEISURE:
			_awning(trnAt, vc3Half.z, 6.0, 3.0, COL_BLUE)
			_door(trnAt, vc3Half.z + 0.1, 3.4, COL_GLASS)
			_name_over(objHouse, trnAt, "Leisure Centre", minf(fltHigh - 0.6, 6.8), COL_BLUE)
		RealHouses.Kind.MUSEUM:
			_door(trnAt, vc3Half.z, 3.0, COL_BLUE)
			_name_over(objHouse, trnAt, "Museum", 3.6, COL_BLUE)
		RealHouses.Kind.MARKET:
			var intStalls: int = clampi(floori(objHouse.vc3Size.x / 4.0), 2, 16)
			for intStall: int in intStalls: # Striped blinds over the shops along the front.
				if absi(intStall * 2 + 1 - intStalls) > 1:
					_block(trnAt, Vector3((float(intStall) + 0.5) * 4.0 - float(intStalls) * 2.0, 2.7, vc3Half.z + 0.8), Vector3(3.6, 0.2, 1.7), Stuff.RENDER, [COL_RED, COL_BOARD, Color(0.05, 0.36, 0.2)][intStall % 3])
			_door(trnAt, vc3Half.z, 3.6, COL_GLASS)
			_name_over(objHouse, trnAt, "Market", minf(fltHigh - 0.9, 4.2), Color(0.05, 0.36, 0.2))
		RealHouses.Kind.COURT:
			_door(trnAt, vc3Half.z + 1.3, 3.2, COL_GLASS)
			_disc(trnAt, Vector3(0.0, fltHigh + 0.5, vc3Half.z + 1.14), 0.75, COL_GOLD)
			_words(_name(objHouse, "Court"), trnAt, Vector3(0.0, fltHigh * 0.84 + 0.45, vc3Half.z + 1.14), 8.4, 0.5, COL_BLACK)
		RealHouses.Kind.CREMATORIUM:
			_door(trnAt, vc3Half.z, 2.6, Color(0.3, 0.17, 0.1))
		RealHouses.Kind.FASTFOOD:
			_words(_name(objHouse, "Burgers"), trnAt, Vector3(vc3Half.x * 0.36, fltHigh - 0.25, vc3Half.z + 0.4), objHouse.vc3Size.x * 0.5, 0.8, COL_WORDS)
			_door(trnAt, vc3Half.z + 0.1, 2.2, COL_GLASS)


## The bays' lines, the cars in some of them, and by the road the tall sign of the place it belongs to.
func _bays(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var vc2Size: Vector2 = Vector2(objHouse.vc3Size.x, objHouse.vc3Size.z)
	for recBay: Rect2 in bays(vc2Size):
		for fltEnd: float in [recBay.position.x, recBay.end.x]:
			_block(trnAt, Vector3(fltEnd, 0.055, recBay.get_center().y), Vector3(0.1, 0.02, recBay.size.y), Stuff.RENDER, COL_LINES)
	var intCars: PackedInt32Array = cars(vc2Size, objHouse.intDice)
	for intCar: int in intCars.size():
		if intCars[intCar] >= 0:
			var vc2At: Vector2 = bays(vc2Size)[intCar].get_center()
			_parked(trnAt.translated_local(Vector3(vc2At.x, 0.05, vc2At.y)), RoadPlaces.ARR_CARS[intCars[intCar]])
	if objHouse.strName.is_empty():
		return
	var trnSign: Transform3D = trnAt.translated_local(Vector3(vc2Size.x * 0.5 - 1.0, 0.0, vc2Size.y * 0.5 - 0.8))
	_block(trnSign, Vector3(0.0, 3.6, 0.0), Vector3(0.4, 7.4, 0.4), Stuff.RENDER, COL_POLE)
	_block(trnSign, Vector3(0.0, 7.2, 0.0), Vector3(0.5, 1.9, 3.2), Stuff.RENDER, food_colour(objHouse))
	for fltFace: float in [-1.0, 1.0]:
		_words(objHouse.strName, trnSign * Transform3D(Basis(Vector3.UP, PI * 0.5 * fltFace), Vector3.ZERO), Vector3(0.0, 7.2, 0.27), 2.9, 0.9, COL_WORDS)


func _parked(trnAt: Transform3D, colCar: Color) -> void:
	_block(trnAt, Vector3(0.0, 0.62, 0.0), Vector3(1.75, 0.62, 4.2), Stuff.RENDER, colCar)
	_block(trnAt, Vector3(0.0, 1.13, -0.15), Vector3(1.5, 0.44, 2.2), Stuff.RENDER, COL_BLACK)
	_block(trnAt, Vector3(0.0, 1.38, -0.15), Vector3(1.42, 0.08, 1.9), Stuff.RENDER, colCar)
	for fltEnd: float in [-1.3, 1.3]:
		_block(trnAt, Vector3(0.0, 0.3, fltEnd), Vector3(1.8, 0.62, 0.64), Stuff.RENDER, COL_BLACK)


## Where the bays of a car park this big are, from its middle: rows across it with a lane beside each.
static func bays(vc2Size: Vector2) -> Array[Rect2]:
	var arrOut: Array[Rect2] = []
	var intEach: int = floori((vc2Size.x - 3.0) / VC2_BAY.x)
	var fltRow: float = VC2_BAY.y * 2.0 + FLT_LANE
	var fltFrom: float = -vc2Size.y * 0.5 + 0.3
	while fltFrom + VC2_BAY.y <= vc2Size.y * 0.5 and intEach > 0:
		# One row, the lane, and the row across it if it fits.
		for fltAt: float in [fltFrom, fltFrom + VC2_BAY.y + FLT_LANE]:
			if fltAt + VC2_BAY.y > vc2Size.y * 0.5:
				continue
			for intBay: int in intEach:
				arrOut.append(Rect2(Vector2((float(intBay) - float(intEach) * 0.5) * VC2_BAY.x, fltAt), VC2_BAY))
		fltFrom += fltRow
	return arrOut


## For each bay the colour of the car in it (RoadPlaces.ARR_CARS), or -1 if it is empty. The same every time.
static func cars(vc2Size: Vector2, intDice: int) -> PackedInt32Array:
	var intOut: PackedInt32Array = PackedInt32Array()
	for intBay: int in bays(vc2Size).size():
		var intHere: int = hash([intDice, intBay]) & 0xffff
		intOut.append((intHere >> 4) % RoadPlaces.ARR_CARS.size() if intHere % 100 < 38 else -1)
	return intOut
