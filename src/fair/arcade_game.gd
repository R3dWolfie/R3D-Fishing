class_name ArcadeGame
extends RefCounted
## What the small games have in common. A game is a row of steps, thirty a second, made of whole
## numbers only: with the same seed and the same keys it goes the same way on every computer. So only
## keys are ever sent, and anybody can work out the picture and the score.

const W := 96
const H := 72
const RATE := 30
const INTRO := 90                   # three, two, one
const PLAY := 1800                  # a minute
const TOTAL := INTRO + PLAY
const BRAIN := -1                   # keys: whoever lives in the cabinet plays this one
enum {LEFT = 1, RIGHT = 2, UP = 4, DOWN = 8, BUTTON = 16}

var tick := 0
var score := [0, 0]
var skill := [1, 1]
var sounds: Array[String] = []      # of the last step
var thought := [0, 0]               # what each place pressed in the last step
var _dice := 1


func begin(seed_: int, skills: Array) -> void:
	_dice = maxi(1, seed_ & 0x7fffffff)
	skill = skills.duplicate()
	_set_up()


func _set_up() -> void:
	pass


## A number from 0 to n - 1. Part of the state, like everything else.
func roll(n: int) -> int:
	_dice = (_dice * 48271) % 2147483647
	return _dice % n


func step(keys: Array) -> void:
	sounds.clear()
	if tick < INTRO:
		if tick % RATE == 0:
			sounds.append("arcade_blip")
	elif tick < TOTAL:
		thought = [_think(0) if keys[0] == BRAIN else int(keys[0]), _think(1) if keys[1] == BRAIN else int(keys[1])]
		_play(thought)
	tick += 1
	if tick == TOTAL:
		sounds.append("arcade_over")


func _play(_keys: Array) -> void:
	pass


func _think(_i: int) -> int:
	return 0


func state() -> Array:
	return [tick, _dice, score.duplicate()]


func restore(s: Array) -> void:
	tick = s[0]
	_dice = s[1]
	score = s[2].duplicate()


func draw(img: Image) -> void:
	_draw(img)
	if tick < INTRO:
		var n := str(3 - tick / RATE)
		Pixels.write(img, n, W / 2 - 5, 26, Pixels.INK.k, 4)
		Pixels.write(img, n, W / 2 - 6, 25, Pixels.INK.y, 4)


func _draw(_img: Image) -> void:
	pass


func left() -> int:
	return clampi(ceili((TOTAL - maxi(tick, INTRO)) / float(RATE)), 0, 60)


static func of(kind: String) -> ArcadeGame:
	return CrabGame.new() if kind == FairData.CRABS else HookGame.new()
