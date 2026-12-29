class_name PauseMenu
extends Control
## The pause card (Esc, Tab while riding, or Start on a gamepad): carry on, back to the start of the route,
## options, the title screen or quit; and to the right what the player has done on this island (StatsPanel).
## The game stands still behind it.
##
## Drop it in: Main makes one in its Menus layer and listens to its signals. Set the vars below first.

signal resume_pressed
signal restart_pressed
signal title_pressed
signal options_changed

## On the bike, rather than looking round.
var bolRiding: bool = true
## In a time trial or a race: what it is called. "" for neither.
var strEvent: String = ""
## A race with friends goes on behind the card.
var bolGoesOn: bool = false
## With every road open, and no route.
var bolFree: bool = false
## For the numbers on the right: what is counted, what the land is called and the chosen route's name.
## Without nodStats there is nothing to ride (a real place without a route), and neither numbers nor the ride button.
var nodStats: RideStats = null
var strLand: String = ""
var strRoute: String = ""
## The road is wet now, so the numbers open on those of wet laps.
var bolWet: bool = false
## And on those of this class of bike.
var intBike: int = 0

var _pnlCard: PanelContainer
var _nodOptions: OptionsMenu
var _btnResume: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Ui.theme()
	_pnlCard = PanelContainer.new()
	add_child(_pnlCard)
	var boxCard: VBoxContainer = VBoxContainer.new()
	boxCard.custom_minimum_size = Vector2(404.0, 0.0)
	boxCard.add_theme_constant_override("separation", 13)
	if nodStats == null:
		Ui.fill_card(_pnlCard, 460.0).add_child(boxCard)
	else:
		var pnlStats: StatsPanel = StatsPanel.new()
		pnlStats.nodStats = nodStats
		pnlStats.strLand = strLand
		pnlStats.strRoute = strRoute
		pnlStats.bolWet = bolWet
		pnlStats.intBike = intBike
		var boxBoth: HBoxContainer = Ui.side_by_side([boxCard, VSeparator.new(), pnlStats])
		boxBoth.add_theme_constant_override("separation", 28)
		Ui.fill_card(_pnlCard, 460.0).add_child(boxBoth)
	boxCard.add_child(Ui.title("Paused" if not bolGoesOn else "The race goes on", 54 if not bolGoesOn else 40))
	_btnResume = Ui.button("Keep riding" if bolRiding else "Keep looking", func() -> void: resume_pressed.emit(), 62.0)
	boxCard.add_child(_btnResume)
	if nodStats != null:
		boxCard.add_child(Ui.button(("Back to the start" if strEvent.is_empty() else "Back to the grid" if bolGoesOn else "Restart the %s" % strEvent) if bolRiding else ("Ride" if bolFree else "Ride the route"), func() -> void: restart_pressed.emit()))
	boxCard.add_child(Ui.button("Options", _show_options))
	boxCard.add_child(Ui.button("Title screen", func() -> void: title_pressed.emit()))
	if not GameSettings.in_browser():
		boxCard.add_child(Ui.button("Quit", func() -> void: get_tree().quit()))
	_nodOptions = OptionsMenu.new()
	_nodOptions.visible = false
	add_child(_nodOptions)
	_nodOptions.changed.connect(func() -> void: options_changed.emit())
	_nodOptions.closed.connect(_hide_options)
	_btnResume.grab_focus.call_deferred()


func _show_options() -> void:
	_pnlCard.visible = false
	_nodOptions.open()


func _hide_options() -> void:
	_nodOptions.visible = false
	_pnlCard.visible = true
	_btnResume.grab_focus()


## Tab again closes the card, before the buttons use it to go to the next one. In the options it does that.
func _input(evInput: InputEvent) -> void:
	if Main.is_stats(evInput) and not _nodOptions.visible:
		get_viewport().set_input_as_handled()
		resume_pressed.emit()


func _unhandled_input(evInput: InputEvent) -> void:
	if not evInput.is_action_pressed("ui_cancel") and not Main.is_pause(evInput):
		return
	get_viewport().set_input_as_handled()
	if _nodOptions.visible:
		_hide_options()
	else:
		resume_pressed.emit()
