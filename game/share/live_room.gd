class_name LiveRoom
extends Node
## Being in a game together now, through a NoisyServer (JyveAFK/NoisyServer): it sends what is new of the player's and gets what is
## new of the others. The room is that of a player, and has their share code; they open it by going in themselves. It asks the
## server first who is there (REST), then opens a WebSocket. If that can't be had it asks a few times a second instead, over one
## connection. It waits for a friend who isn't there yet, and comes back by itself after trouble with the network.
##
## To only show where things are, put a LiveTrack in each of them; this then needs no cbSay, and nothing has to listen to `heard`.
##
## Drop it in: a Node, with nodServer set to a NoisyServer that has an address, key and code. Set cbSay to what gives the bytes
## to send, and strInfo to a little text about the player (it only goes to the others when it changes). Then enter() with
## a share code, or the player's own to open their room. Listen to `heard` for what the others say, and to `said`: only then
## does the server have what cbSay last gave, so until then give it again. It works while the game is paused. Everything from
## the others comes from somebody else's computer: check it.
## The master copy is godot/live_room.gd in JyveAFK/NoisyServer: fix it there.

## What cbSay gave has arrived.
signal said
## What this one sent since the last time, oldest first.
signal heard(intNumber: int, arrData: Array[PackedByteArray])
## Who is in the room, what they say about themselves, or how the room is doing.
signal changed

enum State {
	OUT,     ## In no room. strTrouble says why, if it was not the player who left.
	WAITING, ## Not in yet, or out for the moment: strTrouble says why. It keeps trying.
	IN,
}

enum Step { RESTING, REGISTERING, CONNECTING, ASKING, READING, OPENING, TALKING }

## After trouble it tries again so much later (s), and later still when the server says it is too often.
const FLT_AGAIN: float = 3.0
const FLT_TOO_OFTEN: float = 15.0
const FLT_TIMEOUT: float = 8.0
const INT_MOST_BODY: int = 512 * 1024
## The server takes no larger ones.
const INT_MOST_SAID: int = 4096
const INT_MOST_INFO: int = 2000
## The group it is in, for LiveTrack to find it.
const STR_GROUP: String = "live_rooms"
## Where things are goes at most this often (s) over a WebSocket. The server allows 40 messages a second (Limits:LiveMessagesPerSecond).
const FLT_TRACKS: float = 0.05
## In front of a message with where things are, to tell it from the game's own.
const INT_TRACKS: int = 0x3152544C
const INT_TRACK_MOST: int = 255
## In front of each message over a WebSocket: whose it is and its place in the room.
const INT_HEADER: int = 12
## Why the server closed it: this player came in from somewhere else, or left in another way.
const INT_ELSEWHERE: int = 4000
const INT_OUT: int = 4001

@export var nodServer: NoisyServer
## Seconds from one message to the next (cbSay). LiveTracks have their own.
@export_range(0.1, 10.0, 0.01) var fltEvery: float = 0.33

var cbSay: Callable = Callable()
var strInfo: String = ""
var enmState: State = State.OUT
var strTrouble: String = ""
## The share code of whose room it is, or "".
var strCode: String = ""
var strHostName: String = ""
## The player's own number in the room, from 1; the host's is not always 1.
var intNumber: int = 0
## Whether it is the player's own room.
var bolHost: bool = false
## The others, by number: {"name": String, "host": bool, "info": String}.
var dicOthers: Dictionary[int, Dictionary] = {}

var _enmStep: Step = Step.RESTING
var _objHttp: HTTPClient = HTTPClient.new()
var _strOpenTo: String = ""     # the address it is connected to
var _fltWait: float = 0.0
var _fltTook: float = 0.0       # since this message was begun
var _bolFresh: bool = false     # a new connection, not one kept from before
var _strRoom: String = ""       # the server's name for the room, and how far this one has heard
var _intLast: int = 0
var _bytBody: PackedByteArray = PackedByteArray()
var _strMessage: String = ""
var _bolSaying: bool = false    # what cbSay gave is on its way
var _bolPolling: bool = false   # no WebSocket this visit
var _objSocket: WebSocketPeer = null
var _objLeaving: WebSocketPeer = null # one that is still saying goodbye
var _strInfoSaid: String = ""
var _intSent: int = 0           # over this WebSocket, how many of those have arrived, and which one was cbSay's
var _intArrived: int = 0
var _intSaying: int = 0
var _fltSilent: float = 0.0     # since something was sent that has not arrived
var _fltTracks: float = 0.0
var _dicTracks: Dictionary[int, Track] = {}
var _intTurn: int = 0
var _bolTracksNext: bool = false
var _intVisit: int = 0          # goes up with every enter() and leave(), for answers that come too late


