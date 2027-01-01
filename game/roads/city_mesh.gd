class_name CityMesh
extends BargeMesh
## Builds the towers, blocks of flats and halls of a big city (CityLook), with shops and signs on the side that is by a road.
## All other houses are as BargeMesh and those before it have them.
##
## Drop it in: you don't; RealTownView uses it for every real place.

const FLT_PARAPET: float = 0.9
const FLT_SHOP: float = 3.4
const COL_DARK_FRAME: Color = Color(0.13, 0.14, 0.15)
const COL_PLANT: Color = Color(0.55, 0.57, 0.58)


static func is_city(intKind: RealHouses.Kind) -> bool:
	return intKind in [RealHouses.Kind.TOWER, RealHouses.Kind.APARTMENTS, RealHouses.Kind.HALL]


## intStreet: a number that its neighbours mostly have too, for the British city.
static func dress(objHouse: RoadPlaces.House, intStreet: int = 0) -> void:
	objHouse.bolBay = false
	objHouse.bolPorch = false
	objHouse.intStoreys = 0
	objHouse.fltRoof = 0.0
	if CityLook.bolBritish: # (No glass there on what is low.)
		objHouse.intKind = RealHouses.Kind.TOWER if objHouse.intKind == RealHouses.Kind.TOWER and objHouse.vc3Size.y > CityLook.FLT_BRITISH_HIGH else RealHouses.Kind.APARTMENTS
	if CityLook.bolBritish and objHouse.intKind != RealHouses.Kind.TOWER:
		objHouse.colWall = CityLook.british_wall(objHouse.intDice, intStreet, Vector2(minf(objHouse.vc3Size.x, objHouse.vc3Size.z), objHouse.vc3Size.y))
	else:
		objHouse.colWall = CityLook.wall(objHouse.intKind, objHouse.intDice)
	objHouse.colRoof = CityLook.flat_top()


## What its front and back are made of, and its ends.
static func stuff(intKind: RealHouses.Kind, bolEnd: bool) -> Stuff:
	if CityLook.bolBritish and intKind != RealHouses.Kind.TOWER:
		return Stuff.SASH
	if intKind == RealHouses.Kind.APARTMENTS or CityLook.bolRiviera: # (Balconies on every front there.)
		return Stuff.END_WALL if bolEnd else Stuff.BALCONIES
	return Stuff.TOWER if intKind == RealHouses.Kind.TOWER else Stuff.CLADDING


## One of its four sides: 0 its front, then the one on its right and so on. +z is out of the wall, and +x to the right of
## whoever looks at it.
static func side(objHouse: RoadPlaces.House, intSide: int) -> Transform3D:
	var fltOut: float = (objHouse.vc3Size.z if (intSide & 1) == 0 else objHouse.vc3Size.x) * 0.5
	return objHouse.trnAt * Transform3D(Basis(Vector3.UP, PI * 0.5 * float(intSide)), Vector3.ZERO).translated_local(Vector3(0.0, 0.0, fltOut))


static func side_long(objHouse: RoadPlaces.House, intSide: int) -> float:
	return objHouse.vc3Size.x if (intSide & 1) == 0 else objHouse.vc3Size.z


## The side with shops and signs is the one nearest to a road, if any is near enough.
static func find_shown(objHouse: RoadPlaces.House, objGround: RoadGround) -> void:
	objHouse.intShown = -1
	var fltBest: float = CityLook.FLT_SHOWN
	for intSide: int in 4:
		var trnSide: Transform3D = side(objHouse, intSide)
		var fltFar: float = objGround.distance(trnSide.origin.x, trnSide.origin.z)
		if fltFar < fltBest:
			fltBest = fltFar
			objHouse.intShown = intSide


## The narrower part with the lifts and tanks on top of a high one: its size, or zero without one.
static func crown(objHouse: RoadPlaces.House) -> Vector3:
	if objHouse.intKind == RealHouses.Kind.HALL or objHouse.vc3Size.y < (CityLook.FLT_BRITISH_HIGH if CityLook.bolBritish else 24.0):
		return Vector3.ZERO
	var fltShare: float = 0.45 + 0.08 * float((objHouse.intDice >> 4) & 3)
	return Vector3(objHouse.vc3Size.x * fltShare, 3.5 + float((objHouse.intDice >> 6) & 3) * 1.6, objHouse.vc3Size.z * fltShare)


