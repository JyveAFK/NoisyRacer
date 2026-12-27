class_name RailMesh
extends RoadPlaceMesh
## Builds the shapes of a railway (RailNet): the ballast, the rails and their sleepers, buffers, platforms with their
## name boards, lamps, benches and roofs, and the roof over the tracks of a big station. Same material as the roadside.
##
## Drop it in: you don't; RailView uses it on worker threads: set vc3Middle, call what is wanted, then arrays().

const COL_RAIL_TOP: Color = Color(0.62, 0.61, 0.6)
const COL_RAIL_SIDE: Color = Color(0.36, 0.26, 0.2)
const COL_SLEEPER: Color = Color(0.56, 0.54, 0.5)
const COL_DECK: Color = Color(0.17, 0.17, 0.175)
const COL_EDGE: Color = Color(0.9, 0.89, 0.85)
const COL_PLATFORM: Color = Color(0.5, 0.49, 0.47)
const COL_PLATFORM_WALL: Color = Color(0.5, 0.33, 0.26)
const COL_STEEL: Color = Color(0.09, 0.2, 0.33)
const COL_CANOPY: Color = Color(0.86, 0.87, 0.86)
const COL_SHED_ROOF: Color = Color(0.4, 0.42, 0.44)
const COL_SKYLIGHT: Color = Color(0.68, 0.76, 0.78)

## From the middle of a track to the middle of a rail (m), and how wide its head is; the same for a little railway.
const FLT_RAIL_OUT: float = 0.75
const FLT_RAIL_OUT_NARROW: float = 0.22
const FLT_HEAD: float = 0.075
const FLT_SLEEPERS: float = 0.65
## A platform's top over the rails' foot (m), and how far from its edge its white line is.
const FLT_PLATFORM: float = 1.05
const FLT_LINE_IN: float = 0.45
## Along a platform (m): lamps, name boards and benches about so far apart, and how long its roof is.
const FLT_LAMPS_APART: float = 24.0
const FLT_BOARDS_APART: float = 48.0
const FLT_ROOF: float = 42.0
const FLT_ROOF_HIGH: float = 3.3


func arrays() -> Array:
	_colTint = Color.BLACK
	return _arrays()


# ---------------------------------------------------------------- tracks

func _up(vc2At: Vector2, fltHigh: float) -> Vector3:
	return Vector3(vc2At.x, fltHigh, vc2At.y) - vc3Middle


