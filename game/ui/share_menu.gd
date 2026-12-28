class_name ShareMenu
extends PanelContainer
## The Friends card: on the left the server, the player's name, whether their best laps are shared and the code to give to
## friends; on the right a friend's laps of the chosen route, to pick one to race as a ghost. GhostShare does the work.
##
## Drop it in: the title menu makes one, with nodMain set, calls open() and listens for `closed`.

signal closed

const COL_FAINT: Color = Color(0.72, 0.8, 0.76)
const INT_TEXT: int = 17

var nodMain: Main

var _nodShare: GhostShare
var _edtServer: LineEdit
var _edtName: LineEdit
var _chkUpload: CheckButton
var _lblServer: Label
var _lblState: Label
var _lblCode: Label
var _btnCopy: Button
var _btnRemove: Button
var _lblRoute: Label
var _edtFriend: LineEdit
var _btnFind: Button
var _boxLaps: VBoxContainer
var _lblRacing: Label
var _btnNobody: Button
var _btnBack: Button
## Goes up with each question to the server, so that a late answer to an earlier one is not shown.
var _intAsked: int = 0


func _ready() -> void:
	_nodShare = nodMain.nodShare
	var boxCard: VBoxContainer = Ui.fill_card(self, 1180.0)
	boxCard.add_child(Ui.title("Friends", 34))
	var boxLeft: VBoxContainer = OptionsMenu._column()
	var boxRight: VBoxContainer = OptionsMenu._column()
	var boxBoth: HBoxContainer = Ui.side_by_side([boxLeft, boxRight])
	boxBoth.add_theme_constant_override("separation", 44)
	boxCard.add_child(boxBoth)

	boxLeft.add_child(Ui.text("Share your laps", 26))
	_edtServer = _edit("such as ghosts.example.com", 200)
	_edtServer.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	_edtServer.text_submitted.connect(func(_strText: String) -> void: _use_server())
	_edtServer.focus_exited.connect(_use_server)
	_edtServer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var btnConnect: Button = Ui.button("Connect", _use_server.bind(true))
	btnConnect.size_flags_horizontal = Control.SIZE_FILL
	boxLeft.add_child(Ui.row("Server", Ui.side_by_side([_edtServer, btnConnect])))
	_lblServer = _faint(boxLeft)
	_edtName = _edit("Shown above your ghost", NoisyServer.INT_MOST_NAME)
	_edtName.text_submitted.connect(func(_strText: String) -> void: _use_name())
	_edtName.focus_exited.connect(_use_name)
	boxLeft.add_child(Ui.row("Your name", _edtName))
	_chkUpload = Ui.tick("Share my best laps", false, func(bolOn: bool) -> void:
		_nodShare.share(bolOn))
	boxLeft.add_child(_chkUpload)
	_lblState = _faint(boxLeft)
	_lblCode = Ui.text("", 30)
	_lblCode.add_theme_color_override("font_color", Ui.COL_EDGE)
	_btnCopy = Ui.button("Copy", func() -> void:
		DisplayServer.clipboard_set(_nodShare.nodServer.strCode)
		_btnCopy.text = "Copied")
	boxLeft.add_child(Ui.row("Your share code", Ui.side_by_side([_lblCode, _btnCopy])))
	_btnRemove = Ui.button("Take my laps off the server", _remove)
	boxLeft.add_child(_btnRemove)

	boxRight.add_child(Ui.text("Race a friend", 26))
	_lblRoute = _faint(boxRight)
	_edtFriend = _edit("Their share code", 12)
	_edtFriend.text_submitted.connect(func(_strText: String) -> void: _find())
	_btnFind = Ui.button("Show their laps", _find)
	_btnFind.size_flags_horizontal = Control.SIZE_FILL
	_edtFriend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boxRight.add_child(Ui.side_by_side([_edtFriend, _btnFind]))
	var scrLaps: ScrollContainer = ScrollContainer.new()
	scrLaps.custom_minimum_size = Vector2(0.0, 230.0)
	scrLaps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scrLaps.follow_focus = true
	boxRight.add_child(scrLaps)
	_boxLaps = VBoxContainer.new()
	_boxLaps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrLaps.add_child(_boxLaps)
	_lblRacing = Ui.text("", 20)
	_lblRacing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boxRight.add_child(_lblRacing)
	_btnNobody = Ui.button("Race without them", func() -> void: _nodShare.race_nobody())
	boxRight.add_child(_btnNobody)

	_btnBack = Ui.button("Back", func() -> void: closed.emit(), 50.0)
	boxCard.add_child(_btnBack)
	_nodShare.changed.connect(_show_now)


static func _edit(strHint: String, intMost: int) -> LineEdit:
	var edtNew: LineEdit = LineEdit.new()
	edtNew.placeholder_text = strHint
	edtNew.max_length = intMost
	return edtNew


static func _faint(boxIn: VBoxContainer) -> Label:
	var lblNew: Label = Ui.text("", INT_TEXT)
	lblNew.modulate = COL_FAINT
	lblNew.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boxIn.add_child(lblNew)
	return lblNew


## Shows the card, for the route chosen now.
func open() -> void:
	_edtServer.text = _nodShare.nodServer.strUrl
	_edtName.text = _nodShare.nodServer.strName
	_edtFriend.text = _nodShare.strFriend
	_lblServer.text = "The address of a NoisyServer. Nothing of yours is sent to it until you share your laps."
	_btnCopy.text = "Copy"
	_clear_laps("")
	visible = true
	_show_now()
	_btnBack.grab_focus.call_deferred()


