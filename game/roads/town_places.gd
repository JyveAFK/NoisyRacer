class_name TownPlaces
extends RefCounted
## Which pubs, churches, petrol stations and so on the island's towns and villages have, how big they are and what they
## are called. All names are invented. How many follows from Grimsby and Cleethorpes, where there is a pub and a church
## for every 1,000 homes, mostly near the bigger roads, and a petrol station on a main road for every 4,000.
## There are no railway stations, as the island has no railway. A real place has its own from its map file.
##
## Drop it in: you don't; RoadPlaces asks it for a list and finds the room.

## Place -> what it has, the most important first: what there is no room for is left out.
const DIC_HAS: Dictionary[String, Array] = {
	"Bay town": [RealHouses.Kind.PETROL, RealHouses.Kind.CHURCH, RealHouses.Kind.PUB, RealHouses.Kind.SUPERMARKET, RealHouses.Kind.HOSPITAL, RealHouses.Kind.HOTEL, RealHouses.Kind.LIBRARY, RealHouses.Kind.POLICE, RealHouses.Kind.PUB],
	"South town": [RealHouses.Kind.PETROL, RealHouses.Kind.CHURCH, RealHouses.Kind.PUB, RealHouses.Kind.SCHOOL, RealHouses.Kind.FIRE, RealHouses.Kind.PUB],
	"West town": [RealHouses.Kind.PETROL, RealHouses.Kind.CHURCH, RealHouses.Kind.PUB, RealHouses.Kind.SCHOOL, RealHouses.Kind.SUPERMARKET, RealHouses.Kind.FIRE, RealHouses.Kind.PUB],
	"South port": [RealHouses.Kind.PETROL, RealHouses.Kind.CHURCH, RealHouses.Kind.PUB, RealHouses.Kind.HOTEL, RealHouses.Kind.POLICE, RealHouses.Kind.PUB],
}
## Every village.
const ARR_VILLAGE: Array[RealHouses.Kind] = [RealHouses.Kind.PUB, RealHouses.Kind.CHURCH]

## Kind -> its front, up to its eaves, its depth, and from there up to its ridge (0: a flat roof), all m.
const DIC_SIZES: Dictionary[RealHouses.Kind, Vector4] = {
	RealHouses.Kind.PUB: Vector4(13.0, 5.4, 8.5, 2.9),
	RealHouses.Kind.CHURCH: Vector4(21.0, 6.6, 9.5, 5.2),
	RealHouses.Kind.PETROL: Vector4(12.0, 3.7, 7.0, 0.0),
	RealHouses.Kind.CANOPY: Vector4(14.0, 5.3, 8.0, 0.0),
	RealHouses.Kind.SCHOOL: Vector4(32.0, 6.8, 11.0, 2.4),
	RealHouses.Kind.SUPERMARKET: Vector4(30.0, 6.4, 20.0, 0.0),
	RealHouses.Kind.HOTEL: Vector4(22.0, 9.4, 11.0, 2.8),
	RealHouses.Kind.LIBRARY: Vector4(16.0, 5.6, 10.0, 2.6),
	RealHouses.Kind.FIRE: Vector4(18.0, 6.2, 12.0, 0.0),
	RealHouses.Kind.POLICE: Vector4(17.0, 7.2, 10.0, 0.0),
	RealHouses.Kind.HOSPITAL: Vector4(36.0, 10.2, 13.0, 0.0),
}
## From the tarmac's edge to its front (m). Kinds not here stand as near as a cottage does.
const DIC_OUT: Dictionary[RealHouses.Kind, float] = {
	RealHouses.Kind.CHURCH: 9.0, RealHouses.Kind.PETROL: 18.0, RealHouses.Kind.CANOPY: 6.0, RealHouses.Kind.SCHOOL: 10.0, RealHouses.Kind.SUPERMARKET: 14.0,
	RealHouses.Kind.HOTEL: 6.0, RealHouses.Kind.LIBRARY: 6.5, RealHouses.Kind.FIRE: 9.0, RealHouses.Kind.POLICE: 6.0, RealHouses.Kind.HOSPITAL: 10.0,
}
const FLT_OUT: float = 5.0
## The pavement, from the tarmac's edge (m).
const FLT_PAVEMENT: float = 2.0

const ARR_PUBS: Array[String] = ["The Lame Heron", "The Three Lanterns", "The Copper Kettle", "The Tin Whistle", "The Sleeping Fox", "The Barley Mow", "The Lobster Pot", "The Crooked Oar", "The Old Cartwheel", "The Merry Badger", "The Leaping Hare", "The Hay Wagon", "The Curlew", "The Last Ferry", "The Silver Herring"]
const ARR_CHURCHES: Array[String] = ["St Aldwin's", "St Merryn's", "St Orla's", "St Corbin's", "St Winna's", "St Tamsel's", "St Edda's", "All Hallows"]
const ARR_FUELS: Array[String] = ["Harbour Fuels", "Cartwheel Garage", "Lantern Fuels", "Curlew Garage"]
const ARR_MARKETS: Array[String] = ["Basket & Barrow", "Larder Lane"]


## What this place on the island has, or nothing if it is no town or village.
static func has_kinds(strPlace: String) -> Array[RealHouses.Kind]:
	var arrOut: Array[RealHouses.Kind] = []
	if DIC_HAS.has(strPlace):
		arrOut.assign(DIC_HAS[strPlace])
	elif strPlace.contains("village"):
		arrOut.assign(ARR_VILLAGE)
	return arrOut


## A building of this kind, not yet standing anywhere.
static func building(intKind: RealHouses.Kind, strName: String, intDice: int) -> RoadPlaces.House:
	var objHouse: RoadPlaces.House = RoadPlaces.House.new()
	var vc4Size: Vector4 = DIC_SIZES[intKind]
	objHouse.vc3Size = Vector3(vc4Size.x, vc4Size.y, vc4Size.z)
	objHouse.fltRoof = vc4Size.w
	objHouse.intKind = intKind
	objHouse.bolMain = true
	objHouse.strName = strName
	objHouse.intDice = intDice & 0xffff
	RoadKindMesh.dress(objHouse)
	if objHouse.fltPaved > 0.0: # All the way to the pavement, and round the pumps to the shop.
		objHouse.fltPaved = 4.0 if intKind == RealHouses.Kind.CANOPY else float(DIC_OUT[intKind]) - FLT_PAVEMENT
	return objHouse


## Its name in this place. intCount is how many of its kind had one before, so that no two are the same.
static func name_for(intKind: RealHouses.Kind, strPlace: String, intSeed: int, intCount: int) -> String:
	var arrNames: Array[String] = []
	match intKind:
		RealHouses.Kind.PUB:
			arrNames = ARR_PUBS
		RealHouses.Kind.CHURCH:
			arrNames = ARR_CHURCHES
		RealHouses.Kind.PETROL:
			arrNames = ARR_FUELS
		RealHouses.Kind.SUPERMARKET:
			arrNames = ARR_MARKETS
		RealHouses.Kind.HOTEL:
			return strPlace.get_slice(" ", 0) + (" Harbour Hotel" if strPlace.contains("port") else " Hotel")
		RealHouses.Kind.SCHOOL:
			return strPlace.get_slice(" ", 0) + " School"
		_:
			return "" # The sign says what it is.
	return arrNames[((hash([intSeed, intKind]) & 0xffff) + intCount) % arrNames.size()]
