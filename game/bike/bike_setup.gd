class_name BikeSetup
extends RefCounted
## The player's own colours and tuning, for each class of bike apart. Tuning always gives something and takes something
## (ARR_DIALS), so there is no setting that is simply faster, and laps of a tuned bike stay in the same lists as all the others.
## Rivals ride the class as it comes; friends see the colours (LiveRide), and tune their own.
##
## Drop it in: nothing to add. GameSettings saves and loads it, BikeSetupCard changes it, and Main puts it on the bike (put_on()).

## The parts to colour, in the order of MotorbikeModel.arrPaint.
const ARR_PARTS: Array[String] = ["Body", "Stripe", "Helmet", "Suit"]
## The colours to pick from at once; any other goes too.
const ARR_COLOURS: Array[Color] = [
	Color(0.75, 0.08, 0.07), Color(0.95, 0.5, 0.05), Color(0.95, 0.75, 0.1), Color(0.05, 0.42, 0.2), Color(0.1, 0.62, 0.62),
	Color(0.06, 0.2, 0.6), Color(0.42, 0.16, 0.6), Color(0.9, 0.35, 0.6), Color(0.93, 0.93, 0.9), Color(0.11, 0.12, 0.15),
]

## The dials: what each end is called, and what it does all the way to the high end, as shares of the bike's own numbers
## (MotorbikeController.dicTune). The low end does the opposite. After a change here, tools/setup_check.gd says what each is worth.
const ARR_DIALS: Array[Dictionary] = [
	{
		"name": "Gearing", "low": "Short", "high": "Tall",
		"about": "Short pulls harder out of bends, tall is faster on long straights",
		"shares": {"fltTopSpeed": 0.04, "fltPower": -0.05, "fltLaunch": -0.05},
	},
	{
		"name": "Steering", "low": "Steady", "high": "Quick",
		"about": "Quick turns into bends sooner, steady brakes harder",
		"shares": {"fltLeanRateDeg": 0.2, "fltFastLeanRateDeg": 0.2, "fltPullRate": 0.2, "fltSteerResponse": 0.15, "fltBraking": -0.04},
	},
	{
		"name": "Tyres", "low": "Hard", "high": "Soft",
		"about": "Soft holds more in bends, hard rolls easier and is faster on the straights",
		"shares": {"fltTyreGrip": 0.02, "fltTopSpeed": -0.04},
	},
]
## Classes that this would be out of balance for, with shares of their own for some dials (by their number in ARR_DIALS). The slower one
## is, the more of a lap it rides flat out, and the more its top speed is worth.
const DIC_OWN_SHARES: Dictionary[int, Dictionary] = {
	MotorbikeController.Class.SPORTBIKE: {
		0: {"fltTopSpeed": 0.03, "fltPower": -0.06, "fltLaunch": -0.06},
		2: {"fltTyreGrip": 0.026, "fltTopSpeed": -0.03},
	},
	MotorbikeController.Class.SIDECAR: {
		0: {"fltTopSpeed": 0.03, "fltPower": -0.06, "fltLaunch": -0.06},
		2: {"fltTyreGrip": 0.026, "fltTopSpeed": -0.03},
	},
	MotorbikeController.Class.KART: {
		0: {"fltTopSpeed": 0.015, "fltPower": -0.12, "fltLaunch": -0.12},
		2: {"fltTyreGrip": 0.05, "fltTopSpeed": -0.009},
	},
	MotorbikeController.Class.TROLLEY: {
		0: {"fltTopSpeed": 0.008, "fltPower": -0.12, "fltLaunch": -0.12},
	},
	MotorbikeController.Class.GRAND_PRIX: {
		0: {"fltTopSpeed": 0.025, "fltPower": -0.075, "fltLaunch": -0.075},
	},
	MotorbikeController.Class.STOCK_CAR: {
		0: {"fltTopSpeed": 0.03, "fltPower": -0.012, "fltLaunch": -0.012},
		2: {"fltTyreGrip": 0.013, "fltTopSpeed": -0.055},
	},
}
## Dials that mean something else on a class, in place of the ones above: skates have no gears, a trolley tips over before its tyres let go,
## and a Grand Prix car goes by its wings: its brakes are as good as its tyres, so there the steering is paid for with grip.
const DIC_OWN_DIALS: Dictionary[int, Dictionary] = {
	MotorbikeController.Class.SKATER: {
		0: {
			"name": "Wheels", "low": "Small", "high": "Big",
			"about": "Small leaves more push for climbs, big rolls easier and is faster downhill",
			"shares": {"fltRolling": -0.3, "fltPower": -0.0375, "fltTiredPower": -0.0375},
		},
		2: {
			"name": "Rubber", "low": "Hard", "high": "Soft",
			"about": "Soft holds more in bends, hard rolls easier",
			"shares": {"fltTyreGrip": 0.08, "fltRolling": 0.03},
		},
	},
	MotorbikeController.Class.TROLLEY: {
		2: {
			"name": "Shopping", "low": "Light", "high": "Heavy",
			"about": "Heavy sits lower and is harder to tip over, light pulls harder and is faster",
			"shares": {"fltTipPull": 0.1, "fltTopSpeed": -0.0025, "fltPower": -0.03, "fltLaunch": -0.03},
		},
	},
	MotorbikeController.Class.GRAND_PRIX: {
		1: {
			"name": "Steering", "low": "Steady", "high": "Quick",
			"about": "Quick turns into bends sooner, steady holds a little more",
			"shares": {"fltPullRate": 0.2, "fltSteerResponse": 0.15, "fltTyreGrip": -0.01},
		},
		2: {
			"name": "Wings", "low": "Low", "high": "High",
			"about": "High holds more in fast bends, low is faster on the straights",
			"shares": {"fltDownforce": 0.12, "fltTopSpeed": -0.034},
		},
	},
}
## The one that a worked out lap says nothing of: it is for the rider.
const INT_STEERING: int = 1
## Steps of a dial to each side of the middle.
const INT_STEPS: int = 5

