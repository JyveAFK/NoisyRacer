class_name LandmarkMesh
extends RoadSideMesh
## Builds what a real place is known by from far off: the bridges its roads go over (RoadLine.vc2Bridges), and the
## models of famous buildings, such as the Grimsby Dock Tower. Same material as the rest of the roadside.
##
## Drop it in: you don't; LandmarkView uses it, and LandmarkModels, which adds those that more than one place has, and
## CastleMesh, which adds a castle, then FamousMesh and WestminsterMesh with those of central London.
## For another building of one place alone: a name for it in NoisyMapMaker's landmarks.py, and here its sort in Sort and
## ARR_KINDS, what of it is solid in DIC_SOLID, and a part of landmark().

## In the order of ARR_KINDS, what the map file calls them.
enum Sort { DOCK_TOWER, WINDMILL, WATER_TOWER, WATER_TOWER_FRAME, SAND_FORT, FOOTBALL_GROUND, TELEPHONE_EXCHANGE, SUSPENSION_BRIDGE, CASTLE_MANSION, CASTLE_GATEHOUSE, CASTLE_WALL,
	BUCKINGHAM_PALACE, VICTORIA_MEMORIAL, ADMIRALTY_ARCH, NELSONS_COLUMN, NATIONAL_GALLERY, HORSE_GUARDS, WESTMINSTER_PALACE, WESTMINSTER_ABBEY }
const ARR_KINDS: Array[String] = ["dock_tower", "windmill", "water_tower", "water_tower_frame", "sand_fort", "football_ground", "telephone_exchange", "suspension_bridge", "castle_mansion", "castle_gatehouse", "castle_wall",
	"buckingham_palace", "victoria_memorial", "admiralty_arch", "nelsons_column", "national_gallery", "horse_guards", "westminster_palace", "westminster_abbey"]
