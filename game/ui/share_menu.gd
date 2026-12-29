class_name ShareMenu
extends PanelContainer
## The Friends card: on the left the server, the player's name, whether their best laps are shared and the code to give to
## friends; on the right either a friend's laps of the chosen route, to pick one to race as a ghost, or riding together live: opening
## a ride, joining a friend's, who is there, and going to the road the friend is on. GhostShare and LiveRide do the work.
##
## Drop it in: the title menu makes one, with nodMain set, calls open() and listens for `closed`.

signal closed

const COL_FAINT: Color = Color(0.72, 0.8, 0.76)
const INT_TEXT: int = 17

var nodMain: Main

var _nodShare: GhostShare
var _nodLive: LiveRide
var _btnGhost: Button           # which of the two is on the right
var _btnLive: Button
var _boxGhost: VBoxContainer
var _boxLive: VBoxContainer
var _btnOpen: Button
var _boxJoin: HBoxContainer
var _edtJoin: LineEdit
var _btnJoin: Button
var _lblJoin: Label
var _lblLive: Label
var _boxRiders: VBoxContainer
var _btnGo: Button
var _btnLeave: Button
## What went wrong with the last thing asked for.
var _strLiveWrong: String = ""
var _bolGoing: bool = false     # in or out of a ride: wait for the server
## The card opens where it was left.
static var bolShowsLive: bool = false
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
	_nodLive = nodMain.nodLive
	var boxCard: VBoxContainer = Ui.fill_card(self, 1180.0)
	boxCard.add_child(Ui.title("Friends", 34))
	var boxLeft: VBoxContainer = OptionsMenu._column()
	var boxRight: VBoxContainer = OptionsMenu._column()
	var boxBoth: HBoxContainer = Ui.side_by_side([boxLeft, boxRight])
	boxBoth.add_theme_constant_override("separation", 44)
	boxCard.add_child(boxBoth)

	boxLeft.add_child(Ui.text("You", 26))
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

	_btnGhost = Ui.button("Race their ghost", _show_side.bind(false))
	_btnLive = Ui.button("Ride live", _show_side.bind(true))
	for btnSide: Button in [_btnGhost, _btnLive]:
		btnSide.toggle_mode = true
		btnSide.add_theme_color_override("font_pressed_color", Ui.COL_EDGE)
		btnSide.add_theme_color_override("font_hover_pressed_color", Ui.COL_EDGE)
	boxRight.add_child(Ui.side_by_side([_btnGhost, _btnLive]))
	_boxGhost = OptionsMenu._column()
	boxRight.add_child(_boxGhost)
	_boxLive = OptionsMenu._column()
	boxRight.add_child(_boxLive)
	_make_live()
	_lblRoute = _faint(_boxGhost)
	_edtFriend = _edit("Their share code", 12)
	_edtFriend.text_submitted.connect(func(_strText: String) -> void: _find())
	_btnFind = Ui.button("Show their laps", _find)
	_btnFind.size_flags_horizontal = Control.SIZE_FILL
	_edtFriend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boxGhost.add_child(Ui.side_by_side([_edtFriend, _btnFind]))
	var scrLaps: ScrollContainer = ScrollContainer.new()
	scrLaps.custom_minimum_size = Vector2(0.0, 200.0)
	scrLaps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scrLaps.follow_focus = true
	_boxGhost.add_child(scrLaps)
	_boxLaps = VBoxContainer.new()
	_boxLaps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrLaps.add_child(_boxLaps)
	_lblRacing = Ui.text("", 20)
	_lblRacing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_boxGhost.add_child(_lblRacing)
	_btnNobody = Ui.button("Race without them", func() -> void: _nodShare.race_nobody())
	_boxGhost.add_child(_btnNobody)

	_btnBack = Ui.button("Back", func() -> void: closed.emit(), 50.0)
	boxCard.add_child(_btnBack)
	_nodShare.changed.connect(_show_now)
	_nodLive.changed.connect(_show_live)
	_nodLive.fetching.connect(_show_live)
	visibility_changed.connect(_stop_fetching)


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
	_edtJoin.text = _nodShare.strFriend
	_strLiveWrong = ""
	_lblServer.text = "The address of a NoisyServer. Nothing of yours is sent to it until you share your laps or ride live."
	_btnCopy.text = "Copy"
	_clear_laps("")
	visible = true
	_show_side(bolShowsLive or _nodLive.is_on())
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
		_lblState.text = "Off: your laps are not sent." if not _nodShare.bolUpload else ""
	_lblCode.text = _nodShare.nodServer.strCode if not _nodShare.nodServer.strCode.is_empty() else "–"
	_btnCopy.disabled = _nodShare.nodServer.strCode.is_empty()
	_btnRemove.disabled = not bolServer or _nodShare.nodServer.strKey.is_empty()
	_show_live()
	var bolRoute: bool = nodMain.has_routes() and not nodMain.needs_loading() and not nodMain.bolFree
	_btnFind.disabled = not bolServer or not bolRoute
	_edtFriend.editable = bolRoute
	_lblRoute.text = "Load the map first: laps belong to a map and route."
	if nodMain.bolFree:
		_lblRoute.text = "Pick a route to race first: a free ride has no laps."
	if bolRoute:
		_lblRoute.text = "%s, %s" % [(nodMain.nodTerrain.settings as IslandSettings).title(), nodMain.chosen_route().strName]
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
		_nodLive.leave()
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


