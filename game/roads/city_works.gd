class_name CityWorks
extends LandmarkModels
## Builds what a big city has over its streets and its harbour, for map files that have it: expressways and railways on piers
## (PlaceMap.arrViaducts), which nobody rides on, and a great suspension bridge.
##
## Drop it in: you don't; LandmarkView uses it, and PlaceSettings tells RealHouses where the piers stand (posts()).

## Pieces of the viaducts are listed by squares this big (m).
const FLT_SQUARE: float = 400.0
## From a viaduct's top to its underside, its edge beams, and how high the walls along it are (m).
const FLT_THICK: float = 1.6
const FLT_EDGE: float = 0.7
const FLT_WALL: float = 1.05
## Half as thick as a pier in the middle, and as a leg beside a road (m).
const FLT_PIER_HALF: float = 1.1
const FLT_LEG_HALF: float = 0.75
const FLT_FRAME_DEEP: float = 1.7
## How deep they go into the ground, and how far apart the lamps are (m).
const FLT_FOOT: float = 4.0
const FLT_LAMPS: float = 55.0

const COL_WHITE_STEEL: Color = Color(0.86, 0.88, 0.89)
const COL_SOFFIT: Color = Color(0.47, 0.48, 0.48)
const COL_LAMP: Color = Color(1.0, 0.72, 0.42)
const COL_CABLE_LAMP: Color = Color(0.8, 0.95, 1.0)

## Of the great bridge: half its width, how deep its lattice is, and from one hanger to the next (m).
const FLT_HALF: float = 14.5
const FLT_LATTICE: float = 8.5
const FLT_HANGERS: float = 19.0
const FLT_DECK_LAMPS: float = 18.0 # Metres between two lamps over the lower deck.


## Which pieces of the viaducts are in which square: Vector2i -> [viaduct, point, viaduct, point...]; a piece goes on to the
## next point.
static func squares(arrViaducts: Array) -> Dictionary:
	var dicOut: Dictionary = {}
	for intOne: int in arrViaducts.size():
		var arrLine: Array = arrViaducts[intOne].line
		for intPoint: int in range(0, arrLine.size() - 2, 3):
			var vc2iSquare: Vector2i = Vector2i(floori(float(arrLine[intPoint]) / FLT_SQUARE), floori(float(arrLine[intPoint + 2]) / FLT_SQUARE))
			var intHere: PackedInt32Array = dicOut.get(vc2iSquare, PackedInt32Array())
			@warning_ignore("integer_division") # Three numbers for each point: there is no rest.
			intHere.append_array([intOne, intPoint / 3])
			dicOut[vc2iSquare] = intHere
	return dicOut


## Where the piers and legs stand that a bike could reach: x, z and half as wide for each.
static func posts(arrViaducts: Array) -> PackedVector3Array:
	var vc3Out: PackedVector3Array = PackedVector3Array()
	for dicOne: Dictionary in arrViaducts:
		for varPier: Variant in dicOne.get("piers", []):
			var vc3At: Vector3 = _point_of(dicOne, int(varPier))
			vc3Out.append(Vector3(vc3At.x, vc3At.z, FLT_PIER_HALF))
		var arrFrames: Array = dicOne.get("frames", [])
		for intFrame: int in range(0, arrFrames.size() - 4, 5):
			vc3Out.append(Vector3(float(arrFrames[intFrame]), float(arrFrames[intFrame + 1]), FLT_LEG_HALF))
			vc3Out.append(Vector3(float(arrFrames[intFrame + 2]), float(arrFrames[intFrame + 3]), FLT_LEG_HALF))
	return vc3Out


## Is this what the map file's FORMAT.md says? What is not is left out.
static func good(arrViaducts: Array) -> Array:
	return arrViaducts.filter(func(varOne: Variant) -> bool:
		if not varOne is Dictionary or not varOne.get("line") is Array:
			return false
		var arrLine: Array = varOne.line
		if arrLine.size() < 6 or arrLine.size() % 3 != 0 or not arrLine.all(func(varNumber: Variant) -> bool: return varNumber is float or varNumber is int):
			return false
		if not varOne.get("piers", []) is Array or not varOne.get("frames", []) is Array:
			return false
		return (varOne.get("piers", []) as Array).all(func(varPier: Variant) -> bool: return varPier is float and float(varPier) >= 0.0 and float(varPier) * 3.0 < float(arrLine.size())))