## The board on the roof of some that stand by a road: its size, or zero without one.
static func roof_board(objHouse: RoadPlaces.House) -> Vector2:
	if not CityLook.bolOn or objHouse.intShown < 0 or objHouse.intKind != RealHouses.Kind.TOWER or objHouse.vc3Size.y > 48.0 or (objHouse.intDice & 3) == 0:
		return Vector2.ZERO
	var fltWide: float = minf(side_long(objHouse, objHouse.intShown) * 0.75, 16.0)
	return Vector2(fltWide, fltWide * 0.25) if fltWide > 5.0 else Vector2.ZERO


static func board_colour(objHouse: RoadPlaces.House) -> Color:
	return CityLook.ARR_NEON[(objHouse.intDice >> 5) % CityLook.ARR_NEON.size()]


## The same as blocks, for far off: rows as RealTownView._blocks() makes them, with what each is made of in the first
## colour. The shader puts the windows on them.
static func far_blocks(arrHouses: Array[RoadPlaces.House], vc3From: Vector3) -> PackedFloat32Array:
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	for objHouse: RoadPlaces.House in arrHouses:
		var vc3Size: Vector3 = objHouse.vc3Size
		var trnAt: Transform3D = Transform3D(objHouse.trnAt.basis, objHouse.trnAt.origin - vc3From)
		_far_block(fltOut, trnAt, Vector3(0.0, -RoadPlaces.FLT_FOOT, 0.0), vc3Size + Vector3(0.0, RoadPlaces.FLT_FOOT, 0.0), stuff(objHouse.intKind, false), objHouse.colWall)
		if objHouse.fltFoot > RoadPlaces.FLT_FOOT: # (The shader counts its storeys from one depth for all.)
			_far_block(fltOut, trnAt, Vector3(0.0, -objHouse.fltFoot, 0.0), Vector3(vc3Size.x, objHouse.fltFoot - RoadPlaces.FLT_FOOT, vc3Size.z), Stuff.RENDER, objHouse.colWall)
		var vc3Crown: Vector3 = crown(objHouse)
		if vc3Crown != Vector3.ZERO:
			_far_block(fltOut, trnAt, Vector3(0.0, vc3Size.y, 0.0), vc3Crown, Stuff.RENDER, COL_PLANT)
		if vc3Size.y > CityLook.FLT_LIT:
			for fltEnd: float in [-0.47, 0.47]:
				_far_block(fltOut, trnAt, Vector3(vc3Size.x * fltEnd, vc3Size.y, vc3Size.z * fltEnd), Vector3(1.3, 1.3, 1.3), Stuff.GLOW, CityLook.COL_AIRCRAFT)
		var vc2Board: Vector2 = roof_board(objHouse)
		if vc2Board != Vector2.ZERO:
			var trnBoard: Transform3D = side(objHouse, objHouse.intShown).translated_local(Vector3(0.0, vc3Size.y + 1.6, -0.9))
			trnBoard.origin -= vc3From
			_far_block(fltOut, trnBoard, Vector3.ZERO, Vector3(vc2Board.x, vc2Board.y, 0.4), Stuff.GLOW, board_colour(objHouse) * 0.35)
	return fltOut


## vc3Foot is the middle of its foot.
static func _far_block(fltOut: PackedFloat32Array, trnAt: Transform3D, vc3Foot: Vector3, vc3Size: Vector3, intStuff: Stuff, colTint: Color) -> void:
	var vc3X: Vector3 = trnAt.basis.x * vc3Size.x
	var vc3Z: Vector3 = trnAt.basis.z * vc3Size.z
	var vc3At: Vector3 = trnAt * vc3Foot
	fltOut.append_array([vc3X.x, 0.0, vc3Z.x, vc3At.x, 0.0, vc3Size.y, 0.0, vc3At.y, vc3X.z, 0.0, vc3Z.z, vc3At.z, float(intStuff) / 32.0, colTint.r, colTint.g, colTint.b])


# ---------------------------------------------------------------- near by

