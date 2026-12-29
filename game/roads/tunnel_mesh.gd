class_name TunnelMesh
extends LandmarkMesh
## Builds a road tunnel (RoadLine.vc2Tunnels): walls and a ceiling with lamps, the walls round its two mouths, and over
## it all a low hill of grass, as the land is cut away down to the road there (RoadGround). Under the houses of a town (a
## racetrack through streets) it is a flat roof with walls down to the ground instead. Nobody rides up there.
##
## Drop it in: you don't; LandmarkView uses it. The walls hold a bike as a bridge's do (RoadSides.Part.PARAPET). What is
## painted on the walls, and how bright it is inside, is in tunnel.gdshaderinc: keep FLT_LAMPS there in step.

## From the road to the ceiling, and to where the walls begin to lean in (m).
const FLT_HIGH: float = 5.3
const FLT_WALL_HIGH: float = 4.3
## The corner between them comes in this far (m).
const FLT_LEAN: float = 0.9
## From the road to the grass above its middle (m), which is level this far out from the middle and in the ground at the second.
const FLT_TOP: float = 6.3
const FLT_LEVEL: float = 8.0
const FLT_FOOT: float = 20.0
const FLT_UNDER: float = 0.5
## Metres between two lamps, two signs for the way out and two pairs of fans.
const FLT_LAMPS: float = 10.0
const FLT_SIGNS: float = 50.0
const FLT_FANS: float = 120.0
const COL_LAMP: Color = Color(1.0, 0.86, 0.62)
const COL_WAY_OUT: Color = Color(0.1, 0.75, 0.35)
const COL_FAN: Color = Color(0.12, 0.11, 0.09)

## What stands at each side of the middle on the hill: metres out from the middle.
const ARR_OUTS: Array[float] = [0.0, FLT_LEVEL, 14.0, FLT_FOOT]

## The same in a town: level out to its wall, which has a parapet on it.
const ARR_TOWN_OUTS: Array[float] = [0.0, FLT_LEVEL, 11.0]
const FLT_ROOF_WALL: float = 0.6
const COL_ROOF_WALL: Color = Color(0.78, 0.7, 0.58)

## Which of the two it is.
var _arrOuts: Array[float] = ARR_OUTS
## The land as it would be without roads, and as it is: called with x and z in the world, they give metres.
var _calNatural: Callable
var _calLand: Callable


## The inside: it has its own light.
func inside(objRoad: RoadLine, vc2Tunnel: Vector2) -> Array:
	_objRoad = objRoad
	vc3Middle = objRoad.at((vc2Tunnel.x + vc2Tunnel.y) * 0.5).round()
	var fltIn: float = RoadSides.FLT_PARAPET
	var fltHalf: float = objRoad.half((vc2Tunnel.x + vc2Tunnel.y) * 0.5)
	for fltSide: float in [-1.0, 1.0]:
		var objRun: RoadSides.Run = RoadSides.Run.new()
		objRun.fltSide = fltSide
		objRun.fltFrom = vc2Tunnel.x
		objRun.fltTo = vc2Tunnel.y
		_colTint = Color.WHITE
		# From the tarmac out, up the wall, and in under the ceiling to the middle.
		_lining(objRun, [Vector2(-0.05, -0.12), Vector2(0.0, 0.05), Vector2(fltIn, 0.05), Vector2(fltIn, FLT_WALL_HIGH), Vector2(fltIn - FLT_LEAN, FLT_HIGH), Vector2(-fltHalf, FLT_HIGH)])
		_colTint = COL_LAMP
		for fltAt: float in _spots(vc2Tunnel, FLT_LAMPS):
			_box(objRun, fltAt, fltIn - FLT_LEAN - 0.35, FLT_HIGH - 0.14, Vector3(0.35, 0.12, 2.2), Stuff.LIT)
		for fltAt: float in _spots(vc2Tunnel, FLT_SIGNS):
			_colTint = COL_WAY_OUT
			_box(objRun, fltAt, fltIn - 0.06, 2.6, Vector3(0.12, 0.45, 1.1), Stuff.LIT)
		_colTint = COL_FAN
		for fltAt: float in _spots(vc2Tunnel, FLT_FANS):
			_box(objRun, fltAt, -fltHalf + 1.0, FLT_HIGH - 0.75, Vector3(0.7, 0.7, 3.2), Stuff.LIT)
	# Along it the shader wants to know how far in from its nearest mouth it is.
	for intVertex: int in _vc2Uvs.size():
		if roundi(_colStuff[intVertex].r * 32.0) == Stuff.TUNNEL:
			var fltAlong: float = _vc2Uvs[intVertex].x
			_vc2Uvs[intVertex].x = minf(fltAlong - vc2Tunnel.x, vc2Tunnel.y - fltAlong)
	_colTint = Color.BLACK
	return _arrays()