## The ballast and the rails between two points of a track. Where it crosses a road there are dark boards instead.
func track(objTrack: RailNet.Track, intFrom: int, intTo: int) -> void:
	var fltScale: float = 0.4 if objTrack.bolNarrow else 1.0
	var fltTop: float = RailNet.FLT_SLEEPER * fltScale + 0.15
	var fltFoot: float = RailNet.FLT_FOOT * fltScale + 0.1
	var fltRail: float = FLT_RAIL_OUT_NARROW if objTrack.bolNarrow else FLT_RAIL_OUT
	for intPoint: int in range(intFrom, intTo):
		var vc2Ends: Array[Vector2] = [objTrack.vc2Points[intPoint], objTrack.vc2Points[intPoint + 1]]
		var vc2Rights: Array[Vector2] = [objTrack.right(intPoint), objTrack.right(intPoint + 1)]
		var fltBeds: Array[float] = [objTrack.fltBeds[intPoint], objTrack.fltBeds[intPoint + 1]]
		var fltLows: Array[float] = [objTrack.fltGround[intPoint] - 0.35, objTrack.fltGround[intPoint + 1] - 0.35]
		var fltU: float = float(intPoint) * RailNet.FLT_STEP
		var vc2FromUv: Vector2 = Vector2(fltU, 1.0)
		var vc2ToUv: Vector2 = Vector2(fltU + RailNet.FLT_STEP, 2.0)
		if is_nan(objTrack.fltRoads[intPoint]) or is_nan(objTrack.fltRoads[intPoint + 1]):
			_colTint = Color.BLACK
			_quad(_up(vc2Ends[0] - vc2Rights[0] * fltTop, fltBeds[0]), _up(vc2Ends[1] - vc2Rights[1] * fltTop, fltBeds[1]), _up(vc2Ends[1] + vc2Rights[1] * fltTop, fltBeds[1]), _up(vc2Ends[0] + vc2Rights[0] * fltTop, fltBeds[0]),
					vc2FromUv, vc2ToUv, Stuff.GRAVEL, false, Vector3.ZERO, Vector3.UP)
			for fltSide: float in [-1.0, 1.0]:
				# (Wider where it stands higher over the ground.)
				var vc2Feet: Array[Vector2] = []
				for intEnd: int in 2:
					vc2Feet.append(vc2Ends[intEnd] + vc2Rights[intEnd] * fltSide * (fltFoot + maxf(fltBeds[intEnd] - fltLows[intEnd] - 0.6, 0.0) * 1.2))
				_quad(_up(vc2Ends[0] + vc2Rights[0] * fltSide * fltTop, fltBeds[0]), _up(vc2Ends[1] + vc2Rights[1] * fltSide * fltTop, fltBeds[1]), _up(vc2Feet[1], fltLows[1]), _up(vc2Feet[0], fltLows[0]),
						vc2FromUv, vc2ToUv, Stuff.GRAVEL, false, Vector3.ZERO, Vector3(vc2Rights[0].x * fltSide, 1.0, vc2Rights[0].y * fltSide))
		else: # Just under the rails' tops, a little wider than they are.
			_colTint = COL_DECK
			var fltDeck: float = fltRail + 0.4 * fltScale
			var fltOver: float = RailNet.FLT_RAIL - 0.012
			_quad(_up(vc2Ends[0] - vc2Rights[0] * fltDeck, fltBeds[0] + fltOver), _up(vc2Ends[1] - vc2Rights[1] * fltDeck, fltBeds[1] + fltOver), _up(vc2Ends[1] + vc2Rights[1] * fltDeck, fltBeds[1] + fltOver), _up(vc2Ends[0] + vc2Rights[0] * fltDeck, fltBeds[0] + fltOver),
					vc2FromUv, vc2ToUv, Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
		for fltSide: float in [-1.0, 1.0]:
			var fltIn: float = fltRail * fltSide - FLT_HEAD * 0.5
			var fltOut: float = fltRail * fltSide + FLT_HEAD * 0.5
			var fltHigh: float = RailNet.FLT_RAIL
			_colTint = COL_RAIL_TOP
			_quad(_up(vc2Ends[0] + vc2Rights[0] * fltIn, fltBeds[0] + fltHigh), _up(vc2Ends[1] + vc2Rights[1] * fltIn, fltBeds[1] + fltHigh), _up(vc2Ends[1] + vc2Rights[1] * fltOut, fltBeds[1] + fltHigh), _up(vc2Ends[0] + vc2Rights[0] * fltOut, fltBeds[0] + fltHigh),
					vc2FromUv, vc2ToUv, Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
			_colTint = COL_RAIL_SIDE
			for fltFace: float in [-1.0, 1.0]:
				var fltAcross: float = fltIn if fltFace < 0.0 else fltOut
				_quad(_up(vc2Ends[0] + vc2Rights[0] * fltAcross, fltBeds[0]), _up(vc2Ends[1] + vc2Rights[1] * fltAcross, fltBeds[1]), _up(vc2Ends[1] + vc2Rights[1] * fltAcross, fltBeds[1] + fltHigh), _up(vc2Ends[0] + vc2Rights[0] * fltAcross, fltBeds[0] + fltHigh),
						vc2FromUv, vc2ToUv, Stuff.RENDER, false, Vector3.ZERO, Vector3(vc2Rights[0].x * fltFace, 0.0, vc2Rights[0].y * fltFace))


## The sleepers between two points of a track: only for close by. None in a road.
func sleepers(objTrack: RailNet.Track, intFrom: int, intTo: int) -> void:
	var fltHalf: float = RailNet.FLT_NARROW * 0.75 if objTrack.bolNarrow else RailNet.FLT_SLEEPER
	_colTint = COL_SLEEPER
	for intPoint: int in range(intFrom, intTo):
		if not is_nan(objTrack.fltRoads[intPoint]) or not is_nan(objTrack.fltRoads[intPoint + 1]):
			continue
		var vc2Way: Vector2 = objTrack.vc2Points[intPoint + 1] - objTrack.vc2Points[intPoint]
		var intHere: int = maxi(roundi(vc2Way.length() / FLT_SLEEPERS), 1)
		var vc2Along: Vector2 = vc2Way.normalized() * 0.13
		var vc2Right: Vector2 = Vector2(-vc2Way.y, vc2Way.x).normalized() * fltHalf
		for intSleeper: int in intHere:
			var fltShare: float = (float(intSleeper) + 0.5) / float(intHere)
			var vc2At: Vector2 = objTrack.vc2Points[intPoint] + vc2Way * fltShare
			var fltTop: float = lerpf(objTrack.fltBeds[intPoint], objTrack.fltBeds[intPoint + 1], fltShare) + 0.05
			_quad(_up(vc2At - vc2Right - vc2Along, fltTop), _up(vc2At + vc2Right - vc2Along, fltTop), _up(vc2At + vc2Right + vc2Along, fltTop), _up(vc2At - vc2Right + vc2Along, fltTop), Vector2.ZERO, Vector2(2.6, 0.26), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
			for fltFace: float in [-1.0, 1.0]:
				var vc2Face: Vector2 = vc2Along * fltFace
				_quad(_up(vc2At - vc2Right + vc2Face, fltTop - 0.06), _up(vc2At + vc2Right + vc2Face, fltTop - 0.06), _up(vc2At + vc2Right + vc2Face, fltTop), _up(vc2At - vc2Right + vc2Face, fltTop), Vector2.ZERO, Vector2(2.6, 0.06), Stuff.RENDER, false, Vector3.ZERO, Vector3(vc2Face.x, 0.0, vc2Face.y))


## A red beam on two posts at the end of a track.
func buffer(dicBuffer: Dictionary, fltBed: float) -> void:
	var vc2Way: Vector2 = dicBuffer.way
	var trnAt: Transform3D = Transform3D(Basis(Vector3(vc2Way.y, 0.0, -vc2Way.x), Vector3.UP, Vector3(vc2Way.x, 0.0, vc2Way.y)), _up(dicBuffer.at as Vector2, fltBed))
	for fltSide: float in [-1.0, 1.0]:
		_block(trnAt, Vector3(FLT_RAIL_OUT * fltSide, 0.55, -0.3), Vector3(0.18, 1.1, 0.18), Stuff.RENDER, COL_BLACK)
		_block(trnAt.translated_local(Vector3(FLT_RAIL_OUT * fltSide, 0.45, 0.1)) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-38.0)), Vector3.ZERO), Vector3.ZERO, Vector3(0.12, 1.2, 0.12), Stuff.RENDER, COL_BLACK)
		_block(trnAt, Vector3(0.87 * fltSide, 1.0, -0.5), Vector3(0.32, 0.32, 0.14), Stuff.RENDER, COL_BLACK)
	_block(trnAt, Vector3(0.0, 1.0, -0.4), Vector3(2.5, 0.36, 0.16), Stuff.RENDER, COL_RED)


