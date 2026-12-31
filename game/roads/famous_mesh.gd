class_name FamousMesh
extends CastleMesh
## Builds famous old buildings of central London: Buckingham Palace with the Victoria Memorial before it, Admiralty Arch,
## Nelson's Column, the National Gallery and Horse Guards. Their outlines and heights are from the map data, rounded; the
## windows are painted on by the shader (Stuff.OLD_FRONT), so that a whole palace is only some thousand triangles.
## WestminsterMesh adds the Houses of Parliament and the Abbey.
##
## Drop it in: you don't; LandmarkView uses it. Where they stand is up to NoisyMapMaker (famous.py there).
## For another one: its sort in LandmarkMesh, what of it is solid in DIC_SOLID there, and a part of landmark() here, made of
## _walls() (an outline with its storeys), _band() (cornices), _gable(), _column() and so on.

## How a storey looks: road_side.gdshader paints it. ARCHES have round heads, GOTHIC pointed ones, PANELS are wide windows
## with carving below, SMALL is for attics, COURSES for ground floors of big stones, BLIND has panels but no windows.
enum Style { SASHES, ARCHES, GOTHIC, PANELS, SMALL, COURSES, BLIND }

const COL_PORTLAND: Color = Color(0.83, 0.81, 0.75)
const COL_BATH: Color = Color(0.78, 0.73, 0.62)
const COL_PALE_LEAD: Color = Color(0.46, 0.49, 0.51)
const COL_LEAD_ROOF: Color = Color(0.36, 0.38, 0.4)
const COL_GRANITE: Color = Color(0.5, 0.49, 0.47)
const COL_LION: Color = Color(0.13, 0.13, 0.12)
const COL_GILT: Color = Color(0.92, 0.66, 0.16)
const COL_DOOR: Color = Color(0.1, 0.1, 0.1)
const COL_FORECOURT: Color = Color(0.56, 0.47, 0.42)
const COL_POLE: Color = Color(0.88, 0.88, 0.86)
## How far their walls go into the ground, for one that slopes (m).
const FLT_FOOTING: float = 7.0
## A Union Flag over a roof (m).
const VC2_BIG_FLAG: Vector2 = Vector2(5.4, 2.9)

## Half the opening of Admiralty Arch that the road goes through, how thick the piers beside it are, and half of the two for
## those on foot (m). The Mall's tarmac is 7.5 m wide.
const FLT_GATEWAY: float = 4.9
const FLT_GATE_PIER: float = 1.3
const FLT_FOOT_GATE: float = 1.5


func landmark(strKind: String, vc3At: Vector3, fltTurn: float) -> Array:
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP, fltTurn), Vector3.ZERO)
	vc3Middle = vc3At
	match ARR_KINDS.find(strKind):
		Sort.BUCKINGHAM_PALACE:
			_palace(trnAt)
		Sort.VICTORIA_MEMORIAL:
			_memorial(trnAt)
		Sort.ADMIRALTY_ARCH:
			_admiralty_arch(trnAt)
		Sort.NELSONS_COLUMN:
			_nelson(trnAt)
		Sort.NATIONAL_GALLERY:
			_gallery_of_art(trnAt)
		Sort.HORSE_GUARDS:
			_horse_guards(trnAt)
		_:
			return super.landmark(strKind, vc3At, fltTurn)
	_colTint = Color.BLACK
	return _arrays()


# ---------------------------------------------------------------- what they are made of

static func _corners(recFoot: Rect2) -> PackedVector2Array:
	return PackedVector2Array([recFoot.position, Vector2(recFoot.end.x, recFoot.position.y), recFoot.end, Vector2(recFoot.position.x, recFoot.end.y)])


## Eight sides round a middle.
static func _eight(vc2At: Vector2, fltWide: float) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	for intCorner: int in 8:
		vc2Out.append(vc2At + Vector2.RIGHT.rotated(TAU * (float(intCorner) + 0.5) / 8.0) * fltWide)
	return vc2Out


## Walls round an outline (x and z) from one height to another, with a flat top. Each of arrStoreys is Vector4(foot, top, its
## Style, about how wide a bay is); what is between them stays plain, and so do walls narrower than most of a bay.
func _walls(trnAt: Transform3D, vc2Outline: PackedVector2Array, fltFrom: float, fltTo: float, colWall: Color, arrStoreys: Array[Vector4] = [], colTop: Color = COL_LEAD_ROOF) -> void:
	var fltWay: float = -1.0 if Geometry2D.is_polygon_clockwise(vc2Outline) else 1.0
	_colTint = colWall
	for intSide: int in vc2Outline.size():
		var vc2A: Vector2 = vc2Outline[intSide]
		var vc2B: Vector2 = vc2Outline[(intSide + 1) % vc2Outline.size()]
		var fltLong: float = vc2A.distance_to(vc2B)
		var vc2Off: Vector2 = (vc2B - vc2A).orthogonal() * fltWay
		var vc3Out: Vector3 = trnAt.basis * Vector3(vc2Off.x, 0.0, vc2Off.y)
		var fltDone: float = fltFrom
		for vc4Storey: Vector4 in arrStoreys:
			if fltLong < vc4Storey.w * 0.7:
				continue
			_wall_part(trnAt, vc2A, vc2B, Vector2(fltDone, vc4Storey.x), Vector2(0.0, fltDone), Vector2(fltLong, vc4Storey.x), Stuff.RENDER, vc3Out)
			var fltBays: float = maxf(roundf(fltLong / vc4Storey.w), 1.0)
			_wall_part(trnAt, vc2A, vc2B, Vector2(vc4Storey.x, vc4Storey.y), Vector2(0.0, vc4Storey.z + 0.004), Vector2(fltBays, vc4Storey.z + 0.996), Stuff.OLD_FRONT, vc3Out)
			fltDone = vc4Storey.y
		_wall_part(trnAt, vc2A, vc2B, Vector2(fltDone, fltTo), Vector2(0.0, fltDone), Vector2(fltLong, fltTo), Stuff.RENDER, vc3Out)
	_lid(trnAt, vc2Outline, fltTo, colTop, true)


func _wall_part(trnAt: Transform3D, vc2A: Vector2, vc2B: Vector2, vc2Up: Vector2, vc2From: Vector2, vc2To: Vector2, intStuff: Stuff, vc3Out: Vector3) -> void:
	if vc2Up.y - vc2Up.x < 0.01:
		return
	_quad(trnAt * Vector3(vc2A.x, vc2Up.x, vc2A.y), trnAt * Vector3(vc2B.x, vc2Up.x, vc2B.y), trnAt * Vector3(vc2B.x, vc2Up.y, vc2B.y), trnAt * Vector3(vc2A.x, vc2Up.y, vc2A.y), vc2From, vc2To, intStuff, false, Vector3.ZERO, vc3Out)


## What closes an outline, seen from above or from below.
func _lid(trnAt: Transform3D, vc2Outline: PackedVector2Array, fltUp: float, colLid: Color, bolUp: bool) -> void:
	_colTint = colLid
	var intCorners: PackedInt32Array = Geometry2D.triangulate_polygon(vc2Outline)
	for intFirst: int in range(0, intCorners.size(), 3):
		var vc3Three: PackedVector3Array = PackedVector3Array()
		for intOne: int in 3:
			var vc2At: Vector2 = vc2Outline[intCorners[intFirst + intOne]]
			vc3Three.append(trnAt * Vector3(vc2At.x, fltUp, vc2At.y))
		_triangle(vc3Three[0], vc3Three[1], vc3Three[2], Stuff.RENDER, ((vc3Three[1] - vc3Three[0]).cross(vc3Three[2] - vc3Three[0]).y > 0.0) == bolUp)


