class_name LandmarkModels
extends LandmarkMesh
## Builds the landmarks that more than one place has: windmills, water towers, a football ground, a fort in the sea and a
## telephone exchange. Modelled on those of Grimsby and Cleethorpes, all without names, so that any map can use them.
##
## Drop it in: you don't; LandmarkView uses it. For another one: a name for it in NoisyMapMaker's landmarks.py (MODELS),
## its sort in LandmarkMesh, what of it is solid in DIC_SOLID there, and a part of landmark() here.

const COL_TAR: Color = Color(0.13, 0.12, 0.12)
const COL_WHITE: Color = Color(0.9, 0.9, 0.87)
const COL_BUFF: Color = Color(0.62, 0.44, 0.33)
const COL_STONEWORK: Color = Color(0.8, 0.75, 0.64)
const COL_CLADDING: Color = Color(0.72, 0.74, 0.76)
const COL_ROOF: Color = Color(0.8, 0.81, 0.82)
const COL_SEATS: Color = Color(0.16, 0.16, 0.18)
const COL_RUST: Color = Color(0.36, 0.2, 0.13)
const COL_PLATES: Color = Color(0.44, 0.34, 0.24)
const COL_OLD_BRICK: Color = Color(0.72, 0.62, 0.42)
const COL_TIMBER: Color = Color(0.3, 0.25, 0.2)
const COL_RIBBED: Color = Color(0.44, 0.42, 0.4)
const COL_DARK_RED: Color = Color(0.42, 0.1, 0.1)
const COL_WINDOW: Color = Color(0.2, 0.26, 0.3)

## How deep the walls go into the ground, for one that slopes (m).
const FLT_DEEP: float = 4.0
## Half the pitch (m), and how high the floodlights are.
const VC2_PITCH: Vector2 = Vector2(50.0, 32.0)
const FLT_LIGHTS: float = 30.0


## A landmark with its foot at vc3At, turned as houses are. Empty for one that is not known.
func landmark(strKind: String, vc3At: Vector3, fltTurn: float) -> Array:
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP, fltTurn), Vector3.ZERO)
	vc3Middle = vc3At
	match ARR_KINDS.find(strKind):
		Sort.WINDMILL:
			_windmill(trnAt)
		Sort.WATER_TOWER:
			_water_tower(trnAt)
		Sort.WATER_TOWER_FRAME:
			_water_tower_frame(trnAt)
		Sort.SAND_FORT:
			_sand_fort(trnAt)
		Sort.FOOTBALL_GROUND:
			_football_ground(trnAt)
		Sort.TELEPHONE_EXCHANGE:
			_telephone_exchange(trnAt)
		_:
			return super.landmark(strKind, vc3At, fltTurn)
	_colTint = Color.BLACK
	return _arrays()


## A box from one corner to the opposite one.
func _solid(trnAt: Transform3D, vc3From: Vector3, vc3To: Vector3, intStuff: Stuff, colTint: Color) -> void:
	_colTint = colTint
	var vc3Half: Vector3 = Vector3((vc3To.x - vc3From.x) * 0.5, vc3To.y - vc3From.y, (vc3To.z - vc3From.z) * 0.5)
	_block(trnAt, Vector3((vc3From.x + vc3To.x) * 0.5, vc3From.y, (vc3From.z + vc3To.z) * 0.5), vc3Half, Vector3(vc3Half.x, 0.0, vc3Half.z), intStuff)


## A straight beam from one place to another, as thick as it is wide.
func _beam(trnAt: Transform3D, vc3From: Vector3, vc3To: Vector3, fltThick: float, colTint: Color) -> void:
	_colTint = colTint
	var vc3Up: Vector3 = (vc3To - vc3From).normalized()
	var vc3Side: Vector3 = vc3Up.cross(Vector3.RIGHT if absf(vc3Up.x) < 0.8 else Vector3.BACK).normalized()
	var trnBeam: Transform3D = trnAt * Transform3D(Basis(vc3Side, vc3Up, vc3Side.cross(vc3Up)), vc3From)
	_block(trnBeam, Vector3.ZERO, Vector3(fltThick * 0.5, vc3From.distance_to(vc3To), fltThick * 0.5), Vector3(fltThick * 0.5, 0.0, fltThick * 0.5), Stuff.RENDER)


## The frame of a wall fltOut from the middle, turned round it by this much.
static func _facing(trnAt: Transform3D, fltTurn: float) -> Transform3D:
	return trnAt * Transform3D(Basis(Vector3.UP, fltTurn), Vector3.ZERO)


# ---------------------------------------------------------------- mills and towers

