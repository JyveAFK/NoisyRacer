class_name ServerSettings
extends Resource
## The NoisyServer the game is exported with. Fill it in in res://server_settings.tres: click that file in the editor and
## type the address in the Inspector.

## The server for maps, friends' laps and riding live, such as https://games.example.com, for every player who has not typed
## another one under Friends. Empty: none. A game in a browser needs one that begins with https.
@export var strAddress: String = ""