## What add_track() was given.
class Track:
	var cbWrite: Callable
	var cbRead: Callable
	var cbGone: Callable
	var bolAgain: bool = true


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(STR_GROUP)


## Goes into the room of whoever has this share code. With the player's own code it opens it.
func enter(strCodeOf: String) -> void:
	if strCodeOf == strCode and enmState != State.OUT:
		return
	leave()
	strCode = strCodeOf
	_change(State.WAITING, "")


## Out of the room, and tells the server.
func leave() -> void:
	if strCode.is_empty():
		return
	var strWas: String = strCode
	var bolTell: bool = not _strRoom.is_empty() # (Also when the connection is lost: the server keeps the place for a while.)
	if _enmStep == Step.TALKING:
		_objLeaving = _objSocket
		_objLeaving.close(1000)
		_objSocket = null
		bolTell = false
	_stop("")
	if bolTell:
		nodServer.leave_live(strWas)


func is_in() -> bool:
	return enmState == State.IN


func _stop(strWhy: String) -> void:
	_intVisit += 1
	_close()
	_enmStep = Step.RESTING
	_fltWait = 0.0
	strCode = ""
	strHostName = ""
	intNumber = 0
	bolHost = false
	_strRoom = ""
	_intLast = 0
	_bolPolling = false
	_nobody()
	_change(State.OUT, strWhy)


func _nobody() -> void:
	var arrGone: Array[int] = dicOthers.keys()
	dicOthers.clear()
	for intOther: int in arrGone:
		_gone(intOther)


func _change(enmNow: State, strWhy: String) -> void:
	if enmNow == enmState and strWhy == strTrouble:
		return
	enmState = enmNow
	strTrouble = strWhy
	changed.emit()


func _close() -> void:
	_objHttp.close()
	_strOpenTo = ""
	if _objSocket != null:
		_objSocket.close(-1)
		_objSocket = null


## It didn't work this time.
func _trouble(strWhy: String, fltAgain: float = FLT_AGAIN) -> void:
	_close()
	_enmStep = Step.RESTING
	_fltWait = fltAgain
	_change(State.WAITING, strWhy)


func _process(fltDelta: float) -> void:
	if _objLeaving != null:
		_objLeaving.poll()
		if _objLeaving.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			_objLeaving = null
	if strCode.is_empty():
		return
	_fltWait -= fltDelta
	if _enmStep == Step.RESTING:
		if _fltWait <= 0.0:
			_begin()
		return
	if _enmStep == Step.REGISTERING:
		return
	_fltTook += fltDelta
	if _enmStep == Step.OPENING:
		_open()
		return
	if _enmStep == Step.TALKING:
		_talk(fltDelta)
		return
	_objHttp.poll()
	var enmNow: HTTPClient.Status = _objHttp.get_status()
	if enmNow in [HTTPClient.STATUS_DISCONNECTED, HTTPClient.STATUS_CANT_RESOLVE, HTTPClient.STATUS_CANT_CONNECT, HTTPClient.STATUS_CONNECTION_ERROR, HTTPClient.STATUS_TLS_HANDSHAKE_ERROR]:
		_broken(enmNow)
	elif _fltTook > FLT_TIMEOUT:
		_trouble("The server took too long to answer.")
	elif _enmStep == Step.CONNECTING and enmNow == HTTPClient.STATUS_CONNECTED:
		_ask()
	elif _enmStep == Step.ASKING and enmNow in [HTTPClient.STATUS_BODY, HTTPClient.STATUS_CONNECTED]:
		_bytBody.clear()
		_enmStep = Step.READING
	if _enmStep == Step.READING:
		_read()


func _broken(enmNow: HTTPClient.Status) -> void:
	if _enmStep == Step.READING and not _objHttp.is_response_chunked() and _objHttp.get_response_body_length() == _bytBody.size() and not _bytBody.is_empty():
		_answer() # (All of it is here; the server only doesn't keep the connection.)
		return
	if not _bolFresh: # The server had closed the one kept from before.
		_connect()
		return
	match enmNow:
		HTTPClient.STATUS_CANT_RESOLVE:
			_trouble("There is no server at that address.")
		HTTPClient.STATUS_TLS_HANDSHAKE_ERROR:
			_trouble("The server has no valid https certificate.")
		_:
			_trouble("Couldn't reach the server.")


