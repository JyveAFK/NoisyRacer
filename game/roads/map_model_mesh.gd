class_name MapModelMesh
extends RoadSideMesh
## Builds the models that a map file carries itself (its models.json), in place of the game's own or for a kind that the game
## hasn't got. Only shapes and colours are read from the file, never anything to run: maps come from other people.
## NoisyMapMaker's FORMAT.md says what is in one, and its models.py has the same limits: change both together.
##
## Drop it in: PlaceMap reads them with read(). LandmarkView shows those of landmarks with landmark(), and RealTownView
## those of kinds of buildings with buildings(), each as big as its building. What is solid is LandmarkMesh.solids_of().

## What a face can be made of, as the file says it. Those from STONE on have a colour of their own.
const DIC_STUFFS: Dictionary[String, Stuff] = {"plain": Stuff.RENDER, "brick": Stuff.BRICK, "tiles": Stuff.ROOF, "sheets": Stuff.CLADDING, "windows": Stuff.FACADE, "lamp": Stuff.GLOW,
	"stone": Stuff.STONE, "wood": Stuff.WOOD, "paving": Stuff.PAVING, "leaves": Stuff.LEAVES}
const ARR_UNCOLOURED: Array[String] = ["stone", "wood", "paving", "leaves"]
## The game builds these from sizes in the map.
const ARR_TO_MEASURE: Array[String] = ["suspension_bridge", "castle_wall"]

const INT_MOST: int = 64
const INT_MOST_TRIANGLES: int = 20000
const INT_MOST_TRIANGLES_BUILDING: int = 600
const INT_MOST_SOLID: int = 64
const INT_MOST_CORNERS: int = 32
const INT_MOST_OUTLINE: int = 64
const VC2I_SIDES: Vector2i = Vector2i(3, 32)
const INT_MOST_WINDOWS: int = 200
const INT_MOST_NAME: int = 40
## No shape goes further than this from the middle, nor higher up (m).
const FLT_REACH: float = 300.0
const FLT_HIGH: float = 600.0
## And nothing solid further than this (m): it has to stay within RealHouses.FLT_LANDMARK.
const FLT_REACH_SOLID: float = 160.0


## One model, ready to be built anywhere. Never changed once it is read, so any thread may use it.
class Model:
	extends RefCounted
	## The corners of all its faces, those of each against the clock as seen from outside, and how many each has.
	var vc3Corners: PackedVector3Array = PackedVector3Array()
	var intCorners: PackedInt32Array = PackedInt32Array()
	## For each face: what it is made of, its colour, and how many windows across and up it has (ZERO without).
	var intStuffs: PackedInt32Array = PackedInt32Array()
	var colTints: PackedColorArray = PackedColorArray()
	var vc2Windows: PackedVector2Array = PackedVector2Array()
	var intTriangles: int = 0
	## What of it is solid, seen from above and from its middle (m).
	var recSolids: Array[Rect2] = []

	func add_face(vc3Face: PackedVector3Array, intStuff: Stuff, colTint: Color, vc2Panes: Vector2 = Vector2.ZERO) -> void:
		vc3Corners.append_array(vc3Face)
		intCorners.append(vc3Face.size())
		intStuffs.append(intStuff)
		colTints.append(colTint)
		vc2Windows.append(vc2Panes)
		intTriangles += vc3Face.size() - 2

	## The box round all of it.
	func bounds() -> AABB:
		var boxAll: AABB = AABB(vc3Corners[0], Vector3.ZERO)
		for vc3Corner: Vector3 in vc3Corners:
			boxAll = boxAll.expand(vc3Corner)
		return boxAll


# ---------------------------------------------------------------- reading

## The models in a map file's models.json, by kind. One with anything wrong in it is left out, so that the game's own is
## there. arrBuildings has the file's names for kinds of buildings: those can be there many times, so they have to be simple.
static func read(varModels: Variant, arrBuildings: Array) -> Dictionary[String, Model]:
	var dicOut: Dictionary[String, Model] = {}
	if not varModels is Dictionary:
		return dicOut
	for varKind: Variant in (varModels as Dictionary).keys().slice(0, INT_MOST):
		var strKind: String = str(varKind)
		if strKind.length() > INT_MOST_NAME or ARR_TO_MEASURE.has(strKind):
			continue
		var objModel: Model = _model(varModels[varKind], INT_MOST_TRIANGLES_BUILDING if arrBuildings.has(strKind) else INT_MOST_TRIANGLES)
		if objModel == null:
			push_warning("The map's own model of %s can't be used." % strKind.left(INT_MOST_NAME).c_escape())
		else:
			dicOut[strKind] = objModel
	return dicOut