## Walls and ceiling of one side at full height right up to the mouths, and open there (_strip would sink or close them).
func _lining(objRun: RoadSides.Run, vc2Outline: Array[Vector2]) -> void:
	var fltCuts: PackedFloat32Array = _cuts(objRun.fltFrom, objRun.fltTo, _objRoad.fltStep)
	for intCut: int in fltCuts.size() - 1:
		var fltA: float = fltCuts[intCut]
		var fltB: float = fltCuts[intCut + 1]
		var fltRound: float = 0.0
		for intCorner: int in vc2Outline.size() - 1:
			var vc2Low: Vector2 = vc2Outline[intCorner]
			var vc2High: Vector2 = vc2Outline[intCorner + 1]
			var fltNext: float = fltRound + vc2Low.distance_to(vc2High)
			_quad(_place(objRun.fltSide, fltA, vc2Low.x, vc2Low.y), _place(objRun.fltSide, fltB, vc2Low.x, vc2Low.y), _place(objRun.fltSide, fltB, vc2High.x, vc2High.y), _place(objRun.fltSide, fltA, vc2High.x, vc2High.y),
					Vector2(fltA, fltRound), Vector2(fltB, fltNext), Stuff.TUNNEL, objRun.fltSide < 0.0)
			fltRound = fltNext


## The hill on top and the mouths: lit by the sun as everything else.
func outside(objRoad: RoadLine, vc2Tunnel: Vector2, calNatural: Callable, calLand: Callable) -> Array:
	_objRoad = objRoad
	_calNatural = calNatural
	_calLand = calLand
	vc3Middle = objRoad.at((vc2Tunnel.x + vc2Tunnel.y) * 0.5).round()
	_arrOuts = ARR_TOWN_OUTS if objRoad.bolStreet else ARR_OUTS
	var fltCuts: PackedFloat32Array = _cuts(vc2Tunnel.x, vc2Tunnel.y, objRoad.fltStep * 2.0)
	for fltSide: float in [-1.0, 1.0]:
		if objRoad.bolStreet:
			_town_roof(fltSide, fltCuts)
			continue
		_colTint = Color.BLACK
		var vc3Rows: Array[PackedVector3Array] = []
		for fltAt: float in fltCuts:
			vc3Rows.append(_row(fltSide, fltAt))
		for intRow: int in vc3Rows.size() - 1:
			for intOut: int in ARR_OUTS.size() - 1:
				_quad(vc3Rows[intRow][intOut], vc3Rows[intRow + 1][intOut], vc3Rows[intRow + 1][intOut + 1], vc3Rows[intRow][intOut + 1],
						Vector2(fltCuts[intRow], ARR_OUTS[intOut]), Vector2(fltCuts[intRow + 1], ARR_OUTS[intOut + 1]), Stuff.GRASS, false, Vector3.ZERO, Vector3.UP)
			for intBush: int in 3: # Bushes, but none over the mouths' walls.
				var intOwn: int = intRow * 16 + intBush * 2 + (1 if fltSide > 0.0 else 0)
				if _chance(intOwn, 1) < 0.5 and intRow > 0:
					var vc3On: Vector3 = vc3Rows[intRow][1].lerp(vc3Rows[intRow][2], _chance(intOwn, 2)) if intBush > 0 else vc3Rows[intRow][0].lerp(vc3Rows[intRow][1], _chance(intOwn, 2))
					_bush(vc3On, 0.7 + 1.1 * _chance(intOwn, 3), intOwn, Stuff.LEAVES)
	_mouth(vc2Tunnel.x, -1.0)
	_mouth(vc2Tunnel.y, 1.0)
	_colTint = Color.BLACK
	return _arrays()