## A tower mill of tarred brick with a white cap, a fantail and six sails, which stand still.
func _windmill(trnAt: Transform3D) -> void:
	_turned(trnAt, PackedVector2Array([Vector2(4.7, -FLT_DEEP), Vector2(4.6, 0.0), Vector2(3.1, 17.0), Vector2(3.3, 17.2), Vector2(3.3, 17.6)]), 12, Stuff.RENDER, COL_TAR)
	for intFloor: int in 5: # Small white windows, not all on one side.
		var fltUp: float = 1.4 + 3.1 * float(intFloor)
		for fltTurn: float in [0.5 * float(intFloor & 1), PI + 0.5 * float(intFloor & 1)]:
			var trnFace: Transform3D = _facing(trnAt, fltTurn)
			var fltWall: float = lerpf(4.6, 3.1, fltUp / 17.0)
			_solid(trnFace, Vector3(-0.6, fltUp, fltWall - 0.5), Vector3(0.6, fltUp + 1.5, fltWall + 0.06), Stuff.RENDER, COL_WHITE)
			_solid(trnFace, Vector3(-0.42, fltUp + 0.15, fltWall - 0.5), Vector3(0.42, fltUp + 1.35, fltWall + 0.12), Stuff.RENDER, COL_WINDOW)
	_solid(trnAt, Vector3(-0.9, -0.5, 3.5), Vector3(0.9, 2.4, 4.72), Stuff.RENDER, COL_WHITE)
	_solid(trnAt, Vector3(-0.7, -0.5, 3.5), Vector3(0.7, 2.2, 4.78), Stuff.RENDER, Color(0.08, 0.25, 0.16))
	# The cap, like an onion, with a ball on it.
	_turned(trnAt, PackedVector2Array([Vector2(3.4, 17.6), Vector2(3.35, 18.4), Vector2(2.9, 19.4), Vector2(1.8, 20.4), Vector2(0.75, 21.0), Vector2(0.3, 21.7), Vector2(0.12, 22.2)]), 12, Stuff.RENDER, COL_WHITE)
	_turned(trnAt.translated_local(Vector3(0.0, 22.2, 0.0)), PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.35, 0.3), Vector2(0.1, 0.65)]), 8, Stuff.RENDER, COL_WHITE)
	# The sails on their shaft, in front, leaning back a little.
	var trnSails: Transform3D = trnAt * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0)), Vector3(0.0, 18.9, 4.7))
	_beam(trnSails, Vector3(0.0, 0.0, -3.0), Vector3(0.0, 0.0, 0.5), 0.6, COL_IRON)
	for intSail: int in 6:
		var trnSail: Transform3D = trnSails * Transform3D(Basis(Vector3.BACK, TAU * float(intSail) / 6.0 + 0.2), Vector3.ZERO)
		_beam(trnSail, Vector3(0.0, 0.0, 0.1), Vector3(0.0, 11.0, 0.1), 0.28, COL_WHITE)
		for intBar: int in 9:
			_solid(trnSail, Vector3(-0.35, 2.2 + float(intBar) * 1.05, 0.02), Vector3(1.65, 2.75 + float(intBar) * 1.05, 0.1), Stuff.RENDER, COL_WHITE)
		_solid(trnSail, Vector3(1.6, 2.1, 0.0), Vector3(1.72, 11.0, 0.14), Stuff.RENDER, COL_WHITE)
	# The fantail behind, which turns the cap into the wind.
	for fltSide: float in [-0.5, 0.5]:
		_beam(trnAt, Vector3(fltSide, 18.0, -2.6), Vector3(fltSide, 20.4, -5.6), 0.2, COL_WHITE)
	var trnFan: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 20.6, -5.7))
	for intBlade: int in 8:
		_solid(trnFan * Transform3D(Basis(Vector3.BACK, TAU * float(intBlade) / 8.0), Vector3.ZERO), Vector3(-0.22, 0.2, -0.04), Vector3(0.22, 1.7, 0.04), Stuff.RENDER, COL_WHITE if (intBlade & 1) == 0 else Color(0.1, 0.25, 0.5))