## A cornice or course of stones that stands out by fltOut all round.
func _band(trnAt: Transform3D, vc2Outline: PackedVector2Array, fltFrom: float, fltTo: float, fltOut: float, colBand: Color) -> void:
	for vc2Wider: PackedVector2Array in Geometry2D.offset_polygon(vc2Outline, fltOut, Geometry2D.JOIN_MITER):
		_walls(trnAt, vc2Wider, fltFrom, fltTo, colBand, [], colBand)
		_lid(trnAt, vc2Wider, fltFrom, colBand.darkened(0.2), false)


## A cornice, and a parapet over it.
func _crown(trnAt: Transform3D, vc2Outline: PackedVector2Array, fltUp: float, fltHigh: float, colStone: Color) -> void:
	_band(trnAt, vc2Outline, fltUp, fltUp + 0.7, 0.8, colStone.lightened(0.1))
	_band(trnAt, vc2Outline, fltUp + 0.7, fltUp + 0.7 + fltHigh, 0.12, colStone)


## A roof with a ridge along x, or along z, between its two gables; as a pediment those are of the wall's stone.
func _gable(trnAt: Transform3D, recFoot: Rect2, fltFoot: float, fltTop: float, bolAlongX: bool, colRoof: Color, colEnds: Color) -> void:
	var trnHere: Transform3D = trnAt.translated_local(Vector3(recFoot.get_center().x, 0.0, recFoot.get_center().y))
	var vc2Half: Vector2 = recFoot.size * 0.5
	if not bolAlongX:
		trnHere = _facing(trnHere, PI * 0.5)
		vc2Half = Vector2(vc2Half.y, vc2Half.x)
	for fltSide: float in [-1.0, 1.0]:
		_colTint = colRoof
		_quad(trnHere * Vector3(-vc2Half.x, fltFoot, vc2Half.y * fltSide), trnHere * Vector3(vc2Half.x, fltFoot, vc2Half.y * fltSide), trnHere * Vector3(vc2Half.x, fltTop, 0.0), trnHere * Vector3(-vc2Half.x, fltTop, 0.0),
				Vector2.ZERO, Vector2(vc2Half.x * 2.0, vc2Half.y), Stuff.RENDER, false, Vector3.ZERO, trnHere.basis * Vector3(0.0, vc2Half.y, (fltTop - fltFoot) * fltSide))
		_colTint = colEnds
		var vc3Top: Vector3 = trnHere * Vector3(vc2Half.x * fltSide, fltTop, 0.0)
		_quad(trnHere * Vector3(vc2Half.x * fltSide, fltFoot, -vc2Half.y), trnHere * Vector3(vc2Half.x * fltSide, fltFoot, vc2Half.y), vc3Top, vc3Top,
				Vector2.ZERO, Vector2(vc2Half.y * 2.0, fltTop - fltFoot), Stuff.RENDER, false, Vector3.ZERO, trnHere.basis.x * fltSide)


## A roof that slopes in from all four sides by fltIn.
func _hipped(trnAt: Transform3D, recFoot: Rect2, fltFoot: float, fltTop: float, fltIn: float, colRoof: Color) -> void:
	_colTint = colRoof
	var vc2Half: Vector2 = recFoot.size * 0.5
	_block(trnAt, Vector3(recFoot.get_center().x, fltFoot, recFoot.get_center().y), Vector3(vc2Half.x, fltTop - fltFoot, vc2Half.y), Vector3(maxf(vc2Half.x - fltIn, 0.05), 0.0, maxf(vc2Half.y - fltIn, 0.05)), Stuff.RENDER)


## A round column with its foot and its capital.
func _column(trnAt: Transform3D, vc2At: Vector2, fltWide: float, fltFrom: float, fltTo: float, colStone: Color, intSides: int = 8) -> void:
	var fltHead: float = fltWide * 1.9
	_turned(trnAt.translated_local(Vector3(vc2At.x, 0.0, vc2At.y)), PackedVector2Array([Vector2(fltWide * 1.35, fltFrom), Vector2(fltWide * 1.3, fltFrom + fltWide * 0.5), Vector2(fltWide, fltFrom + fltWide * 0.6),
			Vector2(fltWide * 0.86, fltTo - fltHead), Vector2(fltWide * 1.4, fltTo - fltWide * 0.2), Vector2(fltWide * 1.4, fltTo)]), intSides, Stuff.RENDER, colStone)


## A square stone post with a point on it, as on Gothic roofs.
func _pinnacle(trnAt: Transform3D, vc2At: Vector2, fltHalf: float, fltFrom: float, fltPoint: float, fltTop: float, colStone: Color) -> void:
	_colTint = colStone
	_block(trnAt, Vector3(vc2At.x, fltFrom, vc2At.y), Vector3(fltHalf, fltPoint - fltFrom, fltHalf), Vector3(fltHalf, 0.0, fltHalf), Stuff.RENDER)
	_block(trnAt, Vector3(vc2At.x, fltPoint, vc2At.y), Vector3(fltHalf * 1.25, fltTop - fltPoint, fltHalf * 1.25), Vector3(0.05, 0.0, 0.05), Stuff.RENDER)


## The wall over a round arch: from its curve up to fltTop, in front (vc2Deep.y along z) and behind, and its underside.
## vc2Across is its middle and half its width.
func _arch(trnAt: Transform3D, vc2Across: Vector2, fltSpring: float, fltTop: float, vc2Deep: Vector2, colStone: Color) -> void:
	_colTint = colStone
	var intParts: int = 10
	for intPart: int in intParts:
		var vc2A: Vector2 = Vector2(vc2Across.x - cos(PI * float(intPart) / float(intParts)) * vc2Across.y, fltSpring + sin(PI * float(intPart) / float(intParts)) * vc2Across.y)
		var vc2B: Vector2 = Vector2(vc2Across.x - cos(PI * float(intPart + 1) / float(intParts)) * vc2Across.y, fltSpring + sin(PI * float(intPart + 1) / float(intParts)) * vc2Across.y)
		for bolFront: bool in [true, false]:
			var fltZ: float = vc2Deep.y if bolFront else vc2Deep.x
			_quad(trnAt * Vector3(vc2A.x, vc2A.y, fltZ), trnAt * Vector3(vc2B.x, vc2B.y, fltZ), trnAt * Vector3(vc2B.x, fltTop, fltZ), trnAt * Vector3(vc2A.x, fltTop, fltZ),
					vc2A, Vector2(vc2B.x, fltTop), Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z * (1.0 if bolFront else -1.0))
		var vc2In: Vector2 = Vector2(vc2Across.x, fltSpring) * 2.0 - vc2A - vc2B
		_quad(trnAt * Vector3(vc2A.x, vc2A.y, vc2Deep.x), trnAt * Vector3(vc2B.x, vc2B.y, vc2Deep.x), trnAt * Vector3(vc2B.x, vc2B.y, vc2Deep.y), trnAt * Vector3(vc2A.x, vc2A.y, vc2Deep.y),
				Vector2(vc2A.x, vc2Deep.x), Vector2(vc2B.x, vc2Deep.y), Stuff.RENDER, false, Vector3.ZERO, trnAt.basis * Vector3(vc2In.x, vc2In.y, 0.0))