## What of each is solid for the bike, seen from above and from its middle (m).
const DIC_SOLID: Dictionary[Sort, Array] = {
	Sort.DOCK_TOWER: [Rect2(-4.7, -4.7, 9.4, 9.4)],
	Sort.WINDMILL: [Rect2(-4.2, -4.2, 8.4, 8.4)],
	Sort.WATER_TOWER: [Rect2(-4.4, -4.4, 8.8, 8.8)],
	Sort.WATER_TOWER_FRAME: [Rect2(-5.4, -5.4, 10.8, 10.8)],
	Sort.SAND_FORT: [Rect2(-14.0, -14.0, 28.0, 31.0)],
	Sort.FOOTBALL_GROUND: [Rect2(-35.0, 39.5, 61.5, 19.6), Rect2(-27.3, -54.0, 94.8, 16.8), Rect2(51.4, -37.2, 16.0, 58.7), Rect2(-73.0, -31.2, 17.2, 65.2)],
	Sort.TELEPHONE_EXCHANGE: [Rect2(-30.4, -27.5, 60.8, 55.0)],
	Sort.CASTLE_MANSION: [Rect2(-36.4, 0.0, 72.8, 17.6), Rect2(-36.4, -17.0, 21.8, 17.0), Rect2(14.6, -17.0, 21.8, 17.0), Rect2(-15.0, -5.0, 30.0, 5.0)],
	Sort.CASTLE_GATEHOUSE: [Rect2(-10.6, -8.2, 21.2, 12.8), Rect2(-19.0, -3.4, 38.0, 1.6)], # Its other walls, and those of CASTLE_WALL, are CastleMesh.walls().
	Sort.BUCKINGHAM_PALACE: [Rect2(-93.9, -56.0, 163.6, 128.4), Rect2(-108.3, -71.8, 190.9, 21.8), Rect2(69.0, 44.2, 39.2, 4.6), Rect2(-42.6, 125.4, 116.6, 1.2), Rect2(-42.6, 70.0, 1.2, 56.0), Rect2(72.8, 70.0, 1.2, 56.0)],
	Sort.VICTORIA_MEMORIAL: [Rect2(-12.5, -12.5, 25.0, 25.0), Rect2(-16.6, -7.0, 33.2, 14.0), Rect2(-7.0, -16.6, 14.0, 33.2)],
	Sort.ADMIRALTY_ARCH: [Rect2(4.9, -7.8, 1.3, 11.0), Rect2(-6.2, -7.8, 1.3, 11.0), Rect2(9.2, -9.6, 7.0, 13.8), Rect2(16.2, -13.0, 7.0, 21.0), Rect2(23.2, -22.0, 12.0, 36.0), Rect2(35.2, -14.0, 9.0, 20.0),
			Rect2(-16.2, -12.0, 7.0, 18.0), Rect2(-22.0, -20.0, 5.8, 36.0), Rect2(-34.0, -26.0, 12.0, 48.0), Rect2(-45.0, -6.0, 11.0, 24.0)],
	Sort.NELSONS_COLUMN: [Rect2(-9.0, -9.0, 18.0, 18.0), Rect2(-12.8, -12.8, 6.0, 6.0), Rect2(6.8, -12.8, 6.0, 6.0), Rect2(-12.8, 6.8, 6.0, 6.0), Rect2(6.8, 6.8, 6.0, 6.0)],
	Sort.NATIONAL_GALLERY: [Rect2(-74.8, -39.1, 142.0, 63.8), Rect2(-83.6, -81.8, 44.4, 42.7), Rect2(-39.2, -52.0, 43.0, 13.0), Rect2(-20.6, 24.7, 33.1, 10.3), Rect2(-60.4, 24.0, 112.8, 3.0)],
	Sort.HORSE_GUARDS: [Rect2(-46.8, -11.0, 93.6, 27.2), Rect2(-41.4, 16.2, 26.2, 21.4), Rect2(15.2, 16.2, 26.2, 21.4), Rect2(-15.4, 33.6, 8.7, 3.8), Rect2(6.7, 33.6, 8.7, 3.8)],
	Sort.WESTMINSTER_PALACE: [Rect2(-136.6, -4.0, 267.4, 55.0), Rect2(-137.6, -48.0, 24.0, 44.0), Rect2(-115.4, -46.0, 107.4, 42.0), Rect2(-8.0, -79.0, 15.0, 75.0), Rect2(6.0, -73.0, 82.0, 69.0), Rect2(88.0, -20.0, 49.0, 16.0), Rect2(136.4, -22.1, 14.1, 14.1)],
	Sort.WESTMINSTER_ABBEY: [Rect2(-78.0, -16.8, 158.0, 33.6), Rect2(-9.2, -35.5, 28.0, 71.0), Rect2(15.0, 15.0, 22.0, 36.0), Rect2(17.0, -74.5, 9.6, 30.0), Rect2(26.0, -70.0, 37.5, 25.0), Rect2(18.0, -20.0, 18.0, 40.0)],
}

const COL_CONCRETE: Color = Color(0.6, 0.59, 0.55)
const COL_SHADED: Color = Color(0.42, 0.41, 0.39)
const COL_DARK: Color = Color(0.09, 0.075, 0.07)
const COL_IRON: Color = Color(0.1, 0.12, 0.13)
const COL_BRICK: Color = Color(0.66, 0.33, 0.24)
const COL_BRICK_DARK: Color = Color(0.45, 0.2, 0.15)

## A bridge: from the road down to the underside of its edge beams, and of what is between them (m).
const FLT_BEAM: float = 1.35
const FLT_SLAB: float = 0.95
## Its piers are about so far apart, and so far from its ends, which rest on banks (m). They go down into the ground.
const FLT_PIERS: float = 24.0
const FLT_PIER_DEEP: float = 11.0
const FLT_PIER: float = 0.55
## A long bridge is made in pieces of about this length (m).
const FLT_PIECE: float = 400.0
## A high one, more than this over the ground, has fewer and thicker piers.
const FLT_TALL: float = 15.0
const FLT_PIERS_TALL: float = 48.0
const FLT_PIER_TALL: float = 1.1
## A pier stays this far from the tarmac of a road below, and moves along by so much to do so (m).
const FLT_PIER_CLEAR: float = 2.0
const ARR_MOVES: Array[float] = [0.0, 8.0, -8.0, 16.0, -16.0]