## The colours of each class that has its own, all four of them, and its dials, -1 to 1. A class that is not there is as it comes.
static var dicPaint: Dictionary[int, Array] = {}
static var dicDials: Dictionary[int, PackedFloat32Array] = {}
## The classes whose rider wears a helmet that was won (HelmetFinish.Kind). Its colour is in dicPaint too, for friends to see.
static var dicHelmets: Dictionary[int, int] = {}


## Its four colours, or none if it has those it comes with.
static func paint(intClass: int) -> Array[Color]:
	var arrOut: Array[Color] = []
	arrOut.assign(dicPaint.get(intClass, []))
	return arrOut


## The helmet that was won, if they wear it and it is still theirs.
static func helmet(intClass: int) -> HelmetFinish.Kind:
	return HelmetFinish.Kind.WHITE if Campaign.has_white_helmet() and dicHelmets.get(intClass, 0) == HelmetFinish.Kind.WHITE else HelmetFinish.Kind.NONE


static func dial(intClass: int, intDial: int) -> float:
	return dicDials[intClass][intDial] if dicDials.has(intClass) else 0.0


static func set_dial(intClass: int, intDial: int, fltTo: float) -> void:
	if not dicDials.has(intClass):
		dicDials[intClass] = _level()
	dicDials[intClass][intDial] = clampf(fltTo, -1.0, 1.0)
	if dicDials[intClass] == _level():
		dicDials.erase(intClass)


static func _level() -> PackedFloat32Array:
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	fltOut.resize(ARR_DIALS.size())
	return fltOut


## What a dial is called and does on this class: an entry as in ARR_DIALS.
static func about(intClass: int, intDial: int) -> Dictionary:
	return (DIC_OWN_DIALS.get(intClass, {}) as Dictionary).get(intDial, ARR_DIALS[intDial])