func _shell(objHouse: RoadPlaces.House) -> void:
	if not is_city(objHouse.intKind):
		super._shell(objHouse)
		return
	var trnAt: Transform3D = _in_mesh(objHouse.trnAt)
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var fltHigh: float = objHouse.vc3Size.y
	for intSide: int in 4:
		var trnSide: Transform3D = _in_mesh(side(objHouse, intSide))
		var fltHalf: float = side_long(objHouse, intSide) * 0.5
		_colTint = objHouse.colWall
		_city_wall(trnSide, fltHalf, -objHouse.fltFoot, fltHigh, float(intSide) * 256.0, stuff(objHouse.intKind, (intSide & 1) == 1))
		_city_wall(trnSide, fltHalf, fltHigh, fltHigh + FLT_PARAPET, 0.0, Stuff.RENDER)
	_colTint = objHouse.colRoof
	_quad(trnAt * Vector3(-vc3Half.x, fltHigh + FLT_PARAPET, vc3Half.z), trnAt * Vector3(vc3Half.x, fltHigh + FLT_PARAPET, vc3Half.z), trnAt * Vector3(vc3Half.x, fltHigh + FLT_PARAPET, -vc3Half.z), trnAt * Vector3(-vc3Half.x, fltHigh + FLT_PARAPET, -vc3Half.z),
			Vector2.ZERO, Vector2(objHouse.vc3Size.x, objHouse.vc3Size.z), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
	var vc3Crown: Vector3 = crown(objHouse)
	if vc3Crown != Vector3.ZERO:
		_block(trnAt, Vector3(0.0, fltHigh + vc3Crown.y * 0.5, 0.0), vc3Crown, Stuff.RENDER, COL_PLANT)
	if fltHigh > CityLook.FLT_LIT:
		for fltEnd: float in [-0.47, 0.47]:
			_block(trnAt, Vector3(objHouse.vc3Size.x * fltEnd, fltHigh + 1.2, objHouse.vc3Size.z * fltEnd), Vector3(0.6, 0.8, 0.6), Stuff.GLOW, CityLook.COL_AIRCRAFT)
	if objHouse.intShown >= 0 and not CityLook.bolBritish: # (BritishMesh has theirs.)
		_street_front(objHouse)


func _city_wall(trnSide: Transform3D, fltHalf: float, fltFrom: float, fltTo: float, fltFirst: float, intStuff: Stuff) -> void:
	var vc2From: Vector2 = Vector2(fltFirst - fltHalf, fltFrom / CityLook.FLT_STOREY)
	var vc2To: Vector2 = Vector2(fltFirst + fltHalf, fltTo / CityLook.FLT_STOREY)
	if intStuff == Stuff.SASH:
		var vc2Many: Vector2 = sashes(fltHalf * 2.0, fltTo)
		vc2From = Vector2(fltFirst, fltFrom / fltTo * vc2Many.y)
		vc2To = Vector2(fltFirst + vc2Many.x, vc2Many.y)
	_quad(trnSide * Vector3(-fltHalf, fltFrom, 0.0), trnSide * Vector3(fltHalf, fltFrom, 0.0), trnSide * Vector3(fltHalf, fltTo, 0.0), trnSide * Vector3(-fltHalf, fltTo, 0.0),
			vc2From, vc2To, intStuff, false, Vector3.ZERO, trnSide.basis.z)


## How many windows and storeys a British front of this size has: whole ones, none cut off at a corner.
static func sashes(fltWide: float, fltHigh: float) -> Vector2:
	return Vector2(maxf(floorf(fltWide / CityLook.FLT_SASH + 0.5), 1.0), maxf(floorf(fltHigh / CityLook.FLT_STOREY + 0.5), 1.0))


## Shops along the pavement and signs over them.
func _street_front(objHouse: RoadPlaces.House) -> void:
	var trnSide: Transform3D = _in_mesh(side(objHouse, objHouse.intShown))
	var fltLong: float = side_long(objHouse, objHouse.intShown)
	var fltHigh: float = objHouse.vc3Size.y
	var intDice: int = objHouse.intDice
	if CityLook.bolRiviera:
		_awnings(objHouse, trnSide, fltLong)
		return
	if objHouse.intKind == RealHouses.Kind.HALL:
		if fltLong > 14.0 and fltHigh > 7.0: # Its name, right across.
			var fltName: float = minf(fltLong * 0.5, 18.0)
			board(trnSide, Vector3(0.0, fltHigh - fltName * 0.125 - 1.0, 0.12), Vector2(fltName, fltName * 0.25), CityLook.lying(intDice % CityLook.INT_LYING), CityLook.Sign.PANEL, _panel(intDice >> 4))
		return
	if fltHigh < 6.0 or fltLong < 6.0 or (objHouse.intKind == RealHouses.Kind.APARTMENTS and (intDice & 3) == 0):
		return
	# Lit windows down to the pavement, and a band over them with the shops' names.
	_colTint = objHouse.colWall
	_quad(trnSide * Vector3(-fltLong * 0.5 + 0.5, 0.0, 0.1), trnSide * Vector3(fltLong * 0.5 - 0.5, 0.0, 0.1), trnSide * Vector3(fltLong * 0.5 - 0.5, FLT_SHOP, 0.1), trnSide * Vector3(-fltLong * 0.5 + 0.5, FLT_SHOP, 0.1),
			Vector2(0.0, 0.0), Vector2(fltLong - 1.0, FLT_SHOP), Stuff.SHOP, false, Vector3.ZERO, trnSide.basis.z)
	_block(trnSide, Vector3(0.0, FLT_SHOP + 0.65, 0.3), Vector3(fltLong - 0.6, 1.3, 0.6), Stuff.RENDER, COL_DARK_FRAME)
	var intShops: int = clampi(roundi(fltLong / 9.0), 1, 6)
	for intShop: int in intShops:
		var intOwn: int = hash(Vector2i(intDice, intShop)) & 0xffff
		if (intOwn & 7) == 0:
			continue
		var fltAt: float = ((float(intShop) + 0.5) / float(intShops) - 0.5) * fltLong
		board(trnSide, Vector3(fltAt, FLT_SHOP + 0.65, 0.62), Vector2(4.6, 1.15), CityLook.lying((intOwn >> 3) % CityLook.INT_LYING), CityLook.Sign.PANEL if (intOwn & 24) != 0 else CityLook.Sign.PALE, _panel(intOwn >> 6))
	if objHouse.intKind == RealHouses.Kind.APARTMENTS:
		return
	var bolScreen: bool = _screen(objHouse, trnSide, fltLong)
	# Upright signs out over the pavement, one over the other, as many as there are storeys for.
	var intMost: int = mini(floori((fltHigh - 5.6) / 6.4), 3)
	for fltEnd: float in [-1.0, 1.0]:
		var intOwn: int = hash(Vector2(float(intDice), fltEnd)) & 0xffff
		if (intOwn & 3) == 0 or fltLong < 9.0 and fltEnd > 0.0:
			continue
		for intOver: int in mini(intMost, 1 + ((intOwn >> 2) & 3)):
			upright_sign(trnSide.translated_local(Vector3((fltLong * 0.5 - 0.5) * fltEnd, 5.6 + 6.4 * float(intOver), 0.0)), hash(Vector2i(intOwn, intOver)) & 0xffff)
	# A big one on the wall, higher up.
	if not bolScreen and fltHigh > 26.0 and fltLong > 13.0 and (intDice & 12) == 4:
		board(trnSide, Vector3(0.0, minf(fltHigh - 4.0, 22.0), 0.25), Vector2(11.0, 2.75), CityLook.lying((intDice >> 6) % 16), CityLook.Sign.NEON, board_colour(objHouse))
	var vc2Board: Vector2 = roof_board(objHouse)
	if vc2Board != Vector2.ZERO:
		var vc3Board: Vector3 = Vector3(0.0, fltHigh + 1.6 + vc2Board.y * 0.5, -0.9)
		_block(trnSide, vc3Board, Vector3(vc2Board.x, vc2Board.y, 0.3), Stuff.RENDER, COL_DARK_FRAME)
		board(trnSide, vc3Board + Vector3(0.0, 0.0, 0.17), vc2Board, CityLook.lying((intDice >> 6) % 16), CityLook.Sign.NEON, board_colour(objHouse))
		for fltPost: float in [-0.4, 0.4]:
			_block(trnSide, Vector3(vc2Board.x * fltPost, fltHigh + 1.0, -1.2), Vector3(0.25, 2.2, 0.25), Stuff.RENDER, COL_DARK_FRAME)


## By the Mediterranean: shop windows, and an awning over each. No writing.
func _awnings(objHouse: RoadPlaces.House, trnSide: Transform3D, fltLong: float) -> void:
	var intDice: int = objHouse.intDice
	if objHouse.vc3Size.y < 6.0 or fltLong < 6.0 or (intDice & 3) == 0:
		return
	var intShops: int = clampi(roundi(fltLong / 6.5), 1, 8)
	var fltEach: float = fltLong / float(intShops)
	for intShop: int in intShops:
		var intOwn: int = hash(Vector2i(intDice, intShop)) & 0xffff
		if (intOwn & 3) == 0:
			continue
		var fltA: float = (float(intShop) / float(intShops) - 0.5) * fltLong + 0.6
		var fltB: float = fltA + fltEach - 1.2
		_colTint = objHouse.colWall
		_quad(trnSide * Vector3(fltA, 0.0, 0.08), trnSide * Vector3(fltB, 0.0, 0.08), trnSide * Vector3(fltB, FLT_SHOP - 0.5, 0.08), trnSide * Vector3(fltA, FLT_SHOP - 0.5, 0.08),
				Vector2.ZERO, Vector2(fltB - fltA, FLT_SHOP), Stuff.SHOP, false, Vector3.ZERO, trnSide.basis.z)
		_awning_over(trnSide, fltA, fltB, FLT_SHOP, CityLook.ARR_AWNINGS[(intOwn >> 3) % CityLook.ARR_AWNINGS.size()])


## An awning on a wall between two places along it, coming down from so high up.
func _awning_over(trnSide: Transform3D, fltA: float, fltB: float, fltUp: float, colCloth: Color) -> void:
	_colTint = colCloth
	var vc3Edge: PackedVector3Array = PackedVector3Array([trnSide * Vector3(fltA - 0.2, fltUp, 0.05), trnSide * Vector3(fltB + 0.2, fltUp, 0.05), trnSide * Vector3(fltB + 0.2, fltUp - 0.55, 1.3), trnSide * Vector3(fltA - 0.2, fltUp - 0.55, 1.3)])
	var vc3Down: Vector3 = Vector3(0.0, 0.25, 0.0)
	for vc3Way: Vector3 in [Vector3.UP, Vector3.DOWN]:
		_quad(vc3Edge[0], vc3Edge[1], vc3Edge[2], vc3Edge[3], Vector2.ZERO, Vector2(fltB - fltA, 1.4), Stuff.RENDER, false, Vector3.ZERO, vc3Way)
	_quad(vc3Edge[3] - vc3Down, vc3Edge[2] - vc3Down, vc3Edge[2], vc3Edge[3], Vector2.ZERO, Vector2(fltB - fltA, 0.25), Stuff.RENDER, false, Vector3.ZERO, trnSide.basis.z)


## A great screen with moving pictures on the wall, by the famous crossing.
func _screen(objHouse: RoadPlaces.House, trnSide: Transform3D, fltLong: float) -> bool:
	if not CityLook.has_screens(side(objHouse, objHouse.intShown).origin):
		return false
	var fltWide: float = minf(fltLong - 4.0, CityLook.VC2_SCREEN.x)
	var vc2Size: Vector2 = Vector2(fltWide, minf(fltWide * CityLook.VC2_SCREEN.y / CityLook.VC2_SCREEN.x, objHouse.vc3Size.y - 7.5))
	if vc2Size.x < 5.0 or vc2Size.y < 3.0:
		return false
	var vc3At: Vector3 = Vector3(0.0, 6.5 + vc2Size.y * 0.5, 0.45)
	_block(trnSide, vc3At - Vector3(0.0, 0.0, 0.25), Vector3(vc2Size.x + 0.6, vc2Size.y + 0.6, 0.45), Stuff.RENDER, COL_DARK_FRAME)
	board(trnSide, vc3At, vc2Size, Rect2(0.0, 1.0, 1.0, -1.0), CityLook.Sign.SCREEN, Color8((objHouse.intDice >> 2) & 255, 0, 0))
	return true


static func _panel(intOwn: int) -> Color:
	return CityLook.ARR_PANELS[intOwn % CityLook.ARR_PANELS.size()]


## A flat board with writing: vc3At is its middle and rectCell where the writing is (CityLook.lying() or upright()).
func board(trnAt: Transform3D, vc3At: Vector3, vc2Size: Vector2, recCell: Rect2, intSign: CityLook.Sign, colTint: Color) -> void:
	_colTint = colTint
	var vc2Half: Vector2 = vc2Size * 0.5
	var vc2Mode: Vector2 = Vector2(float(intSign), 0.0)
	# (A hair less than the cell, to stay in the right whole number.)
	_quad(trnAt * (vc3At + Vector3(-vc2Half.x, -vc2Half.y, 0.0)), trnAt * (vc3At + Vector3(vc2Half.x, -vc2Half.y, 0.0)), trnAt * (vc3At + Vector3(vc2Half.x, vc2Half.y, 0.0)), trnAt * (vc3At + Vector3(-vc2Half.x, vc2Half.y, 0.0)),
			recCell.position + recCell.size * 0.01 + vc2Mode, recCell.end - recCell.size * 0.01 + vc2Mode, Stuff.SIGN, false, Vector3.ZERO, trnAt.basis.z)


## One that sticks out of a wall, to be read from both ways along the street. trnAt is its foot, on the wall.
func upright_sign(trnAt: Transform3D, intOwn: int) -> void:
	var intSign: CityLook.Sign = [CityLook.Sign.NEON, CityLook.Sign.PANEL, CityLook.Sign.NEON, CityLook.Sign.PALE][intOwn & 3]
	var colTint: Color = CityLook.ARR_NEON[(intOwn >> 2) % CityLook.ARR_NEON.size()] if intSign == CityLook.Sign.NEON else _panel(intOwn >> 2)
	var recCell: Rect2 = CityLook.upright((intOwn >> 5) % CityLook.INT_UPRIGHT)
	_block(trnAt, Vector3(0.0, 3.0, 1.0), Vector3(0.24, 6.1, 1.6), Stuff.RENDER, COL_DARK_FRAME)
	for fltFace: float in [-1.0, 1.0]:
		board(trnAt * Transform3D(Basis(Vector3.UP, PI * 0.5 * fltFace), Vector3(0.13 * fltFace, 3.0, 1.0)), Vector3.ZERO, Vector2(1.5, 6.0), recCell, intSign, colTint)


# ---------------------------------------------------------------- beside the road

## A blue board over the edge of the road, with white arrows and the places they lead to.
func _direction(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace)
	var intCells: PackedInt32Array = PackedInt32Array()
	for strCell: String in objPlace.strText.split(" "):
		intCells.append(int(strCell))
	var fltArm: float = 3.3 * -objPlace.fltSide * float(objPlace.intFacing)
	var trnBoard: Transform3D = trnAt.translated_local(Vector3(fltArm, 6.1, 0.0))
	_block(trnAt, Vector3(0.0, 3.4, -0.12), Vector3(0.2, 7.6, 0.2), Stuff.RENDER, COL_CITY_RAIL)
	for fltUp: float in [5.6, 6.6]:
		_block(trnAt, Vector3(fltArm * 0.5, fltUp, -0.12), Vector3(absf(fltArm), 0.1, 0.1), Stuff.RENDER, COL_CITY_RAIL)
	_block(trnBoard, Vector3.ZERO, Vector3(4.2, 2.6, 0.06), Stuff.RENDER, COL_CITY_RAIL)
	_block(trnBoard, Vector3(0.0, 0.0, 0.02), Vector3(4.08, 2.48, 0.06), Stuff.RENDER, CityLook.COL_ROAD_BLUE)
	# The junction as a picture: up from the bottom, and an arm for each way.
	_block(trnBoard, Vector3(0.0, -0.85 if intCells[1] < 0 else -0.45, 0.055), Vector3(0.2, 0.7 if intCells[1] < 0 else 1.5, 0.01), Stuff.RENDER, COL_CITY_RAIL)
	if intCells[1] >= 0:
		_point(trnBoard, Vector3(0.0, 0.3, 0.06), 0.0)
		board(trnBoard, Vector3(0.0, 0.88, 0.06), Vector2(2.3, 0.57), CityLook.lying(intCells[1]), CityLook.Sign.ROAD, CityLook.COL_ROAD_BLUE)
	for intSide: int in [0, 2]:
		if intCells[intSide] < 0:
			continue
		var fltWay: float = -1.0 if intSide == 0 else 1.0
		_block(trnBoard, Vector3(0.6 * fltWay, -0.5, 0.055), Vector3(1.2, 0.2, 0.01), Stuff.RENDER, COL_CITY_RAIL)
		_point(trnBoard, Vector3(1.2 * fltWay, -0.5, 0.06), -PI * 0.5 * fltWay)
		board(trnBoard, Vector3(1.15 * fltWay, 0.08, 0.06), Vector2(1.65, 0.41), CityLook.lying(intCells[intSide]), CityLook.Sign.ROAD, CityLook.COL_ROAD_BLUE)


## An arrow's head on a board, turned this far to the left from up.
func _point(trnBoard: Transform3D, vc3At: Vector3, fltTurn: float) -> void:
	_colTint = COL_CITY_RAIL
	var trnHead: Transform3D = trnBoard.translated_local(vc3At) * Transform3D(Basis(Vector3.BACK, fltTurn), Vector3.ZERO)
	_quad(trnHead * Vector3(-0.3, 0.0, 0.0), trnHead * Vector3(0.3, 0.0, 0.0), trnHead * Vector3(0.0, 0.4, 0.0), trnHead * Vector3(0.0, 0.4, 0.0), Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnBoard.basis.z)
