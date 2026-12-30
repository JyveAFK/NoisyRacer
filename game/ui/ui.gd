class_name Ui
extends RefCounted
## The menus' shared look: rounded dark green cards with an amber top edge, big titles, and rows of a
## label and a control. After SnowTrain's Ui, in NoisyRacer's colours.
##
## Drop it in: nothing to add; the menus call these.

const COL_CARD: Color = Color(0.06, 0.12, 0.1)
const COL_EDGE: Color = Color(0.96, 0.66, 0.13)
## A block on a card, text on something bright, and text that matters less.
const COL_BLOCK: Color = Color(0.08, 0.15, 0.12)
const COL_DARK: Color = Color(0.08, 0.13, 0.11)
const COL_FAINT: Color = Color(0.76, 0.83, 0.79)
const COL_NEWS: Color = Color(1.0, 0.83, 0.54)


static func theme() -> Theme:
	var thmMenus: Theme = Theme.new()
	thmMenus.default_font_size = 22
	for strState: String in ["normal", "hover", "pressed", "disabled"]:
		var fltLight: float = {"normal": 0.0, "hover": 0.07, "pressed": -0.03, "disabled": -0.04}[strState]
		var sbxButton: StyleBoxFlat = StyleBoxFlat.new()
		sbxButton.bg_color = Color(0.13 + fltLight, 0.23 + fltLight, 0.19 + fltLight, 0.95)
		sbxButton.set_corner_radius_all(8)
		sbxButton.set_content_margin_all(8.0)
		sbxButton.content_margin_left = 14.0
		sbxButton.content_margin_right = 14.0
		for strKind: String in ["Button", "OptionButton"]:
			thmMenus.set_stylebox(strState, strKind, sbxButton)
	for strState: String in ["normal", "hover", "pressed", "hover_pressed"]:
		thmMenus.set_stylebox(strState, "CheckButton", StyleBoxEmpty.new())
	var sbxFocus: StyleBoxFlat = _ring(COL_EDGE)
	for strKind: String in ["Button", "OptionButton", "CheckButton"]:
		thmMenus.set_stylebox("focus", strKind, sbxFocus)
	return thmMenus


## Makes this panel a card and returns the box inside it, for the rows.
static func fill_card(pnlCard: PanelContainer, fltWide: float) -> VBoxContainer:
	var sbxCard: StyleBoxFlat = StyleBoxFlat.new()
	sbxCard.bg_color = Color(COL_CARD, 0.86)
	sbxCard.border_color = COL_EDGE
	sbxCard.border_width_top = 4
	sbxCard.set_corner_radius_all(18)
	sbxCard.set_content_margin_all(28.0)
	pnlCard.add_theme_stylebox_override("panel", sbxCard)
	pnlCard.custom_minimum_size = Vector2(fltWide, 0.0)
	pnlCard.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 48)
	pnlCard.grow_vertical = Control.GROW_DIRECTION_BOTH
	var boxInside: VBoxContainer = VBoxContainer.new()
	boxInside.add_theme_constant_override("separation", 13)
	pnlCard.add_child(boxInside)
	return boxInside


static func title(strText: String, intSize: int) -> Label:
	var lblTitle: Label = text(strText, intSize)
	lblTitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lblTitle.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.4))
	return lblTitle


static func text(strText: String, intSize: int = 22) -> Label:
	var lblText: Label = Label.new()
	lblText.text = strText
	lblText.add_theme_font_size_override("font_size", intSize)
	return lblText


static func button(strText: String, cbPressed: Callable, fltHeight: float = 46.0) -> Button:
	var btnNew: Button = Button.new()
	btnNew.text = strText
	btnNew.custom_minimum_size = Vector2(0.0, fltHeight)
	btnNew.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if cbPressed.is_valid():
		btnNew.pressed.connect(cbPressed)
	return btnNew


## The one button that matters most on a card: big and amber.
static func main_button(strText: String, cbPressed: Callable, fltHeight: float = 56.0) -> Button:
	var btnNew: Button = button(strText, cbPressed, fltHeight)
	btnNew.add_theme_font_size_override("font_size", 24)
	for strState: String in ["normal", "hover", "pressed", "disabled"]:
		var sbxState: StyleBoxFlat = _box({"normal": COL_EDGE, "hover": COL_EDGE.lightened(0.2), "pressed": COL_EDGE.darkened(0.15), "disabled": Color(COL_EDGE.darkened(0.6), 0.6)}[strState])
		sbxState.content_margin_left = 24.0
		sbxState.content_margin_right = 24.0
		btnNew.add_theme_stylebox_override(strState, sbxState)
	for strState: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		btnNew.add_theme_color_override(strState, COL_DARK)
	btnNew.add_theme_stylebox_override("focus", _ring(Color.WHITE)) # (Amber would not show.)
	return btnNew


## One of a few to pick from, all in sight: the picked one is light. Buttons with the same group let go of each other.
static func pick_button(strText: String, grpAll: ButtonGroup, cbPressed: Callable, fltHeight: float = 46.0) -> Button:
	var btnNew: Button = button(strText, cbPressed, fltHeight)
	btnNew.toggle_mode = true
	btnNew.button_group = grpAll
	for strState: String in ["pressed", "hover_pressed"]:
		btnNew.add_theme_stylebox_override(strState, _box(Color(0.91, 0.94, 0.91)))
	for strState: String in ["font_pressed_color", "font_hover_pressed_color"]:
		btnNew.add_theme_color_override(strState, COL_DARK)
	btnNew.clip_text = true
	return btnNew