## A round tower of brick with a wider tank on it, as at Cleethorpes.
func _water_tower(trnAt: Transform3D) -> void:
	_turned(trnAt, PackedVector2Array([Vector2(4.9, -FLT_DEEP), Vector2(4.9, 1.2), Vector2(4.5, 1.4), Vector2(4.4, 20.0), Vector2(5.0, 21.0), Vector2(6.1, 22.6), Vector2(6.1, 29.0), Vector2(6.4, 29.1), Vector2(6.4, 29.7), Vector2(0.4, 31.6)]), 16, Stuff.RENDER, COL_BUFF)
	for fltUp: float in [7.4, 13.6, 19.6]: # Bands of stone.
		_turned(trnAt, PackedVector2Array([Vector2(4.4, fltUp), Vector2(4.62, fltUp + 0.05), Vector2(4.62, fltUp + 0.45), Vector2(4.4, fltUp + 0.5)]), 16, Stuff.RENDER, COL_STONEWORK)
	for intRib: int in 16:
		var trnRib: Transform3D = _facing(trnAt, TAU * (float(intRib) + 0.5) / 16.0)
		_solid(trnRib, Vector3(-0.22, 22.6, 5.8), Vector3(0.22, 29.0, 6.22), Stuff.RENDER, COL_STONEWORK)
	for intSide: int in 4:
		var trnSide: Transform3D = _facing(trnAt, PI * 0.5 * float(intSide))
		for fltUp: float in [2.6, 9.0, 15.2]:
			_solid(trnSide, Vector3(-0.75, fltUp, 4.0), Vector3(0.75, fltUp + 3.0, 4.52), Stuff.RENDER, COL_STONEWORK)
			_solid(trnSide, Vector3(-0.5, fltUp + 0.2, 4.0), Vector3(0.5, fltUp + 2.7, 4.58), Stuff.RENDER, COL_WINDOW)


## A concrete tank held in an open frame of tall posts, as at Grimsby.
func _water_tower_frame(trnAt: Transform3D) -> void:
	_turned(trnAt, PackedVector2Array([Vector2(1.1, -FLT_DEEP), Vector2(1.1, 18.5), Vector2(4.4, 20.2), Vector2(4.9, 20.6), Vector2(4.9, 29.0), Vector2(0.4, 29.9)]), 16, Stuff.RENDER, COL_CONCRETE)
	for intPost: int in 6:
		var trnPost: Transform3D = _facing(trnAt, TAU * float(intPost) / 6.0)
		_solid(trnPost, Vector3(-0.42, -FLT_DEEP, 5.0), Vector3(0.42, 32.0, 6.1), Stuff.RENDER, COL_WHITE)
		for fltUp: float in [6.5, 13.0]: # Braces to the pipe in the middle.
			_solid(trnPost, Vector3(-0.2, fltUp, 0.9), Vector3(0.2, fltUp + 0.5, 5.1), Stuff.RENDER, COL_WHITE)
	for fltUp: float in [6.4, 12.9, 19.4, 31.2]:
		for intSide: int in 6:
			var trnSide: Transform3D = _facing(trnAt, TAU * (float(intSide) + 0.5) / 6.0)
			_solid(trnSide, Vector3(-2.8, fltUp, 4.6), Vector3(2.8, fltUp + 0.7, 5.0), Stuff.RENDER, COL_WHITE)


# ---------------------------------------------------------------- the fort