## The next message: the player has to be known there first.
func _begin() -> void:
	_fltWait = fltEvery
	_fltTook = 0.0
	if nodServer.strUrl.is_empty():
		_stop("No server is set.")
		return
	if not _bolPolling:
		_look()
		return
	if not nodServer.bolRegistered:
		_enmStep = Step.REGISTERING
		var intVisit: int = _intVisit
		var dicAnswer: Dictionary = await nodServer.register()
		if intVisit != _intVisit:
			return
		if not dicAnswer.ok:
			_trouble(str(dicAnswer.error))
			return
		_fltTook = 0.0
	# One thing at a time: by turns what cbSay gives and where things are.
	var bytSay: PackedByteArray = _tracks() if _bolTracksNext else PackedByteArray()
	_bolTracksNext = not _bolTracksNext
	_bolSaying = bytSay.is_empty()
	if _bolSaying:
		bytSay = _say()
		if bytSay.is_empty():
			bytSay = _tracks()
	_strMessage = JSON.stringify({"info": strInfo.left(INT_MOST_INFO), "data": Marshalls.raw_to_base64(bytSay) if not bytSay.is_empty() else "", "room": _strRoom, "after": _intLast})
	if _strOpenTo == nodServer.strUrl and _objHttp.get_status() == HTTPClient.STATUS_CONNECTED:
		_bolFresh = false
		_ask()
	else:
		_connect()


func _say() -> PackedByteArray:
	var bytSay: PackedByteArray = cbSay.call() if cbSay.is_valid() else PackedByteArray()
	if bytSay.size() > INT_MOST_SAID:
		push_error("LiveRoom: cbSay gave more than %d bytes" % INT_MOST_SAID)
		return PackedByteArray()
	return bytSay


# ---------------------------------------------------------------- over a WebSocket

## Asks the server who is there, and for a ticket to open a WebSocket with.
func _look() -> void:
	_enmStep = Step.REGISTERING
	var intVisit: int = _intVisit
	_strInfoSaid = strInfo.left(INT_MOST_INFO)
	var dicLobby: Dictionary = await nodServer.fetch_lobby(strCode, _strInfoSaid, _strRoom, _intLast)
	if intVisit != _intVisit:
		return
	if not dicLobby.ok:
		var intCode: int = int(dicLobby.get("code", 0))
		if intCode in [404, 405] and not dicLobby.get("told", false):
			_poll_instead() # A server from before WebSockets.
		elif intCode in [403, 404, 410]:
			_stop(str(dicLobby.error))
		else:
			_trouble(str(dicLobby.error), FLT_TOO_OFTEN if intCode == 429 else FLT_AGAIN)
	elif not dicLobby.open and not dicLobby.yours:
		_nobody()
		_strRoom = ""
		_trouble("They aren't there right now.")
	elif dicLobby.full:
		_stop("There is no room for one more.")
	else:
		_close()
		_objSocket = WebSocketPeer.new()
		_objSocket.inbound_buffer_size = INT_MOST_BODY
		_objSocket.heartbeat_interval = 10.0
		_fltTook = 0.0
		_enmStep = Step.OPENING
		if _objSocket.connect_to_url(nodServer.live_url(strCode, str(dicLobby.ticket))) != OK:
			_poll_instead()


## Something between here and the server doesn't let a WebSocket through, or the server has none.
func _poll_instead() -> void:
	_close()
	_bolPolling = true
	_enmStep = Step.RESTING
	_fltWait = 0.0


func _open() -> void:
	_objSocket.poll()
	var enmNow: WebSocketPeer.State = _objSocket.get_ready_state()
	if enmNow == WebSocketPeer.STATE_OPEN:
		if not OS.has_feature("web"):
			_objSocket.set_no_delay(true)
		_enmStep = Step.TALKING
		_intSent = 0
		_intArrived = 0
		_intSaying = 0
		_bolSaying = false
		_fltSilent = 0.0
		_fltWait = 0.0
	elif enmNow == WebSocketPeer.STATE_CLOSED or _fltTook > FLT_TIMEOUT:
		_poll_instead()


