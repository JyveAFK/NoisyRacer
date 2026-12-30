class_name ResultsCard
extends Control
## The card after an event, with the medal in one of the campaign, while the bike rides on by itself behind it: the total, each lap, the best one, crashes and
## the score; after a race who came where, with those still riding added as they get home.
##
## Drop it in: Main makes one in its Menus layer, with nodRace set, and listens to its signals.

signal again_pressed
signal title_pressed

const INT_TEXT: int = 20
## With more riders and laps than this together, a race with friends shows no laps.
const INT_MOST_ROWS: int = 9

var nodRace: RaceEvent

var _pnlCard: PanelContainer
var _grdRiders: GridContainer = null
var _strShown: String = ""
var _lblTitle: Label
var _lblVerdict: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_pnlCard = PanelContainer.new()
	add_child(_pnlCard)
	var boxCard: VBoxContainer = Ui.fill_card(_pnlCard, 560.0)
	var objYou: RaceEvent.Rider = nodRace.objPlayer
	var bolRace: bool = nodRace.enmKind == RaceEvent.Kind.RACE
	_lblTitle = Ui.title("Finished", 50)
	boxCard.add_child(_lblTitle)
	boxCard.add_child(Ui.title("%s, %s, %s" % [nodRace.objRoute.strName, "1 lap" if nodRace.intLaps == 1 else "%d laps" % nodRace.intLaps, MotorbikeController.ARR_CLASS_NAMES[nodRace.nodBike.enmClass].to_lower()], 20))
	if not bolRace:
		var lblTotal: Label = Ui.title(RideStats.time_text(objYou.fltTotal), 44)
		lblTotal.add_theme_color_override("font_color", Ui.COL_EDGE)
		boxCard.add_child(lblTotal)
	_lblVerdict = Ui.title(_verdict(), 20)
	boxCard.add_child(_lblVerdict)
	if bolRace:
		_grdRiders = _grid(4 if not nodRace.is_live() else 5, boxCard)
		boxCard.add_child(HSeparator.new())
	if not nodRace.is_live() or nodRace.objLive.arrFriends.size() + objYou.fltLaps.size() < INT_MOST_ROWS: # (Or it would not fit.)
		_show_laps(boxCard)
	if Campaign.is_on() and Campaign.objLast != null:
		_show_campaign(boxCard)
	boxCard.add_child(HSeparator.new())
	var grdRest: GridContainer = _grid(2, boxCard)
	for arrOne: Array in [
		["Crashes", str(objYou.intCrashes)],
		["Riding help", GameSettings.help_name(objYou.fltHelp)],
		["Score", _score()],
	] + ([["Pit stops", "%d, %.0f s standing" % [objYou.objNeeds.intStops, objYou.objNeeds.fltStood]]] if objYou.objNeeds != null else []):
		_cell(grdRest, str(arrOne[0]), StatsPanel.COL_FAINT)
		_cell(grdRest, str(arrOne[1]))
	var btnAgain: Button = Ui.button(("Back to the grid" if nodRace.is_live() else "Race again") if bolRace else "Ride it again", func() -> void: again_pressed.emit(), 62.0)
	var btnTitle: Button = Ui.button("Title screen: another race, route or vehicle" if not Campaign.is_on() else "Back to the campaign", func() -> void: title_pressed.emit())
	# What one most likely wants next is on top: after a medal in the campaign that is to go on.
	var bolGoOn: bool = Campaign.is_on() and Campaign.result(Campaign.objNow).counts()
	if bolGoOn:
		btnTitle.custom_minimum_size.y = btnAgain.custom_minimum_size.y
		btnAgain.custom_minimum_size.y = 46.0
	for btnOne: Button in [btnTitle, btnAgain] if bolGoOn else [btnAgain, btnTitle]:
		boxCard.add_child(btnOne)
	_show_riders()
	(btnTitle if bolGoOn else btnAgain).grab_focus.call_deferred()


## The medal, and what it opened.
func _show_campaign(boxInto: VBoxContainer) -> void:
	var objOut: Campaign.Outcome = Campaign.objLast
	var arrLines: Array[String] = objOut.arrNews.duplicate()
	if objOut.enmMedal != Campaign.Medal.NONE:
		var lblMedal: Label = Ui.title("%s medal%s" % [Campaign.ARR_MEDAL_NAMES[objOut.enmMedal], "" if objOut.bolBetter else ", no better than your best"], 26)
		lblMedal.add_theme_color_override("font_color", CampaignMenu.COL_MEDALS[objOut.enmMedal])
		var icnMedal: TextureRect = TextureRect.new()
		icnMedal.texture = CampaignMenu.medal_icon(objOut.enmMedal, 44)
		icnMedal.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		var boxMedal: HBoxContainer = Ui.side_by_side([icnMedal, lblMedal])
		boxMedal.alignment = BoxContainer.ALIGNMENT_CENTER
		boxInto.add_child(boxMedal)
	elif arrLines.is_empty():
		arrLines.append("No medal this time")
	for strLine: String in arrLines:
		var lblLine: Label = Ui.words(strLine, 18, Ui.COL_NEWS)
		lblLine.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		boxInto.add_child(lblLine)