static func _point_of(dicOne: Dictionary, intPoint: int) -> Vector3:
	var arrLine: Array = dicOne.line
	var intAt: int = clampi(intPoint * 3, 0, arrLine.size() - 3)
	return Vector3(float(arrLine[intAt]), float(arrLine[intAt + 1]), float(arrLine[intAt + 2]))


## To the right of a viaduct at one of its points, level, and as long as it takes to keep its width in a bend.
static func _right_of(dicOne: Dictionary, intPoint: int) -> Vector3:
	var vc3Here: Vector3 = _point_of(dicOne, intPoint)
	var vc3In: Vector3 = (vc3Here - _point_of(dicOne, intPoint - 1)) * Vector3(1.0, 0.0, 1.0)
	var vc3On: Vector3 = (_point_of(dicOne, intPoint + 1) - vc3Here) * Vector3(1.0, 0.0, 1.0)
	var vc3Way: Vector3 = (vc3In.normalized() + vc3On.normalized()).normalized()
	return Vector3(-vc3Way.z, 0.0, vc3Way.x)


# ---------------------------------------------------------------- viaducts

## All pieces in one square, round vc3At. intPieces is what squares() has for it, and cbGround(x, z) the land's height.
func viaducts(arrViaducts: Array, intPieces: PackedInt32Array, vc3At: Vector3, cbGround: Callable) -> Array:
	vc3Middle = vc3At
	for intItem: int in range(0, intPieces.size(), 2):
		var dicOne: Dictionary = arrViaducts[intPieces[intItem]]
		var intPoint: int = intPieces[intItem + 1]
		_piece(dicOne, intPoint)
		if (dicOne.get("piers", []) as Array).has(float(intPoint)):
			_stand(dicOne, intPoint, cbGround)
	for dicOne: Dictionary in arrViaducts:
		var arrFrames: Array = dicOne.get("frames", [])
		for intFrame: int in range(0, arrFrames.size() - 4, 5):
			var vc3A: Vector3 = Vector3(float(arrFrames[intFrame]), float(arrFrames[intFrame + 4]), float(arrFrames[intFrame + 1]))
			if Vector2i(floori(vc3A.x / FLT_SQUARE), floori(vc3A.z / FLT_SQUARE)) == Vector2i(floori(vc3At.x / FLT_SQUARE), floori(vc3At.z / FLT_SQUARE)):
				_frame_over(vc3A, Vector3(float(arrFrames[intFrame + 2]), vc3A.y, float(arrFrames[intFrame + 3])), cbGround)
	_colTint = Color.BLACK
	return _arrays()