## Heights of the Dock Tower over the quay, measured off a photo of its 94 metres; its width is from the plans (m).
const FLT_TOWER_FOOT: float = 8.0
const FLT_TOWER_HALF: float = 4.27
const FLT_TOWER_HALF_TOP: float = 3.96
const FLT_TOWER_SHAFT: float = 62.0


# ---------------------------------------------------------------- bridges

## The pieces a bridge is made in: from and to (m), and whether each is its first or last one.
static func pieces(vc2Bridge: Vector2) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	var intPieces: int = maxi(roundi((vc2Bridge.y - vc2Bridge.x) / FLT_PIECE), 1)
	for intPiece: int in intPieces:
		vc2Out.append(Vector2(lerpf(vc2Bridge.x, vc2Bridge.y, float(intPiece) / float(intPieces)), lerpf(vc2Bridge.x, vc2Bridge.y, float(intPiece + 1) / float(intPieces))))
	return vc2Out


## One piece of a road's bridge (all of a short one): parapets with a rail, beams, the slab and its piers. vc3Middle says
## where the mesh belongs. calLand gives the height of the ground (x and z in the world); calFree says whether a pier may stand at a place.
func bridge(objRoad: RoadLine, vc2Bridge: Vector2, vc2Piece: Vector2, calLand: Callable, calFree: Callable) -> Array:
	_objRoad = objRoad
	vc3Middle = objRoad.at((vc2Piece.x + vc2Piece.y) * 0.5).round()
	var fltFrom: float = maxf(vc2Piece.x - (RoadSides.FLT_PARAPET_MORE if vc2Piece.x == vc2Bridge.x else 0.0), 0.0)
	var fltTo: float = minf(vc2Piece.y + (RoadSides.FLT_PARAPET_MORE if vc2Piece.y == vc2Bridge.y else 0.0), objRoad.length())
	var fltIn: float = RoadSides.FLT_PARAPET
	var fltOut: float = fltIn + RoadSides.FLT_PARAPET_WIDE
	for fltSide: float in [-1.0, 1.0]:
		var objRun: RoadSides.Run = RoadSides.Run.new()
		objRun.fltSide = fltSide
		var vc2Stands: Vector2 = objRoad.parapet(vc2Bridge, fltSide)
		vc2Stands = Vector2(vc2Stands.x if vc2Piece.x == vc2Bridge.x else vc2Piece.x, vc2Stands.y if vc2Piece.y == vc2Bridge.y else vc2Piece.y)
		objRun.fltFrom = vc2Stands.x
		objRun.fltTo = vc2Stands.y
		_colTint = COL_CONCRETE
		# From the tarmac out, over the wall, and down the outside to the underside of the beam.
		_strip(objRun, vc2Stands.x, vc2Stands.y, [[-0.05, -0.12], [0.0, 0.05], [fltIn, 0.05], [fltIn, 0.72], [fltOut, 0.72], [fltOut, -0.35], [fltOut + 0.12, -0.35], [fltOut + 0.12, -FLT_BEAM], [fltOut - 0.6, -FLT_BEAM], [fltOut - 0.6, -FLT_SLAB]], Stuff.RENDER, 0.0, 0.0)
		_colTint = Color.BLACK
		_rail(objRun, vc2Stands.x, vc2Stands.y, fltIn + 0.1, RoadSides.FLT_PARAPET_HIGH - 0.08, 0.08, Stuff.METAL)
		for fltAt: float in _every(objRun, vc2Stands.x, vc2Stands.y, 2.5):
			_box(objRun, fltAt, fltIn + 0.14, 0.7, Vector3(0.07, 0.4, 0.07), Stuff.METAL)
	_underside(fltFrom, fltTo, fltOut - 0.6)
	var vc3Low: Vector3 = objRoad.at((vc2Piece.x + vc2Piece.y) * 0.5)
	var bolTall: bool = vc3Low.y - float(calLand.call(vc3Low.x, vc3Low.z)) > FLT_TALL
	var intSpans: int = maxi(roundi((vc2Piece.y - vc2Piece.x) / (FLT_PIERS_TALL if bolTall else FLT_PIERS)), 2)
	for intPier: int in range(1 if vc2Piece.x == vc2Bridge.x else 0, intSpans): # (Where two pieces meet the later one has it.)
		var fltPier: float = lerpf(vc2Piece.x, vc2Piece.y, float(intPier) / float(intSpans))
		for fltMove: float in ARR_MOVES:
			var fltAt: float = clampf(fltPier + fltMove, vc2Bridge.x, vc2Bridge.y)
			var vc3At: Vector3 = objRoad.at(fltAt)
			if bool(calFree.call(vc3At, objRoad.half(fltAt))):
				_pier(fltAt, maxf(vc3At.y - float(calLand.call(vc3At.x, vc3At.z)) + 3.0, FLT_PIER_DEEP), FLT_PIER_TALL if bolTall else FLT_PIER)
				break
	_colTint = Color.BLACK
	return _arrays()