func _talk(fltDelta: float) -> void:
	var objSocket: WebSocketPeer = _objSocket
	objSocket.poll()
	while objSocket.get_available_packet_count() > 0:
		var bytCame: PackedByteArray = objSocket.get_packet()
		if objSocket.was_string_packet():
			var varData: Variant = JSON.parse_string(bytCame.get_string_from_utf8())
			var dicData: Dictionary = varData if varData is Dictionary else {}
			if dicData.get("room") is String and dicData.get("number") is float and dicData.get("others") is Array:
				_people(dicData)
		elif bytCame.size() >= INT_HEADER:
			_came(bytCame.decode_s32(0), bytCame.decode_s64(4), bytCame.slice(INT_HEADER))
		if objSocket != _objSocket: # (Somebody who listens left the room.)
			return
	if objSocket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		if objSocket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			if objSocket.get_close_code() in [INT_ELSEWHERE, INT_OUT]:
				_stop(objSocket.get_close_reason())
			else:
				_trouble("The connection to the server was lost.", 1.0)
		elif _fltSilent > FLT_TIMEOUT:
			_trouble("The connection to the server was lost.", 1.0)
		_fltSilent += fltDelta
		return
	if enmState != State.IN: # The server says first who is there.
		if _fltTook > FLT_TIMEOUT:
			_trouble("The server took too long to answer.")
		return
	_fltSilent = _fltSilent + fltDelta if _intArrived < _intSent else 0.0
	if _fltSilent > FLT_TIMEOUT:
		_trouble("The connection to the server was lost.", 1.0)
		return
	if strInfo.left(INT_MOST_INFO) != _strInfoSaid:
		_strInfoSaid = strInfo.left(INT_MOST_INFO)
		objSocket.send_text(JSON.stringify({"info": _strInfoSaid}))
	if _fltWait <= 0.0 and not _bolSaying:
		_fltWait = fltEvery
		var bytSay: PackedByteArray = _say()
		if bytSay.is_empty():
			said.emit()
		elif _send(bytSay):
			_bolSaying = true
			_intSaying = _intSent
		if objSocket != _objSocket:
			return
	_fltTracks -= fltDelta
	if _fltTracks <= 0.0:
		var bytTracks: PackedByteArray = _tracks()
		if not bytTracks.is_empty():
			_fltTracks = FLT_TRACKS
			_send(bytTracks)


func _send(bytAny: PackedByteArray) -> bool:
	if _objSocket.put_packet(bytAny) != OK:
		return false
	_intSent += 1
	return true


func _came(intWhose: int, intAt: int, bytData: PackedByteArray) -> void:
	_intLast = maxi(_intLast, intAt)
	if intWhose != intNumber:
		var arrData: Array[PackedByteArray] = [bytData]
		_emit_heard(intWhose, arrData)
		return
	_intArrived += 1
	_fltSilent = 0.0
	if _bolSaying and _intArrived >= _intSaying:
		_bolSaying = false
		said.emit()


# ---------------------------------------------------------------- where things are (LiveTrack)

## For LiveTrack. strId is the same in everybody's game. cbWrite(bolAgain: bool) gives the bytes to send (at most 255), or none if
## there is nothing new; with bolAgain somebody new is there, and it is to give them anyway. cbRead(intWhose: int, bolFromHost: bool,
## bytState: PackedByteArray) gets them on the other side, and cbGone(intWhose: int) hears that somebody left.
func add_track(strId: String, cbWrite: Callable, cbRead: Callable, cbGone: Callable) -> bool:
	if _dicTracks.has(strId.hash()):
		push_error("LiveRoom: there are two LiveTracks called \"%s\". Give each its own strId." % strId)
		return false
	var objTrack: Track = Track.new()
	objTrack.cbWrite = cbWrite
	objTrack.cbRead = cbRead
	objTrack.cbGone = cbGone
	_dicTracks[strId.hash()] = objTrack
	return true


func remove_track(strId: String) -> void:
	_dicTracks.erase(strId.hash())