func _show_now() -> void:
	if not visible:
		return
	var bolServer: bool = not _nodShare.nodServer.strUrl.is_empty()
	_chkUpload.set_pressed_no_signal(_nodShare.bolUpload)
	_chkUpload.disabled = not bolServer
	_lblState.text = _nodShare.strState
	if _nodShare.strState.is_empty():
		_lblState.text = "Off: nothing of yours is sent." if not _nodShare.bolUpload else ""
	_lblCode.text = _nodShare.nodServer.strCode if not _nodShare.nodServer.strCode.is_empty() else "–"
	_btnCopy.disabled = _nodShare.nodServer.strCode.is_empty()
	_btnRemove.disabled = not bolServer or _nodShare.nodServer.strKey.is_empty()
	var bolRoute: bool = nodMain.has_routes() and not nodMain.needs_loading() and not nodMain.bolFree
	_btnFind.disabled = not bolServer or not bolRoute
	_edtFriend.editable = bolRoute
	_lblRoute.text = "Load the map first: laps belong to a map and route."
	if nodMain.bolFree:
		_lblRoute.text = "Pick a route to race first: a free ride has no laps."
	if bolRoute:
		_lblRoute.text = "%s, %s" % [(nodMain.nodTerrain.settings as IslandSettings).title(), nodMain.get_net().arrRoutes[nodMain.intRoute].strName]
	var dicLap: Dictionary = nodMain.nodFriend.dicLap if bolRoute else {}
	_btnNobody.visible = not dicLap.is_empty()
	_lblRacing.text = "" if dicLap.is_empty() else "Racing %s, %s\n%s" % [FriendGhost.who(dicLap), RideStats.time_text(float(dicLap.time)), GhostRider.about_lap(str(dicLap.slot), GhostRider.known_help(str(dicLap.slot), dicLap.get("help")))]


## The address as typed, and whether it works. It is only tried again if bolAgain.
func _use_server(bolAgain: bool = false) -> void:
	var strUrl: String = NoisyServer.clean_url(_edtServer.text)
	if strUrl.is_empty() and not _edtServer.text.strip_edges().is_empty():
		_lblServer.text = "That is no address."
		return
	_edtServer.text = strUrl
	if strUrl == _nodShare.nodServer.strUrl and not bolAgain:
		return
	if strUrl != _nodShare.nodServer.strUrl:
		_nodShare.nodServer.strUrl = strUrl
		_nodShare.save()
		_clear_laps("")
		_show_now()
	if strUrl.is_empty():
		_lblServer.text = "No server."
		return
	_lblServer.text = "Looking for it..."
	var dicAnswer: Dictionary = await _nodShare.nodServer.check()
	if strUrl != _nodShare.nodServer.strUrl:
		return
	_lblServer.text = str(dicAnswer.get("error", "The server is there."))
	if dicAnswer.ok and strUrl.begins_with("http://") and not NoisyServer.is_at_home(strUrl):
		_lblServer.text = "The server is there, but without https others on the way could read what is sent."
	_nodShare.send_laps()


func _use_name() -> void:
	_edtName.text = NoisyServer.clean_name(_edtName.text)
	if _edtName.text == _nodShare.nodServer.strName:
		return
	_nodShare.nodServer.strName = _edtName.text
	_nodShare.save()
	_nodShare.send_laps() # (Tells the server the name too, if laps are shared.)


func _remove() -> void:
	_btnRemove.disabled = true
	var strWrong: String = await _nodShare.remove_laps()
	_show_now()
	_lblState.text = "Your laps are off the server, and no new ones are sent." if strWrong.is_empty() else strWrong


func _clear_laps(strText: String) -> void:
	_intAsked += 1
	for ctlOld: Node in _boxLaps.get_children():
		_boxLaps.remove_child(ctlOld)
		ctlOld.queue_free()
	if not strText.is_empty():
		_faint(_boxLaps).text = strText


func _find() -> void:
	if _btnFind.disabled:
		return
	var strCode: String = NoisyServer.clean_code(_edtFriend.text)
	if strCode.is_empty():
		_clear_laps("A share code is 5 letters and numbers, without I, O, 0 and 1.")
		return
	_edtFriend.text = strCode
	_clear_laps("Looking...")
	var intAsked: int = _intAsked
	var dicAnswer: Dictionary = await _nodShare.look_up(strCode)
	if intAsked != _intAsked:
		return
	if not dicAnswer.ok:
		_clear_laps(dicAnswer.error)
		return
	var strWho: String = FriendGhost.who({"code": strCode, "name": dicAnswer.name})
	var arrLaps: Array[Dictionary] = dicAnswer.laps
	if arrLaps.is_empty():
		_clear_laps("%s has no laps of this route yet." % strWho if int(dicAnswer.others) == 0 else "%s has laps of this route, but on another version of the road. You both need the same version of the game or map file." % strWho)
		return
	_clear_laps("%s's best laps. Pick one to race:" % strWho)
	for dicLap: Dictionary in arrLaps:
		var btnLap: Button = Ui.button("%s   %s" % [RideStats.time_text(float(dicLap.time)), GhostRider.about_lap(str(dicLap.slot), dicLap.help)], _race.bind(strCode, str(dicLap.slot)), 40.0)
		btnLap.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btnLap.add_theme_font_size_override("font_size", 18)
		_boxLaps.add_child(btnLap)


func _race(strCode: String, strSlot: String) -> void:
	_lblRacing.text = "Fetching the lap..."
	var strWrong: String = await _nodShare.race(strCode, strSlot)
	if not strWrong.is_empty():
		_show_now()
		_lblRacing.text = strWrong