## The slab as seen from below.
func _underside(fltFrom: float, fltTo: float, fltOut: float) -> void:
	_colTint = COL_SHADED
	var fltCuts: PackedFloat32Array = _cuts(fltFrom, fltTo, _objRoad.fltStep)
	for intCut: int in fltCuts.size() - 1:
		var fltA: float = fltCuts[intCut]
		var fltB: float = fltCuts[intCut + 1]
		var vc3A: Vector3 = _place(-1.0, fltA, fltOut, -FLT_SLAB)
		_quad(vc3A, _place(-1.0, fltB, fltOut, -FLT_SLAB), _place(1.0, fltB, fltOut, -FLT_SLAB), _place(1.0, fltA, fltOut, -FLT_SLAB),
				Vector2(fltA, 0.0), Vector2(fltB, 10.0), Stuff.RENDER, false, Vector3.ZERO, Vector3.DOWN)


## A row of columns under a beam right across, down to fltDeep below the road.
func _pier(fltAlong: float, fltDeep: float, fltThick: float) -> void:
	var vc3Left: Vector3 = _place(-1.0, fltAlong, 0.0, 0.0)
	var vc3Right: Vector3 = _place(1.0, fltAlong, 0.0, 0.0)
	var vc3Across: Vector3 = (vc3Right - vc3Left).normalized()
	var fltWide: float = vc3Left.distance_to(vc3Right)
	var trnPier: Transform3D = Transform3D(Basis(vc3Across, Vector3.UP, vc3Across.cross(Vector3.UP)), (vc3Left + vc3Right) * 0.5)
	_colTint = COL_CONCRETE
	_block(trnPier, Vector3(0.0, -FLT_BEAM - 0.75, 0.0), Vector3(fltWide * 0.5 + 0.2, 0.85, fltThick + 0.15), Vector3(fltWide * 0.5 + 0.2, 0.0, fltThick + 0.15), Stuff.RENDER)
	var intColumns: int = maxi(roundi(fltWide / (5.0 if fltThick == FLT_PIER else 9.0)), 2)
	for intColumn: int in intColumns:
		var fltX: float = ((float(intColumn) + 0.5) / float(intColumns) - 0.5) * fltWide
		_block(trnPier, Vector3(fltX, -fltDeep, 0.0), Vector3(fltThick, fltDeep - FLT_BEAM - 0.7, fltThick), Vector3(fltThick, 0.0, fltThick), Stuff.RENDER)


# ---------------------------------------------------------------- buildings

