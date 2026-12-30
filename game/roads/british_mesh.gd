class_name BritishMesh
extends CityMesh
## Builds the buildings in the middle of a British city (CityLook.bolBritish): fronts of stone, stucco or brick with a cornice, slate roofs
## with chimneys and dormers, and at the foot of those by a road shops with their names, or front doors. The shader draws the
## windows. All other houses are as CityMesh and those before it have them.
##
## Drop it in: you don't; RealTownView uses it for every real place. Only made-up names, no real brands.

const FLT_CORNICE_OUT: float = 0.38
const FLT_CORNICE_HIGH: float = 0.5
## How far a slate roof leans back over its height (m), at most this share of the building's shorter side.
const FLT_LEAN: float = 1.7
const FLT_LEAN_SHARE: float = 0.3
## A chimney stack this often along a roof (m), at most so many.
const FLT_STACKS: float = 9.0
const INT_STACKS: int = 5
const VC3_STACK: Vector3 = Vector3(0.75, 2.2, 1.7)
## A dormer over every other window, at most so many on a front.
const INT_DORMERS: int = 14
## Shops about so wide (m), how high their windows and the board with the name are, and how much of the wall one needs.
const FLT_SHOP_WIDE: float = 6.4
const FLT_WINDOW: float = 2.75
const FLT_BOARD: float = 0.72
const INT_MOST_SHOPS: int = 12
## Front doors: one for so many windows, and what is in front of those of stucco houses (m).
const INT_DOOR_EVERY: int = 3
const INT_MOST_DOORS: int = 10
const FLT_PORTICO: float = 0.9
const COL_ROOF_LEAD: Color = Color(0.4, 0.41, 0.42)
const COL_POTS: Color = Color(0.62, 0.32, 0.2)
const COL_STACK: Color = Color(0.5, 0.36, 0.28)
const COL_PORTLAND: Color = Color(0.8, 0.78, 0.71)
const COL_STUCCO: Color = Color(0.86, 0.84, 0.79)
const ARR_FRONT_DOORS: Array[Color] = [Color(0.03, 0.03, 0.035), Color(0.05, 0.1, 0.2), Color(0.04, 0.16, 0.1), Color(0.4, 0.04, 0.05), Color(0.03, 0.03, 0.035)]


static func is_british(objHouse: RoadPlaces.House) -> bool:
	return CityLook.bolBritish and objHouse.intKind == RealHouses.Kind.APARTMENTS


## Up to where its walls go (m): above that are its slates, if it has any.
static func eaves(objHouse: RoadPlaces.House) -> float:
	return objHouse.vc3Size.y - (CityLook.FLT_SLATES if CityLook.has_slates(objHouse.colWall) else 0.0)


func _shell(objHouse: RoadPlaces.House) -> void:
	if not is_british(objHouse):
		super._shell(objHouse)
		return
	var trnAt: Transform3D = _in_mesh(objHouse.trnAt)
	var fltEaves: float = eaves(objHouse)
	var intFront: CityLook.Front = CityLook.front(objHouse.colWall)
	var colTrim: Color = COL_PORTLAND if intFront == CityLook.Front.BRICK else objHouse.colWall.lightened(0.15)
	for intSide: int in 4:
		var trnSide: Transform3D = _in_mesh(side(objHouse, intSide))
		var fltHalf: float = side_long(objHouse, intSide) * 0.5
		_colTint = objHouse.colWall
		_city_wall(trnSide, fltHalf, -RoadPlaces.FLT_FOOT, fltEaves, float(intSide) * 256.0, Stuff.SASH)
		_cornice(trnSide, fltHalf, fltEaves, FLT_CORNICE_OUT * (0.5 if intFront == CityLook.Front.BRICK else 1.0), colTrim)
	var vc2Half: Vector2 = Vector2(objHouse.vc3Size.x, objHouse.vc3Size.z) * 0.5
	if CityLook.has_slates(objHouse.colWall):
		_slates(objHouse, trnAt, fltEaves, vc2Half)
		return
	for intSide: int in 4: # A low wall round a flat roof.
		var trnSide: Transform3D = _in_mesh(side(objHouse, intSide))
		_colTint = colTrim
		_city_wall(trnSide, side_long(objHouse, intSide) * 0.5, fltEaves, fltEaves + FLT_PARAPET, 0.0, Stuff.RENDER)
	_colTint = objHouse.colRoof
	_flat_roof(trnAt, vc2Half, fltEaves + FLT_PARAPET)