## A round sea fort of the First World War, as at Haile Sand: steel plates below, brick above on the side that looks at the
## shore (+z), a rusty tower on top, on a base of piles with a timber jetty. Its foot is at the level of the sea.
func _sand_fort(trnAt: Transform3D) -> void:
	_turned(trnAt, PackedVector2Array([Vector2(15.0, -12.0), Vector2(15.0, 2.6)]), 6, Stuff.RENDER, COL_RUST)
	_colTint = COL_CONCRETE
	_turned(trnAt, PackedVector2Array([Vector2(15.2, 2.6), Vector2(15.2, 3.0)]), 6, Stuff.RENDER, COL_CONCRETE)
	# The jetty along its landward side.
	_solid(trnAt, Vector3(-15.0, 2.5, 10.0), Vector3(17.0, 3.1, 17.5), Stuff.WOOD, COL_TIMBER)
	for intPile: int in 9:
		var fltX: float = -14.6 + 3.9 * float(intPile)
		for fltZ: float in [13.4, 17.1]:
			_solid(trnAt, Vector3(fltX - 0.22, -12.0, fltZ - 0.22), Vector3(fltX + 0.22, 4.1 if fltZ > 15.0 else 2.6, fltZ + 0.22), Stuff.RENDER, COL_TIMBER)
		if intPile < 8:
			_beam(trnAt, Vector3(fltX, -1.0, 17.2), Vector3(fltX + 3.9, 2.5, 17.2), 0.3, COL_TIMBER)
	_solid(trnAt, Vector3(-14.8, 3.95, 17.05), Vector3(16.8, 4.1, 17.2), Stuff.RENDER, COL_TIMBER)
	# The body: bands of plates, each a little different from the next.
	for intBand: int in 3:
		var fltFrom: float = 3.0 + 2.2 * float(intBand)
		_turned(trnAt, PackedVector2Array([Vector2(10.5, fltFrom), Vector2(10.5, fltFrom + 2.0), Vector2(10.68, fltFrom + 2.0), Vector2(10.68, fltFrom + 2.2)]), 24, Stuff.RENDER, [COL_RUST, COL_PLATES, COL_PLATES.lightened(0.08)][intBand])
	_turned(trnAt, PackedVector2Array([Vector2(10.4, 9.6), Vector2(10.4, 13.6)]), 24, Stuff.RENDER, COL_OLD_BRICK)
	_turned(trnAt, PackedVector2Array([Vector2(10.45, 13.6), Vector2(10.6, 13.7), Vector2(10.6, 14.0)]), 24, Stuff.RENDER, COL_CONCRETE)
	for intWindow: int in 7:
		var trnFace: Transform3D = _facing(trnAt, (float(intWindow) - 3.0) * 0.36)
		_solid(trnFace, Vector3(-0.5, 11.2, 10.0), Vector3(0.5, 12.2, 10.46), Stuff.RENDER, COL_DARK)
		_solid(trnFace, Vector3(-0.35, 8.0, 10.0), Vector3(0.35, 8.8, 10.56), Stuff.RENDER, COL_DARK)
	# Out to sea, steel instead of brick, and three turrets.
	for intPart: int in 9:
		var trnSea: Transform3D = _facing(trnAt, PI + (float(intPart) - 4.0) * TAU / 24.0)
		_solid(trnSea, Vector3(-1.42, 9.6, 10.0), Vector3(1.42, 13.7, 10.6), Stuff.RENDER, COL_RUST)
	for intTurret: int in 3:
		var trnTurret: Transform3D = _facing(trnAt, PI + (float(intTurret) - 1.0) * 0.75).translated_local(Vector3(0.0, 0.0, 9.4))
		_turned(trnTurret, PackedVector2Array([Vector2(2.1, 3.0), Vector2(2.1, 16.0), Vector2(2.3, 16.1), Vector2(0.15, 17.6 if intTurret != 1 else 16.2)]), 10, Stuff.RENDER, COL_RUST)
	# The tower in the middle, its ladder, the chimneys and the masts.
	_solid(trnAt, Vector3(-3.6, 13.9, -3.4), Vector3(3.6, 19.6, 3.4), Stuff.RENDER, COL_RUST)
	_solid(trnAt, Vector3(-3.8, 19.4, -3.6), Vector3(3.8, 19.7, 3.6), Stuff.RENDER, COL_RUST.darkened(0.3))
	_solid(trnAt, Vector3(-0.8, 14.0, 3.3), Vector3(1.2, 16.4, 3.5), Stuff.RENDER, COL_DARK)
	_solid(trnAt, Vector3(-0.9, 16.8, 3.3), Vector3(1.6, 17.0, 4.4), Stuff.RENDER, COL_RUST.darkened(0.2))
	_beam(trnAt, Vector3(-5.6, 13.8, 7.5), Vector3(-5.9, 16.4, 7.5), 0.4, COL_DARK)
	_beam(trnAt, Vector3(9.6, 12.0, 3.0), Vector3(9.2, 17.8, 3.0), 0.4, COL_DARK)
	for vc3Mast: Vector3 in [Vector3(-3.0, 24.6, 2.6), Vector3(0.6, 23.4, 2.4), Vector3(1.9, 22.4, -2.0)]:
		_solid(trnAt, Vector3(vc3Mast.x - 0.08, 19.6, vc3Mast.z - 0.08), Vector3(vc3Mast.x + 0.08, vc3Mast.y, vc3Mast.z + 0.08), Stuff.RENDER, COL_IRON)
	for fltX: float in [0.9, 1.5]:
		_solid(trnAt, Vector3(fltX - 0.05, 3.0, 10.7), Vector3(fltX + 0.05, 14.4, 10.8), Stuff.RENDER, COL_IRON)


# ---------------------------------------------------------------- the football ground