## What of a landmark is solid: see DIC_SOLID. Nothing of one that is not known.
static func solids(strKind: String) -> Array[Rect2]:
	var arrOut: Array[Rect2] = []
	arrOut.assign(DIC_SOLID.get(ARR_KINDS.find(strKind), []))
	return arrOut


## The same for a landmark from PlaceMap.arrLandmarks: the map file may have a model of its own for it (MapModelMesh).
static func solids_of(dicOne: Dictionary) -> Array[Rect2]:
	return (dicOne.model as MapModelMesh.Model).recSolids if dicOne.has("model") else solids(str(dicOne.kind))


## A famous building, with its foot on the ground at vc3At, turned as houses are. Empty for one that is not known.
func landmark(strKind: String, vc3At: Vector3, fltTurn: float) -> Array:
	vc3Middle = vc3At
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP, fltTurn), Vector3.ZERO)
	match ARR_KINDS.find(strKind):
		Sort.DOCK_TOWER:
			_dock_tower(trnAt)
	_colTint = Color.BLACK
	return _arrays()


## Grimsby Dock Tower, 1852: a brick shaft 94 m high, after the Torre del Mangia in Siena.
func _dock_tower(trnAt: Transform3D) -> void:
	# The quay under it.
	_colTint = Color.BLACK
	_block(trnAt, Vector3(0.0, -FLT_TOWER_FOOT, 0.0), Vector3(6.2, FLT_TOWER_FOOT + 0.3, 6.2), Vector3(6.0, 0.0, 6.0), Stuff.STONE)
	_colTint = COL_BRICK
	_block(trnAt, Vector3(0.0, 0.3, 0.0), Vector3(FLT_TOWER_HALF + 0.25, 1.2, FLT_TOWER_HALF + 0.25), Vector3(FLT_TOWER_HALF + 0.12, 0.0, FLT_TOWER_HALF + 0.12), Stuff.BRICK)
	_block(trnAt, Vector3(0.0, 1.5, 0.0), Vector3(FLT_TOWER_HALF, FLT_TOWER_SHAFT - 1.5, FLT_TOWER_HALF), Vector3(FLT_TOWER_HALF_TOP, 0.0, FLT_TOWER_HALF_TOP), Stuff.BRICK)
	for intFace: int in 4:
		var trnFace: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, float(intFace) * PI * 0.5), Vector3.ZERO)
		for fltUp: float in [8.6, 18.7, 28.5, 38.3, 47.9, 57.3]:
			for fltAcross: float in [-2.05, 0.0, 2.05]:
				_slit(trnFace, fltAcross, fltUp, Vector2(0.62, 2.2), _shaft_half(fltUp + 1.1))
	# The door, in a tall frame.
	_colTint = COL_BRICK_DARK
	_block(trnAt, Vector3(1.7, 0.3, FLT_TOWER_HALF + 0.1), Vector3(1.55, 7.0, 0.3), Vector3(1.55, 0.0, 0.3), Stuff.BRICK)
	_colTint = COL_DARK
	_block(trnAt, Vector3(1.7, 0.3, FLT_TOWER_HALF + 0.3), Vector3(0.95, 3.4, 0.14), Vector3(0.95, 0.0, 0.14), Stuff.RENDER)
	# The big gallery, 200 feet up, then the small stage with one of its own.
	_gallery(trnAt, FLT_TOWER_SHAFT, FLT_TOWER_HALF_TOP, 4.95, 5.0, 4.7)
	_colTint = COL_BRICK
	_block(trnAt, Vector3(0.0, 70.6, 0.0), Vector3(2.35, 6.7, 2.35), Vector3(2.2, 0.0, 2.2), Stuff.BRICK)
	for intFace: int in 4:
		var trnFace: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, float(intFace) * PI * 0.5), Vector3.ZERO)
		for fltAcross: float in [-0.8, 0.8]:
			_slit(trnFace, fltAcross, 73.2, Vector2(0.5, 1.9), 2.3)
	_gallery(trnAt, 77.3, 2.2, 2.85, 2.5, 2.4)
	_colTint = COL_BRICK
	_block(trnAt, Vector3(0.0, 81.4, 0.0), Vector3(1.6, 2.9, 1.6), Vector3(1.45, 0.0, 1.45), Stuff.BRICK)
	# The iron lantern and its spire.
	_colTint = COL_IRON
	_ring(trnAt, 84.3, 1.75, 84.6, 1.75)
	_ring(trnAt, 84.6, 1.75, 84.6, 0.0)
	_ring(trnAt, 84.3, 0.0, 84.3, 1.75)
	for intPost: int in 8:
		var fltTurn: float = TAU * float(intPost) / 8.0
		_block(trnAt, Vector3(cos(fltTurn) * 1.45, 84.6, sin(fltTurn) * 1.45), Vector3(0.11, 3.6, 0.11), Vector3(0.11, 0.0, 0.11), Stuff.RENDER)
	_ring(trnAt, 84.6, 0.7, 88.2, 0.7) # What is inside it.
	_ring(trnAt, 88.2, 1.75, 88.5, 1.8)
	_ring(trnAt, 88.2, 0.0, 88.2, 1.75)
	_ring(trnAt, 88.5, 1.8, 93.2, 0.14)
	_ring(trnAt, 93.2, 0.14, 94.8, 0.05)
	_ring(trnAt, 93.0, 0.3, 93.4, 0.3)