## A dark doorway with a round head, in a frame, on a wall that is fltWall in front (+z).
func _doorway(trnAt: Transform3D, fltAt: float, fltHalf: float, fltHigh: float, fltWall: float, colFrame: Color, fltFoot: float = 0.0) -> void:
	for bolFrame: bool in [true, false]:
		var fltWide: float = fltHalf + (0.35 if bolFrame else 0.0)
		_colTint = colFrame if bolFrame else COL_DOOR
		var vc2Shape: PackedVector2Array = PackedVector2Array([Vector2(fltWide, fltFoot), Vector2(-fltWide, fltFoot)])
		for intPart: int in 9:
			vc2Shape.append(Vector2(-cos(PI * float(intPart) / 8.0) * fltWide, fltHigh - fltHalf + sin(PI * float(intPart) / 8.0) * fltWide))
		var fltZ: float = fltWall + (0.12 if bolFrame else 0.2)
		for intPart: int in range(1, vc2Shape.size() - 1):
			var vc3A: Vector3 = trnAt * Vector3(fltAt + vc2Shape[0].x, vc2Shape[0].y, fltZ)
			_quad(vc3A, trnAt * Vector3(fltAt + vc2Shape[intPart].x, vc2Shape[intPart].y, fltZ), trnAt * Vector3(fltAt + vc2Shape[intPart + 1].x, vc2Shape[intPart + 1].y, fltZ), vc3A,
					Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z)


## One window of the shader's on a wall that is fltWall in front (+z). recBay is its whole bay, across and up.
func _painted(trnAt: Transform3D, recBay: Rect2, fltWall: float, intStyle: Style, colStone: Color) -> void:
	_colTint = colStone
	_quad(trnAt * Vector3(recBay.position.x, recBay.position.y, fltWall), trnAt * Vector3(recBay.end.x, recBay.position.y, fltWall), trnAt * Vector3(recBay.end.x, recBay.end.y, fltWall), trnAt * Vector3(recBay.position.x, recBay.end.y, fltWall),
			Vector2(0.0, float(intStyle) + 0.004), Vector2(1.0, float(intStyle) + 0.996), Stuff.OLD_FRONT, false, Vector3.ZERO, trnAt.basis.z)


## A row of iron railings between two places (x and z), fltHigh over its foot, seen from both sides, on a low wall.
func _railings(trnAt: Transform3D, vc2A: Vector2, vc2B: Vector2, fltHigh: float) -> void:
	var vc2Way: Vector2 = (vc2B - vc2A).normalized()
	var trnRow: Transform3D = trnAt * Transform3D(Basis(Vector3(vc2Way.x, 0.0, vc2Way.y), Vector3.UP, Vector3(-vc2Way.y, 0.0, vc2Way.x)), Vector3(vc2A.x, 0.0, vc2A.y))
	var fltLong: float = vc2A.distance_to(vc2B)
	_solid(trnRow, Vector3(0.0, -FLT_FOOTING, -0.25), Vector3(fltLong, 0.45, 0.25), Stuff.RENDER, COL_PORTLAND)
	_colTint = Color.BLACK
	for fltSide: float in [-1.0, 1.0]:
		_quad(trnRow * Vector3(0.0, 0.45, 0.02 * fltSide), trnRow * Vector3(fltLong, 0.45, 0.02 * fltSide), trnRow * Vector3(fltLong, fltHigh, 0.02 * fltSide), trnRow * Vector3(0.0, fltHigh, 0.02 * fltSide),
				Vector2.ZERO, Vector2(fltLong, 1.0), Stuff.RAILINGS, false, Vector3.ZERO, trnRow.basis.z * fltSide)


## A white pole on a roof with the Union Flag, which the shader paints and has wave.
func _flagpole(trnAt: Transform3D, vc2At: Vector2, fltFrom: float, fltTop: float) -> void:
	_solid(trnAt, Vector3(vc2At.x - 0.12, fltFrom, vc2At.y - 0.12), Vector3(vc2At.x + 0.12, fltTop, vc2At.y + 0.12), Stuff.RENDER, COL_POLE)
	_solid(trnAt, Vector3(vc2At.x - 0.25, fltTop, vc2At.y - 0.25), Vector3(vc2At.x + 0.25, fltTop + 0.5, vc2At.y + 0.25), Stuff.RENDER, COL_GILT)
	var vc3Foot: Vector3 = trnAt * Vector3(vc2At.x, fltTop - 0.2 - VC2_BIG_FLAG.y, vc2At.y)
	var vc3Up: Vector3 = Vector3(0.0, VC2_BIG_FLAG.y, 0.0)
	var vc3Way: Vector3 = trnAt.basis.x * VC2_BIG_FLAG.x
	_colTint = Color.BLACK
	for intPart: int in 6:
		var fltA: float = float(intPart) / 6.0
		var fltB: float = float(intPart + 1) / 6.0
		for bolBack: bool in [false, true]: # (Its last bit of UV.x stays below the next whole number.)
			_quad(vc3Foot + vc3Way * fltA, vc3Foot + vc3Way * fltB, vc3Foot + vc3Way * fltB + vc3Up, vc3Foot + vc3Way * fltA + vc3Up,
					Vector2(float(CityLook.Sign.FLAG) + fltA * 0.99, 0.0), Vector2(float(CityLook.Sign.FLAG) + fltB * 0.99, 1.0), Stuff.SIGN, bolBack)


## A statue on its foot, fltHigh tall: a body in a cloak, a head, and an arm. Far too small for more.
func _statue(trnAt: Transform3D, vc3Foot: Vector3, fltHigh: float, colStatue: Color) -> void:
	var fltPart: float = fltHigh / 8.0
	_turned(trnAt.translated_local(vc3Foot), PackedVector2Array([Vector2(fltPart * 1.1, 0.0), Vector2(fltPart * 0.8, fltPart * 3.0), Vector2(fltPart * 1.15, fltPart * 6.2), Vector2(fltPart * 0.4, fltPart * 6.8), Vector2(fltPart * 0.55, fltPart * 7.4), Vector2(fltPart * 0.2, fltPart * 8.0)]), 6, Stuff.RENDER, colStatue)


# ---------------------------------------------------------------- Buckingham Palace