## A pitch between four stands with streets right behind them, as at Blundell Park: a high one of two tiers whose back
## looks at the main road (+z), a long low one across from it that goes on round the corner, and an old one at the end.
func _football_ground(trnAt: Transform3D) -> void:
	_solid(trnAt, Vector3(-55.0, -FLT_DEEP, -36.5), Vector3(50.5, 0.06, 37.5), Stuff.PATH, Color.BLACK)
	_solid(trnAt, Vector3(-VC2_PITCH.x - 2.5, 0.0, -VC2_PITCH.y - 2.5), Vector3(VC2_PITCH.x - 1.0, 0.1, VC2_PITCH.y + 2.5), Stuff.GRASS, Color.BLACK)
	_pitch_lines(trnAt.translated_local(Vector3(-1.75, 0.11, 0.0)))
	# The high stand. Its upper half hangs out over the car park behind.
	var trnHigh: Transform3D = _facing(trnAt, PI).translated_local(Vector3(4.2, 0.0, -39.0)) # Its front looks at the pitch (+z), its foot is at 0.
	_tier(trnHigh, 61.0, Vector2(-1.0, 1.2), Vector2(-11.0, 5.6))
	_tier(trnHigh, 61.0, Vector2(-5.0, 8.2), Vector2(-18.0, 14.2))
	_solid(trnHigh, Vector3(-30.5, 5.8, -17.0), Vector3(30.5, 8.4, -5.0), Stuff.RENDER, COL_SEATS)
	_solid(trnHigh, Vector3(-30.5, -FLT_DEEP, -18.6), Vector3(30.5, 11.0, -16.6), Stuff.RENDER, COL_CLADDING)
	_solid(trnHigh, Vector3(-30.8, 11.0, -20.4), Vector3(30.8, 17.2, -16.6), Stuff.RENDER, COL_CLADDING.lightened(0.12))
	for fltEnd: float in [-1.0, 1.0]:
		_solid(trnHigh, Vector3(30.3 * fltEnd - 0.3, -FLT_DEEP, -18.6), Vector3(30.3 * fltEnd + 0.3, 11.0, -8.0), Stuff.RENDER, COL_CLADDING)
		_solid(trnHigh, Vector3(30.5 * fltEnd - 0.3, 11.0, -20.4), Vector3(30.5 * fltEnd + 0.3, 17.2, -6.0), Stuff.RENDER, COL_CLADDING.lightened(0.12))
	for intPost: int in 9:
		var fltX: float = -30.2 + 7.55 * float(intPost)
		_solid(trnHigh, Vector3(fltX - 0.3, -FLT_DEEP, -20.3), Vector3(fltX + 0.3, 11.0, -19.6), Stuff.RENDER, COL_IRON)
	_roof(trnHigh, 62.0, Vector2(1.0, 18.6), Vector2(-20.6, 17.0))
	# The long low one and what goes on from it round the corner, and the old one at the other end.
	_low_stand(trnAt.translated_local(Vector3(12.0, 0.0, -37.5)), 78.5, 16.5, 7.2, COL_ROOF)
	_low_stand(_facing(trnAt, -PI * 0.5).translated_local(Vector3(-7.5, 0.0, -51.4)), 58.0, 16.0, 7.2, COL_ROOF)
	_low_stand(_facing(trnAt, PI * 0.5).translated_local(Vector3(-1.4, 0.0, -56.0)), 65.0, 17.0, 8.0, Color(0.42, 0.44, 0.47))
	_solid(trnAt, Vector3(51.3, -FLT_DEEP, -54.0), Vector3(67.5, 7.0, -36.5), Stuff.RENDER, COL_CLADDING)
	_solid(trnAt, Vector3(51.0, 7.0, -54.3), Vector3(67.8, 7.4, -36.3), Stuff.RENDER, COL_ROOF)
	for vc2At: Vector2 in [Vector2(-60.0, -44.0), Vector2(70.5, -46.0), Vector2(57.0, 30.0), Vector2(-60.0, 44.0)]:
		_floodlight(trnAt, vc2At)


## Rows of seats from their front, low, to their back (how far out along z, and how high).
func _tier(trnAt: Transform3D, fltWide: float, vc2Front: Vector2, vc2Back: Vector2) -> void:
	var intRows: int = 7
	for intRow: int in intRows:
		var fltA: float = float(intRow) / float(intRows)
		var fltB: float = float(intRow + 1) / float(intRows)
		var fltTop: float = lerpf(vc2Front.y, vc2Back.y, fltA)
		_solid(trnAt, Vector3(-fltWide * 0.5, fltTop - 1.2, lerpf(vc2Front.x, vc2Back.x, fltB)), Vector3(fltWide * 0.5, fltTop, lerpf(vc2Front.x, vc2Back.x, fltA)), Stuff.RENDER, COL_SEATS if (intRow & 1) == 0 else COL_CONCRETE)


## A sloping roof from its front edge to its back one.
func _roof(trnAt: Transform3D, fltWide: float, vc2Front: Vector2, vc2Back: Vector2, colRoof: Color = COL_ROOF) -> void:
	for fltUnder: float in [0.0, -0.45]:
		_colTint = colRoof if fltUnder == 0.0 else COL_SHADED
		_quad(trnAt * Vector3(-fltWide * 0.5, vc2Front.y + fltUnder, vc2Front.x), trnAt * Vector3(fltWide * 0.5, vc2Front.y + fltUnder, vc2Front.x), trnAt * Vector3(fltWide * 0.5, vc2Back.y + fltUnder, vc2Back.x), trnAt * Vector3(-fltWide * 0.5, vc2Back.y + fltUnder, vc2Back.x),
				Vector2.ZERO, Vector2(fltWide, vc2Front.distance_to(vc2Back)), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP if fltUnder == 0.0 else Vector3.DOWN)
	_solid(trnAt, Vector3(-fltWide * 0.5, vc2Front.y - 0.9, vc2Front.x - 0.2), Vector3(fltWide * 0.5, vc2Front.y + 0.05, vc2Front.x), Stuff.RENDER, COL_IRON)


