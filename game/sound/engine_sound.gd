class_name EngineSound
extends Resource
## What one engine sounds like: a folder of short loops, each recorded at steady revs, and how to play them. EngineVoice
## bends the pitch of the nearest two to the revs in between.
##
## Drop it in: put sound files in the folder and nothing else is needed. A file's name says what it is: on_09500.ogg is the
## engine pulling at 9,500 revs a minute, off_06000.wav is it at 6,000 with the throttle shut. Any number of them, .ogg, .wav or
## .mp3; more make for less bending. Without any "off" the "on" ones are played softer and duller instead. They should all be about
## as loud, and loop without a click: tools/sounds/cut_loop.py cuts such loops out of a recording.
##
## Which bike has which is the list on the Sounds node in main.tscn. A car's engine can do for a bike: raise fltPitch until
## it is high enough, then fltGrunt and fltBass to make it rougher and deeper.

@export_dir var strFolder: String = ""
## Revs a minute at full revs (the end of the last gear).
@export_range(4000.0, 20000.0, 100.0) var fltTopRpm: float = 14000.0
@export_range(-24.0, 12.0, 0.5, "suffix:dB") var fltLoud: float = 0.0
@export_group("Reshape it")
## Everything this many times higher than the names of the files say.
@export_range(0.25, 4.0, 0.01) var fltPitch: float = 1.0
## Roughness: overdrives it, 0 (as recorded) to 1. Only the player's own bike has this and the bass, not the rivals'.
@export_range(0.0, 1.0, 0.01) var fltGrunt: float = 0.0
@export_range(-12.0, 12.0, 0.5, "suffix:dB") var fltBass: float = 0.0
@export_group("")
## How likely the exhaust is to pop when the throttle shuts at high revs.
@export_range(0.0, 1.0, 0.05) var fltPops: float = 0.6

## One of the loops.
class Loop:
	var sndLoop: AudioStream
	var fltRpm: float


## The loops for the throttle open or shut, slowest first.
func loops(bolPulling: bool) -> Array[Loop]:
	var arrOut: Array[Loop] = []
	var strStart: String = "on_" if bolPulling else "off_"
	for strFile: String in ResourceLoader.list_directory(strFolder):
		var fltNamed: float = rpm_of(strFile, strStart)
		if fltNamed <= 0.0:
			continue
		var sndFile: AudioStream = load(strFolder.path_join(strFile)) as AudioStream
		if sndFile == null:
			push_warning("EngineSound: %s is no sound" % strFile)
			continue
		var objLoop: Loop = Loop.new()
		objLoop.sndLoop = endless(sndFile)
		objLoop.fltRpm = fltNamed / maxf(fltPitch, 0.01)
		arrOut.append(objLoop)
	arrOut.sort_custom(func(objOne: Loop, objTwo: Loop) -> bool: return objOne.fltRpm < objTwo.fltRpm)
	return arrOut


## The revs in a file's name, or 0 if it is not one of these.
static func rpm_of(strFile: String, strStart: String) -> float:
	if not strFile.begins_with(strStart) or not strFile.get_extension().to_lower() in ["ogg", "wav", "mp3"]:
		return 0.0
	var strNumber: String = strFile.get_basename().trim_prefix(strStart)
	return float(strNumber) if strNumber.is_valid_int() else 0.0


## The same sound, going round without end, whatever its import settings say.
static func endless(sndAny: AudioStream) -> AudioStream:
	if sndAny is AudioStreamOggVorbis:
		(sndAny as AudioStreamOggVorbis).loop = true
	elif sndAny is AudioStreamMP3:
		(sndAny as AudioStreamMP3).loop = true
	elif sndAny is AudioStreamWAV and (sndAny as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED:
		var sndWav: AudioStreamWAV = sndAny as AudioStreamWAV
		sndWav.loop_begin = 0
		sndWav.loop_end = roundi(sndWav.get_length() * float(sndWav.mix_rate))
		sndWav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return sndAny
