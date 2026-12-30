class_name IslandNames
extends RefCounted
## The name an island or a lake has from its seed, such as "Isle of Merrin" or "Loch Skarrock": a beginning and an ending, always the same for the same seed. The
## ending decides whether it is an "Isle of". All invented; joined names that are ordinary words or common surnames are skipped.
##
## Drop it in: IslandList.title_of() asks for one when the player gave the island no name of their own.
## Change the lists or INT_STEP and every island gets another name, so only add to ARR_SKIP if a name turns out to be a bad one
## (that too moves on the names after it).

const ARR_BEGINNINGS: Array[String] = ["Merr", "Skarr", "Tamm", "Corr", "Brann", "Fenn", "Hald", "Kell", "Lorr", "Orr", "Pell", "Rann",
	"Sull", "Torr", "Ulv", "Varr", "Wenn", "Dunn", "Garr", "Hess", "Thorr", "Quenn"]
const ARR_ENDINGS: Array[String] = ["in", "ow", "aven", "ey", "ock", "oway", "isk", "enish", "anby", "olm", "ick", "una"]
## The endings that stand alone, without "Isle of".
const ARR_ALONE: Array[String] = ["aven", "oway", "isk", "anby", "una"]
const ARR_SKIP: Array[String] = ["Kelley", "Corrin", "Sulley", "Sullow", "Torrow", "Hessian", "Orrin", "Dunnock", "Fennick", "Garrick",
	"Brannock", "Merrow", "Merrick", "Merrey", "Torrin", "Tammy", "Brannick", "Garrow", "Kellow", "Corrow", "Tammany", "Kelloway",
	"Corrick", "Garrey", "Lorrey", "Dunnow", "Varrow"]
## From one seed to the next it goes this far through all the pairs, so that neighbours sound different. It has no divisor in
## common with their number, so that it gets round to every one of them.
const INT_STEP: int = 115

## A lake goes by the same words, with one of these round it: a round one, then a long one.
const ARR_ROUND_LAKES: Array[String] = ["Lake %s", "%s Mere"]
const ARR_LONG_LAKES: Array[String] = ["Loch %s", "%s Water"]
## Where in the words the lakes begin, so that number 1 is not the same word in every style.
const INT_LAKES_FROM: int = 97

static var _arrNames: Array[String] = []
static var _arrWords: Array[String] = []


## There are about 240; after the last one they begin again.
static func of(intSeed: int) -> String:
	if _arrNames.is_empty():
		_make()
	var enmStyle: LandStyle.Style = LandStyle.style_of(intSeed)
	if enmStyle == LandStyle.Style.ISLAND:
		return _arrNames[posmod(intSeed - 1, _arrNames.size())]
	var intNumber: int = LandStyle.number_of(intSeed)
	var arrForms: Array[String] = ARR_ROUND_LAKES if enmStyle == LandStyle.Style.ROUND_LAKE else ARR_LONG_LAKES
	return arrForms[intNumber % arrForms.size()] % _arrWords[posmod(intNumber - 1 + INT_LAKES_FROM * int(enmStyle), _arrWords.size())]


static func _make() -> void:
	var arrNew: Array[String] = []
	_arrWords.clear()
	var intPairs: int = ARR_BEGINNINGS.size() * ARR_ENDINGS.size()
	for intOne: int in intPairs:
		var intPair: int = (intOne * INT_STEP) % intPairs
		var strEnding: String = ARR_ENDINGS[floori(float(intPair) / float(ARR_BEGINNINGS.size()))]
		var strWhole: String = ARR_BEGINNINGS[intPair % ARR_BEGINNINGS.size()] + strEnding
		if strWhole not in ARR_SKIP:
			_arrWords.append(strWhole)
			arrNew.append(strWhole if strEnding in ARR_ALONE else "Isle of %s" % strWhole)
	_arrNames = arrNew