## A stand of one tier. trnAt is at the middle of its front, which looks at the pitch (+z).
func _low_stand(trnAt: Transform3D, fltWide: float, fltDeep: float, fltHigh: float, colRoof: Color) -> void:
	_tier(trnAt, fltWide, Vector2(0.0, 0.9), Vector2(-fltDeep + 0.5, fltHigh * 0.68))
	_solid(trnAt, Vector3(-fltWide * 0.5, -FLT_DEEP, -fltDeep), Vector3(fltWide * 0.5, fltHigh - 0.4, -fltDeep + 0.5), Stuff.RENDER, COL_CLADDING)
	for fltEnd: float in [-1.0, 1.0]:
		var fltX: float = (fltWide * 0.5 - 0.2) * fltEnd
		_solid(trnAt, Vector3(fltX - 0.2, -FLT_DEEP, -fltDeep), Vector3(fltX + 0.2, fltHigh - 0.4, -fltDeep * 0.35), Stuff.RENDER, COL_CLADDING)
	var intPosts: int = maxi(roundi(fltWide / 11.0), 2)
	for intPost: int in intPosts + 1:
		var fltAcross: float = (float(intPost) / float(intPosts) - 0.5) * (fltWide - 1.0)
		_solid(trnAt, Vector3(fltAcross - 0.14, 0.0, -2.2), Vector3(fltAcross + 0.14, fltHigh, -1.9), Stuff.RENDER, COL_IRON)
	_roof(trnAt, fltWide + 0.8, Vector2(0.6, fltHigh + 0.9), Vector2(-fltDeep - 0.3, fltHigh - 0.4), colRoof)


func _pitch_lines(trnAt: Transform3D) -> void:
	var vc2Half: Vector2 = VC2_PITCH - Vector2(1.0, 1.0)
	_outline_box(trnAt, Rect2(-vc2Half, vc2Half * 2.0))
	_outline_box(trnAt, Rect2(Vector2(-0.07, -vc2Half.y), Vector2(0.0, vc2Half.y * 2.0)))
	for fltEnd: float in [-1.0, 1.0]:
		for vc2Box: Vector2 in [Vector2(16.5, 20.15), Vector2(5.5, 9.16)]:
			_outline_box(trnAt, Rect2(Vector2(vc2Half.x * fltEnd - (vc2Box.x if fltEnd > 0.0 else 0.0), -vc2Box.y), Vector2(vc2Box.x, vc2Box.y * 2.0)))
		for fltPost: float in [-3.66, 3.66]:
			_solid(trnAt, Vector3(vc2Half.x * fltEnd - 0.06, 0.0, fltPost - 0.06), Vector3(vc2Half.x * fltEnd + 0.06, 2.44, fltPost + 0.06), Stuff.RENDER, Color.WHITE)
		_solid(trnAt, Vector3(vc2Half.x * fltEnd - 0.06, 2.38, -3.72), Vector3(vc2Half.x * fltEnd + 0.06, 2.5, 3.72), Stuff.RENDER, Color.WHITE)
	for intPart: int in 24:
		var trnPart: Transform3D = _facing(trnAt, TAU * float(intPart) / 24.0)
		_solid(trnPart, Vector3(-1.2, -0.02, 9.08), Vector3(1.2, 0.03, 9.22), Stuff.RENDER, Color.WHITE)


func _outline_box(trnAt: Transform3D, recBox: Rect2) -> void:
	for fltX: float in [recBox.position.x, recBox.end.x]:
		_solid(trnAt, Vector3(fltX - 0.07, -0.02, recBox.position.y), Vector3(fltX + 0.07, 0.03, recBox.end.y), Stuff.RENDER, Color.WHITE)
	for fltZ: float in [recBox.position.y, recBox.end.y]:
		_solid(trnAt, Vector3(recBox.position.x, -0.02, fltZ - 0.07), Vector3(recBox.end.x, 0.03, fltZ + 0.07), Stuff.RENDER, Color.WHITE)


