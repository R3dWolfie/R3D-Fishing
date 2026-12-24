extends "res://tests/simple_stage.gd"
## Only the clock: how long a drawing takes on this computer's own graphics card, on Light and on
## Normal, and how much of it is felt. export XDG_DATA_HOME first, then tools/gpu.sh /folder book_time


func _enter_tree() -> void:
	only = "timing"