## Its long east front, of 1913, looks along +z at the memorial; the state rooms round the yard behind are lower and older.
## x 15.7 is the middle of the front.
func _palace(trnAt: Transform3D) -> void:
	var arrOld: Array[Vector4] = [Vector4(0.6, 5.6, Style.COURSES, 4.6), Vector4(6.4, 12.0, Style.SASHES, 4.6), Vector4(12.6, 16.6, Style.SMALL, 4.6)]
	for recWing: Rect2 in [Rect2(-67.6, -15.0, 47.4, 15.0), Rect2(-35.7, -47.0, 24.2, 94.7), Rect2(43.4, -48.0, 26.0, 95.0), Rect2(-67.0, -45.0, 32.0, 30.0)]:
		_walls(trnAt, _corners(recWing), -FLT_FOOTING, 17.4, COL_BATH, arrOld)
		_crown(trnAt, _corners(recWing), 17.4, 0.9, COL_BATH)
	# The west wing, which looks at the garden, with its bow; the throne room before it, and the portico in the yard.
	var recWest: Rect2 = Rect2(-11.8, -50.4, 55.3, 37.0)
	var arrState: Array[Vector4] = [Vector4(0.6, 6.0, Style.COURSES, 4.6), Vector4(7.0, 14.4, Style.ARCHES, 4.6), Vector4(16.0, 20.6, Style.SMALL, 4.6)]
	_walls(trnAt, _corners(recWest), -FLT_FOOTING, 21.8, COL_BATH, arrState)
	_crown(trnAt, _corners(recWest), 21.8, 1.2, COL_BATH)
	_walls(trnAt, _eight(Vector2(15.7, -49.0), 7.4), -FLT_FOOTING, 20.6, COL_BATH, arrState)
	_turned(trnAt.translated_local(Vector3(15.7, 0.0, -49.0)), PackedVector2Array([Vector2(7.2, 20.6), Vector2(5.6, 23.0), Vector2(2.4, 24.6)]), 12, Stuff.RENDER, COL_PALE_LEAD)
	_walls(trnAt, _corners(Rect2(7.4, -14.0, 16.6, 8.6)), 13.0, 16.0, COL_BATH, [], COL_BATH)
	_walls(trnAt, _corners(Rect2(7.4, -14.0, 16.6, 8.6)), -FLT_FOOTING, 6.0, COL_BATH, [Vector4(0.6, 5.6, Style.COURSES, 4.0)], COL_BATH)
	for intColumn: int in 4:
		_column(trnAt, Vector2(8.4 + 4.87 * float(intColumn), -6.2), 0.55, 6.0, 13.0, COL_PORTLAND)
	_gable(trnAt, Rect2(7.4, -14.0, 16.6, 8.6), 16.0, 19.4, false, COL_LEAD_ROOF, COL_PORTLAND)
	# Low parts: kitchens on one side, the gallery and its terrace on the other, and the big block behind.
	for arrLow: Array in [[Rect2(-108.3, -71.8, 51.4, 16.6), 6.4], [Rect2(-93.9, -50.2, 24.0, 35.4), 11.6], [Rect2(-77.4, 13.6, 39.9, 35.8), 6.4], [Rect2(69.2, -71.8, 13.4, 30.4), 6.4], [Rect2(67.4, 5.3, 3.2, 42.0), 6.0], [Rect2(69.6, 44.2, 38.6, 4.6), 5.2]]:
		_walls(trnAt, _corners(arrLow[0] as Rect2), -FLT_FOOTING, float(arrLow[1]), COL_BATH, [Vector4(0.8, 5.0, Style.ARCHES, 4.4)])
		_band(trnAt, _corners(arrLow[0] as Rect2), float(arrLow[1]), float(arrLow[1]) + 0.8, 0.35, COL_BATH)
	_walls(trnAt, _corners(Rect2(-69.4, -51.8, 20.6, 36.8)), 6.0, 21.6, COL_BATH, [Vector4(8.0, 14.0, Style.ARCHES, 5.0)])
	_east_front(trnAt)
	_palace_yard(trnAt)


## The side that everybody knows: three parts stand out, with columns and pediments, and a balcony in the middle.
func _east_front(trnAt: Transform3D) -> void:
	var arrFront: Array[Vector4] = [Vector4(0.4, 6.0, Style.COURSES, 4.5), Vector4(7.2, 12.9, Style.SASHES, 4.5), Vector4(13.4, 17.2, Style.SMALL, 4.5), Vector4(20.2, 23.0, Style.SMALL, 4.5)]
	var recFront: Rect2 = Rect2(-37.6, 48.0, 106.6, 21.4)
	var arrParts: Array[Rect2] = [recFront, Rect2(-38.1, 47.6, 13.8, 23.8), Rect2(55.9, 47.6, 13.8, 23.8), Rect2(6.0, 50.0, 19.4, 22.4)]
	for recPart: Rect2 in arrParts:
		var vc2Outline: PackedVector2Array = _corners(recPart)
		_walls(trnAt, vc2Outline, -FLT_FOOTING, 23.4, COL_PORTLAND, arrFront)
		_band(trnAt, vc2Outline, 6.2, 6.9, 0.35, COL_PORTLAND)
		_band(trnAt, vc2Outline, 17.8, 18.7, 0.3, COL_PORTLAND)
		_band(trnAt, vc2Outline, 18.7, 19.3, 1.0, COL_PORTLAND.lightened(0.1))
		_crown(trnAt, vc2Outline, 23.4, 0.9, COL_PORTLAND)
	# Flat columns between the windows, round ones where it stands out.
	for intColumn: int in 25:
		var fltX: float = 15.7 + (float(intColumn) - 12.0) * 4.44
		if absf(fltX - 15.7) > 10.0 and absf(fltX - 15.7) < 40.0:
			_solid(trnAt, Vector3(fltX - 0.45, 6.9, 69.0), Vector3(fltX + 0.45, 17.8, 69.75), Stuff.RENDER, COL_PORTLAND.lightened(0.06))
	for vc3Part: Vector3 in [Vector3(-31.2, 71.4, 6.3), Vector3(62.8, 71.4, 6.3), Vector3(15.7, 72.4, 9.0)]: # Its middle, its wall, and half its columns' width.
		var intColumns: int = 6 if vc3Part.z > 8.0 else 4
		for intColumn: int in intColumns:
			_column(trnAt, Vector2(vc3Part.x + (float(intColumn) / float(intColumns - 1) * 2.0 - 1.0) * vc3Part.z, vc3Part.y + 0.35), 0.55, 6.9, 17.8, COL_PORTLAND)
		var fltHalf: float = vc3Part.z + 0.9
		_solid(trnAt, Vector3(vc3Part.x - fltHalf, 17.8, vc3Part.y - 1.0), Vector3(vc3Part.x + fltHalf, 19.3, vc3Part.y + 1.2), Stuff.RENDER, COL_PORTLAND)
		_gable(trnAt, Rect2(vc3Part.x - fltHalf, vc3Part.y - 6.0, fltHalf * 2.0, 7.2), 24.6 if vc3Part.z > 8.0 else 24.2, 28.4 if vc3Part.z > 8.0 else 26.6, false, COL_LEAD_ROOF, COL_PORTLAND.lightened(0.05))
	# The way in, the balcony over it and the two gates at its sides.
	_solid(trnAt, Vector3(11.2, 6.1, 72.0), Vector3(20.2, 6.6, 75.0), Stuff.RENDER, COL_PORTLAND)
	_solid(trnAt, Vector3(11.2, 6.6, 74.7), Vector3(20.2, 7.7, 75.0), Stuff.RENDER, COL_PORTLAND.lightened(0.05))
	for fltX: float in [11.6, 13.7, 17.7, 19.8]:
		_solid(trnAt, Vector3(fltX - 0.25, 4.6, 72.0), Vector3(fltX + 0.25, 6.1, 74.4), Stuff.RENDER, COL_PORTLAND)
	for vc2Door: Vector2 in [Vector2(15.7, 72.4), Vector2(9.0, 72.4), Vector2(22.4, 72.4), Vector2(-31.2, 71.4), Vector2(62.6, 71.4)]:
		_doorway(trnAt, vc2Door.x, 1.7, 5.4, vc2Door.y, COL_PORTLAND.lightened(0.1))
	_solid(trnAt, Vector3(13.7, 24.0, 60.0), Vector3(17.7, 26.6, 64.0), Stuff.RENDER, COL_PORTLAND)
	_flagpole(trnAt, Vector2(15.7, 62.0), 26.0, 43.0)


