extends "res://tests/trailer/shot.gd"
## A fish flies out of the net into the fox's paws, seen by the friends beside it.

const KIND := "butterbelly"
const OUT := Vector3(-1.5, 0.25, -64.2)
const SCOOP := 0.8


func _init() -> void:
	seconds = 4.0
	still = 1.05
	part = 0.545
	warm = 30
	path = [[0.0, Vector3(-6.2, 2.3, -66.4), Vector3(-0.9, 1.75, -61.9), 46.0], [4.0, Vector3(-5.7, 2.2, -65.8), Vector3(-0.7, 1.95, -61.4), 44.0]]


func build() -> void:
	s.bay(1)
	var fox: Player = s.friend("fox", Vector3(-0.2, 1.31, -61.0), 0.35, "rod")
	s.friend("sheep", Vector3(-1.05, 1.31, -59.7), 0.45)
	fox.line = Player.Line.FIGHT
	fox.bobber = OUT
	fox.hook = OUT
	fox.tension = 0.4


func play(t: float, _delta: float) -> void:
	var fox: Player = world.players[3]
	fox.pitch = -0.25
	if t < SCOOP:
		fox.hook = OUT + Vector3(sin(t * 5.0) * 0.4, -0.2 + 0.1 * sin(t * 9.0), 0)
	if is_equal_approx(t, SCOOP):
		var kind := FishDB.ids().find(KIND)
		world.shoal._scooped(3, 1, fox.hook, 3)
		fox.line = Player.Line.NONE
		world.shoal._tell_catch(3, kind, 2.1)
		s.gesture(world.players[5], Gestures.WAVE)
