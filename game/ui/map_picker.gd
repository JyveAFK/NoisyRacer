class_name MapPicker
extends RefCounted
## Lets the player choose a map file (.nrmap) from their own computer or phone in a browser, where the game's folder can't be
## opened. The file is read by the page itself and never leaves the device; whoever gets `picked` decides what to do with it.
##
## Drop it in: keep one for as long as it may be needed, listen to its signals and call choose() from a button's `pressed`: a
## browser only opens its file window right after a click, touch or key. Web only: elsewhere choose() does nothing.

## A file was chosen and read.
signal picked(strFile: String, bytFile: PackedByteArray)
## It could not be, with the reason to show.
signal failed(strWhy: String)

## Bigger than this is no map of ours, and might not fit in the browser's memory.
const INT_MOST_BYTES: int = 256 * 1024 * 1024

## The page's own <input type="file">, hidden, made at the first use.
var _objInput: JavaScriptObject = null
var _strFile: String = ""
# (The browser only knows these for as long as something here holds on to them.)
var _cbChosen: JavaScriptObject = null
var _cbRead: JavaScriptObject = null
var _cbUnread: JavaScriptObject = null


func choose() -> void:
	if not OS.has_feature("web"):
		return
	var objActive: JavaScriptObject = JavaScriptBridge.get_interface("navigator").userActivation
	if objActive != null and not objActive.isActive: # (A gamepad's button does not count.)
		failed.emit("The browser only opens files after a click or a touch on the button")
		return
	if _objInput == null:
		_cbChosen = JavaScriptBridge.create_callback(_on_chosen)
		_cbRead = JavaScriptBridge.create_callback(_on_read)
		_cbUnread = JavaScriptBridge.create_callback(_on_unread)
		var objPage: JavaScriptObject = JavaScriptBridge.get_interface("document")
		_objInput = objPage.createElement("input")
		_objInput.type = "file" # (Without a filter: phones then grey out files whose ending they don't know.)
		_objInput.style.display = "none"
		_objInput.onchange = _cbChosen
		objPage.body.appendChild(_objInput)
	_objInput.value = "" # Or choosing the same file again would not count as a change.
	_objInput.click()


## Takes the hidden input off the page again.
func close() -> void:
	if _objInput != null:
		_objInput.onchange = null
		_objInput.remove()
		_objInput = null


func _on_chosen(_arrEvent: Array) -> void:
	if _objInput == null or int(_objInput.files.length) == 0:
		return
	var objFile: JavaScriptObject = _objInput.files.item(0)
	_strFile = str(objFile.name)
	if float(objFile.size) > float(INT_MOST_BYTES):
		failed.emit("%s is too big to be a map file" % _strFile)
		return
	objFile.arrayBuffer().then(_cbRead, _cbUnread)


func _on_read(arrBuffer: Array) -> void:
	if _objInput != null:
		picked.emit.call_deferred(_strFile, JavaScriptBridge.js_buffer_to_packed_byte_array(arrBuffer[0]))


func _on_unread(_arrError: Array) -> void:
	failed.emit("The browser could not read %s" % _strFile)