## Railings with stone posts and gilded gates along the front, back to the palace at both ends.
func _palace_yard(trnAt: Transform3D) -> void:
	_solid(trnAt, Vector3(-42.0, -FLT_FOOTING, 70.0), Vector3(73.4, 0.05, 126.0), Stuff.RENDER, COL_FORECOURT)
	for arrRow: Array in [[Vector2(-42.0, 126.0), Vector2(73.4, 126.0), 9], [Vector2(-42.0, 126.0), Vector2(-42.0, 60.0), 4], [Vector2(73.4, 126.0), Vector2(73.4, 60.0), 4]]:
		var vc2A: Vector2 = arrRow[0]
		var vc2B: Vector2 = arrRow[1]
		_railings(trnAt, vc2A, vc2B, 3.4)
		for intPost: int in int(arrRow[2]) + 1:
			var vc2Post: Vector2 = vc2A.lerp(vc2B, float(intPost) / float(int(arrRow[2])))
			_solid(trnAt, Vector3(vc2Post.x - 0.8, -FLT_FOOTING, vc2Post.y - 0.8), Vector3(vc2Post.x + 0.8, 4.4, vc2Post.y + 0.8), Stuff.RENDER, COL_PORTLAND)
			_solid(trnAt, Vector3(vc2Post.x - 1.05, 4.4, vc2Post.y - 1.05), Vector3(vc2Post.x + 1.05, 4.8, vc2Post.y + 1.05), Stuff.RENDER, COL_PORTLAND)
			_turned(trnAt.translated_local(Vector3(vc2Post.x, 4.8, vc2Post.y)), PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.65, 0.7), Vector2(0.3, 1.4)]), 6, Stuff.RENDER, COL_PORTLAND)
	for fltGate: float in [-9.94, 15.7, 41.34]: # Higher over the gates, with gilded arms.
		_solid(trnAt, Vector3(fltGate - 2.6, 3.4, 125.94), Vector3(fltGate + 2.6, 3.7, 126.06), Stuff.RENDER, COL_IRON)
		_turned(trnAt.translated_local(Vector3(fltGate, 3.7, 126.0)), PackedVector2Array([Vector2(0.7, 0.0), Vector2(0.85, 0.5), Vector2(0.2, 1.2)]), 6, Stuff.RENDER, COL_GILT)
		_solid(trnAt, Vector3(fltGate - 0.45, 2.0, 125.9), Vector3(fltGate + 0.45, 3.0, 126.1), Stuff.RENDER, COL_GILT)


## Queen Victoria's memorial: white marble on round steps, and a gilded Victory with wings on top, 25 m up.
func _memorial(trnAt: Transform3D) -> void:
	var colMarble: Color = Color(0.9, 0.89, 0.86)
	_turned(trnAt, PackedVector2Array([Vector2(17.6, -FLT_FOOTING), Vector2(17.6, 0.35), Vector2(17.1, 0.35), Vector2(17.1, 0.7), Vector2(16.6, 0.7), Vector2(16.6, 1.0)]), 24, Stuff.RENDER, colMarble.darkened(0.12))
	_turned(trnAt, PackedVector2Array([Vector2(12.6, 1.0), Vector2(12.6, 2.6), Vector2(12.9, 2.7), Vector2(12.9, 3.1), Vector2(12.2, 3.1), Vector2(12.2, 2.3)]), 24, Stuff.RENDER, colMarble)
	for intStep: int in 5:
		var fltWide: float = 8.6 - 0.7 * float(intStep)
		_solid(trnAt, Vector3(-fltWide, 1.0, -fltWide), Vector3(fltWide, 2.7 + 0.45 * float(intStep), fltWide), Stuff.RENDER, colMarble.darkened(0.05 * float(intStep & 1)))
	_walls(trnAt, _corners(Rect2(-3.6, -3.6, 7.2, 7.2)), 4.0, 11.6, colMarble, [], colMarble)
	_band(trnAt, _corners(Rect2(-3.6, -3.6, 7.2, 7.2)), 11.6, 12.4, 0.6, colMarble)
	_colTint = colMarble
	_block(trnAt, Vector3(0.0, 12.4, 0.0), Vector3(2.5, 6.2, 2.5), Vector3(1.7, 0.0, 1.7), Stuff.RENDER)
	for intSide: int in 4: # The queen looks down the Mall, with Truth, Justice and Charity on the other three sides.
		var trnSide: Transform3D = _facing(trnAt, PI * 0.5 * float(intSide))
		_solid(trnSide, Vector3(-1.5, 4.0, 3.4), Vector3(1.5, 5.6, 5.2), Stuff.RENDER, colMarble)
		_statue(trnSide, Vector3(0.0, 5.6, 4.3), 5.0 if intSide == 0 else 4.2, colMarble)
		_colTint = COL_BRONZE # A lion with a figure at each corner.
		var trnCorner: Transform3D = _facing(trnAt, PI * 0.5 * (float(intSide) + 0.5))
		_solid(trnCorner, Vector3(-1.2, 1.0, 12.4), Vector3(1.2, 3.8, 15.6), Stuff.RENDER, colMarble)
		_lion(trnCorner.translated_local(Vector3(0.0, 3.8, 14.0)), 0.55, COL_BRONZE)
		_statue(trnCorner, Vector3(0.9, 3.8, 13.2), 3.4, COL_BRONZE)
		_statue(trnSide, Vector3(0.0, 18.0, 1.4), 2.4, COL_GILT)
	_turned(trnAt.translated_local(Vector3(0.0, 18.6, 0.0)), PackedVector2Array([Vector2(1.2, 0.0), Vector2(1.5, 0.8), Vector2(0.9, 1.6), Vector2(0.4, 1.7)]), 8, Stuff.RENDER, COL_GILT)
	_statue(trnAt, Vector3(0.0, 20.2, 0.0), 4.6, COL_GILT)
	for fltSide: float in [-1.0, 1.0]:
		_beam(trnAt, Vector3(0.0, 22.6, -0.3), Vector3(1.9 * fltSide, 25.6, -0.8), 0.5, COL_GILT)
		_beam(trnAt, Vector3(0.0, 22.8, -0.3), Vector3(1.3 * fltSide, 23.6, -0.8), 0.6, COL_GILT)
	_beam(trnAt, Vector3(0.3, 23.2, 0.1), Vector3(0.9, 25.4, 0.4), 0.22, COL_GILT)


## A lion lying down with its head up, looking along +z: 1 is as big as those round Nelson's Column, 6 m long.
func _lion(trnAt: Transform3D, fltBig: float, colLion: Color) -> void:
	var trnLion: Transform3D = trnAt.scaled_local(Vector3.ONE * fltBig)
	_colTint = colLion
	_block(trnLion, Vector3(0.0, 0.0, -0.6), Vector3(0.95, 1.9, 2.3), Vector3(0.6, 0.0, 2.0), Stuff.RENDER)
	_block(trnLion, Vector3(0.0, 0.6, 1.3), Vector3(0.95, 2.3, 0.85), Vector3(0.75, 0.0, 0.7), Stuff.RENDER) # Its mane.
	_block(trnLion, Vector3(0.0, 2.1, 1.9), Vector3(0.55, 1.1, 0.75), Vector3(0.45, 0.0, 0.5), Stuff.RENDER)
	for fltSide: float in [-1.0, 1.0]:
		_block(trnLion, Vector3(0.6 * fltSide, 0.0, 2.3), Vector3(0.28, 0.6, 1.2), Vector3(0.24, 0.0, 1.1), Stuff.RENDER)
		_block(trnLion, Vector3(0.95 * fltSide, 0.0, -1.6), Vector3(0.4, 1.2, 1.0), Vector3(0.25, 0.0, 0.6), Stuff.RENDER)


# ---------------------------------------------------------------- Admiralty Arch