## One message with all that is new, as far as it fits. The next one begins where this one ended.
func _tracks() -> PackedByteArray:
	var bytAll: PackedByteArray = PackedByteArray()
	if dicOthers.is_empty() or _dicTracks.is_empty():
		return bytAll
	bytAll.resize(4)
	bytAll.encode_u32(0, INT_TRACKS)
	var arrIds: Array[int] = _dicTracks.keys()
	for intStep: int in arrIds.size():
		if bytAll.size() + 5 + INT_TRACK_MOST > INT_MOST_SAID:
			break
		var intId: int = arrIds[_intTurn % arrIds.size()]
		_intTurn = (_intTurn + 1) % arrIds.size()
		var objTrack: Track = _dicTracks[intId]
		var bytOne: PackedByteArray = objTrack.cbWrite.call(objTrack.bolAgain)
		objTrack.bolAgain = false
		if bytOne.is_empty() or bytOne.size() > INT_TRACK_MOST:
			continue
		var intAt: int = bytAll.size()
		bytAll.resize(intAt + 5)
		bytAll.encode_u32(intAt, intId)
		bytAll.encode_u8(intAt + 4, bytOne.size())
		bytAll.append_array(bytOne)
	return bytAll if bytAll.size() > 4 else PackedByteArray()


## Keeps what is for LiveTracks, and tells the game the rest.
func _emit_heard(intWhose: int, arrData: Array[PackedByteArray]) -> void:
	var arrRest: Array[PackedByteArray] = []
	for bytOne: PackedByteArray in arrData:
		if bytOne.size() >= 4 and bytOne.decode_u32(0) == INT_TRACKS:
			_read_tracks(intWhose, bytOne)
		else:
			arrRest.append(bytOne)
	if not arrRest.is_empty():
		heard.emit(intWhose, arrRest)


func _read_tracks(intWhose: int, bytAll: PackedByteArray) -> void:
	var bolFromHost: bool = dicOthers.has(intWhose) and dicOthers[intWhose].host
	var intAt: int = 4
	while intAt + 5 <= bytAll.size():
		var intSize: int = bytAll.decode_u8(intAt + 4)
		var objTrack: Track = _dicTracks.get(bytAll.decode_u32(intAt))
		if objTrack != null and intAt + 5 + intSize <= bytAll.size() and dicOthers.has(intWhose):
			objTrack.cbRead.call(intWhose, bolFromHost, bytAll.slice(intAt + 5, intAt + 5 + intSize))
		intAt += 5 + intSize


func _gone(intWhose: int) -> void:
	for objTrack: Track in _dicTracks.values():
		objTrack.cbGone.call(intWhose)


func _all_again() -> void:
	for objTrack: Track in _dicTracks.values():
		objTrack.bolAgain = true


# ---------------------------------------------------------------- asking a few times a second, without a WebSocket

func _connect() -> void:
	_close()
	_bolFresh = true
	_enmStep = Step.CONNECTING
	var bolSafe: bool = nodServer.strUrl.begins_with("https://")
	var strHost: String = nodServer.strUrl.get_slice("://", 1).get_slice("/", 0)
	var intPort: int = 443 if bolSafe else 80
	var intColon: int = strHost.rfind(":")
	if intColon > strHost.rfind("]"): # (An IPv6 address has colons between square brackets.)
		intPort = int(strHost.substr(intColon + 1))
		strHost = strHost.left(intColon)
	var enmError: Error = _objHttp.connect_to_host(strHost.trim_prefix("[").trim_suffix("]"), intPort, TLSOptions.client() if bolSafe else null)
	if enmError != OK:
		_trouble("The server's address doesn't work (%s)." % error_string(enmError))
		return
	_strOpenTo = nodServer.strUrl


func _ask() -> void:
	var strWhole: String = nodServer.strUrl.get_slice("://", 1)
	var intSlash: int = strWhole.find("/")
	var strPath: String = "%s/api/%s/live/%s" % [strWhole.substr(intSlash) if intSlash >= 0 else "", nodServer.strGame, strCode]
	var enmError: Error = _objHttp.request(HTTPClient.METHOD_POST, strPath, PackedStringArray(["Accept: application/json", "Content-Type: application/json", "X-Player-Key: " + nodServer.strKey]), _strMessage)
	if enmError == OK:
		_enmStep = Step.ASKING
	elif _bolFresh:
		_trouble("Couldn't reach the server.")
	else:
		_connect()