func _flat_roof(trnAt: Transform3D, vc2Half: Vector2, fltUp: float) -> void:
	_quad(trnAt * Vector3(-vc2Half.x, fltUp, vc2Half.y), trnAt * Vector3(vc2Half.x, fltUp, vc2Half.y), trnAt * Vector3(vc2Half.x, fltUp, -vc2Half.y), trnAt * Vector3(-vc2Half.x, fltUp, -vc2Half.y),
			Vector2.ZERO, vc2Half * 2.0, Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)


## A ledge along the top of a wall: sloping out below, an edge, and flat above. It goes round the corners.
func _cornice(trnSide: Transform3D, fltHalf: float, fltTop: float, fltOut: float, colTrim: Color) -> void:
	_colTint = colTrim
	var arrOutline: Array[Vector2] = [Vector2(0.0, fltTop - FLT_CORNICE_HIGH), Vector2(fltOut, fltTop - FLT_CORNICE_HIGH * 0.4), Vector2(fltOut, fltTop), Vector2(0.0, fltTop + 0.03)]
	for intFace: int in 3:
		var vc2Low: Vector2 = arrOutline[intFace]
		var vc2High: Vector2 = arrOutline[intFace + 1]
		var vc3Out: Vector3 = trnSide.basis * Vector3(0.0, vc2Low.x - vc2High.x, vc2High.y - vc2Low.y)
		_quad(trnSide * Vector3(-fltHalf - vc2Low.x, vc2Low.y, vc2Low.x), trnSide * Vector3(fltHalf + vc2Low.x, vc2Low.y, vc2Low.x), trnSide * Vector3(fltHalf + vc2High.x, vc2High.y, vc2High.x), trnSide * Vector3(-fltHalf - vc2High.x, vc2High.y, vc2High.x),
				Vector2.ZERO, Vector2(fltHalf * 2.0, 0.4), Stuff.RENDER, false, Vector3.ZERO, vc3Out)


static func _lean(vc3Size: Vector3) -> float:
	return minf(FLT_LEAN, minf(vc3Size.x, vc3Size.z) * FLT_LEAN_SHARE)


## A steep slope of slates on all four sides, a flat top, and chimneys on brick and stucco houses.
func _slates(objHouse: RoadPlaces.House, trnAt: Transform3D, fltEaves: float, vc2Half: Vector2) -> void:
	var fltLean: float = _lean(objHouse.vc3Size)
	var fltTop: float = objHouse.vc3Size.y
	for intSide: int in 4:
		var trnSide: Transform3D = _in_mesh(side(objHouse, intSide))
		var fltHalf: float = side_long(objHouse, intSide) * 0.5
		_colTint = CityLook.COL_SLATES
		_quad(trnSide * Vector3(-fltHalf, fltEaves, 0.0), trnSide * Vector3(fltHalf, fltEaves, 0.0), trnSide * Vector3(fltHalf - fltLean, fltTop, -fltLean), trnSide * Vector3(-fltHalf + fltLean, fltTop, -fltLean),
				Vector2.ZERO, Vector2(fltHalf * 2.0, Vector2(fltLean, CityLook.FLT_SLATES).length()), Stuff.ROOF, false, Vector3.ZERO, trnSide.basis.z + Vector3.UP)
	_colTint = COL_ROOF_LEAD
	_flat_roof(trnAt, vc2Half - Vector2(fltLean, fltLean), fltTop)
	if CityLook.front(objHouse.colWall) == CityLook.Front.STONE:
		return
	# In a row along the longer way, across it.
	var bolAlongX: bool = vc2Half.x >= vc2Half.y
	var fltLong: float = maxf(vc2Half.x, vc2Half.y) * 2.0
	var intStacks: int = clampi(roundi(fltLong / FLT_STACKS), 1, INT_STACKS)
	var vc3Stack: Vector3 = VC3_STACK if bolAlongX else Vector3(VC3_STACK.z, VC3_STACK.y, VC3_STACK.x)
	for intStack: int in intStacks:
		var fltAt: float = ((float(intStack) + 0.5) / float(intStacks) - 0.5) * fltLong
		var fltAcross: float = (0.35 if (intStack & 1) == 0 else -0.35) * (minf(vc2Half.x, vc2Half.y) - fltLean)
		var vc3At: Vector3 = Vector3(fltAt, fltTop, fltAcross) if bolAlongX else Vector3(fltAcross, fltTop, fltAt)
		_block(trnAt, vc3At + Vector3(0.0, vc3Stack.y * 0.5 - 0.3, 0.0), vc3Stack, Stuff.RENDER, COL_STACK if CityLook.front(objHouse.colWall) == CityLook.Front.BRICK else COL_STUCCO.darkened(0.15))
		_block(trnAt, vc3At + Vector3(0.0, vc3Stack.y - 0.1, 0.0), Vector3(vc3Stack.x * 0.65, 0.5, vc3Stack.z * 0.8) if bolAlongX else Vector3(vc3Stack.x * 0.8, 0.5, vc3Stack.z * 0.65), Stuff.RENDER, COL_POTS)