## Three arches between two curved wings, 1912. The road goes through the middle one along z, and its pavements through the
## other two, wider and nearer than they are, since the game's road is. +z looks at Trafalgar Square.
func _admiralty_arch(trnAt: Transform3D) -> void:
	var arrStoreys: Array[Vector4] = [Vector4(0.4, 5.4, Style.COURSES, 4.0), Vector4(6.0, 11.4, Style.SASHES, 4.0), Vector4(12.4, 16.2, Style.SASHES, 4.0), Vector4(16.4, 19.2, Style.SMALL, 4.0), Vector4(21.0, 23.8, Style.SMALL, 4.0)]
	var fltSide: float = FLT_GATEWAY + FLT_GATE_PIER + FLT_FOOT_GATE * 2.0
	var vc2Deep: Vector2 = Vector2(-7.8, 3.2)
	var vc2North: PackedVector2Array = PackedVector2Array([Vector2(fltSide, vc2Deep.x), Vector2(11.0, -10.2), Vector2(16.4, -12.1), Vector2(20.4, -15.2), Vector2(23.1, -18.4), Vector2(26.3, -24.7), Vector2(32.1, -23.7), Vector2(48.2, -2.0), Vector2(27.9, 17.5), Vector2(26.3, 17.4), Vector2(22.6, 11.4), Vector2(19.2, 7.9), Vector2(15.3, 5.5), Vector2(fltSide, vc2Deep.y)])
	var vc2South: PackedVector2Array = PackedVector2Array([Vector2(-fltSide, vc2Deep.y), Vector2(-15.0, 8.9), Vector2(-19.7, 15.0), Vector2(-22.1, 21.1), Vector2(-27.2, 26.9), Vector2(-47.6, 18.7), Vector2(-49.4, 13.9), Vector2(-40.0, -5.4), Vector2(-34.1, -19.4), Vector2(-28.7, -28.9), Vector2(-22.6, -28.5), Vector2(-19.5, -19.2), Vector2(-14.2, -14.0), Vector2(-fltSide, vc2Deep.x)])
	for vc2Wing: PackedVector2Array in [vc2North, vc2South]:
		_walls(trnAt, vc2Wing, -FLT_FOOTING, 24.2, COL_PORTLAND, arrStoreys)
		_band(trnAt, vc2Wing, 5.5, 5.9, 0.25, COL_PORTLAND)
		_band(trnAt, vc2Wing, 11.5, 12.2, 0.4, COL_PORTLAND)
		_band(trnAt, vc2Wing, 19.4, 20.5, 0.9, COL_PORTLAND.lightened(0.08))
		_band(trnAt, vc2Wing, 24.2, 25.2, 0.3, COL_PORTLAND)
	# The middle: four piers, three arches between them, and the storeys over those.
	for fltPier: float in [-1.0, 1.0]:
		var fltA: float = FLT_GATEWAY * fltPier
		var fltB: float = (FLT_GATEWAY + FLT_GATE_PIER) * fltPier
		_solid(trnAt, Vector3(minf(fltA, fltB), -FLT_FOOTING, vc2Deep.x), Vector3(maxf(fltA, fltB), 11.6, vc2Deep.y), Stuff.RENDER, COL_PORTLAND)
		_arch(trnAt, Vector2((FLT_GATEWAY + FLT_GATE_PIER + FLT_FOOT_GATE) * fltPier, FLT_FOOT_GATE), 4.4, 11.6, vc2Deep, COL_PORTLAND)
	_arch(trnAt, Vector2(0.0, FLT_GATEWAY), 6.2, 11.6, vc2Deep, COL_PORTLAND)
	var vc2Middle: PackedVector2Array = _corners(Rect2(-fltSide, vc2Deep.x, fltSide * 2.0, vc2Deep.y - vc2Deep.x))
	_walls(trnAt, vc2Middle, 11.6, 24.2, COL_PORTLAND, arrStoreys.slice(2))
	_band(trnAt, vc2Middle, 11.5, 12.2, 0.5, COL_PORTLAND)
	_band(trnAt, vc2Middle, 19.4, 20.5, 1.2, COL_PORTLAND.lightened(0.08))
	_band(trnAt, vc2Middle, 24.2, 26.0, 0.4, COL_PORTLAND)
	for bolBack: bool in [false, true]:
		var trnFront: Transform3D = _facing(trnAt, PI if bolBack else 0.0)
		var fltWall: float = -vc2Deep.x if bolBack else vc2Deep.y
		for fltX: float in [-9.0, -6.4, 6.4, 9.0, -2.1, 2.1]: # Columns before the storeys over the arches.
			_column(trnFront, Vector2(fltX, fltWall + 0.35), 0.45, 12.2, 19.4, COL_PORTLAND.lightened(0.06))
		_solid(trnFront, Vector3(-0.8, 10.2, fltWall), Vector3(0.8, 12.2, fltWall + 0.6), Stuff.RENDER, COL_PORTLAND.lightened(0.1)) # The keystone.
	_flagpole(trnAt, Vector2(0.0, -2.3), 24.2, 36.0)


# ---------------------------------------------------------------- Trafalgar Square

## Nelson on his column, 52 m up, with the four lions round its foot. He looks along +z, down Whitehall.
func _nelson(trnAt: Transform3D) -> void:
	for vc3Step: Vector3 in [Vector3(8.5, -FLT_FOOTING, 1.1), Vector3(5.3, 1.1, 2.7), Vector3(4.5, 2.7, 3.7), Vector3(3.7, 3.7, 4.7)]: # Half as wide, from, to.
		_solid(trnAt, Vector3(-vc3Step.x, vc3Step.y, -vc3Step.x), Vector3(vc3Step.x, vc3Step.z, vc3Step.x), Stuff.RENDER, COL_GRANITE)
	_solid(trnAt, Vector3(-2.7, 4.7, -2.7), Vector3(2.7, 12.0, 2.7), Stuff.RENDER, COL_GRANITE)
	_solid(trnAt, Vector3(-3.4, 12.0, -3.4), Vector3(3.4, 13.0, 3.4), Stuff.RENDER, COL_GRANITE.lightened(0.1))
	for intSide: int in 4:
		_solid(_facing(trnAt, PI * 0.5 * float(intSide)), Vector3(-2.2, 5.6, 2.6), Vector3(2.2, 10.6, 2.8), Stuff.RENDER, COL_BRONZE) # Its battles, in bronze.
		var trnCorner: Transform3D = _facing(trnAt, PI * 0.5 * (float(intSide) + 0.5))
		_solid(trnCorner, Vector3(-1.6, -FLT_FOOTING, 9.0), Vector3(1.6, 3.0, 17.0), Stuff.RENDER, COL_GRANITE)
		_lion(trnCorner.translated_local(Vector3(0.0, 3.0, 13.0)), 1.0, COL_LION)
	_turned(trnAt, PackedVector2Array([Vector2(2.4, 13.0), Vector2(2.4, 13.6), Vector2(1.85, 14.4), Vector2(1.6, 41.6), Vector2(1.75, 41.8)]), 14, Stuff.RENDER, COL_GRANITE.lightened(0.12))
	_turned(trnAt, PackedVector2Array([Vector2(1.6, 41.8), Vector2(2.4, 44.4)]), 14, Stuff.RENDER, COL_BRONZE)
	_solid(trnAt, Vector3(-2.5, 44.4, -2.5), Vector3(2.5, 45.0, 2.5), Stuff.RENDER, COL_BRONZE)
	_turned(trnAt, PackedVector2Array([Vector2(1.5, 45.0), Vector2(1.4, 46.4)]), 10, Stuff.RENDER, COL_GRANITE.lightened(0.12))
	_statue(trnAt, Vector3(0.0, 46.4, 0.0), 4.9, COL_GRANITE.lightened(0.05))
	_solid(trnAt, Vector3(-0.75, 50.9, -0.18), Vector3(0.75, 51.5, 0.18), Stuff.RENDER, COL_GRANITE) # His hat,
	_beam(trnAt, Vector3(-0.6, 49.0, 0.2), Vector3(-0.8, 46.4, 0.7), 0.14, COL_GRANITE) # and his sword.