# ---------------------------------------------------------------- riding live

## The right side for riding together.
func _make_live() -> void:
	_faint(_boxLive).text = "See each other on the road as you ride. You can't touch: friends ride through one another. Pick a race on the title card to race each other."
	_btnOpen = Ui.button("Open a ride for friends", func() -> void: _go_live(_nodLive.open))
	_boxLive.add_child(_btnOpen)
	_lblJoin = _faint(_boxLive)
	_lblJoin.text = "Or join a friend who has opened one:"
	_edtJoin = _edit("Their share code", 12)
	_edtJoin.text_submitted.connect(func(_strText: String) -> void: _join())
	_edtJoin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btnJoin = Ui.button("Join", _join)
	_btnJoin.size_flags_horizontal = Control.SIZE_FILL
	_boxJoin = Ui.side_by_side([_edtJoin, _btnJoin])
	_boxLive.add_child(_boxJoin)
	_lblLive = Ui.text("", 20)
	_lblLive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_boxLive.add_child(_lblLive)
	_boxRiders = VBoxContainer.new()
	_boxRiders.add_theme_constant_override("separation", 2)
	_boxLive.add_child(_boxRiders)
	_btnGo = Ui.button("", _go_there)
	_boxLive.add_child(_btnGo)
	_btnLeave = Ui.button("Leave this ride", func() -> void:
		_nodLive.leave()
		_show_live())
	_boxLive.add_child(_btnLeave)


func _show_side(bolLive: bool) -> void:
	bolShowsLive = bolLive
	_btnGhost.set_pressed_no_signal(not bolLive)
	_btnLive.set_pressed_no_signal(bolLive)
	_boxGhost.visible = not bolLive
	_boxLive.visible = bolLive
	_show_live()


func _join() -> void:
	var strCode: String = NoisyServer.clean_code(_edtJoin.text)
	if strCode.is_empty():
		_strLiveWrong = "A share code is 5 letters and numbers, without I, O, 0 and 1."
		_show_live()
		return
	_edtJoin.text = strCode
	if strCode != _nodShare.nodServer.strCode:
		_nodShare.strFriend = strCode
		_nodShare.save()
	_go_live(_nodLive.join.bind(strCode))


func _go_live(cbHow: Callable) -> void:
	if _bolGoing or _nodShare.nodServer.strUrl.is_empty():
		return
	_use_name()
	_bolGoing = true
	_strLiveWrong = ""
	_show_live()
	_strLiveWrong = await cbHow.call()
	_bolGoing = false
	_show_now()


