extends SceneTree
## Checks the web build (the "Web build" group on the Main node): off by itself on a computer, what it starts with, the
## player's own choices winning and only those being saved; and how AutoQuality follows the frame rate, on made-up slow
## and fast machines. Needs no display and takes about half a minute; --part=auto does only the made-up machines.
## godot --headless --path . -s tools/web_check.gd [-- --part=auto]
## Any settings file of the web build on this computer is put back at the end.

## Milliseconds between the frames of the screen: it shows 60 a second at most.
const FLT_SCREEN_MS: float = 1000.0 / 60.0

var _intBad: int = 0
var _nodAuto: AutoQuality = null
var _arrChanges: Array[float] = [] # Seconds at which it changed something.
var _fltClock: float = 0.0


func _init() -> void:
	_run()


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[web_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _run() -> void:
	GameSettings.bolUnlockAll = true # Every vehicle, whatever was earned: tools/campaign_check.gd looks after that.
	await process_frame
	_check_machines()
	AutoQuality.clear()
	if not "--part=auto" in OS.get_cmdline_user_args():
		await _check_game()
	print("[web_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


# ---------------------------------------------------------------- made-up machines

## The web build as it starts, with nothing picked.
func _begin() -> void:
	if _nodAuto != null:
		_nodAuto.free()
	GameSettings.dicPicked.clear()
	GameSettings.fltSharp = 0.8
	GameSettings.intClouds = 0
	GameSettings.intSmooth = 0
	GameSettings.bolAuto = true
	AutoQuality.set_up(60.0, 0.5)
	_nodAuto = AutoQuality.new()
	_nodAuto.changed.connect(func() -> void: _arrChanges.append(_fltClock))
	_fltClock = 0.0
	_arrChanges.clear()


## Rides for some seconds on a machine that takes fltFixed milliseconds a frame, and fltDrawing more for the whole
## picture with low clouds. Every so many frames one takes 90 ms more.
func _play(fltSeconds: float, fltFixed: float, fltDrawing: float, intHitchEvery: int = 0) -> void:
	var fltUntil: float = _fltClock + fltSeconds
	var intFrame: int = 0
	while _fltClock < fltUntil:
		var fltMs: float = fltFixed + fltDrawing * GameSettings.fltSharp * GameSettings.fltSharp * (1.0 + 0.5 * float(GameSettings.intClouds) + 0.5 * float(GameSettings.intSmooth))
		fltMs = maxf(fltMs, FLT_SCREEN_MS if Engine.max_fps == 0 else 1000.0 / float(Engine.max_fps))
		intFrame += 1
		if intHitchEvery > 0 and intFrame % intHitchEvery == 0:
			fltMs += 90.0
		_nodAuto.count(fltMs)
		_fltClock += fltMs / 1000.0


func _check_machines() -> void:
	_begin()
	_play(150.0, 2.0, 5.0)
	_expect(is_equal_approx(GameSettings.fltSharp, AutoQuality.FLT_MOST_SHARP) and GameSettings.intClouds == 2 and GameSettings.intSmooth == 1, "a fast machine goes up to everything")
	var intUps: int = _arrChanges.size()
	_play(300.0, 2.0, 5.0)
	_expect(intUps == 5 and _arrChanges.size() == intUps, "one step at a time, and stays there (%d steps)" % intUps)

	_begin()
	_play(15.0, 2.0, 40.0)
	_expect(is_equal_approx(GameSettings.fltSharp, 0.6) and _arrChanges.size() == 2, "a slow machine goes down until it is fast enough, within seconds (at %s)" % [_arrChanges])
	_arrChanges.clear()
	_play(1200.0, 2.0, 40.0)
	_expect(is_equal_approx(GameSettings.fltSharp, 0.6) and _arrChanges.size() <= 12, "it tries more less and less often (%d changes in 20 minutes)" % _arrChanges.size())
	_begin()
	_play(20.0, 2.0, 400.0)
	_expect(is_equal_approx(GameSettings.fltSharp, 0.5), "a very slow machine stops at the lowest sharpness")

	_begin()
	_play(30.0, 33.3, 0.5)
	_expect(is_equal_approx(GameSettings.fltSharp, 0.8) and _arrChanges.size() == 4, "where drawing less does not help, it goes back (at %s)" % [_arrChanges])
	Engine.max_fps = 30
	_begin()
	_play(20.0, 2.0, 40.0)
	_expect(GameSettings.fltSharp >= 0.8 and _arrChanges.all(func(fltAt: float) -> bool: return fltAt > 8.0), "a frame limit of 30 does not count as slow")
	Engine.max_fps = 0
	_begin()
	_play(60.0, 2.0, 24.0, 20)
	_expect(GameSettings.fltSharp >= 0.8, "nor do hitches from new land")
	_begin()
	_nodAuto.count(4000.0)
	_expect(_arrChanges.is_empty(), "nor does a hidden tab")

	_begin()
	GameSettings.fltSharp = 0.9
	GameSettings.pick("render_scale")
	_play(20.0, 2.0, 40.0)
	_expect(is_equal_approx(GameSettings.fltSharp, 0.9), "a sharpness the player picked stays")
	_play(120.0, 2.0, 3.0)
	_expect(is_equal_approx(GameSettings.fltSharp, 0.9) and GameSettings.intSmooth == 1, "while the rest still changes")
	AutoQuality.switch(false)
	_expect(GameSettings.intSmooth == 0 and is_equal_approx(GameSettings.fltSharp, 0.9), "switched off, the web build's own settings are back, but for what was picked")
	_play(60.0, 2.0, 400.0)
	_expect(is_equal_approx(GameSettings.fltSharp, 0.9), "and stay")
	AutoQuality.switch(true)
	_expect(is_equal_approx(GameSettings.fltSharp, 0.8) and GameSettings.dicPicked.is_empty(), "switched on again, it has them all")
	_nodAuto.free()


# ---------------------------------------------------------------- the game with it

func _check_game() -> void:
	var bolHad: bool = FileAccess.file_exists(GameSettings.STR_WEB_PATH)
	var bytHad: PackedByteArray = FileAccess.get_file_as_bytes(GameSettings.STR_WEB_PATH)
	if bolHad:
		DirAccess.remove_absolute(GameSettings.STR_WEB_PATH)
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	_expect(nodMain.enmWebBuild == Main.WebBuild.AUTO and nodMain.web_start().is_empty(), "on a computer it is off by itself")
	nodMain.enmWebBuild = Main.WebBuild.ON
	root.add_child(nodMain)
	while nodMain.nodLoading.is_covering():
		root.disable_3d = true
		await process_frame
	_expect(is_equal_approx(root.scaling_3d_scale, 0.8) and root.msaa_3d == Viewport.MSAA_DISABLED and nodMain.nodClouds.cloud_steps == GameSettings.ARR_CLOUDS[0], "switched on, it starts with less sharpness, low clouds and no smooth edges")
	_expect(nodMain.nodTerrain.view_cells == GameSettings.ARR_DETAIL_CELLS[0] and not nodMain.nodSun.shadow_enabled, "low detail, and no shadows")
	_expect(GameSettings.path() == GameSettings.STR_WEB_PATH, "with a settings file of its own")
	var nodOptions: OptionsMenu = (nodMain._ctlMenu as TitleMenu)._nodOptions
	(nodMain._ctlMenu as TitleMenu)._show_options()
	await process_frame
	await process_frame
	_expect(Rect2(Vector2.ZERO, (nodMain._ctlMenu as TitleMenu).size).encloses(nodOptions.get_global_rect()), "the options still fit on the screen (%s)" % nodOptions.get_global_rect())
	nodOptions._optClouds.select(2)
	nodOptions._optClouds.item_selected.emit(2)
	var cfgSaved: ConfigFile = ConfigFile.new()
	cfgSaved.load(GameSettings.STR_WEB_PATH)
	_expect(int(cfgSaved.get_value("options", "clouds", -1)) == 2 and not cfgSaved.has_section_key("options", "render_scale") and not cfgSaved.has_section_key("options", "detail"), "of how much is drawn, only what was picked is saved")
	AutoQuality._go(0)
	nodOptions.open()
	_expect(is_equal_approx(nodOptions._sldSharp.value, 0.5) and nodOptions._optClouds.selected == 2 and not GameSettings.dicPicked.has("render_scale"), "the options show what it changed, and that is not a choice of the player's")
	AutoQuality.switch(true)
	nodMain.use_options()
	var nodAuto: AutoQuality = nodMain.get_node("AutoQuality") as AutoQuality
	_expect(not nodAuto.cbRiding.call(), "frames under a menu do not count")
	nodAuto._change(0, 30.0, "a test")
	_expect(is_equal_approx(root.scaling_3d_scale, 0.5), "what it changes is seen at once")
	nodMain.free()
	if FileAccess.file_exists(GameSettings.STR_WEB_PATH):
		DirAccess.remove_absolute(GameSettings.STR_WEB_PATH)
	if bolHad:
		FileAccess.open(GameSettings.STR_WEB_PATH, FileAccess.WRITE).store_buffer(bytHad)