## Half the width of the Dock Tower's shaft this high up (m).
static func _shaft_half(fltUp: float) -> float:
	return lerpf(FLT_TOWER_HALF, FLT_TOWER_HALF_TOP, clampf((fltUp - 1.5) / (FLT_TOWER_SHAFT - 1.5), 0.0, 1.0))


## A narrow window: dark, in a frame of darker brick. trnFace has the wall in front (+z).
func _slit(trnFace: Transform3D, fltAcross: float, fltUp: float, vc2Size: Vector2, fltWall: float) -> void:
	_colTint = COL_BRICK_DARK
	_block(trnFace, Vector3(fltAcross, fltUp - 0.2, fltWall), Vector3(vc2Size.x * 0.5 + 0.12, 0.2, 0.16), Vector3(vc2Size.x * 0.5 + 0.12, 0.0, 0.16), Stuff.BRICK)
	_colTint = COL_DARK
	_block(trnFace, Vector3(fltAcross, fltUp, fltWall), Vector3(vc2Size.x * 0.5, vc2Size.y, 0.05), Vector3(vc2Size.x * 0.5, 0.0, 0.05), Stuff.RENDER)


## A gallery that stands out from the shaft on corbels, with arches between them, up to fltWall over those.
func _gallery(trnAt: Transform3D, fltUp: float, fltFrom: float, fltTo: float, fltCorbels: float, fltWall: float) -> void:
	var intCorbels: int = 6
	var fltThick: float = fltTo * 2.0 / 15.0
	_colTint = COL_DARK # In the shade behind the arches.
	_block(trnAt, Vector3(0.0, fltUp, 0.0), Vector3(fltFrom, fltCorbels, fltFrom), Vector3(fltFrom, 0.0, fltFrom), Stuff.RENDER)
	_colTint = COL_BRICK
	for intFace: int in 4:
		var trnFace: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, float(intFace) * PI * 0.5), Vector3.ZERO)
		for intCorbel: int in intCorbels:
			var fltAcross: float = (float(intCorbel) / float(intCorbels - 1) * 2.0 - 1.0) * (fltFrom - fltThick * 0.5)
			var fltOver: float = (float(intCorbel) / float(intCorbels - 1) * 2.0 - 1.0) * (fltTo - fltThick * 0.5)
			_corbel(trnFace, Vector2(fltAcross, fltOver), fltThick * 0.5, Vector2(fltUp, fltUp + fltCorbels), Vector2(fltFrom, fltTo))
			if intCorbel == 0:
				continue
			# The arch from the last one to this.
			var fltLast: float = (float(intCorbel - 1) / float(intCorbels - 1) * 2.0 - 1.0) * (fltTo - fltThick * 0.5) + fltThick * 0.5
			var fltNext: float = fltOver - fltThick * 0.5
			var fltRound: float = (fltNext - fltLast) * 0.5
			for intPart: int in 6:
				var vc2A: Vector2 = Vector2(fltLast + fltRound - cos(PI * float(intPart) / 6.0) * fltRound, sin(PI * float(intPart) / 6.0) * fltRound)
				var vc2B: Vector2 = Vector2(fltLast + fltRound - cos(PI * float(intPart + 1) / 6.0) * fltRound, sin(PI * float(intPart + 1) / 6.0) * fltRound)
				var fltTop: float = fltUp + fltCorbels
				var fltSpring: float = fltTop - fltRound - 0.1
				_quad(trnFace * Vector3(vc2A.x, fltSpring + vc2A.y, fltTo), trnFace * Vector3(vc2B.x, fltSpring + vc2B.y, fltTo), trnFace * Vector3(vc2B.x, fltTop, fltTo), trnFace * Vector3(vc2A.x, fltTop, fltTo),
						Vector2(vc2A.x, fltTop - 1.0), Vector2(vc2B.x, fltTop), Stuff.BRICK, false, Vector3.ZERO, trnFace.basis.z)
				_quad(trnFace * Vector3(vc2A.x, fltSpring + vc2A.y, fltTo), trnFace * Vector3(vc2B.x, fltSpring + vc2B.y, fltTo), trnFace * Vector3(vc2B.x, fltSpring + vc2B.y, fltFrom), trnFace * Vector3(vc2A.x, fltSpring + vc2A.y, fltFrom),
						Vector2(vc2A.x, 0.0), Vector2(vc2B.x, 1.0), Stuff.BRICK, false, Vector3.ZERO, Vector3.DOWN)
	# The wall on top, with a ledge, and higher at its corners.
	var fltFoot: float = fltUp + fltCorbels
	_block(trnAt, Vector3(0.0, fltFoot, 0.0), Vector3(fltTo, fltWall, fltTo), Vector3(fltTo * 1.01, 0.0, fltTo * 1.01), Stuff.BRICK)
	_block(trnAt, Vector3(0.0, fltFoot + fltWall - 0.55, 0.0), Vector3(fltTo + 0.14, 0.3, fltTo + 0.14), Vector3(fltTo + 0.14, 0.0, fltTo + 0.14), Stuff.BRICK)
	var fltCorner: float = fltTo * 0.12
	for vc2Corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		_block(trnAt, Vector3(vc2Corner.x * (fltTo - fltCorner), fltFoot + fltWall, vc2Corner.y * (fltTo - fltCorner)), Vector3(fltCorner, fltTo * 0.13, fltCorner), Vector3(fltCorner * 0.8, 0.0, fltCorner * 0.8), Stuff.BRICK)