func _show_live() -> void:
	if not visible or not _boxLive.visible:
		return
	var bolOn: bool = _nodLive.is_on()
	var bolServer: bool = not _nodShare.nodServer.strUrl.is_empty()
	for ctlOut: Control in [_btnOpen, _lblJoin, _boxJoin]:
		ctlOut.visible = not bolOn
	_btnOpen.disabled = _bolGoing or not bolServer
	_btnJoin.disabled = _btnOpen.disabled
	_btnLeave.visible = bolOn
	for ctlOld: Node in _boxRiders.get_children():
		_boxRiders.remove_child(ctlOld)
		ctlOld.queue_free()
	_btnGo.visible = false
	if not bolOn:
		_lblLive.text = _strLiveWrong if not _strLiveWrong.is_empty() else _nodLive.nodRoom.strTrouble
		if not bolServer:
			_lblLive.text = "Connect to a server first, on the left."
		elif _bolGoing:
			_lblLive.text = "One moment..."
		return
	var nodRoom: LiveRoom = _nodLive.nodRoom
	if not _nodLive.strFetching.is_empty():
		_lblLive.text = _nodLive.strFetching
	elif not _strLiveWrong.is_empty():
		_lblLive.text = _strLiveWrong
	elif nodRoom.enmState == LiveRoom.State.WAITING:
		_lblLive.text = "%s It keeps trying." % nodRoom.strTrouble if not nodRoom.strTrouble.is_empty() else "Connecting..."
	elif LiveRide.bolOwn:
		_lblLive.text = "Your ride is open. Friends join with your share code, %s." % nodRoom.strCode
	else:
		_lblLive.text = "You're in the ride of %s." % (nodRoom.strHostName if not nodRoom.strHostName.is_empty() else nodRoom.strCode)
	for intNumber: int in _nodLive.dicRiders:
		var nodRider: LiveRider = _nodLive.dicRiders[intNumber]
		var lblRider: Label = _faint(_boxRiders)
		lblRider.modulate = Color.WHITE
		lblRider.add_theme_color_override("font_color", nodRider.colRider.lightened(0.35))
		lblRider.text = "%s: %s" % [nodRider.strWho, _where(nodRider.dicAbout)]
	var intLeader: int = _nodLive.leader()
	if intLeader > 0:
		var dicAbout: Dictionary = _nodLive.dicRiders[intLeader].dicAbout
		_btnGo.visible = int(dicAbout.v) == LiveRide.INT_VERSION and (LiveRide.rides_freely(dicAbout) or LiveRide.races(dicAbout) or not _nodLive.is_with(dicAbout))
		_btnGo.text = ("Ride with %s" if LiveRide.rides_freely(dicAbout) else "Race %s" if LiveRide.races(dicAbout) else "Go to %s's road") % _nodLive.who(intLeader)
		if LiveRide.lacks_map(dicAbout):
			_btnGo.text = "Fetch their map and %s" % (_btnGo.text.left(1).to_lower() + _btnGo.text.substr(1))
	if not _nodLive.strFetching.is_empty():
		_btnGo.visible = true
		_btnGo.text = "Stop"


static func _where(dicAbout: Dictionary) -> String:
	if dicAbout.is_empty() or int(dicAbout.v) != LiveRide.INT_VERSION:
		return "has another version of the game"
	return "%s, %s%s" % [dicAbout.title, "a free ride" if bool(dicAbout.free) else ("a race, " if LiveRide.races(dicAbout) else "") + str(dicAbout.route), "" if bool(dicAbout.riding) else " (not riding yet)"]


## To the land and route of the friend whose ride it is, to right behind them if they are on a free ride, or to the grid of their race. A map
## the player lacks is fetched first; the same button stops that. This card goes with the title screen it is on.
func _go_there() -> void:
	if not _nodLive.strFetching.is_empty():
		_nodLive.stop_fetching()
		return
	_strLiveWrong = ""
	_strLiveWrong = await _nodLive.go_to()
	if not _strLiveWrong.is_empty():
		_show_live()


## Nobody waits for a map with the card gone.
func _stop_fetching() -> void:
	if not is_visible_in_tree():
		_nodLive.stop_fetching()