## A darker block inside a card, with this in it.
static func block(ctlInside: Control, fltMargin: float = 10.0) -> PanelContainer:
	var pnlBlock: PanelContainer = PanelContainer.new()
	var sbxBlock: StyleBoxFlat = _box(COL_BLOCK)
	sbxBlock.set_corner_radius_all(12)
	sbxBlock.set_content_margin_all(fltMargin)
	pnlBlock.add_theme_stylebox_override("panel", sbxBlock)
	pnlBlock.add_child(ctlInside)
	return pnlBlock


## Text that may take several lines, as wide as there is room.
static func words(strText: String, intSize: int, colText: Color = Color.WHITE) -> Label:
	var lblWords: Label = text(strText, intSize)
	lblWords.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lblWords.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lblWords.add_theme_color_override("font_color", colText)
	return lblWords


## Takes up the room that is left.
static func gap() -> Control:
	var ctlGap: Control = Control.new()
	ctlGap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ctlGap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ctlGap


static func _box(colBack: Color) -> StyleBoxFlat:
	var sbxNew: StyleBoxFlat = StyleBoxFlat.new()
	sbxNew.bg_color = colBack
	sbxNew.set_corner_radius_all(8)
	sbxNew.set_content_margin_all(8.0)
	return sbxNew


static func _ring(colRing: Color) -> StyleBoxFlat:
	var sbxRing: StyleBoxFlat = StyleBoxFlat.new()
	sbxRing.draw_center = false
	sbxRing.border_color = colRing
	sbxRing.set_border_width_all(2)
	sbxRing.set_corner_radius_all(8)
	return sbxRing


## Things side by side.
static func side_by_side(arrControls: Array[Control]) -> HBoxContainer:
	var boxRow: HBoxContainer = HBoxContainer.new()
	boxRow.add_theme_constant_override("separation", 12)
	for ctlOne: Control in arrControls:
		boxRow.add_child(ctlOne)
	return boxRow


## A label, then the control filling the rest.
static func row(strLabel: String, ctlControl: Control) -> HBoxContainer:
	var lblName: Label = text(strLabel)
	lblName.custom_minimum_size = Vector2(170.0, 0.0)
	ctlControl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return side_by_side([lblName, ctlControl])


## A slider with its value written after it, as cbText puts it; cbMoved gets the new value.
static func slider(fltStep: float, fltNow: float, cbText: Callable, cbMoved: Callable) -> HBoxContainer:
	var sldNew: HSlider = HSlider.new()
	sldNew.max_value = 1.0
	sldNew.step = fltStep
	sldNew.value = fltNow
	sldNew.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sldNew.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lblValue: Label = text(str(cbText.call(sldNew.value)))
	lblValue.custom_minimum_size = Vector2(62.0, 0.0)
	lblValue.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sldNew.value_changed.connect(func(fltValue: float) -> void:
		lblValue.text = str(cbText.call(fltValue))
		cbMoved.call(fltValue))
	return side_by_side([sldNew, lblValue])


## A drop-down list; cbPicked gets the number picked.
static func choice(arrNames: Array[String], intNow: int, cbPicked: Callable) -> OptionButton:
	var optNew: OptionButton = OptionButton.new()
	for strName: String in arrNames:
		optNew.add_item(strName)
	optNew.selected = intNow
	optNew.item_selected.connect(cbPicked)
	return optNew


## The bikes, in the order of GameSettings.ARR_BIKE_ORDER. What it is given and hands on is the class, not the place in the list.
static func bike_choice(intClass: int, cbPicked: Callable) -> OptionButton:
	var arrNames: Array[String] = []
	for enmOne: MotorbikeController.Class in GameSettings.ARR_BIKE_ORDER:
		arrNames.append(MotorbikeController.ARR_CLASS_NAMES[enmOne])
	return choice(arrNames, GameSettings.ARR_BIKE_ORDER.find(intClass), func(intPick: int) -> void: cbPicked.call(int(GameSettings.ARR_BIKE_ORDER[intPick])))


## Marks the vehicles that are still to be earned (Campaign.is_open()) in a list from bike_choice(), and closes them.
static func show_locks(optBikes: OptionButton) -> void:
	for intPlace: int in GameSettings.ARR_BIKE_ORDER.size():
		var bolOpen: bool = Campaign.is_open(GameSettings.ARR_BIKE_ORDER[intPlace])
		optBikes.set_item_text(intPlace, MotorbikeController.ARR_CLASS_NAMES[GameSettings.ARR_BIKE_ORDER[intPlace]] + ("" if bolOpen else ", won in the campaign"))
		optBikes.set_item_disabled(intPlace, not bolOpen)


static func tick(strText: String, bolNow: bool, cbToggled: Callable) -> CheckButton:
	var chkNew: CheckButton = CheckButton.new()
	chkNew.text = strText
	chkNew.button_pressed = bolNow
	chkNew.toggled.connect(cbToggled)
	return chkNew