## The deck from one point to the next: its walls, its top and what is seen from below.
func _piece(dicOne: Dictionary, intPoint: int) -> void:
	var vc3A: Vector3 = _point_of(dicOne, intPoint) - vc3Middle
	var vc3B: Vector3 = _point_of(dicOne, intPoint + 1) - vc3Middle
	var vc3Ra: Vector3 = _right_of(dicOne, intPoint)
	var vc3Rb: Vector3 = _right_of(dicOne, intPoint + 1)
	var fltHalf: float = float(dicOne.get("wide", 7.5)) * 0.5
	var fltLong: float = vc3A.distance_to(vc3B)
	var bolRail: bool = dicOne.get("rail") is bool and bool(dicOne.rail)
	for fltSide: float in [-1.0, 1.0]:
		var vc3Out: Vector3 = vc3Ra * fltSide
		# In over the wall and down its outside, then in under the edge to the deep middle: how far out and how high.
		var arrOutline: Array[Vector2] = [Vector2(fltHalf - 0.25, 0.0), Vector2(fltHalf - 0.25, FLT_WALL), Vector2(fltHalf, FLT_WALL), Vector2(fltHalf, -FLT_EDGE), Vector2(fltHalf * 0.5, -FLT_THICK)]
		for intStrip: int in arrOutline.size() - 1:
			var vc2P: Vector2 = arrOutline[intStrip]
			var vc2Q: Vector2 = arrOutline[intStrip + 1]
			_colTint = COL_SOFFIT if intStrip == 3 else COL_CONCRETE
			var vc3P: Vector3 = Vector3(0.0, vc2P.y, 0.0)
			var vc3Q: Vector3 = Vector3(0.0, vc2Q.y, 0.0)
			var vc3Face: Vector3 = [-vc3Out, Vector3.UP, vc3Out, Vector3.DOWN][intStrip]
			_quad(vc3A + vc3Ra * vc2P.x * fltSide + vc3P, vc3B + vc3Rb * vc2P.x * fltSide + vc3P, vc3B + vc3Rb * vc2Q.x * fltSide + vc3Q, vc3A + vc3Ra * vc2Q.x * fltSide + vc3Q,
					Vector2.ZERO, Vector2(fltLong, vc2P.distance_to(vc2Q)), Stuff.RENDER, false, Vector3.ZERO, vc3Face)
	_colTint = COL_SOFFIT
	var vc3Under: Vector3 = Vector3(0.0, -FLT_THICK, 0.0)
	_quad(vc3A - vc3Ra * fltHalf * 0.5 + vc3Under, vc3B - vc3Rb * fltHalf * 0.5 + vc3Under, vc3B + vc3Rb * fltHalf * 0.5 + vc3Under, vc3A + vc3Ra * fltHalf * 0.5 + vc3Under,
			Vector2.ZERO, Vector2(fltLong, fltHalf), Stuff.RENDER, false, Vector3.ZERO, Vector3.DOWN)
	_colTint = Color(0.2, 0.2, 0.21) if not bolRail else COL_CONCRETE
	_quad(vc3A - vc3Ra * fltHalf, vc3B - vc3Rb * fltHalf, vc3B + vc3Rb * fltHalf, vc3A + vc3Ra * fltHalf, Vector2.ZERO, Vector2(fltLong, fltHalf * 2.0), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
	if bolRail:
		return
	# Lamps on thin posts, first on one side and then on the other.
	var fltDone: float = 0.0
	for intBefore: int in intPoint:
		fltDone += _point_of(dicOne, intBefore).distance_to(_point_of(dicOne, intBefore + 1))
	for intLamp: int in range(ceili(fltDone / FLT_LAMPS), ceili((fltDone + fltLong) / FLT_LAMPS)):
		var fltShare: float = (float(intLamp) * FLT_LAMPS - fltDone) / maxf(fltLong, 0.01)
		var vc3Side: Vector3 = vc3Ra * (1.0 if (intLamp & 1) == 0 else -1.0)
		var trnLamp: Transform3D = Transform3D(Basis(vc3Side, Vector3.UP, vc3Side.cross(Vector3.UP)), vc3A.lerp(vc3B, fltShare) + vc3Side * (fltHalf - 0.12))
		_colTint = COL_CONCRETE
		_block(trnLamp, Vector3(0.0, FLT_WALL, 0.0), Vector3(0.08, 7.5, 0.08), Vector3(0.05, 0.0, 0.05), Stuff.RENDER)
		_colTint = COL_LAMP
		_block(trnLamp, Vector3(-0.9, FLT_WALL + 7.4, 0.0), Vector3(0.9, 0.14, 0.16), Vector3(0.9, 0.0, 0.16), Stuff.GLOW)


## One pier under the middle, with a head as wide as the deck needs.
func _stand(dicOne: Dictionary, intPoint: int, cbGround: Callable) -> void:
	var vc3Top: Vector3 = _point_of(dicOne, intPoint)
	var fltFoot: float = float(cbGround.call(vc3Top.x, vc3Top.z)) - FLT_FOOT
	var fltHigh: float = vc3Top.y - FLT_THICK - fltFoot
	if fltHigh < FLT_FOOT + 0.5: # It lies on the ground here.
		return
	var vc3Right: Vector3 = _right_of(dicOne, intPoint)
	var trnPier: Transform3D = Transform3D(Basis(vc3Right, Vector3.UP, vc3Right.cross(Vector3.UP)), Vector3(vc3Top.x, fltFoot, vc3Top.z) - vc3Middle)
	var fltWide: float = float(dicOne.get("wide", 7.5)) * 0.5
	_colTint = COL_CONCRETE
	_block(trnPier, Vector3.ZERO, Vector3(FLT_PIER_HALF, fltHigh - 1.0, FLT_PIER_HALF * 0.85), Vector3(FLT_PIER_HALF, 0.0, FLT_PIER_HALF * 0.85), Stuff.RENDER)
	_block(trnPier, Vector3(0.0, fltHigh - 1.9, 0.0), Vector3(FLT_PIER_HALF, 2.0, FLT_PIER_HALF), Vector3(fltWide * 0.8, 0.0, FLT_PIER_HALF), Stuff.RENDER)


## Where a road is in the way of a pier: a leg on each side of it and a beam across.
func _frame_over(vc3A: Vector3, vc3B: Vector3, cbGround: Callable) -> void:
	var vc3Across: Vector3 = (vc3B - vc3A).normalized()
	var bssFrame: Basis = Basis(vc3Across, Vector3.UP, vc3Across.cross(Vector3.UP))
	_colTint = COL_CONCRETE
	for vc3Leg: Vector3 in [vc3A, vc3B]:
		var fltFoot: float = float(cbGround.call(vc3Leg.x, vc3Leg.z)) - FLT_FOOT
		_block(Transform3D(bssFrame, Vector3(vc3Leg.x, fltFoot, vc3Leg.z) - vc3Middle), Vector3.ZERO, Vector3(FLT_LEG_HALF, vc3Leg.y - fltFoot, FLT_LEG_HALF), Vector3(FLT_LEG_HALF, 0.0, FLT_LEG_HALF), Stuff.RENDER)
	_block(Transform3D(bssFrame, (vc3A + vc3B) * 0.5 - vc3Middle), Vector3(0.0, -FLT_FRAME_DEEP, 0.0), Vector3(vc3A.distance_to(vc3B) * 0.5, FLT_FRAME_DEEP, FLT_LEG_HALF), Vector3(vc3A.distance_to(vc3B) * 0.5, 0.0, FLT_LEG_HALF), Stuff.RENDER)


# ---------------------------------------------------------------- the great bridge

## What holds up a suspension bridge like the one in Tokyo's harbour: two white towers, their cables and hangers, and the
## lattice under its road, which is one of the viaducts. dicOne is from PlaceMap.arrLandmarks; vc3At is on the sea.
func suspension_bridge(dicOne: Dictionary, vc3At: Vector3) -> Array:
	vc3Middle = vc3At
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP, float(dicOne.turn)), Vector3.ZERO)
	var fltLong: float = maxf(float(dicOne.long), 50.0) * 0.5
	var fltEnd: float = fltLong + maxf(float(dicOne.side), 20.0)
	var fltDeck: float = float(dicOne.deck)
	var fltHigh: float = maxf(float(dicOne.high), fltDeck + 20.0)
	var fltUnder: float = fltDeck - FLT_LATTICE
	for fltWay: float in [-1.0, 1.0]:
		var trnTower: Transform3D = trnAt.translated_local(Vector3(0.0, 0.0, fltLong * fltWay))
		_solid(trnTower, Vector3(-FLT_HALF - 8.0, -12.0, -11.0), Vector3(FLT_HALF + 8.0, 5.0, 11.0), Stuff.RENDER, COL_CONCRETE)
		_solid(trnAt.translated_local(Vector3(0.0, 0.0, fltEnd * fltWay)), Vector3(-FLT_HALF - 3.0, -12.0, -9.0), Vector3(FLT_HALF + 3.0, fltUnder, 9.0), Stuff.RENDER, COL_CONCRETE)
		for fltSide: float in [-1.0, 1.0]:
			_colTint = COL_WHITE_STEEL
			_block(trnTower, Vector3((FLT_HALF + 2.2) * fltSide, 5.0, 0.0), Vector3(2.6, fltHigh - 5.0, 3.4), Vector3(1.9, 0.0, 2.6), Stuff.RENDER)
			_colTint = CityLook.COL_AIRCRAFT
			_block(trnTower, Vector3((FLT_HALF + 2.2) * fltSide, fltHigh, 0.0), Vector3(0.6, 1.2, 0.6), Vector3(0.6, 0.0, 0.6), Stuff.GLOW)
		for fltUp: float in [fltUnder - 5.0, lerpf(fltDeck, fltHigh, 0.5), fltHigh - 7.0]:
			_colTint = COL_WHITE_STEEL
			_block(trnTower, Vector3(0.0, fltUp, 0.0), Vector3(FLT_HALF + 1.5, 4.5, 2.2), Vector3(FLT_HALF + 1.5, 0.0, 2.2), Stuff.RENDER)
			_colTint = COL_CABLE_LAMP * 0.4
			_block(trnTower, Vector3(0.0, fltUp - 0.6, 0.0), Vector3(FLT_HALF, 0.5, 2.3), Vector3(FLT_HALF, 0.0, 2.3), Stuff.GLOW)
	var intHangers: int = roundi(fltEnd * 2.0 / FLT_HANGERS)
	for fltSide: float in [-1.0, 1.0]:
		var fltX: float = (FLT_HALF + 1.2) * fltSide
		for intHanger: int in intHangers:
			var fltA: float = lerpf(-fltEnd, fltEnd, float(intHanger) / float(intHangers))
			var fltB: float = lerpf(-fltEnd, fltEnd, float(intHanger + 1) / float(intHangers))
			var fltUpA: float = _cable(fltA, fltLong, fltEnd, fltDeck, fltHigh)
			var fltUpB: float = _cable(fltB, fltLong, fltEnd, fltDeck, fltHigh)
			_beam(trnAt, Vector3(fltX, fltUpA, fltA), Vector3(fltX, fltUpB, fltB), 0.9, COL_WHITE_STEEL)
			if fltUpB > fltDeck + 2.0 and absf(absf(fltB) - fltLong) > 6.0:
				_beam(trnAt, Vector3(fltX, fltDeck - 1.0, fltB), Vector3(fltX, fltUpB, fltB), 0.22, COL_WHITE_STEEL)
			_colTint = COL_CABLE_LAMP
			_block(trnAt, Vector3(fltX, fltUpB + 0.4, fltB), Vector3(0.5, 0.9, 0.5), Vector3(0.5, 0.0, 0.5), Stuff.GLOW)
			# The lattice: a beam along its foot and its top, and slanting ones between them.
			_beam(trnAt, Vector3(fltX, fltUnder, fltA), Vector3(fltX, fltUnder, fltB), 1.2, COL_WHITE_STEEL)
			_beam(trnAt, Vector3(fltX, fltDeck - 1.2, fltA), Vector3(fltX, fltDeck - 1.2, fltB), 1.0, COL_WHITE_STEEL)
			var fltMiddle: float = (fltA + fltB) * 0.5
			_beam(trnAt, Vector3(fltX, fltUnder, fltA), Vector3(fltX, fltDeck - 1.2, fltMiddle), 0.6, COL_WHITE_STEEL)
			_beam(trnAt, Vector3(fltX, fltDeck - 1.2, fltMiddle), Vector3(fltX, fltUnder, fltB), 0.6, COL_WHITE_STEEL)
	# The lower deck, which a road can lie on: that has its own tarmac.
	_solid(trnAt, Vector3(-FLT_HALF, fltUnder - 0.6, -fltEnd), Vector3(FLT_HALF, fltUnder - 0.2, fltEnd), Stuff.RENDER, COL_SOFFIT)
	# Lamps under the upper one, over both sides of the road.
	var intLamps: int = roundi(fltEnd * 2.0 / FLT_DECK_LAMPS)
	_colTint = COL_LAMP
	for intLamp: int in intLamps:
		var fltAt: float = lerpf(-fltEnd, fltEnd, (float(intLamp) + 0.5) / float(intLamps))
		for fltX: float in [-9.0, 9.0]:
			_block(trnAt, Vector3(fltX, fltDeck - 1.75, fltAt), Vector3(0.2, 0.3, 1.6), Vector3(0.2, 0.0, 1.6), Stuff.GLOW)
	_solid(trnAt, Vector3(-FLT_HALF - 1.0, fltDeck - 1.5, -fltEnd), Vector3(FLT_HALF + 1.0, fltDeck - 0.7, fltEnd), Stuff.RENDER, COL_SOFFIT)
	_colTint = Color.BLACK
	return _arrays()


## How high the cable hangs here, this far from the middle of the bridge: in a bow between the towers, and down to the road
## at the ends.
static func _cable(fltAt: float, fltLong: float, fltEnd: float, fltDeck: float, fltHigh: float) -> float:
	var fltOff: float = absf(fltAt)
	if fltOff <= fltLong:
		return lerpf(fltDeck + 5.0, fltHigh, pow(fltOff / fltLong, 2.0))
	var fltShare: float = (fltOff - fltLong) / (fltEnd - fltLong)
	return lerpf(fltHigh, fltDeck, fltShare) - 4.0 * fltShare * (1.0 - fltShare) * 3.0