# ---------------------------------------------------------------- stations

## A platform and what stands on it. cbHigh(place) says how high its top is there; a roof of its own is left out under
## that of a shed.
func platform(dicPlatform: Dictionary, cbHigh: Callable, objRails: RailNet) -> void:
	var vc2Outline: PackedVector2Array = dicPlatform.outline
	if Geometry2D.is_polygon_clockwise(vc2Outline):
		vc2Outline.reverse()
	# Points close enough together to follow the ground.
	var vc2Round: PackedVector2Array = PackedVector2Array()
	for intCorner: int in vc2Outline.size():
		var vc2A: Vector2 = vc2Outline[intCorner]
		var vc2B: Vector2 = vc2Outline[(intCorner + 1) % vc2Outline.size()]
		var intParts: int = maxi(ceili(vc2A.distance_to(vc2B) / 10.0), 1)
		for intPart: int in intParts:
			vc2Round.append(vc2A.lerp(vc2B, float(intPart) / float(intParts)))
	var fltTops: PackedFloat32Array = PackedFloat32Array()
	for vc2At: Vector2 in vc2Round:
		fltTops.append(float(cbHigh.call(vc2At)))
	var intCorners: PackedInt32Array = Geometry2D.triangulate_polygon(vc2Round)
	for intCorner: int in range(0, intCorners.size(), 3):
		var vc3Three: Array[Vector3] = []
		for intOne: int in 3:
			vc3Three.append(_up(vc2Round[intCorners[intCorner + intOne]], fltTops[intCorners[intCorner + intOne]]))
		_colTint = COL_PLATFORM
		_quad(vc3Three[0], vc3Three[1], vc3Three[2], vc3Three[2], Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
	for intPoint: int in vc2Round.size():
		var intNext: int = (intPoint + 1) % vc2Round.size()
		var vc2A: Vector2 = vc2Round[intPoint]
		var vc2B: Vector2 = vc2Round[intNext]
		var vc2Out: Vector2 = Vector2((vc2B - vc2A).y, -(vc2B - vc2A).x).normalized()
		if Geometry2D.is_point_in_polygon((vc2A + vc2B) * 0.5 + vc2Out * 0.05, vc2Round):
			vc2Out = -vc2Out
		_colTint = COL_PLATFORM_WALL
		_quad(_up(vc2A, fltTops[intPoint] - 2.2), _up(vc2B, fltTops[intNext] - 2.2), _up(vc2B, fltTops[intNext]), _up(vc2A, fltTops[intPoint]), Vector2.ZERO, Vector2(vc2A.distance_to(vc2B), 2.2), Stuff.BRICK, false, Vector3.ZERO, Vector3(vc2Out.x, 0.0, vc2Out.y))
		var vc2Beside: Vector2 = (vc2A + vc2B) * 0.5 + vc2Out * 1.6
		if vc2A.distance_to(vc2B) < 3.0 or objRails.distance(vc2Beside.x, vc2Beside.y) > 2.5: # Only along the tracks.
			continue
		_colTint = COL_EDGE
		_quad(_up(vc2A - vc2Out * FLT_LINE_IN, fltTops[intPoint] + 0.012), _up(vc2B - vc2Out * FLT_LINE_IN, fltTops[intNext] + 0.012), _up(vc2B - vc2Out * (FLT_LINE_IN + 0.12), fltTops[intNext] + 0.012), _up(vc2A - vc2Out * (FLT_LINE_IN + 0.12), fltTops[intPoint] + 0.012), Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
	_furnish(vc2Outline, str(dicPlatform.name), cbHigh, objRails.arrSheds)


## Lamps, name boards, benches, and a roof in the middle. They stand along the middle of the platform.
func _furnish(vc2Outline: PackedVector2Array, strName: String, cbHigh: Callable, arrSheds: Array[Dictionary]) -> void:
	# Its long way: from the corner furthest from its middle to the one furthest from that.
	var vc2Mid: Vector2 = Vector2.ZERO
	for vc2At: Vector2 in vc2Outline:
		vc2Mid += vc2At / float(vc2Outline.size())
	var vc2Start: Vector2 = _furthest(vc2Outline, vc2Mid)
	var vc2End: Vector2 = _furthest(vc2Outline, vc2Start)
	if vc2Start.x > vc2End.x: # (Neighbours the same way round.)
		var vc2Swap: Vector2 = vc2Start
		vc2Start = vc2End
		vc2End = vc2Swap
	var fltLong: float = vc2Start.distance_to(vc2End)
	if fltLong < 30.0:
		return
	var vc2Way: Vector2 = (vc2End - vc2Start) / fltLong
	for intPlace: int in range(1, floori(fltLong / 6.0)):
		var fltAt: float = float(intPlace) * 6.0
		var vc2Here: Vector2 = _middle_at(vc2Outline, vc2Start + vc2Way * fltAt, vc2Way)
		var vc2Next: Vector2 = _middle_at(vc2Outline, vc2Start + vc2Way * (fltAt + 6.0), vc2Way)
		var fltWide: float = _wide_at(vc2Outline, vc2Start + vc2Way * fltAt, vc2Way)
		if not vc2Here.is_finite() or fltWide < 1.6:
			continue
		var vc2Along: Vector2 = (vc2Next - vc2Here).normalized() if vc2Next.is_finite() else vc2Way
		var trnAt: Transform3D = Transform3D(Basis(Vector3(vc2Along.x, 0.0, vc2Along.y), Vector3.UP, Vector3(-vc2Along.y, 0.0, vc2Along.x)), _up(vc2Here, float(cbHigh.call(vc2Here))))
		var bolUnder: bool = _is_under(vc2Here, arrSheds)
		var bolRoof: bool = absf(fltAt - fltLong * 0.5) < FLT_ROOF * 0.5 and fltLong > 90.0 and not bolUnder and fltWide > 2.2
		if bolRoof:
			_roof_part(trnAt, minf(fltWide - 0.5, 6.0), 6.05)
		elif intPlace % roundi(FLT_LAMPS_APART / 6.0) == 0 and not bolUnder:
			_block(trnAt, Vector3(0.0, 2.3, 0.0), Vector3(0.11, 4.6, 0.11), Stuff.RENDER, COL_STEEL)
			_block(trnAt, Vector3(0.0, 4.6, 0.0), Vector3(0.24, 0.1, 1.3), Stuff.RENDER, COL_STEEL)
			for fltSide: float in [-1.0, 1.0]:
				_block(trnAt, Vector3(0.0, 4.52, 0.5 * fltSide), Vector3(0.18, 0.08, 0.5), Stuff.LAMP, Color.BLACK)
		if intPlace % roundi(FLT_BOARDS_APART / 6.0) == 2 and not strName.is_empty():
			_station_board(trnAt.translated_local(Vector3(1.6, 0.0, 0.0)), strName)
		if intPlace % 4 == 3:
			_block(trnAt, Vector3(0.0, 0.46, 0.0), Vector3(1.7, 0.07, 0.5), Stuff.RENDER, COL_STEEL)
			_block(trnAt, Vector3(0.0, 0.76, 0.0), Vector3(1.7, 0.4, 0.06), Stuff.RENDER, COL_STEEL)
			for fltLeg: float in [-0.65, 0.65]:
				_block(trnAt, Vector3(fltLeg, 0.22, 0.0), Vector3(0.07, 0.45, 0.4), Stuff.RENDER, COL_STEEL)


static func _furthest(vc2Outline: PackedVector2Array, vc2From: Vector2) -> Vector2:
	var vc2Best: Vector2 = vc2From
	for vc2At: Vector2 in vc2Outline:
		if vc2At.distance_squared_to(vc2From) > vc2Best.distance_squared_to(vc2From):
			vc2Best = vc2At
	return vc2Best


## The two sides of an outline straight across vc2Way here: metres to the left and right (the least and the most), or INF.
static func _sides_at(vc2Outline: PackedVector2Array, vc2At: Vector2, vc2Way: Vector2) -> Vector2:
	var vc2Across: Vector2 = Vector2(-vc2Way.y, vc2Way.x)
	var vc2Out: Vector2 = Vector2(INF, -INF)
	for intCorner: int in vc2Outline.size():
		var varMet: Variant = Geometry2D.segment_intersects_segment(vc2At - vc2Across * 40.0, vc2At + vc2Across * 40.0, vc2Outline[intCorner], vc2Outline[(intCorner + 1) % vc2Outline.size()])
		if varMet is Vector2:
			var fltFar: float = ((varMet as Vector2) - vc2At).dot(vc2Across)
			vc2Out = Vector2(minf(vc2Out.x, fltFar), maxf(vc2Out.y, fltFar))
	return vc2Out


static func _middle_at(vc2Outline: PackedVector2Array, vc2At: Vector2, vc2Way: Vector2) -> Vector2:
	var vc2Sides: Vector2 = _sides_at(vc2Outline, vc2At, vc2Way)
	return vc2At + Vector2(-vc2Way.y, vc2Way.x) * (vc2Sides.x + vc2Sides.y) * 0.5 if vc2Sides.is_finite() else Vector2.INF


static func _wide_at(vc2Outline: PackedVector2Array, vc2At: Vector2, vc2Way: Vector2) -> float:
	var vc2Sides: Vector2 = _sides_at(vc2Outline, vc2At, vc2Way)
	return vc2Sides.y - vc2Sides.x if vc2Sides.is_finite() else 0.0


static func _is_under(vc2At: Vector2, arrSheds: Array[Dictionary]) -> bool:
	for dicShed: Dictionary in arrSheds:
		var vc2In: Vector2 = (vc2At - (dicShed.at as Vector2)).rotated(float(dicShed.turn)).abs()
		if vc2In.x < (dicShed.size as Vector2).x * 0.5 + 3.0 and vc2In.y < (dicShed.size as Vector2).y * 0.5 + 1.0:
			return true
	return false


## A length of a platform's roof, on a row of posts, with its edges cut like saw teeth.
func _roof_part(trnAt: Transform3D, fltWide: float, fltLong: float) -> void:
	_block(trnAt, Vector3(0.0, FLT_ROOF_HIGH * 0.5, 0.0), Vector3(0.17, FLT_ROOF_HIGH, 0.17), Stuff.RENDER, COL_STEEL)
	_block(trnAt, Vector3(0.0, FLT_ROOF_HIGH - 0.05, 0.0), Vector3(0.14, 0.16, fltWide), Stuff.RENDER, COL_STEEL)
	_block(trnAt, Vector3(0.0, FLT_ROOF_HIGH + 0.13, 0.0), Vector3(fltLong, 0.14, fltWide + 0.3), Stuff.RENDER, COL_SHED_ROOF)
	for fltSide: float in [-1.0, 1.0]:
		_block(trnAt, Vector3(0.0, FLT_ROOF_HIGH - 0.02, fltSide * (fltWide * 0.5 + 0.16)), Vector3(fltLong, 0.3, 0.04), Stuff.RENDER, COL_CANOPY)


## The station's name on both sides, on two posts.
func _station_board(trnAt: Transform3D, strName: String) -> void:
	for fltLeg: float in [-1.0, 1.0]:
		_block(trnAt, Vector3(fltLeg, 1.25, 0.0), Vector3(0.08, 2.5, 0.08), Stuff.RENDER, COL_STEEL)
	_block(trnAt, Vector3(0.0, 2.05, 0.0), Vector3(2.5, 0.56, 0.06), Stuff.RENDER, COL_STEEL)
	for bolBack: bool in [false, true]:
		var trnFace: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, PI if bolBack else 0.0), Vector3.ZERO)
		_block(trnFace, Vector3(0.0, 2.05, 0.025), Vector3(2.4, 0.46, 0.03), Stuff.RENDER, COL_BOARD)
		_words(strName, Transform3D(trnFace.basis, trnFace.origin + vc3Middle), Vector3(0.0, 2.05, 0.05), 2.2, 0.32, COL_STEEL)