## The National Gallery's long low front of 1838, with its portico, a dome and two little towers. +z looks at the square.
func _gallery_of_art(trnAt: Transform3D) -> void:
	var arrStoreys: Array[Vector4] = [Vector4(0.6, 4.4, Style.SMALL, 5.2), Vector4(5.6, 13.0, Style.SASHES, 5.2)]
	var arrBlind: Array[Vector4] = [Vector4(0.6, 4.4, Style.SMALL, 6.5), Vector4(5.6, 13.4, Style.BLIND, 6.5)]
	var vc2Body: PackedVector2Array = PackedVector2Array([Vector2(-74.8, 21.4), Vector2(67.2, 20.8), Vector2(66.9, 4.2), Vector2(59.4, 4.2), Vector2(59.4, -39.1), Vector2(3.8, -39.1), Vector2(3.8, -50.0), Vector2(-39.2, -53.0), Vector2(-39.2, -81.8), Vector2(-83.6, -81.8), Vector2(-83.6, -42.0), Vector2(-74.8, -38.0)])
	_walls(trnAt, vc2Body, -FLT_FOOTING, 14.6, COL_PORTLAND, arrBlind)
	_crown(trnAt, vc2Body, 14.6, 1.2, COL_PORTLAND)
	for recPart: Rect2 in [Rect2(-51.0, 12.0, 102.6, 12.6), Rect2(-60.4, 12.0, 9.5, 14.6), Rect2(43.2, 12.0, 9.2, 14.2), Rect2(-20.6, 12.0, 33.1, 15.1)]:
		_walls(trnAt, _corners(recPart), -FLT_FOOTING, 14.8, COL_PORTLAND, arrStoreys)
		_band(trnAt, _corners(recPart), 4.6, 5.2, 0.25, COL_PORTLAND)
		_crown(trnAt, _corners(recPart), 14.8, 1.3, COL_PORTLAND)
	for fltX: float in [-46.0, -40.6, -32.0, -26.0, 17.0, 26.0, 36.4, 41.6]: # Flat columns.
		_solid(trnAt, Vector3(fltX - 0.5, 5.2, 24.0), Vector3(fltX + 0.5, 14.8, 24.95), Stuff.RENDER, COL_PORTLAND.lightened(0.06))
	for vc2Porch: Vector2 in [Vector2(-35.75, 5.6), Vector2(27.95, 5.6)]: # The small porches at both sides, four columns each.
		_porch(trnAt, vc2Porch.x, vc2Porch.y, 28.0, 24.0, 4, Vector2(4.4, 13.6))
	_porch(trnAt, -3.9, 9.6, 35.0, 27.0, 8, Vector2(4.4, 13.6))
	_gable(trnAt, Rect2(-14.6, 20.0, 21.4, 15.6), 15.6, 19.4, false, COL_LEAD_ROOF, COL_PORTLAND.lightened(0.05))
	for intStep: int in 6: # Stairs up to it from both sides.
		var fltUp: float = 4.0 - 0.7 * float(intStep)
		for fltSide: float in [-1.0, 1.0]:
			var fltA: float = -3.9 + fltSide * (10.4 + 1.0 * float(intStep))
			_solid(trnAt, Vector3(minf(fltA, fltA + fltSide), -FLT_FOOTING, 28.0), Vector3(maxf(fltA, fltA + fltSide), fltUp, 33.6), Stuff.RENDER, COL_PORTLAND.darkened(0.08))
	var trnDome: Transform3D = trnAt.translated_local(Vector3(-3.9, 0.0, 19.5))
	_walls(trnDome, _eight(Vector2.ZERO, 5.6), 14.0, 21.0, COL_PORTLAND, [Vector4(16.6, 20.6, Style.ARCHES, 3.0)])
	_turned(trnDome, PackedVector2Array([Vector2(5.9, 21.0), Vector2(5.9, 21.6), Vector2(5.1, 21.7), Vector2(4.6, 24.0), Vector2(3.1, 25.9), Vector2(1.0, 26.8), Vector2(0.9, 28.4), Vector2(1.2, 28.5), Vector2(0.1, 30.0)]), 16, Stuff.RENDER, COL_PALE_LEAD)
	for vc2At: Vector2 in [Vector2(-55.7, 20.5), Vector2(47.8, 20.3)]:
		var trnTower: Transform3D = trnAt.translated_local(Vector3(vc2At.x, 0.0, vc2At.y))
		_walls(trnTower, _eight(Vector2.ZERO, 2.3), 14.0, 20.4, COL_PORTLAND, [Vector4(17.0, 20.0, Style.ARCHES, 1.7)])
		_turned(trnTower, PackedVector2Array([Vector2(2.6, 20.4), Vector2(2.6, 20.8), Vector2(2.1, 21.0), Vector2(1.5, 22.6), Vector2(0.4, 23.4), Vector2(0.1, 24.6)]), 10, Stuff.RENDER, COL_PALE_LEAD)


## A porch on a wall: a base, columns from vc2Up.x to vc2Up.y in a row in front, and what they carry. fltAt is its middle along x.
func _porch(trnAt: Transform3D, fltAt: float, fltHalf: float, fltFront: float, fltWall: float, intColumns: int, vc2Up: Vector2) -> void:
	_solid(trnAt, Vector3(fltAt - fltHalf - 0.6, -FLT_FOOTING, fltWall), Vector3(fltAt + fltHalf + 0.6, vc2Up.x, fltFront), Stuff.RENDER, COL_PORTLAND)
	_solid(trnAt, Vector3(fltAt - fltHalf - 0.6, vc2Up.y, fltWall), Vector3(fltAt + fltHalf + 0.6, vc2Up.y + 1.3, fltFront), Stuff.RENDER, COL_PORTLAND)
	_solid(trnAt, Vector3(fltAt - fltHalf - 1.1, vc2Up.y + 1.3, fltWall), Vector3(fltAt + fltHalf + 1.1, vc2Up.y + 2.0, fltFront + 0.5), Stuff.RENDER, COL_PORTLAND.lightened(0.08))
	_solid(trnAt, Vector3(fltAt - fltHalf, vc2Up.x, fltWall), Vector3(fltAt + fltHalf, vc2Up.y, fltWall + 0.15), Stuff.RENDER, COL_PORTLAND.darkened(0.45)) # In its shade.
	for intColumn: int in intColumns:
		_column(trnAt, Vector2(fltAt + (float(intColumn) / float(intColumns - 1) * 2.0 - 1.0) * (fltHalf - 0.1), fltFront - 0.8), 0.52, vc2Up.x, vc2Up.y, COL_PORTLAND)


# ---------------------------------------------------------------- Horse Guards