## The flat roof of one side, with the wall at its edge: down to the ground outside, and up a little as a parapet.
func _town_roof(fltSide: float, fltCuts: PackedFloat32Array) -> void:
	var fltFar: float = ARR_TOWN_OUTS[-1]
	var arrRows: Array[PackedVector3Array] = []
	for fltAt: float in fltCuts:
		var vc3Edge: Vector3 = _from_middle(fltSide, fltAt, fltFar, 0.0) + vc3Middle
		var fltFoot: float = minf(minf(float(_calNatural.call(vc3Edge.x, vc3Edge.z)), float(_calLand.call(vc3Edge.x, vc3Edge.z))) - vc3Edge.y, FLT_TOP) - FLT_UNDER * 2.0
		arrRows.append(PackedVector3Array([_from_middle(fltSide, fltAt, 0.0, FLT_TOP), _from_middle(fltSide, fltAt, fltFar - 0.3, FLT_TOP), _from_middle(fltSide, fltAt, fltFar - 0.3, FLT_TOP + FLT_ROOF_WALL),
				_from_middle(fltSide, fltAt, fltFar, FLT_TOP + FLT_ROOF_WALL), _from_middle(fltSide, fltAt, fltFar, fltFoot)]))
	for intRow: int in arrRows.size() - 1:
		var vc3Out: Vector3 = (arrRows[intRow][1] - arrRows[intRow][0]).normalized()
		var arrWays: Array[Vector3] = [Vector3.UP, -vc3Out, Vector3.UP, vc3Out]
		for intPart: int in 4:
			_colTint = CityLook.COL_TERRACE if intPart == 0 else COL_ROOF_WALL
			var vc3Low: Vector3 = arrRows[intRow][intPart]
			_quad(vc3Low, arrRows[intRow + 1][intPart], arrRows[intRow + 1][intPart + 1], arrRows[intRow][intPart + 1],
					Vector2(fltCuts[intRow], 0.0), Vector2(fltCuts[intRow + 1], vc3Low.distance_to(arrRows[intRow][intPart + 1])), Stuff.RENDER, false, Vector3.ZERO, arrWays[intPart])


## Distances along a tunnel so far apart, the same from both ends.
static func _spots(vc2Tunnel: Vector2, fltEach: float) -> PackedFloat32Array:
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	var fltHalf: float = (vc2Tunnel.y - vc2Tunnel.x) * 0.5
	var fltIn: float = fltEach * 0.5
	while fltIn < fltHalf - fltEach * 0.25:
		fltOut.append_array([vc2Tunnel.x + fltIn, vc2Tunnel.y - fltIn])
		fltIn += fltEach
	return fltOut


## A row of points over the hill, from its middle out to where it is in the ground.
func _row(fltSide: float, fltAlong: float) -> PackedVector3Array:
	var vc3Out: PackedVector3Array = PackedVector3Array()
	if _objRoad.bolStreet:
		for fltOut: float in _arrOuts:
			vc3Out.append(_from_middle(fltSide, fltAlong, fltOut, FLT_TOP))
		return vc3Out
	var fltTop: float = _objRoad.at(fltAlong).y + FLT_TOP
	var vc3Foot: Vector3 = _from_middle(fltSide, fltAlong, FLT_FOOT, 0.0) + vc3Middle
	var fltFoot: float = minf(float(_calNatural.call(vc3Foot.x, vc3Foot.z)), float(_calLand.call(vc3Foot.x, vc3Foot.z))) - FLT_UNDER
	for fltOut: float in ARR_OUTS:
		var vc3At: Vector3 = _from_middle(fltSide, fltAlong, fltOut, 0.0)
		var fltDown: float = clampf((fltOut - FLT_LEVEL) / (FLT_FOOT - FLT_LEVEL), 0.0, 1.0)
		var fltLand: float = float(_calNatural.call(vc3At.x + vc3Middle.x, vc3At.z + vc3Middle.z))
		vc3At.y = lerpf(maxf(fltTop, fltLand), fltFoot, fltDown * fltDown * (3.0 - 2.0 * fltDown)) - vc3Middle.y
		vc3Out.append(vc3At)
	return vc3Out


func _from_middle(fltSide: float, fltAlong: float, fltOut: float, fltUp: float) -> Vector3:
	return _place(fltSide, fltAlong, fltOut - _objRoad.edge(fltSide, fltAlong), fltUp)