## A big roof over the tracks, open at its ends: pitched, on steel posts, with skylights. fltFloor is the ground there.
## Its posts keep clear of the tracks.
func shed(dicShed: Dictionary, fltFloor: float, objRails: RailNet) -> void:
	var vc2Size: Vector2 = dicShed.size
	var fltHigh: float = float(dicShed.high)
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP, float(dicShed.turn)), _up(dicShed.at as Vector2, fltFloor))
	var vc2Half: Vector2 = vc2Size * 0.5
	var fltRidge: float = fltHigh + minf(vc2Half.y * 0.32, 4.0)
	for fltSide: float in [-1.0, 1.0]:
		var vc3Out: Vector3 = Vector3(0.0, vc2Half.y, (fltRidge - fltHigh) * fltSide)
		# From the eaves to the ridge: roof, a band of glass, roof.
		for arrBand: Array in [[0.0, 0.42, COL_SHED_ROOF], [0.42, 0.78, COL_SKYLIGHT], [0.78, 1.0, COL_SHED_ROOF]]:
			var vc3Low: Vector3 = Vector3(0.0, lerpf(fltHigh, fltRidge, float(arrBand[0])), lerpf(vc2Half.y + 0.4, 0.0, float(arrBand[0])) * fltSide)
			var vc3Top: Vector3 = Vector3(0.0, lerpf(fltHigh, fltRidge, float(arrBand[1])), lerpf(vc2Half.y + 0.4, 0.0, float(arrBand[1])) * fltSide)
			var vc3Along: Vector3 = Vector3(vc2Half.x + 0.4, 0.0, 0.0)
			for bolUnder: bool in [false, true]:
				_colTint = (arrBand[2] as Color).darkened(0.35) if bolUnder else arrBand[2] as Color
				var vc3Down: Vector3 = Vector3(0.0, -0.12 if bolUnder else 0.0, 0.0)
				_quad(trnAt * (vc3Low - vc3Along + vc3Down), trnAt * (vc3Low + vc3Along + vc3Down), trnAt * (vc3Top + vc3Along + vc3Down), trnAt * (vc3Top - vc3Along + vc3Down), Vector2.ZERO, Vector2(vc2Size.x, vc2Half.y), Stuff.RENDER, false, Vector3.ZERO, trnAt.basis * (-vc3Out if bolUnder else vc3Out))
		_block(trnAt, Vector3(0.0, fltHigh - 0.15, vc2Half.y * fltSide), Vector3(vc2Size.x + 0.8, 0.4, 0.2), Stuff.RENDER, COL_CANOPY)
	var intFrames: int = maxi(roundi(vc2Size.x / 8.0), 1)
	for intFrame: int in intFrames + 1:
		var fltX: float = lerpf(-vc2Half.x + 0.3, vc2Half.x - 0.3, float(intFrame) / float(intFrames))
		_block(trnAt, Vector3(fltX, fltHigh - 0.1, 0.0), Vector3(0.16, 0.28, vc2Size.y), Stuff.RENDER, COL_STEEL)
		_block(trnAt, Vector3(fltX, (fltHigh + fltRidge) * 0.5, 0.0), Vector3(0.12, fltRidge - fltHigh, 0.12), Stuff.RENDER, COL_STEEL)
		for fltSide: float in [-1.0, 1.0]:
			for fltIn: float in [0.3, 1.5, 2.7, 3.9]: # The first place in from the edge with room between the tracks.
				var vc3Post: Vector3 = trnAt * Vector3(fltX, 0.0, (vc2Half.y - fltIn) * fltSide) + vc3Middle
				if objRails.distance(vc3Post.x, vc3Post.z) > 2.2:
					_block(trnAt, Vector3(fltX, fltHigh * 0.5 - 0.6, (vc2Half.y - fltIn) * fltSide), Vector3(0.24, fltHigh + 1.0, 0.24), Stuff.RENDER, COL_STEEL)
					break
	for fltEnd: float in [-1.0, 1.0]: # The gables, over the tracks.
		for bolIn: bool in [false, true]:
			_colTint = COL_SKYLIGHT
			var fltX: float = vc2Half.x * fltEnd
			_quad(trnAt * Vector3(fltX, fltHigh, -vc2Half.y), trnAt * Vector3(fltX, fltHigh, vc2Half.y), trnAt * Vector3(fltX, fltRidge, 0.0), trnAt * Vector3(fltX, fltRidge, 0.0), Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.x * fltEnd * (-1.0 if bolIn else 1.0))