func _read() -> void:
	while _objHttp.get_status() == HTTPClient.STATUS_BODY:
		var bytMore: PackedByteArray = _objHttp.read_response_body_chunk()
		if bytMore.is_empty():
			_objHttp.poll()
			if _objHttp.get_status() == HTTPClient.STATUS_BODY:
				return # The rest is still on its way.
			break
		_bytBody.append_array(bytMore)
		if _bytBody.size() > INT_MOST_BODY:
			_trouble("That is not a NoisyServer.")
			return
	if _objHttp.get_status() == HTTPClient.STATUS_CONNECTED or _objHttp.get_status() == HTTPClient.STATUS_DISCONNECTED:
		_answer()


func _answer() -> void:
	var intCode: int = _objHttp.get_response_code()
	_enmStep = Step.RESTING
	var varData: Variant = JSON.parse_string(_bytBody.get_string_from_utf8()) if not _bytBody.is_empty() else null
	var dicData: Dictionary = varData if varData is Dictionary else {}
	if intCode == 200 and dicData.get("room") is String and dicData.get("last") is float and dicData.get("number") is float and dicData.get("others") is Array:
		_hear(dicData)
		return
	var strError: String = str(dicData.get("error", ""))
	match intCode:
		401:
			nodServer.bolRegistered = false
			_trouble("The server is getting to know you again.", 0.5)
		409: # The one whose room it is hasn't opened it.
			_nobody()
			_strRoom = ""
			_trouble(strError if not strError.is_empty() else "They aren't there right now.")
		429:
			_trouble("Too many requests. It tries again soon.", FLT_TOO_OFTEN)
		403, 410:
			_stop(strError)
		404, 405:
			_stop(strError if not strError.is_empty() else "That server can't do this yet: it needs the newest NoisyServer.")
		_:
			if intCode >= 300 and intCode < 400:
				_stop("The server has moved. Try its address with https:// in front.")
			else:
				_trouble(strError if not strError.is_empty() else "The server said %d." % intCode)


func _hear(dicData: Dictionary) -> void:
	var intVisit: int = _intVisit
	if _bolSaying:
		_bolSaying = false
		said.emit()
		if intVisit != _intVisit: # (Somebody who listens left the room.)
			return
	_people(dicData)
	if intVisit != _intVisit:
		return
	_intLast = int(dicData.last)
	for varOther: Variant in dicData.others:
		var dicOther: Dictionary = varOther if varOther is Dictionary else {}
		if not (dicOther.get("number") is float and dicOther.get("data") is Array):
			continue
		var arrData: Array[PackedByteArray] = []
		for varOne: Variant in dicOther.data:
			if varOne is String and not (varOne as String).is_empty():
				arrData.append(Marshalls.base64_to_raw(varOne))
		_emit_heard(int(dicOther.number), arrData)
		if intVisit != _intVisit:
			return


# ---------------------------------------------------------------- both ways

## Who is in the room now, as the server says. An info that is not there is still the same.
func _people(dicData: Dictionary) -> void:
	if _strRoom != str(dicData.room):
		if not _strRoom.is_empty():
			_nobody() # Another room, after a restart of the server: the numbers are others too.
		_strRoom = dicData.room
		_intLast = 0
	intNumber = int(dicData.number)
	bolHost = dicData.host if dicData.get("host") is bool else strCode == nodServer.strCode
	var bolNew: bool = false
	var bolSomebody: bool = enmState != State.IN
	var strHost: String = NoisyServer.clean_name(str(dicData.get("hostName", "")))
	if strHost != strHostName:
		strHostName = strHost
		bolNew = true
	var intHere: Array[int] = []
	for varOther: Variant in dicData.others:
		var dicOther: Dictionary = varOther if varOther is Dictionary else {}
		if not dicOther.get("number") is float:
			continue
		var intOther: int = int(dicOther.number)
		intHere.append(intOther)
		bolSomebody = bolSomebody or not dicOthers.has(intOther)
		var dicWas: Dictionary = dicOthers.get(intOther, {"info": ""})
		var dicNow: Dictionary = {"name": NoisyServer.clean_name(str(dicOther.get("name", ""))), "host": dicOther.get("host") == true, "info": str(dicOther.info) if dicOther.get("info") is String else str(dicWas.info)}
		if dicNow != dicWas:
			dicOthers[intOther] = dicNow
			bolNew = true
	for intOther: int in dicOthers.keys():
		if not intHere.has(intOther):
			dicOthers.erase(intOther)
			_gone(intOther)
			bolNew = true
	if bolSomebody:
		_all_again()
	if enmState != State.IN or bolNew:
		enmState = State.IN
		strTrouble = ""
		changed.emit()