static func _model(varModel: Variant, intMost: int) -> Model:
	if not varModel is Dictionary or not varModel.get("shapes") is Array:
		return null
	var objModel: Model = Model.new()
	for varShape: Variant in varModel.shapes as Array:
		if not varShape is Dictionary or not _add_shape(objModel, varShape as Dictionary) or objModel.intTriangles > intMost:
			return null
	if objModel.intCorners.is_empty():
		return null
	for vc3Corner: Vector3 in objModel.vc3Corners:
		if Vector2(vc3Corner.x, vc3Corner.z).length() > FLT_REACH + 0.1 or vc3Corner.y < -FLT_REACH - 0.1 or vc3Corner.y > FLT_HIGH + 0.1:
			return null
	if varModel.get("solid", []) is not Array or (varModel.get("solid", []) as Array).size() > INT_MOST_SOLID:
		return null
	for varSolid: Variant in varModel.get("solid", []) as Array:
		var fltSolid: PackedFloat64Array = _numbers(varSolid, 4)
		if fltSolid.is_empty() or fltSolid[2] <= 0.0 or fltSolid[3] <= 0.0:
			return null
		var vc2Size: Vector2 = Vector2(fltSolid[2], fltSolid[3])
		var recSolid: Rect2 = Rect2(Vector2(fltSolid[0], fltSolid[1]) - vc2Size * 0.5, vc2Size)
		if (recSolid.get_center().abs() + vc2Size * 0.5).length() > FLT_REACH_SOLID + 0.1:
			return null
		objModel.recSolids.append(recSolid)
	return objModel


## Says whether it made sense.
static func _add_shape(objModel: Model, dicShape: Dictionary) -> bool:
	var strStuff: String = str(dicShape.get("of", "plain"))
	if not DIC_STUFFS.has(strStuff):
		return false
	var intStuff: Stuff = DIC_STUFFS[strStuff]
	var colTint: Color = Color.BLACK
	if not ARR_UNCOLOURED.has(strStuff):
		if not Color.html_is_valid(str(dicShape.get("color", ""))):
			return false
		colTint = Color.html(str(dicShape.color))
	if str(dicShape.get("shape")) == "faces":
		return intStuff != Stuff.FACADE and _add_faces(objModel, dicShape, intStuff, colTint)
	var fltAt: PackedFloat64Array = _numbers(dicShape.get("at", [0.0, 0.0, 0.0]), 3)
	var fltTurn: PackedFloat64Array = _numbers([dicShape.get("turn", 0.0)], 1)
	if fltAt.is_empty() or fltTurn.is_empty():
		return false
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(fltTurn[0])), Vector3(fltAt[0], fltAt[1], fltAt[2]))
	match str(dicShape.get("shape")):
		"block":
			return _add_block(objModel, dicShape, trnAt, intStuff, colTint)
		"round":
			return intStuff != Stuff.FACADE and _add_round(objModel, dicShape, trnAt, intStuff, colTint)
	return false


static func _add_block(objModel: Model, dicShape: Dictionary, trnAt: Transform3D, intStuff: Stuff, colTint: Color) -> bool:
	var fltSize: PackedFloat64Array = _numbers(dicShape.get("size"), 3)
	if fltSize.is_empty():
		return false
	var fltTop: PackedFloat64Array = _numbers(dicShape.get("top", [fltSize[0], fltSize[2]]), 2)
	if fltTop.is_empty() or minf(minf(fltSize[0], fltSize[1]), minf(fltSize[2], minf(fltTop[0], fltTop[1]))) < 0.0:
		return false
	var fltWindows: PackedFloat64Array = PackedFloat64Array()
	if intStuff == Stuff.FACADE:
		fltWindows = _numbers(dicShape.get("windows"), 2)
		if fltWindows.is_empty() or minf(fltWindows[0], fltWindows[1]) < 1.0 or maxf(fltWindows[0], fltWindows[1]) > float(INT_MOST_WINDOWS):
			return false
	var vc3Foot: PackedVector3Array = PackedVector3Array()
	var vc3Top: PackedVector3Array = PackedVector3Array()
	for vc2Corner: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]:
		vc3Foot.append(trnAt * Vector3(vc2Corner.x * fltSize[0], 0.0, vc2Corner.y * fltSize[2]))
		vc3Top.append(trnAt * Vector3(vc2Corner.x * fltTop[0], fltSize[1], vc2Corner.y * fltTop[1]))
	for intSide: int in 4:
		var intNext: int = (intSide + 1) % 4
		var vc2Panes: Vector2 = Vector2.ZERO
		if intStuff == Stuff.FACADE:
			var fltShare: float = 1.0 if intSide % 2 == 0 or fltSize[0] <= 0.0 else fltSize[2] / fltSize[0]
			vc2Panes = Vector2(clampf(roundf(floorf(fltWindows[0]) * fltShare), 1.0, float(INT_MOST_WINDOWS)), floorf(fltWindows[1]))
		objModel.add_face(PackedVector3Array([vc3Foot[intSide], vc3Foot[intNext], vc3Top[intNext], vc3Top[intSide]]), intStuff, colTint, vc2Panes)
	var intFlat: Stuff = Stuff.RENDER if intStuff == Stuff.FACADE else intStuff # (No windows in a roof.)
	objModel.add_face(vc3Top, intFlat, colTint)
	vc3Foot.reverse()
	objModel.add_face(vc3Foot, intFlat, colTint)
	return true