## One of the stones that carry a gallery: it leans out as it goes up. vc2Across is where it stands at its foot and top.
func _corbel(trnFace: Transform3D, vc2Across: Vector2, fltHalf: float, vc2Up: Vector2, vc2Out: Vector2) -> void:
	var vc3Foot: Vector3 = Vector3(vc2Across.x, vc2Up.x, vc2Out.x)
	var vc3Top: Vector3 = Vector3(vc2Across.y, vc2Up.y, vc2Out.y)
	var vc3Back: Vector3 = Vector3(vc2Across.y, vc2Up.y, vc2Out.x)
	var vc3Half: Vector3 = Vector3(fltHalf, 0.0, 0.0)
	var fltLong: float = vc2Up.y - vc2Up.x
	_quad(trnFace * (vc3Foot - vc3Half), trnFace * (vc3Foot + vc3Half), trnFace * (vc3Top + vc3Half), trnFace * (vc3Top - vc3Half), Vector2(0.0, vc2Up.x), Vector2(fltHalf * 2.0, vc2Up.y), Stuff.BRICK, false, Vector3.ZERO, trnFace.basis.z)
	for fltSide: float in [-1.0, 1.0]:
		_quad(trnFace * (vc3Foot + vc3Half * fltSide), trnFace * (vc3Foot + vc3Half * fltSide), trnFace * (vc3Top + vc3Half * fltSide), trnFace * (vc3Back + vc3Half * fltSide), Vector2(0.0, 0.0), Vector2(1.0, fltLong), Stuff.BRICK, false, Vector3.ZERO, trnFace.basis.x * fltSide)


