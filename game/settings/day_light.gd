class_name DayLight
extends RefCounted
## How the island is lit at any hour: the sun by day and the moon by night (one light plays both),
## the haze and the sky. A few hours are described in ARR_LOOKS and every other hour is a blend of
## the two around it, so the title screen's choices and the computer's clock share one table.
##
## Drop it in: nothing to add. GameSettings.apply_time() asks at() for an hour and uses the answer.
## The table is a summer's day: the sun rises at about 5:15 and sets at about 20:40. Other seasons keep what the
## named times look like, but by the computer's clock their days are shorter (table_hour()), and the sun stays lower.

const FLT_DAY: float = 24.0
## Sunrise and sunset in the table.
const FLT_SUNRISE: float = 5.25
const FLT_SUNSET: float = 20.67

## For each hour: the light's angle (degrees), colour and strength; the haze; the light from the sky;
## the sky and clouds; and whether a bike needs its headlight (1) or not (0). In order. Where the sun
## and the moon change places the light is as good as out, so the jump is not seen. (It is never quite
## 0: the sky would think there is no light at all, and draw a sun of its own.)
const ARR_LOOKS: Array[Dictionary] = [
	{"hour": 0.0, "sun": Vector3(-42.0, 0.0, 0.0), "colour": Color(0.62, 0.74, 1.0), "energy": 0.7,
		"fog": Color(0.075, 0.1, 0.16), "ambient": 2.2, "lamp": 1.0,
		"zenith": Color(0.03, 0.05, 0.12), "horizon": Color(0.11, 0.15, 0.24), "ground": Color(0.05, 0.06, 0.09),
		"cloud_lit": Color(0.3, 0.35, 0.46), "cloud_shade": Color(0.08, 0.1, 0.16)},
	{"hour": 3.75, "sun": Vector3(-28.0, -50.0, 0.0), "colour": Color(0.62, 0.74, 1.0), "energy": 0.65,
		"fog": Color(0.08, 0.11, 0.17), "ambient": 2.2, "lamp": 1.0,
		"zenith": Color(0.03, 0.055, 0.13), "horizon": Color(0.13, 0.17, 0.26), "ground": Color(0.05, 0.06, 0.09),
		"cloud_lit": Color(0.3, 0.35, 0.46), "cloud_shade": Color(0.08, 0.1, 0.16)},
	{"hour": 4.75, "sun": Vector3(-18.0, -72.0, 0.0), "colour": Color(0.62, 0.74, 1.0), "energy": 0.01,
		"fog": Color(0.3, 0.32, 0.42), "ambient": 1.9, "lamp": 1.0,
		"zenith": Color(0.08, 0.13, 0.3), "horizon": Color(0.5, 0.42, 0.45), "ground": Color(0.15, 0.16, 0.2),
		"cloud_lit": Color(0.55, 0.45, 0.5), "cloud_shade": Color(0.18, 0.19, 0.28)},
	{"hour": 4.76, "sun": Vector3(-0.5, 128.0, 0.0), "colour": Color(1.0, 0.6, 0.38), "energy": 0.01,
		"fog": Color(0.3, 0.32, 0.42), "ambient": 1.9, "lamp": 1.0,
		"zenith": Color(0.08, 0.13, 0.3), "horizon": Color(0.5, 0.42, 0.45), "ground": Color(0.15, 0.16, 0.2),
		"cloud_lit": Color(0.55, 0.45, 0.5), "cloud_shade": Color(0.18, 0.19, 0.28)},
	{"hour": 5.75, "sun": Vector3(-5.0, 122.0, 0.0), "colour": Color(1.0, 0.68, 0.46), "energy": 0.8,
		"fog": Color(0.78, 0.68, 0.66), "ambient": 0.95, "lamp": 0.0,
		"zenith": Color(0.17, 0.28, 0.56), "horizon": Color(0.95, 0.74, 0.6), "ground": Color(0.4, 0.4, 0.43),
		"cloud_lit": Color(1.0, 0.78, 0.62), "cloud_shade": Color(0.42, 0.41, 0.53)},
	# Morning
	{"hour": 8.0, "sun": Vector3(-24.0, 105.0, 0.0), "colour": Color(1.0, 0.88, 0.72), "energy": 1.25,
		"fog": Color(0.86, 0.86, 0.88), "ambient": 1.0, "lamp": 0.0,
		"zenith": Color(0.2, 0.38, 0.7), "horizon": Color(0.92, 0.87, 0.82), "ground": Color(0.5, 0.52, 0.55),
		"cloud_lit": Color(1.0, 0.92, 0.85), "cloud_shade": Color(0.54, 0.55, 0.66)},
	# Midday
	{"hour": 12.5, "sun": Vector3(-60.0, 25.0, 0.0), "colour": Color(1.0, 0.98, 0.94), "energy": 1.4,
		"fog": Color(0.7, 0.8, 0.91), "ambient": 1.0, "lamp": 0.0,
		"zenith": Color(0.12, 0.32, 0.74), "horizon": Color(0.72, 0.83, 0.94), "ground": Color(0.45, 0.5, 0.55),
		"cloud_lit": Color(1.0, 1.0, 0.98), "cloud_shade": Color(0.52, 0.58, 0.7)},
	# Afternoon: how game/main.tscn is lit.
	{"hour": 16.0, "sun": Vector3(-36.0, -40.0, 0.0), "colour": Color(1.0, 0.95, 0.86), "energy": 1.35,
		"fog": Color(0.72, 0.81, 0.9), "ambient": 1.0, "lamp": 0.0,
		"zenith": Color(0.13, 0.33, 0.72), "horizon": Color(0.74, 0.83, 0.92), "ground": Color(0.45, 0.5, 0.55),
		"cloud_lit": Color(1.0, 0.98, 0.95), "cloud_shade": Color(0.5, 0.56, 0.68)},
	# Evening
	{"hour": 19.5, "sun": Vector3(-10.0, -105.0, 0.0), "colour": Color(1.0, 0.68, 0.42), "energy": 1.2,
		"fog": Color(0.93, 0.78, 0.66), "ambient": 0.9, "lamp": 0.0,
		"zenith": Color(0.2, 0.3, 0.6), "horizon": Color(1.0, 0.77, 0.57), "ground": Color(0.48, 0.45, 0.45),
		"cloud_lit": Color(1.0, 0.8, 0.6), "cloud_shade": Color(0.48, 0.44, 0.55)},
	{"hour": 20.75, "sun": Vector3(-0.5, -122.0, 0.0), "colour": Color(1.0, 0.45, 0.25), "energy": 0.01,
		"fog": Color(0.38, 0.34, 0.42), "ambient": 1.9, "lamp": 1.0,
		"zenith": Color(0.09, 0.13, 0.32), "horizon": Color(0.62, 0.42, 0.42), "ground": Color(0.17, 0.17, 0.21),
		"cloud_lit": Color(0.62, 0.44, 0.46), "cloud_shade": Color(0.2, 0.19, 0.29)},
	{"hour": 20.76, "sun": Vector3(-14.0, 68.0, 0.0), "colour": Color(0.62, 0.74, 1.0), "energy": 0.01,
		"fog": Color(0.38, 0.34, 0.42), "ambient": 1.9, "lamp": 1.0,
		"zenith": Color(0.09, 0.13, 0.32), "horizon": Color(0.62, 0.42, 0.42), "ground": Color(0.17, 0.17, 0.21),
		"cloud_lit": Color(0.62, 0.44, 0.46), "cloud_shade": Color(0.2, 0.19, 0.29)},
	{"hour": 21.75, "sun": Vector3(-26.0, 45.0, 0.0), "colour": Color(0.62, 0.74, 1.0), "energy": 0.65,
		"fog": Color(0.08, 0.11, 0.17), "ambient": 2.2, "lamp": 1.0,
		"zenith": Color(0.03, 0.055, 0.13), "horizon": Color(0.13, 0.17, 0.26), "ground": Color(0.05, 0.06, 0.09),
		"cloud_lit": Color(0.3, 0.35, 0.46), "cloud_shade": Color(0.08, 0.1, 0.16)},
]