static func _add_round(objModel: Model, dicShape: Dictionary, trnAt: Transform3D, intStuff: Stuff, colTint: Color) -> bool:
	var fltSides: PackedFloat64Array = _numbers([dicShape.get("sides", 12.0)], 1)
	if fltSides.is_empty() or fltSides[0] < float(VC2I_SIDES.x) or fltSides[0] > float(VC2I_SIDES.y) or not dicShape.get("outline") is Array:
		return false
	var arrOutline: Array = dicShape.outline
	if arrOutline.size() < 2 or arrOutline.size() > INT_MOST_OUTLINE:
		return false
	var intSides: int = int(fltSides[0])
	var arrRings: Array[PackedVector3Array] = []
	for varPoint: Variant in arrOutline:
		var fltPoint: PackedFloat64Array = _numbers(varPoint, 2)
		if fltPoint.is_empty() or fltPoint[0] < 0.0:
			return false
		var vc3Ring: PackedVector3Array = PackedVector3Array()
		for intSide: int in intSides:
			var fltTurn: float = TAU * (float(intSide) - 0.5) / float(intSides) # A side in front, not a corner.
			vc3Ring.append(trnAt * Vector3(sin(fltTurn) * fltPoint[0], fltPoint[1], cos(fltTurn) * fltPoint[0]))
		arrRings.append(vc3Ring)
	for intRing: int in arrRings.size() - 1:
		for intSide: int in intSides:
			var intNext: int = (intSide + 1) % intSides
			objModel.add_face(PackedVector3Array([arrRings[intRing][intSide], arrRings[intRing][intNext], arrRings[intRing + 1][intNext], arrRings[intRing + 1][intSide]]), intStuff, colTint)
	return true


static func _add_faces(objModel: Model, dicShape: Dictionary, intStuff: Stuff, colTint: Color) -> bool:
	if not dicShape.get("points") is Array or not dicShape.get("faces") is Array:
		return false
	var arrPoints: Array = dicShape.points
	var arrFaces: Array = dicShape.faces
	if arrPoints.size() % 3 != 0 or arrPoints.size() > INT_MOST_TRIANGLES * 9 or arrFaces.size() > INT_MOST_TRIANGLES or arrFaces.is_empty():
		return false
	var fltPoints: PackedFloat64Array = _numbers(arrPoints, arrPoints.size())
	if fltPoints.is_empty():
		return false
	for varFace: Variant in arrFaces:
		if not varFace is Array or (varFace as Array).size() < 3 or (varFace as Array).size() > INT_MOST_CORNERS:
			return false
		var vc3Face: PackedVector3Array = PackedVector3Array()
		for fltCorner: float in _numbers(varFace, (varFace as Array).size()):
			var intFirst: int = int(clampf(fltCorner, -1.0, float(INT_MOST_TRIANGLES * 3))) * 3
			if intFirst < 0 or intFirst >= fltPoints.size():
				return false
			vc3Face.append(Vector3(fltPoints[intFirst], fltPoints[intFirst + 1], fltPoints[intFirst + 2]))
		if vc3Face.is_empty() or objModel.intTriangles > INT_MOST_TRIANGLES:
			return false
		objModel.add_face(vc3Face, intStuff, colTint)
	return true


## So many numbers, or nothing if it is anything else.
static func _numbers(varFrom: Variant, intCount: int) -> PackedFloat64Array:
	var fltOut: PackedFloat64Array = PackedFloat64Array()
	if not varFrom is Array or (varFrom as Array).size() != intCount:
		return fltOut
	for varOne: Variant in varFrom as Array:
		if not (varOne is float or varOne is int) or not is_finite(float(varOne)):
			return PackedFloat64Array()
		fltOut.append(float(varOne))
	return fltOut