## A block standing on vc3Foot: half as wide and deep, and as high, as vc3Size; at its top half as wide and deep as vc3Top.
func _block(trnAt: Transform3D, vc3Foot: Vector3, vc3Size: Vector3, vc3Top: Vector3, intStuff: Stuff) -> void:
	var vc3Corners: PackedVector3Array = PackedVector3Array()
	for vc2Corner: Vector2 in [Vector2(-1.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, -1.0), Vector2(-1.0, -1.0)]:
		vc3Corners.append(trnAt * (vc3Foot + Vector3(vc2Corner.x * vc3Size.x, 0.0, vc2Corner.y * vc3Size.z)))
	for vc2Corner: Vector2 in [Vector2(-1.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, -1.0), Vector2(-1.0, -1.0)]:
		vc3Corners.append(trnAt * (vc3Foot + Vector3(vc2Corner.x * vc3Top.x, vc3Size.y, vc2Corner.y * vc3Top.z)))
	for intSide: int in 4:
		var intNext: int = (intSide + 1) % 4
		var fltWide: float = vc3Corners[intSide].distance_to(vc3Corners[intNext])
		_quad(vc3Corners[intSide], vc3Corners[intNext], vc3Corners[intNext + 4], vc3Corners[intSide + 4], Vector2(-fltWide * 0.5, vc3Foot.y), Vector2(fltWide * 0.5, vc3Foot.y + vc3Size.y), intStuff, false, Vector3.ZERO, vc3Corners[intSide] + vc3Corners[intNext] - vc3Corners[(intNext + 1) % 4] - vc3Corners[(intSide + 3) % 4])
	_quad(vc3Corners[4], vc3Corners[5], vc3Corners[6], vc3Corners[7], Vector2.ZERO, Vector2(vc3Top.x, vc3Top.z) * 2.0, intStuff, false, Vector3.ZERO, Vector3.UP)
	_quad(vc3Corners[0], vc3Corners[1], vc3Corners[2], vc3Corners[3], Vector2.ZERO, Vector2(vc3Size.x, vc3Size.z) * 2.0, intStuff, false, Vector3.ZERO, Vector3.DOWN)


## Between two circles round the middle, one over the other: how high and how wide each is. Level ones close a shape.
func _ring(trnAt: Transform3D, fltUpA: float, fltWideA: float, fltUpB: float, fltWideB: float) -> void:
	for intPart: int in 8:
		var vc3A: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(intPart) / 8.0)
		var vc3B: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(intPart + 1) / 8.0)
		var vc3Out: Vector3 = vc3A + vc3B
		if is_equal_approx(fltUpA, fltUpB):
			vc3Out = Vector3.UP if fltWideA > fltWideB else Vector3.DOWN
		var vc3UpA: Vector3 = Vector3(0.0, fltUpA, 0.0)
		var vc3UpB: Vector3 = Vector3(0.0, fltUpB, 0.0)
		_quad(trnAt * (vc3A * fltWideA + vc3UpA), trnAt * (vc3B * fltWideA + vc3UpA), trnAt * (vc3B * fltWideB + vc3UpB), trnAt * (vc3A * fltWideB + vc3UpB), Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis * vc3Out)
