class_name StatsPanel
extends VBoxContainer
## The right half of the pause card: what the player has done on this island (RideStats). The totals first,
## then a table with the laps and times of every route, the chosen one in amber.
##
## Drop it in: PauseMenu makes one. Set nodStats, strLand (its heading) and strRoute (the chosen route) first. Another
## total is a line in totals().

const COL_FAINT: Color = Color(0.66, 0.74, 0.7)
const INT_TEXT: int = 19

var nodStats: RideStats
var strLand: String = ""
var strRoute: String = ""


func _ready() -> void:
	add_theme_constant_override("separation", 13)
	add_child(Ui.text(strLand, 34))
	var grdTotals: GridContainer = _grid(2)
	for arrTotal: Array in totals():
		_cell(grdTotals, str(arrTotal[0]), COL_FAINT)
		_cell(grdTotals, str(arrTotal[1]))
	add_child(HSeparator.new())
	var grdLaps: GridContainer = _grid(7)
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
			var objLaps: RideStats.Laps = nodStats.laps(strOne, strKind)
			for strText: String in [str(objLaps.intCount) if objLaps.intCount > 0 else "–", RideStats.time_text(objLaps.fltBest), RideStats.time_text(objLaps.average())]:
				_cell(grdLaps, strText, colRow if strText != "–" else COL_FAINT)
	var lblNote: Label = Ui.text("Laps on auto are not counted.", 16)
	lblNote.modulate = COL_FAINT
	add_child(lblNote)


## The numbers for the whole island: [name, value].
func totals() -> Array[Array]:
	return [
		["Distance ridden", "%.1f miles" % (nodStats.fltMetres / ViewHud.FLT_MILE)],
		["Crashes", str(nodStats.intCrashes)],
	]


func _grid(intColumns: int) -> GridContainer:
	var grdNew: GridContainer = GridContainer.new()
	grdNew.columns = intColumns
	grdNew.add_theme_constant_override("h_separation", 28)
	grdNew.add_theme_constant_override("v_separation", 7)
	add_child(grdNew)
	return grdNew


func _cell(grdInto: GridContainer, strText: String, colText: Color = Color.WHITE) -> void:
	var lblCell: Label = Ui.text(strText, INT_TEXT)
	lblCell.add_theme_color_override("font_color", colText)
	grdInto.add_child(lblCell)