# ---------------------------------------------------------------- building

## The mesh's arrays for one that stands by itself, with its foot at vc3At, turned as houses are.
func landmark(objModel: Model, vc3At: Vector3, fltTurn: float) -> Array:
	vc3Middle = vc3At
	_add(objModel, Transform3D(Basis(Vector3.UP, fltTurn), Vector3.ZERO), 0)
	return _arrays()


## The same for buildings, those of dicModels' kinds. vc3Middle is set to vc3At.
func buildings(arrHouses: Array[RoadPlaces.House], dicModels: Dictionary[int, Model], vc3At: Vector3) -> Array:
	vc3Middle = vc3At
	for objHouse: RoadPlaces.House in arrHouses:
		_add(dicModels[objHouse.intKind], fit(dicModels[objHouse.intKind], objHouse).translated(-vc3At), objHouse.intDice & 0xff)
	return _arrays()


## Where a model goes to be as wide, deep and high as a building. What of it is below the ground stays there.
static func fit(objModel: Model, objHouse: RoadPlaces.House) -> Transform3D:
	var boxAll: AABB = objModel.bounds()
	var vc3Scale: Vector3 = Vector3(objHouse.vc3Size.x / maxf(boxAll.size.x, 0.1), (objHouse.vc3Size.y + objHouse.fltRoof) / maxf(boxAll.end.y, 0.1), objHouse.vc3Size.z / maxf(boxAll.size.z, 0.1))
	var vc3Centre: Vector3 = boxAll.get_center()
	return objHouse.trnAt * Transform3D(Basis.from_scale(vc3Scale), Vector3(-vc3Centre.x * vc3Scale.x, 0.0, -vc3Centre.z * vc3Scale.z))


## intDice: which windows are lit and have curtains.
func _add(objModel: Model, trnAt: Transform3D, intDice: int) -> void:
	var intFirst: int = 0
	for intFace: int in objModel.intCorners.size():
		var intCount: int = objModel.intCorners[intFace]
		var vc3Face: PackedVector3Array = PackedVector3Array()
		for intCorner: int in intCount:
			vc3Face.append(trnAt * objModel.vc3Corners[intFirst + intCorner])
		intFirst += intCount
		_colTint = objModel.colTints[intFace]
		_face(vc3Face, trnAt, objModel.intStuffs[intFace] as Stuff, objModel.vc2Windows[intFace], float(intDice * 16 + (intFace % 6) * (INT_MOST_WINDOWS + 3)))
	_colTint = Color.BLACK


## A flat face with its corners against the clock as seen from outside. Its pattern is in metres along it, or by windows.
func _face(vc3Face: PackedVector3Array, trnAt: Transform3D, intStuff: Stuff, vc2Panes: Vector2, fltFirst: float) -> void:
	var vc3Normal: Vector3 = Vector3.ZERO
	for intCorner: int in range(1, vc3Face.size() - 1):
		vc3Normal += (vc3Face[intCorner] - vc3Face[0]).cross(vc3Face[intCorner + 1] - vc3Face[0])
	if vc3Normal.length_squared() < 1e-10: # Nothing to see, such as the top of a pyramid.
		return
	vc3Normal = vc3Normal.normalized()
	var vc3Right: Vector3 = (trnAt.basis.x if absf(vc3Normal.y) > 0.999 else Vector3.UP.cross(vc3Normal)).normalized()
	var vc3Up: Vector3 = vc3Normal.cross(vc3Right)
	var vc2Uv: PackedVector2Array = PackedVector2Array()
	for vc3Corner: Vector3 in vc3Face:
		vc2Uv.append(Vector2(vc3Right.dot(vc3Corner - trnAt.origin), vc3Up.dot(vc3Corner - trnAt.origin)))
	if vc2Panes != Vector2.ZERO: # (The side of a block: its corners go round from the lower left one.)
		vc2Uv = PackedVector2Array([Vector2(fltFirst, 0.0), Vector2(fltFirst + vc2Panes.x, 0.0), Vector2(fltFirst + vc2Panes.x, vc2Panes.y), Vector2(fltFirst, vc2Panes.y)])
	for intCorner: int in range(1, vc3Face.size() - 1):
		if (vc3Face[intCorner] - vc3Face[0]).cross(vc3Face[intCorner + 1] - vc3Face[0]).length_squared() < 1e-12:
			continue
		for intThis: int in [0, intCorner + 1, intCorner]: # Clockwise from the front.
			_vc3Vertices.append(vc3Face[intThis])
			_vc2Uvs.append(vc2Uv[intThis])
		_finish(3, vc3Normal, intStuff)