## A tall mast of four legs with braces, and a board of lamps that looks at the middle of the pitch.
func _floodlight(trnAt: Transform3D, vc2At: Vector2) -> void:
	var trnMast: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, atan2(-vc2At.x, -vc2At.y)), Vector3(vc2At.x, 0.0, vc2At.y))
	var intStages: int = 6
	for intSide: int in 4:
		var trnSide: Transform3D = trnMast * Transform3D(Basis(Vector3.UP, PI * 0.5 * float(intSide)), Vector3.ZERO)
		_beam(trnSide, Vector3(1.6, -FLT_DEEP, 1.6), Vector3(0.7, FLT_LIGHTS, 0.7), 0.2, COL_CLADDING)
		for intStage: int in intStages:
			var fltA: float = float(intStage) / float(intStages)
			var fltB: float = float(intStage + 1) / float(intStages)
			var fltHalfA: float = lerpf(1.5, 0.7, fltA)
			var fltHalfB: float = lerpf(1.5, 0.7, fltB)
			var fltWay: float = 1.0 if (intStage & 1) == 0 else -1.0
			_beam(trnSide, Vector3(-fltHalfA * fltWay, fltA * FLT_LIGHTS, fltHalfA), Vector3(fltHalfB * fltWay, fltB * FLT_LIGHTS, fltHalfB), 0.12, COL_CLADDING)
	var trnHead: Transform3D = trnMast * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(18.0)), Vector3(0.0, FLT_LIGHTS + 1.2, 0.8))
	_solid(trnHead, Vector3(-3.2, -1.6, -0.25), Vector3(3.2, 1.6, 0.0), Stuff.RENDER, COL_IRON)
	for intLamp: int in 18:
		@warning_ignore("integer_division") # Three rows of six: rounding down is meant.
		var vc2Lamp: Vector2 = Vector2(float(intLamp % 6) - 2.5, float(intLamp / 6) - 1.0)
		_solid(trnHead, Vector3(vc2Lamp.x * 1.02 - 0.38, vc2Lamp.y - 0.36, -0.1), Vector3(vc2Lamp.x * 1.02 + 0.38, vc2Lamp.y + 0.36, 0.12), Stuff.LAMP, Color.BLACK)


# ---------------------------------------------------------------- the telephone exchange

## A block of brown brick of the 1930s along two streets (-z, and -x), with the ribbed concrete tower of the 1960s that stands
## over it at the far end of the second, as in Grime Street, Grimsby.
func _telephone_exchange(trnAt: Transform3D) -> void:
	# The brick block, in two arms round a yard.
	for arrArm: Array in [[Vector3(-30.0, 0.0, -27.5), Vector3(30.0, 13.0, -12.0)], [Vector3(-30.0, 0.0, -12.0), Vector3(-14.0, 13.0, 2.0)], [Vector3(14.0, 0.0, -12.0), Vector3(30.0, 8.6, 27.0)]]:
		var vc3From: Vector3 = arrArm[0]
		var vc3To: Vector3 = arrArm[1]
		_solid(trnAt, vc3From - Vector3(0.0, FLT_DEEP, 0.0), vc3To, Stuff.BRICK, COL_BRICK_DARK)
		for fltUp: float in [0.0, 8.7, 12.4]: # Cream bands.
			if fltUp + 0.5 < vc3To.y:
				_solid(trnAt, Vector3(vc3From.x - 0.12, fltUp - (0.5 if fltUp == 0.0 else 0.0), vc3From.z - 0.12), Vector3(vc3To.x + 0.12, fltUp + 0.7, vc3To.z + 0.12), Stuff.RENDER, COL_STONEWORK)
	for intFloor: int in 3:
		var fltUp: float = [1.3, 5.2, 9.6][intFloor]
		for intBay: int in 14:
			_industrial_window(_facing(trnAt, PI), Vector3(-27.9 + 4.29 * float(intBay), fltUp, 27.5))
		for intBay: int in 6:
			_industrial_window(_facing(trnAt, -PI * 0.5), Vector3(-24.9 + 4.6 * float(intBay), fltUp, 30.0))
	# The tower, and the lower wing beside it.
	_ribbed(trnAt, Rect2(-30.4, 2.0, 18.0, 13.0), 40.0)
	_ribbed(trnAt, Rect2(-29.6, 15.0, 17.2, 12.5), 38.6)
	_ribbed(trnAt, Rect2(-12.4, 8.0, 26.0, 16.0), 27.0)
	_solid(trnAt, Vector3(-29.6, 40.0, 3.0), Vector3(-14.0, 44.2, 13.0), Stuff.RENDER, COL_DARK_RED)
	_solid(trnAt, Vector3(-28.8, 38.6, 13.0), Vector3(-14.0, 41.4, 24.0), Stuff.RENDER, COL_DARK_RED)
	_solid(trnAt, Vector3(-12.4, 27.0, 9.0), Vector3(12.6, 30.2, 23.0), Stuff.RENDER, COL_DARK_RED)
	for vc3Mast: Vector3 in [Vector3(4.0, 38.0, 16.0), Vector3(-22.0, 18.5, -20.0)]:
		_solid(trnAt, Vector3(vc3Mast.x - 0.12, 12.0, vc3Mast.z - 0.12), Vector3(vc3Mast.x + 0.12, vc3Mast.y, vc3Mast.z + 0.12), Stuff.RENDER, COL_CLADDING)
		for intPanel: int in 3:
			_solid(trnAt.translated_local(Vector3(vc3Mast.x, 0.0, vc3Mast.z)) * Transform3D(Basis(Vector3.UP, TAU * float(intPanel) / 3.0), Vector3.ZERO), Vector3(-0.2, vc3Mast.y - 2.6, 0.3), Vector3(0.2, vc3Mast.y - 0.4, 0.5), Stuff.RENDER, COL_WHITE)


