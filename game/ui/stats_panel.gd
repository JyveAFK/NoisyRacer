class_name StatsPanel
extends VBoxContainer
## The right half of the pause card: what the player has done on this island (RideStats). The totals first,
## then a table with the laps of every route, the chosen one in amber, and the best laps of that one by score. All for one
## class of bike and a dry or a wet road.
##
## Drop it in: PauseMenu makes one. Set nodStats, strLand (its heading) and strRoute (the chosen route) first. Another
## total is a line in totals().

const COL_FAINT: Color = Color(0.66, 0.74, 0.7)
const INT_TEXT: int = 19

var nodStats: RideStats
var strLand: String = ""
var strRoute: String = ""
## Shows the laps on a wet road, not those in the dry.
var bolWet: bool = false
## Shows the laps in this class (MotorbikeController.Class).
var intBike: int = 0

var _boxLaps: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 13)
	var lblLand: Label = Ui.text(strLand, 34)
	lblLand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var optRoad: OptionButton = Ui.choice(["Laps on a dry road", "Laps on a wet road"], int(bolWet), func(intPick: int) -> void:
		bolWet = intPick == 1
		_show_laps())
	var optBike: OptionButton = Ui.choice(MotorbikeController.ARR_CLASS_NAMES, intBike, func(intPick: int) -> void:
		intBike = intPick
		_show_laps())
	add_child(Ui.side_by_side([lblLand, optBike, optRoad]))
	var grdTotals: GridContainer = _grid(2)
	for arrTotal: Array in totals():
		_cell(grdTotals, str(arrTotal[0]), COL_FAINT)
		_cell(grdTotals, str(arrTotal[1]))
	if nodStats.dicRoutes.is_empty(): # All the streets of a real place: no routes, and no laps.
		optRoad.visible = false
		optBike.visible = false
		return
	add_child(HSeparator.new())
	_boxLaps = VBoxContainer.new()
	add_child(_boxLaps)
	_show_laps()
	var lblNote: Label = Ui.text("%d points for each mph of a lap's average speed, less the most riding help used in it: help 0.30 takes off 30%%.\nLaps on auto are not counted. A lap that was partly on a wet road is a wet one." % roundi(RideStats.FLT_POINTS), 16)
	lblNote.modulate = COL_FAINT
	add_child(lblNote)


func _show_laps() -> void:
	for ctlOld: Node in _boxLaps.get_children():
		_boxLaps.remove_child(ctlOld)
		ctlOld.queue_free()
	var strKind: String = RoadBike.ARR_FILED[intBike] + (RideStats.STR_WET if bolWet else RideStats.STR_DRY)
	var grdRoutes: GridContainer = _grid(6, _boxLaps)
	_row(grdRoutes, ["Route", "Laps", "Best score", "Ridden in", "Quickest", "Last %d avg" % RideStats.INT_LAST], COL_FAINT)
	for strOne: String in nodStats.dicRoutes:
		var objLaps: RideStats.Laps = nodStats.laps(strOne, strKind)
		var objTop: RideStats.Lap = objLaps.arrBest[0] if not objLaps.arrBest.is_empty() else RideStats.Lap.new()
		_row(grdRoutes, [strOne, str(objLaps.intCount) if objLaps.intCount > 0 else "–", _points(objTop.intScore), lap_text(objTop), lap_text(objLaps.objQuickest), _points(objLaps.average())], Ui.COL_EDGE if strOne == strRoute else Color.WHITE)
	_boxLaps.add_child(HSeparator.new())
	var arrBest: Array[RideStats.Lap] = nodStats.laps(strRoute, strKind).arrBest
	_boxLaps.add_child(Ui.text("Best laps: %s" % strRoute, INT_TEXT))
	var grdBest: GridContainer = _grid(5, _boxLaps)
	_row(grdBest, ["", "Score", "Time", "Average speed", "Riding help"], COL_FAINT)
	for intAt: int in RideStats.INT_BEST: # (Always as many rows, so that the card keeps its size.)
		if intAt >= arrBest.size():
			_row(grdBest, [str(intAt + 1), "–", "–", "–", "–"], COL_FAINT)
			continue
		var objLap: RideStats.Lap = arrBest[intAt]
		_row(grdBest, [str(intAt + 1), str(objLap.intScore), RideStats.time_text(objLap.fltSeconds), "%.1f mph" % (nodStats.laps(strRoute, strKind).fltLong / objLap.fltSeconds * ViewHud.FLT_MPH), help_text(objLap.fltHelp)], Color.WHITE)


## A lap's time and the help it had, or a dash for none.
static func lap_text(objLap: RideStats.Lap) -> String:
	return "%s, %s" % [RideStats.time_text(objLap.fltSeconds), help_text(objLap.fltHelp)] if is_finite(objLap.fltSeconds) else "–"


## In numbers, as the score goes by them.
static func help_text(fltHelp: float) -> String:
	if fltHelp < 0.0:
		return "some help"
	return "help %.2f" % fltHelp if fltHelp > 0.001 else "no help"


static func _points(intScore: int) -> String:
	return str(intScore) if intScore >= 0 else "–"


## The numbers for the whole island: [name, value].
func totals() -> Array[Array]:
	return [
		["Distance ridden", "%.1f miles" % (nodStats.fltMetres / ViewHud.FLT_MILE)],
		["Crashes", str(nodStats.intCrashes)],
	]


func _grid(intColumns: int, boxInto: VBoxContainer = self) -> GridContainer:
	var grdNew: GridContainer = GridContainer.new()
	grdNew.columns = intColumns
	grdNew.add_theme_constant_override("h_separation", 28)
	grdNew.add_theme_constant_override("v_separation", 7)
	boxInto.add_child(grdNew)
	return grdNew


## Dashes are always faint.
func _row(grdInto: GridContainer, arrTexts: Array[String], colRow: Color) -> void:
	for strText: String in arrTexts:
		_cell(grdInto, strText, colRow if strText != "–" else COL_FAINT)


func _cell(grdInto: GridContainer, strText: String, colText: Color = Color.WHITE) -> void:
	var lblCell: Label = Ui.text(strText, INT_TEXT)
	lblCell.add_theme_color_override("font_color", colText)
	grdInto.add_child(lblCell)