## What this ride was against the ones before it.
func _verdict() -> String:
	if not nodRace.has_result():
		return "Auto rode some of it, so this is no result" if not nodRace.is_live() else "Auto rode some of it for you"
	if nodRace.is_live():
		return "Everybody is home" if nodRace.objLive.is_over() else "Some are still riding"
	if nodRace.enmKind == RaceEvent.Kind.RACE:
		var objRaces: RaceRecords.Races = nodRace.races_like_this()
		return "Rivals %.2f. Races of this length here: %d, won %d, best %s" % [nodRace.fltSkill, objRaces.finished(), objRaces.wins(), RaceHud.place_text(objRaces.best())]
	var fltWas: float = nodRace.objBest.fltTotal
	if not is_finite(fltWas):
		return "Your first time for this one: now there is something to beat"
	var strBy: String = RaceHud.gap_text(absf(nodRace.objPlayer.fltTotal - fltWas))
	return "A new best, by %s" % strBy if nodRace.bolNewBest else "%s behind your best of %s" % [strBy, RideStats.time_text(fltWas)]


func _score() -> String:
	return str(nodRace.intScore) if nodRace.has_result() else "–"


func _show_laps(boxInto: VBoxContainer) -> void:
	var objYou: RaceEvent.Rider = nodRace.objPlayer
	var grdLaps: GridContainer = _grid(3, boxInto)
	for intLap: int in objYou.fltLaps.size():
		var fltLap: float = objYou.fltLaps[intLap]
		var bolBest: bool = intLap == objYou.fltLaps.find(objYou.best_lap()) and objYou.fltLaps.size() > 1
		var colLap: Color = Ui.COL_EDGE if bolBest else Color.WHITE
		_cell(grdLaps, "Lap %d%s" % [intLap + 1, ", your best" if bolBest else ""], colLap)
		_cell(grdLaps, RideStats.time_text(fltLap), colLap)
		_cell(grdLaps, "%.1f mph" % (nodRace.objRoute.length() / fltLap * ViewHud.FLT_MPH), colLap)


func _process(_fltDelta: float) -> void:
	_show_riders()


## Who came where. Those who are still riding have a dash until they are home.
func _show_riders() -> void:
	if _grdRiders == null or not nodRace.is_on():
		return
	var arrOrder: Array[RaceEvent.Rider] = nodRace.order() if not nodRace.is_live() else nodRace.objLive.order(true)
	var intPlace: int = arrOrder.find(nodRace.objPlayer) + 1
	_lblTitle.text = "You won!" if intPlace == 1 else "You came %s" % RaceHud.place_text(intPlace)
	_lblVerdict.text = _verdict()
	var strNow: String = ""
	for objOne: RaceEvent.Rider in arrOrder:
		strNow += "%s %s %s;" % [objOne.strName, objOne.fltTotal, LiveRace.is_out(objOne)]
	if strNow == _strShown:
		return
	_strShown = strNow
	for nodOld: Node in _grdRiders.get_children():
		_grdRiders.remove_child(nodOld)
		nodOld.queue_free()
	for intAt: int in arrOrder.size():
		var objOne: RaceEvent.Rider = arrOrder[intAt]
		var colRow: Color = Ui.COL_EDGE if objOne.bolPlayer else Color.WHITE
		var strTime: String = "still riding" if not LiveRace.is_out(objOne) else "left the race"
		if objOne.is_done():
			strTime = RideStats.time_text(objOne.fltTotal) if intAt == 0 else "+" + RaceHud.gap_text(objOne.fltTotal - arrOrder[0].fltTotal)
		_cell(_grdRiders, str(intAt + 1), colRow)
		_cell(_grdRiders, objOne.strName, colRow)
		_cell(_grdRiders, strTime, colRow if objOne.is_done() else StatsPanel.COL_FAINT)
		_cell(_grdRiders, "best lap %s" % RideStats.time_text(objOne.best_lap()) if not objOne.fltLaps.is_empty() else "", StatsPanel.COL_FAINT)
		if nodRace.is_live(): # Not everyone rides the same.
			var enmClass: MotorbikeController.Class = (objOne as LiveRace.Friend).enmClass if objOne is LiveRace.Friend else nodRace.nodBike.enmClass
			_cell(_grdRiders, "%s, help: %s" % [MotorbikeController.ARR_CLASS_NAMES[enmClass].to_lower(), GameSettings.help_name(objOne.fltHelp).to_lower()], StatsPanel.COL_FAINT)


func _grid(intColumns: int, boxInto: VBoxContainer) -> GridContainer:
	var grdNew: GridContainer = GridContainer.new()
	grdNew.columns = intColumns
	grdNew.add_theme_constant_override("h_separation", 28)
	grdNew.add_theme_constant_override("v_separation", 5)
	boxInto.add_child(grdNew)
	return grdNew


func _cell(grdInto: GridContainer, strText: String, colText: Color = Color.WHITE) -> void:
	var lblCell: Label = Ui.text(strText, INT_TEXT)
	lblCell.add_theme_color_override("font_color", colText)
	grdInto.add_child(lblCell)


## Esc, or going back on Android.
func _unhandled_input(evInput: InputEvent) -> void:
	if evInput.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		title_pressed.emit()