## The guards' headquarters of 1755: a clock tower over a low arch, four square corners, and wings round the yard on
## Whitehall (+z). Its other side looks at the parade ground.
func _horse_guards(trnAt: Transform3D) -> void:
	var arrLow: Array[Vector4] = [Vector4(0.4, 4.6, Style.COURSES, 4.0), Vector4(5.4, 9.8, Style.SASHES, 4.0)]
	var arrHigh: Array[Vector4] = [Vector4(0.4, 4.6, Style.COURSES, 4.0), Vector4(5.4, 10.4, Style.ARCHES, 4.0)]
	# The middle, with a pediment each way.
	var recMiddle: Rect2 = Rect2(-15.0, -11.6, 31.0, 23.4)
	_walls(trnAt, _corners(recMiddle), -FLT_FOOTING, 12.4, COL_PORTLAND, arrHigh)
	_crown(trnAt, _corners(recMiddle), 12.4, 0.9, COL_PORTLAND)
	for bolBack: bool in [false, true]:
		var trnSide: Transform3D = _facing(trnAt, PI if bolBack else 0.0)
		var fltWall: float = 11.6 if bolBack else 11.8
		var fltAt: float = -0.5 if bolBack else 0.5
		_solid(trnSide, Vector3(fltAt - 5.6, -FLT_FOOTING, fltWall - 2.0), Vector3(fltAt + 5.6, 13.0, fltWall + 0.7), Stuff.RENDER, COL_PORTLAND)
		_gable(trnSide, Rect2(fltAt - 6.2, fltWall - 6.0, 12.4, 7.0), 13.0, 16.4, false, COL_LEAD_ROOF, COL_PORTLAND.lightened(0.05))
		_doorway(trnSide, fltAt, 1.7, 4.3, fltWall + 0.7, COL_PORTLAND.lightened(0.1))
		for fltDoor: float in [-3.9, 3.9]:
			_doorway(trnSide, fltAt + fltDoor, 0.9, 3.4, fltWall + 0.7, COL_PORTLAND.lightened(0.1))
			_painted(trnSide, Rect2(fltAt + fltDoor - 1.7, 5.4, 3.4, 5.2), fltWall + 0.75, Style.SASHES, COL_PORTLAND)
		_painted(trnSide, Rect2(fltAt - 2.2, 5.4, 4.4, 6.4), fltWall + 0.75, Style.ARCHES, COL_PORTLAND)
	for vc2Tower: Vector2 in [Vector2(-12.6, 12.9), Vector2(12.7, 12.8), Vector2(-12.9, -9.4), Vector2(13.1, -9.4)]:
		var recTower: Rect2 = Rect2(vc2Tower - Vector2(3.4, 3.4), Vector2(6.8, 6.8))
		_walls(trnAt, _corners(recTower), -FLT_FOOTING, 16.0, COL_PORTLAND, [Vector4(0.4, 4.6, Style.COURSES, 5.0), Vector4(5.4, 10.4, Style.ARCHES, 5.0), Vector4(12.4, 15.4, Style.SMALL, 5.0)])
		_band(trnAt, _corners(recTower), 16.0, 16.6, 0.6, COL_PORTLAND.lightened(0.08))
		_hipped(trnAt, recTower.grow(0.3), 16.6, 19.4, 3.6, COL_LEAD_ROOF)
	# The clock tower: a drum of eight sides, the clock, and a cupola.
	_walls(trnAt, _corners(Rect2(-5.2, -5.2, 11.4, 10.4)), 12.4, 16.6, COL_PORTLAND, [])
	_walls(trnAt, _eight(Vector2(0.5, 0.0), 4.7), 16.6, 23.4, COL_PORTLAND, [Vector4(17.2, 21.0, Style.ARCHES, 3.4)])
	_band(trnAt, _eight(Vector2(0.5, 0.0), 4.7), 23.4, 24.0, 0.5, COL_PORTLAND.lightened(0.08))
	_walls(trnAt, _eight(Vector2(0.5, 0.0), 2.4), 24.0, 27.6, COL_PORTLAND, [Vector4(24.4, 27.2, Style.ARCHES, 1.8)])
	_turned(trnAt.translated_local(Vector3(0.5, 0.0, 0.0)), PackedVector2Array([Vector2(2.7, 27.6), Vector2(2.6, 28.1), Vector2(2.0, 29.2), Vector2(0.9, 30.0), Vector2(0.15, 30.4), Vector2(0.05, 33.0)]), 10, Stuff.RENDER, COL_PALE_LEAD)
	for bolBack: bool in [false, true]:
		_dial(_facing(trnAt.translated_local(Vector3(0.5, 0.0, 0.0)), PI if bolBack else 0.0).translated_local(Vector3(0.0, 21.2, 4.7)), 1.5, COL_WHITE, false)
	# The wings: a link and an end block on each side, and the lower ones out to the street.
	for fltSide: float in [-1.0, 1.0]:
		for arrPart: Array in [[15.0, 34.0, 1.4, 16.2, 12.4], [33.6, 46.8, -10.9, 5.4, 12.4], [15.4, 33.8, 16.2, 25.7, 10.4], [15.2, 41.4, 25.6, 37.6, 10.4]]: # Along x, along z, and how high.
			var recPart: Rect2 = Rect2(float(arrPart[0]) if fltSide > 0.0 else -float(arrPart[1]), float(arrPart[2]), float(arrPart[1]) - float(arrPart[0]), float(arrPart[3]) - float(arrPart[2]))
			_walls(trnAt, _corners(recPart), -FLT_FOOTING, float(arrPart[4]), COL_PORTLAND, arrLow)
			_band(trnAt, _corners(recPart), float(arrPart[4]), float(arrPart[4]) + 0.6, 0.6, COL_PORTLAND.lightened(0.08))
			_hipped(trnAt, recPart.grow(0.2), float(arrPart[4]) + 0.6, float(arrPart[4]) + 3.4, 5.4, COL_LEAD_ROOF)
		# The two boxes at the street where the mounted guards would be, and the wall between them.
		_solid(trnAt, Vector3(8.6 * fltSide - 1.9, -FLT_FOOTING, 33.6), Vector3(8.6 * fltSide + 1.9, 4.4, 37.4), Stuff.RENDER, COL_PORTLAND)
		_hipped(trnAt, Rect2(8.6 * fltSide - 2.2, 33.3, 4.4, 4.4), 4.4, 5.6, 1.8, COL_PORTLAND.lightened(0.06))
		_doorway(trnAt, 8.6 * fltSide, 1.0, 3.5, 37.4, COL_PORTLAND.lightened(0.1))
		_railings(trnAt, Vector2(10.4 * fltSide, 36.4), Vector2(15.4 * fltSide, 36.4), 2.6)


## A clock's face on a wall in front (+z), fltWide from its middle to its edge: ten past ten.
func _dial(trnAt: Transform3D, fltWide: float, colFace: Color, bolLit: bool) -> void:
	var intParts: int = 24
	for vc3Ring: Vector3 in [Vector3(1.12, 0.04, 0.0), Vector3(1.0, 0.09, 1.0), Vector3(0.7, 0.13, 2.0), Vector3(0.67, 0.17, 1.0)]: # How wide, how far out, and which colour.
		_colTint = COL_GILT if vc3Ring.z == 0.0 else (colFace if vc3Ring.z == 1.0 else COL_DOOR)
		for intPart: int in intParts:
			var vc2A: Vector2 = Vector2.UP.rotated(TAU * float(intPart) / float(intParts)) * fltWide * vc3Ring.x
			var vc2B: Vector2 = Vector2.UP.rotated(TAU * float(intPart + 1) / float(intParts)) * fltWide * vc3Ring.x
			var vc3Hub: Vector3 = trnAt * Vector3(0.0, 0.0, vc3Ring.y)
			_quad(vc3Hub, trnAt * Vector3(vc2A.x, vc2A.y, vc3Ring.y), trnAt * Vector3(vc2B.x, vc2B.y, vc3Ring.y), vc3Hub, Vector2.ZERO, Vector2.ONE, Stuff.GLOW if bolLit and vc3Ring.z == 1.0 else Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z)
	for intHour: int in 12:
		var trnHour: Transform3D = trnAt * Transform3D(Basis(Vector3.BACK, TAU * float(intHour) / 12.0), Vector3.ZERO)
		_solid(trnHour, Vector3(-0.035 * fltWide, 0.74 * fltWide, 0.0), Vector3(0.035 * fltWide, 0.95 * fltWide, 0.2), Stuff.RENDER, COL_DOOR)
	for vc3Hand: Vector3 in [Vector3(TAU / 6.0 - TAU / 72.0, 0.6, 0.055), Vector3(-TAU / 6.0, 0.92, 0.035)]: # Its turn, how long and how wide.
		_solid(trnAt * Transform3D(Basis(Vector3.BACK, vc3Hand.x), Vector3.ZERO), Vector3(-vc3Hand.z * fltWide, -0.15 * fltWide, 0.0), Vector3(vc3Hand.z * fltWide, vc3Hand.y * fltWide, 0.28), Stuff.RENDER, COL_DOOR)