## The concrete round a mouth, and low walls that go on beside the road, where the bike is held already. fltWay is which
## way along the road is out of the tunnel.
func _mouth(fltAlong: float, fltWay: float) -> void:
	var vc3Way: Vector3 = (_objRoad.at(fltAlong + 1.0) - _objRoad.at(fltAlong - 1.0)).normalized() * fltWay
	vc3Way.y = 0.0
	var vc3Front: Vector3 = vc3Way * 0.6
	var fltWall: float = maxf(_objRoad.half(fltAlong), RoadNet.FLT_HALF_WIDTH) + RoadSides.FLT_PARAPET
	for fltSide: float in [-1.0, 1.0]:
		var vc3Tops: PackedVector3Array = _row(fltSide, fltAlong)
		var vc3Out: Vector3 = (_from_middle(fltSide, fltAlong, 1.0, 0.0) - _from_middle(fltSide, fltAlong, 0.0, 0.0)).normalized()
		var fltOuts: PackedFloat32Array = PackedFloat32Array([0.0, fltWall - FLT_LEAN, fltWall])
		fltOuts.append_array(_arrOuts.slice(1))
		var fltLows: PackedFloat32Array = PackedFloat32Array([FLT_HIGH, FLT_HIGH, FLT_WALL_HIGH, -1.0, -1.0, -1.0])
		_colTint = COL_CONCRETE
		for intPart: int in fltOuts.size() - 1:
			var vc3LowA: Vector3 = _from_middle(fltSide, fltAlong, fltOuts[intPart], fltLows[intPart] if intPart != 2 else -1.0)
			var vc3LowB: Vector3 = _from_middle(fltSide, fltAlong, fltOuts[intPart + 1], fltLows[intPart + 1])
			var vc3HighA: Vector3 = _over(vc3Tops, vc3LowA, fltOuts[intPart])
			var vc3HighB: Vector3 = _over(vc3Tops, vc3LowB, fltOuts[intPart + 1])
			_quad(vc3LowA + vc3Front, vc3LowB + vc3Front, vc3HighB + vc3Front, vc3HighA + vc3Front, Vector2(fltOuts[intPart], vc3LowA.y), Vector2(fltOuts[intPart + 1], vc3HighA.y), Stuff.RENDER, false, Vector3.ZERO, vc3Way)
			_quad(vc3HighA + vc3Front, vc3HighB + vc3Front, vc3HighB - vc3Front, vc3HighA - vc3Front, Vector2(fltOuts[intPart], 0.0), Vector2(fltOuts[intPart + 1], 1.2), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
			_quad(vc3HighA - vc3Front, vc3HighB - vc3Front, vc3HighB - vc3Front + Vector3.DOWN * 1.5, vc3HighA - vc3Front + Vector3.DOWN * 1.5, Vector2(fltOuts[intPart], 0.0), Vector2(fltOuts[intPart + 1], 1.5), Stuff.RENDER, false, Vector3.ZERO, -vc3Way)
		# What one sees of its thickness from the road.
		var vc3Foot: Vector3 = _from_middle(fltSide, fltAlong, fltWall, -0.2)
		var vc3Corner: Vector3 = _from_middle(fltSide, fltAlong, fltWall, FLT_WALL_HIGH)
		var vc3Lean: Vector3 = _from_middle(fltSide, fltAlong, fltWall - FLT_LEAN, FLT_HIGH)
		var vc3Top: Vector3 = _from_middle(fltSide, fltAlong, 0.0, FLT_HIGH)
		_colTint = COL_SHADED
		_quad(vc3Foot, vc3Foot + vc3Front, vc3Corner + vc3Front, vc3Corner, Vector2.ZERO, Vector2(0.6, FLT_WALL_HIGH), Stuff.RENDER, false, Vector3.ZERO, -vc3Out)
		_quad(vc3Corner, vc3Corner + vc3Front, vc3Lean + vc3Front, vc3Lean, Vector2.ZERO, Vector2(0.6, 1.4), Stuff.RENDER, false, Vector3.ZERO, -vc3Out + Vector3.DOWN)
		_quad(vc3Lean, vc3Lean + vc3Front, vc3Top + vc3Front, vc3Top, Vector2.ZERO, Vector2(0.6, 4.0), Stuff.RENDER, false, Vector3.ZERO, Vector3.DOWN)
		# The low wall before it.
		var objRun: RoadSides.Run = RoadSides.Run.new()
		objRun.fltSide = fltSide
		objRun.fltFrom = maxf(minf(fltAlong, fltAlong + fltWay * RoadSides.FLT_PARAPET_MORE), 0.0)
		objRun.fltTo = minf(maxf(fltAlong, fltAlong + fltWay * RoadSides.FLT_PARAPET_MORE), _objRoad.length())
		var fltIn: float = RoadSides.FLT_PARAPET
		_colTint = COL_CONCRETE
		_strip(objRun, objRun.fltFrom, objRun.fltTo, [[-0.05, -0.12], [0.0, 0.05], [fltIn, 0.05], [fltIn, RoadSides.FLT_PARAPET_HIGH], [fltIn + 0.4, RoadSides.FLT_PARAPET_HIGH], [fltIn + 0.4, -0.5]], Stuff.RENDER, 0.0, 0.0)


## The top of a mouth's wall over this place in it: a little over the grass.
func _over(vc3Tops: PackedVector3Array, vc3At: Vector3, fltOut: float) -> Vector3:
	for intOut: int in _arrOuts.size() - 1:
		if fltOut <= _arrOuts[intOut + 1]:
			var fltShare: float = (fltOut - _arrOuts[intOut]) / (_arrOuts[intOut + 1] - _arrOuts[intOut])
			return Vector3(vc3At.x, maxf(lerpf(vc3Tops[intOut].y, vc3Tops[intOut + 1].y, fltShare) + 0.6, vc3At.y), vc3At.z)
	return vc3At