## A wide window of many small panes. vc3At is the middle of its foot, on the wall in front (+z).
func _industrial_window(trnAt: Transform3D, vc3At: Vector3) -> void:
	_solid(trnAt, vc3At + Vector3(-1.75, 0.0, -0.3), vc3At + Vector3(1.75, 2.7, 0.06), Stuff.RENDER, COL_STONEWORK)
	_solid(trnAt, vc3At + Vector3(-1.6, 0.15, -0.3), vc3At + Vector3(1.6, 2.55, 0.1), Stuff.RENDER, COL_WINDOW)
	for fltBar: float in [-0.55, 0.55]: # (Any finer and they flicker from afar.)
		_solid(trnAt, vc3At + Vector3(fltBar - 0.08, 0.15, 0.0), vc3At + Vector3(fltBar + 0.08, 2.55, 0.14), Stuff.RENDER, COL_WHITE)
	_solid(trnAt, vc3At + Vector3(-1.6, 1.27, 0.0), vc3At + Vector3(1.6, 1.43, 0.14), Stuff.RENDER, COL_WHITE)


## A tall block of concrete panels: a rib every few metres, a groove between the storeys, slits of windows in the ends
## that look along x, and a bare white ground floor.
func _ribbed(trnAt: Transform3D, recFoot: Rect2, fltHigh: float) -> void:
	var fltFrom: float = 3.6
	_solid(trnAt, Vector3(recFoot.position.x + 0.5, -FLT_DEEP, recFoot.position.y + 0.5), Vector3(recFoot.end.x - 0.5, fltFrom, recFoot.end.y - 0.5), Stuff.RENDER, COL_CONCRETE)
	_solid(trnAt, Vector3(recFoot.position.x, fltFrom, recFoot.position.y), Vector3(recFoot.end.x, fltHigh, recFoot.end.y), Stuff.RENDER, COL_RIBBED)
	var intStoreys: int = roundi((fltHigh - fltFrom) / 4.5)
	var fltStorey: float = (fltHigh - fltFrom) / float(intStoreys)
	for intSide: int in 4:
		var bolEnd: bool = (intSide & 1) == 1
		var fltHalf: float = (recFoot.size.y if bolEnd else recFoot.size.x) * 0.5
		var fltOut: float = (recFoot.size.x if bolEnd else recFoot.size.y) * 0.5
		var trnSide: Transform3D = _facing(trnAt.translated_local(Vector3(recFoot.get_center().x, 0.0, recFoot.get_center().y)), PI * 0.5 * float(intSide))
		var intPanels: int = maxi(roundi(fltHalf * 2.0 / 2.4), 2)
		var fltPanel: float = fltHalf * 2.0 / float(intPanels)
		for intRib: int in intPanels + 1:
			var fltX: float = clampf(float(intRib) * fltPanel - fltHalf, -fltHalf + 0.2, fltHalf - 0.2)
			_solid(trnSide, Vector3(fltX - 0.2, fltFrom, fltOut), Vector3(fltX + 0.2, fltHigh, fltOut + 0.2), Stuff.RENDER, COL_RIBBED.lightened(0.12))
		for intStorey: int in intStoreys:
			var fltUp: float = fltFrom + fltStorey * float(intStorey)
			_solid(trnSide, Vector3(-fltHalf, fltUp, fltOut), Vector3(fltHalf, fltUp + 0.4, fltOut + 0.24), Stuff.RENDER, COL_RIBBED.darkened(0.25))
			for intPanel: int in intPanels if bolEnd else 0:
				if (intPanel + 1) % 3 != 0: # In pairs.
					var fltX: float = (float(intPanel) + 0.5) * fltPanel - fltHalf
					_solid(trnSide, Vector3(fltX - 0.35, fltUp + 0.9, fltOut), Vector3(fltX + 0.35, fltUp + fltStorey - 0.5, fltOut + 0.06), Stuff.RENDER, COL_WINDOW.darkened(0.3) if (intPanel & 1) == 0 else COL_WHITE.darkened(0.2))