## The look at any hour (0 to 24, minutes as a fraction), with the same names as in ARR_LOOKS.
static func at(fltHour: float) -> Dictionary:
	var fltNow: float = fposmod(fltHour, FLT_DAY)
	var intNext: int = 0
	while intNext < ARR_LOOKS.size() and float(ARR_LOOKS[intNext].hour) <= fltNow:
		intNext += 1
	var dicFrom: Dictionary = ARR_LOOKS[intNext - 1]
	var dicTo: Dictionary = ARR_LOOKS[intNext % ARR_LOOKS.size()]
	var fltTo: float = float(dicTo.hour) if intNext < ARR_LOOKS.size() else FLT_DAY
	var fltShare: float = (fltNow - float(dicFrom.hour)) / (fltTo - float(dicFrom.hour))
	var dicLook: Dictionary = {}
	for strPart: String in dicFrom:
		dicLook[strPart] = lerp(dicFrom[strPart], dicTo[strPart], fltShare)
	dicLook.hour = fltNow
	return dicLook



## The hour in the table that looks like this one on the clock, when the sun rises and sets at other times.
static func table_hour(fltClock: float, fltRise: float, fltSet: float) -> float:
	var fltNow: float = fposmod(fltClock, FLT_DAY)
	if fltNow >= fltRise and fltNow <= fltSet:
		return remap(fltNow, fltRise, fltSet, FLT_SUNRISE, FLT_SUNSET)
	if fltNow < fltRise:
		fltNow += FLT_DAY
	return fposmod(remap(fltNow, fltSet, fltRise + FLT_DAY, FLT_SUNSET, FLT_SUNRISE + FLT_DAY), FLT_DAY)


## at() with the sun climbing only this share as high, and the sky greyed over by fltGrey, 0 to 1.
static func outside(fltHour: float, fltHigh: float, fltGrey: float) -> Dictionary:
	var dicLook: Dictionary = at(fltHour)
	var fltNow: float = float(dicLook.hour)
	if fltNow >= FLT_SUNRISE - 0.49 and fltNow <= FLT_SUNSET + 0.08: # (Not the moon.)
		dicLook.sun = (dicLook.sun as Vector3) * Vector3(fltHigh, 1.0, 1.0)
	dicLook.energy = float(dicLook.energy) * (1.0 - 0.72 * fltGrey)
	for strPart: String in ["zenith", "horizon", "fog", "cloud_lit", "cloud_shade"]:
		var colWas: Color = dicLook[strPart]
		var fltLight: float = colWas.get_luminance() * 0.8
		dicLook[strPart] = colWas.lerp(Color(fltLight * 0.96, fltLight, fltLight * 1.06), fltGrey * 0.85)
	return dicLook


## The hour on this computer's clock.
static func clock_hour() -> float:
	var dicNow: Dictionary = Time.get_time_dict_from_system()
	return float(dicNow.hour) + float(dicNow.minute) / 60.0