# ---------------------------------------------------------------- seen near by, on the side by a road

func _trimmings(objHouse: RoadPlaces.House) -> void:
	if not is_british(objHouse):
		super._trimmings(objHouse)
		return
	if objHouse.intShown < 0:
		return
	var trnWorld: Transform3D = side(objHouse, objHouse.intShown)
	var trnSide: Transform3D = _in_mesh(trnWorld)
	var fltLong: float = side_long(objHouse, objHouse.intShown)
	var fltEaves: float = eaves(objHouse)
	if CityLook.has_slates(objHouse.colWall):
		_dormers(objHouse, trnSide, fltLong, fltEaves)
	if fltEaves < 5.5 or fltLong < 4.5:
		return
	if CityLook.has_shops(trnWorld.origin) and (objHouse.intDice >> 7) % 6 != 0:
		_shops(objHouse, trnSide, fltLong)
	else:
		_front_doors(objHouse, trnSide, fltLong, fltEaves)


## Windows in the slates, over those of the wall.
func _dormers(objHouse: RoadPlaces.House, trnSide: Transform3D, fltLong: float, fltEaves: float) -> void:
	var intWindows: int = int(sashes(fltLong, fltEaves).x)
	var fltCell: float = fltLong / float(intWindows)
	var fltLean: float = _lean(objHouse.vc3Size)
	for intDormer: int in mini((intWindows + 1) >> 1, INT_DORMERS):
		var fltAt: float = (float(intDormer * 2 + (0 if (intWindows & 1) == 1 else 1)) + 0.5) * fltCell - fltLong * 0.5
		if absf(fltAt) > fltLong * 0.5 - fltLean - 0.8:
			continue
		var fltFoot: float = fltEaves + 0.45
		_block(trnSide, Vector3(fltAt, fltFoot + 0.8, -fltLean * 0.5 - 0.35), Vector3(1.35, 1.6, fltLean), Stuff.RENDER, CityLook.COL_SLATES)
		_block(trnSide, Vector3(fltAt, fltFoot + 1.65, -fltLean * 0.5 - 0.25), Vector3(1.6, 0.14, fltLean + 0.2), Stuff.RENDER, COL_ROOF_LEAD)
		_colTint = COL_STUCCO
		var fltFront: float = -0.34
		var fltFirst: float = float((objHouse.intDice & 0xff) * 16 + intDormer)
		_quad(trnSide * Vector3(fltAt - 0.95, fltFoot - 0.25, fltFront), trnSide * Vector3(fltAt + 0.95, fltFoot - 0.25, fltFront), trnSide * Vector3(fltAt + 0.95, fltFoot + 1.75, fltFront), trnSide * Vector3(fltAt - 0.95, fltFoot + 1.75, fltFront),
				Vector2(fltFirst, 0.0), Vector2(fltFirst + 1.0, 1.0), Stuff.FACADE, false, Vector3.ZERO, trnSide.basis.z)


