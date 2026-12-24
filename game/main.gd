class_name Main
extends Node3D
## The main scene: starts the camera at the first viewpoint once the island is known, before any
## ground is built, so the ground there is built first.
##
## Drop it in: the root of game/main.tscn. The sun, sky, camera and terrain are nodes of their own
## there, to adjust in the editor; this only connects them.

@export var nodTerrain: NoiseTerrain
@export var nodCamera: FlyCamera


func _ready() -> void:
	# The terrain may already have begun: its _ready() ran before this one.
	nodTerrain.stage_started.connect(_on_stage)


func _on_stage(intStep: int, _intTotal: int, _strTitle: String) -> void:
	if intStep == 3: # The island is prepared; the ground comes next.
		nodCamera.go_to_view(0)