## "Short 3", or "Standard" in the middle.
static func dial_text(intClass: int, intDial: int, fltAt: float) -> String:
	var intSteps: int = roundi(fltAt * float(INT_STEPS))
	if intSteps == 0:
		return "Standard"
	return "%s %d" % [about(intClass, intDial).high if intSteps > 0 else about(intClass, intDial).low, absi(intSteps)]


## What the tuning of this class does to its numbers, for MotorbikeController.dicTune.
static func times(intClass: int) -> Dictionary[String, float]:
	var dicOut: Dictionary[String, float] = {}
	for intDial: int in ARR_DIALS.size():
		var fltAt: float = dial(intClass, intDial)
		if fltAt == 0.0:
			continue
		var dicShares: Dictionary = (DIC_OWN_SHARES.get(intClass, {}) as Dictionary).get(intDial, about(intClass, intDial).shares)
		for strNumber: String in dicShares:
			dicOut[strNumber] = float(dicOut.get(strNumber, 1.0)) * (1.0 + float(dicShares[strNumber]) * fltAt)
	return dicOut


## Makes this the player's bike of that class, in their colours and tuned their way.
static func put_on(nodBike: MotorbikeController, enmClass: MotorbikeController.Class) -> void:
	nodBike.arrPaint = paint(enmClass)
	nodBike.dicTune = times(enmClass)
	nodBike.set_class(enmClass)
	HelmetFinish.wear(nodBike.nodModel, helmet(enmClass))


# ---------------------------------------------------------------- the settings file and the network

static func store(cfgFile: ConfigFile) -> void:
	for intClass: int in dicPaint:
		cfgFile.set_value("bike_colours", _key(intClass), colours_text(paint(intClass)))
	for intClass: int in dicHelmets:
		cfgFile.set_value("bike_helmets", _key(intClass), dicHelmets[intClass])
	for intClass: int in dicDials:
		cfgFile.set_value("bike_tuning", _key(intClass), Array(dicDials[intClass]))


## Anything that makes no sense is left out.
static func load_from(cfgFile: ConfigFile) -> void:
	dicPaint.clear()
	dicDials.clear()
	dicHelmets.clear()
	for intClass: int in MotorbikeController.ARR_CLASS_NAMES.size():
		var arrPaint: Array[Color] = read_colours(cfgFile.get_value("bike_colours", _key(intClass), []))
		if not arrPaint.is_empty():
			dicPaint[intClass] = arrPaint
		if is_same(cfgFile.get_value("bike_helmets", _key(intClass), 0), int(HelmetFinish.Kind.WHITE)):
			dicHelmets[intClass] = HelmetFinish.Kind.WHITE
		var varDials: Variant = cfgFile.get_value("bike_tuning", _key(intClass), [])
		if not varDials is Array:
			continue
		for intDial: int in mini((varDials as Array).size(), ARR_DIALS.size()):
			var varAt: Variant = varDials[intDial]
			if (varAt is float or varAt is int) and is_finite(float(varAt)):
				set_dial(intClass, intDial, roundf(float(varAt) * INT_STEPS) / INT_STEPS)


static func _key(intClass: int) -> String:
	return MotorbikeController.ARR_CLASS_NAMES[intClass].to_lower().replace(" ", "_")


## Colours as text, such as "bf1412", and back: none if there is anything wrong with them, as they may come from
## somebody else's computer.
static func colours_text(arrColours: Array[Color]) -> Array[String]:
	var arrOut: Array[String] = []
	for colOne: Color in arrColours:
		arrOut.append(colOne.to_html(false))
	return arrOut


static func read_colours(varSaid: Variant) -> Array[Color]:
	var arrOut: Array[Color] = []
	if not varSaid is Array or (varSaid as Array).size() != ARR_PARTS.size():
		return arrOut
	for varOne: Variant in varSaid:
		if not varOne is String or (varOne as String).length() != 6 or not Color.html_is_valid(varOne):
			return []
		arrOut.append(Color.html(varOne))
	return arrOut
