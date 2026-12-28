class_name StatsPanel
extends VBoxContainer
## The right half of the pause card: what the player has done on this island (RideStats). The totals first,
## then a table with the laps and times of every route, the chosen one in amber, for one class of bike and a dry or a wet road.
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
	var lblNote: Label = Ui.text("Laps on auto are not counted. A lap that was partly on a wet road is a wet one.", 16)
	lblNote.modulate = COL_FAINT
	add_child(lblNote)


func _show_laps() -> void:
	for ctlOld: Node in _boxLaps.get_children():
		_boxLaps.remove_child(ctlOld)
		ctlOld.queue_free()
	var grdLaps: GridContainer = _grid(7, _boxLaps)
	for strHead: String in ["", "Riding alone", "", "", "With help", "", ""]:
		var ctlHead: Control = Control.new() # Takes no width, so the text can run on over the next columns.
		ctlHead.custom_minimum_size = Vector2(0.0, 26.0)
		ctlHead.add_child(Ui.text(strHead, INT_TEXT))
		grdLaps.add_child(ctlHead)
	for strHead: String in ["Route", "Laps", "Quickest", "Last %d avg" % RideStats.INT_LAST, "Laps", "Quickest", "Last %d avg" % RideStats.INT_LAST]:
		_cell(grdLaps, strHead, COL_FAINT)
	for strOne: String in nodStats.dicRoutes:
		var colRow: Color = Ui.COL_EDGE if strOne == strRoute else Color.WHITE
		_cell(grdLaps, strOne, colRow)
		for strKind: String in [RideStats.STR_ALONE, RideStats.STR_HELPED]:
			var objLaps: RideStats.Laps = nodStats.laps(strOne, RoadBike.ARR_FILED[intBike] + (RideStats.STR_WET if bolWet else "") + strKind)
			for strText: String in [str(objLaps.intCount) if objLaps.intCount > 0 else "–", RideStats.time_text(objLaps.fltBest), RideStats.time_text(objLaps.average())]:
				_cell(grdLaps, strText, colRow if strText != "–" else COL_FAINT)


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


func _cell(grdInto: GridContainer, strText: String, colText: Color = Color.WHITE) -> void:
	var lblCell: Label = Ui.text(strText, INT_TEXT)
	lblCell.add_theme_color_override("font_color", colText)
	grdInto.add_child(lblCell)