## Painted shop fronts side by side, each with its name on a board and some with an awning.
func _shops(objHouse: RoadPlaces.House, trnSide: Transform3D, fltLong: float) -> void:
	var intShops: int = clampi(roundi(fltLong / FLT_SHOP_WIDE), 1, INT_MOST_SHOPS)
	var fltEach: float = fltLong / float(intShops)
	for intShop: int in intShops:
		var intOwn: int = hash([objHouse.intDice, objHouse.intShown, intShop, roundi(fltLong)]) & 0xffffff
		var colPaint: Color = CityLook.ARR_SHOP_FRONTS[intOwn % CityLook.ARR_SHOP_FRONTS.size()]
		var fltAt: float = ((float(intShop) + 0.5) / float(intShops) - 0.5) * fltLong
		var fltHalf: float = fltEach * 0.5 - 0.15
		_colTint = Color(objHouse.colWall, 1.0)
		var fltFirst: float = float(intOwn & 0xff) * 4.5
		_quad(trnSide * Vector3(fltAt - fltHalf, 0.0, 0.1), trnSide * Vector3(fltAt + fltHalf, 0.0, 0.1), trnSide * Vector3(fltAt + fltHalf, FLT_WINDOW, 0.1), trnSide * Vector3(fltAt - fltHalf, FLT_WINDOW, 0.1),
				Vector2(fltFirst, 0.0), Vector2(fltFirst + minf(fltHalf * 2.0, 4.49), FLT_SHOP), Stuff.SHOP, false, Vector3.ZERO, trnSide.basis.z)
		var fltDoor: float = fltAt + (fltHalf - 0.9) * (1.0 if (intOwn & 256) == 0 else -1.0)
		_block(trnSide, Vector3(fltAt, 0.05, 0.12), Vector3(fltHalf * 2.0, 0.95, 0.2), Stuff.RENDER, colPaint)
		_block(trnSide, Vector3(fltDoor, 1.2, 0.2), Vector3(1.0, 2.5, 0.1), Stuff.RENDER, colPaint.lightened(0.06))
		_block(trnSide, Vector3(fltDoor, 1.65, 0.24), Vector3(0.62, 1.25, 0.06), Stuff.RENDER, Color(0.1, 0.12, 0.13))
		for fltEnd: float in [-1.0, 1.0]:
			_block(trnSide, Vector3(fltAt + fltHalf * fltEnd, FLT_WINDOW * 0.5, 0.18), Vector3(0.3, FLT_WINDOW + 0.1, 0.3), Stuff.RENDER, colPaint)
		_block(trnSide, Vector3(fltAt, FLT_WINDOW + FLT_BOARD * 0.5, 0.2), Vector3(fltHalf * 2.0 + 0.3, FLT_BOARD, 0.34), Stuff.RENDER, colPaint)
		_block(trnSide, Vector3(fltAt, FLT_WINDOW + FLT_BOARD + 0.05, 0.26), Vector3(fltHalf * 2.0 + 0.3, 0.12, 0.5), Stuff.RENDER, colPaint.lightened(0.1))
		var fltName: float = minf(fltHalf * 2.0 - 0.2, (FLT_BOARD - 0.04) * 4.0)
		board(trnSide, Vector3(fltAt, FLT_WINDOW + FLT_BOARD * 0.5, 0.385), Vector2(fltName, fltName * 0.25), CityLook.shop_name((intOwn >> 9) % CityLook.INT_SHOPS), CityLook.Sign.ROAD, colPaint)
		if (intOwn >> 14) % 4 == 0:
			_awning_over(trnSide, fltAt - fltHalf, fltAt + fltHalf, FLT_WINDOW + 0.02, CityLook.ARR_AWNINGS[(intOwn >> 16) % CityLook.ARR_AWNINGS.size()])


## Where there are no shops: a front door for every few windows, with a portico on stucco houses, or one big one in stone.
func _front_doors(objHouse: RoadPlaces.House, trnSide: Transform3D, fltLong: float, fltEaves: float) -> void:
	var intFront: CityLook.Front = CityLook.front(objHouse.colWall)
	var intWindows: int = int(sashes(fltLong, fltEaves).x)
	var fltCell: float = fltLong / float(intWindows)
	var intDoors: int = 1 if intFront == CityLook.Front.STONE else clampi(floori(float(intWindows) / float(INT_DOOR_EVERY)), 1, INT_MOST_DOORS)
	for intDoor: int in intDoors:
		var intCell: int = (intWindows >> 1) if intDoors == 1 else intDoor * INT_DOOR_EVERY + 1
		var fltAt: float = (float(intCell) + 0.5) * fltCell - fltLong * 0.5
		if absf(fltAt) + 0.9 > fltLong * 0.5:
			continue
		var colFrame: Color = COL_PORTLAND if intFront == CityLook.Front.STONE else COL_STUCCO
		_block(trnSide, Vector3(fltAt, 1.55, 0.03), Vector3(1.85, 3.3, 0.14), Stuff.RENDER, colFrame)
		_block(trnSide, Vector3(fltAt, 1.15, 0.08), Vector3(1.1, 2.3, 0.12), Stuff.RENDER, ARR_FRONT_DOORS[hash([objHouse.intDice, intDoor]) % ARR_FRONT_DOORS.size()])
		_block(trnSide, Vector3(fltAt, 2.6, 0.08), Vector3(1.1, 0.42, 0.1), Stuff.RENDER, Color(0.12, 0.14, 0.16)) # The light over it.
		_block(trnSide, Vector3(fltAt, -0.45, 0.35), Vector3(1.9, 0.9, 0.75), Stuff.KERB, Color.BLACK)
		if intFront == CityLook.Front.STUCCO:
			for fltEnd: float in [-0.85, 0.85]:
				_block(trnSide, Vector3(fltAt + fltEnd, 1.45, FLT_PORTICO - 0.15), Vector3(0.26, 2.95, 0.26), Stuff.RENDER, COL_STUCCO)
			_block(trnSide, Vector3(fltAt, 3.1, FLT_PORTICO * 0.5), Vector3(2.2, 0.4, FLT_PORTICO + 0.1), Stuff.RENDER, COL_STUCCO)
		else:
			_block(trnSide, Vector3(fltAt, 3.25, 0.2), Vector3(2.1, 0.22, 0.45), Stuff.RENDER, colFrame)
