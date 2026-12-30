class_name CampaignRules
extends Resource
## The numbers of the campaign, all in one place to change: what a medal takes, what opens what, how much riding help there may
## be, and what the events are. Those with several values have one for each season: spring, summer, autumn, winter.
##
## Drop it in: open game/campaign/campaign_rules.tres in the inspector and change it there. Campaign reads it at every start;
## what a player has earned already stays theirs.

@export_group("Medals")
## The least an event needs to count.
@export_enum("Bronze:1", "Silver:2", "Gold:3") var intMedalNeeded: int = 1
## Gold in a time trial: times the lap that RoadRoute works out for the bike, which nobody quite reaches from a standing start. Auto
## takes about 1.10 of it, rivals of 0.2 between 1.16 and 1.20.
@export var arrGoldTimes: Array[float] = [1.1, 1.06, 1.03, 1.0]
## Silver and bronze: times the time for gold.
@export_range(1.0, 2.0, 0.01) var fltSilverTime: float = 1.06
@export_range(1.0, 2.0, 0.01) var fltBronzeTime: float = 1.15
## On a wet road every one of them is this many times as long.
@export_range(1.0, 2.0, 0.01) var fltWetTime: float = 1.1

@export_group("What opens what")
## Events that have to count on a bike before the next one opens.
@export_range(0, 4) var intEventsToOpen: int = 1
## The average that opens the final: gold is 3, silver 2, bronze 1.
@export_range(0.0, 3.0, 0.1) var fltAverage: float = 1.5
## With every event counting, but not that average: after so many more rides, each further one takes this much off it.
@export_range(0, 20) var intRidesBeforeDrop: int = 3
@export_range(0.0, 1.0, 0.05) var fltDrop: float = 0.1

@export_group("Riding help")
## The most there is on each bike in spring, in the order of Campaign.ARR_BIKES, and how much less each season after that.
@export var arrMostHelp: Array[float] = [0.5, 0.4, 0.3, 0.2]
@export_range(0.0, 0.2, 0.01) var fltLessEachSeason: float = 0.05
## An event that does not count after so many tries allows more help: this much more each further try, up to so much. With that
## it is a bronze at best, and with the most of it a finished ride counts as one.
@export_range(1, 20) var intTriesBeforeExtra: int = 3
@export_range(0.0, 0.5, 0.01) var fltExtraStep: float = 0.05
@export_range(0.0, 0.5, 0.01) var fltExtraMost: float = 0.3

@export_group("Events")
## On each bike. The first is a time trial, the next a race, and so on.
@export var arrEventsPerBike: Array[int] = [2, 1, 1, 1]
## How good the rivals are, 0 to 1 (RaceEvent.fltSkill).
@export var arrRivals: Array[float] = [0.2, 0.35, 0.5, 0.65]
@export_range(1, 6) var intLaps: int = 1
## The routes to choose from in spring: numbers in RoadNet.ARR_ROUTES.
@export var arrSpringRoutes: Array[int] = [4, 7, 0, 6]
@export var intFinalRoute: int = 0
## The years that are ridden round a lake instead of on an island, and the style of it (LandStyle.Style: 1 round, 2 long). The number
## of the seed is that of the year in any case. (The islands with seeds 7 and 8 have some faults.)
@export var dicLakeYears: Dictionary[int, int] = {7: LandStyle.Style.ROUND_LAKE, 8: LandStyle.Style.LONG_LAKE}
## The same as arrSpringRoutes and intFinalRoute, for a year round a lake: numbers in LakePlanner.lap_names().
@export var arrLakeSpringRoutes: Array[int] = [1, 0, 4, 5]
@export var intLakeFinalRoute: int = 0
@export_range(1, 6) var intFinalLaps: int = 2
@export_enum("Morning", "Midday", "Afternoon", "Evening", "Night") var intTrialTime: int = 1
@export_enum("Morning", "Midday", "Afternoon", "Evening", "Night") var intRaceTime: int = 2
@export_enum("Morning", "Midday", "Afternoon", "Evening", "Night") var intFinalTime: int = 3
