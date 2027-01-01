class_name ArcadeRun
extends RefCounted
## One game as it goes on, on this computer. Keys may come late from somebody far away: then it goes
## back to just before them and plays the rest again, in no time.

const KEEP := 30                    # steps between two that are remembered
const AT_ONCE := 240                # steps in one frame, when somebody comes late

var game: ArcadeGame
var keys: Array = [[], []]          # for each place: [[from this step on, what's down], ...]
var heard := 0                      # up to here the sounds have been played
var _kept: Array = []


func _init(kind: String, seed_: int, skills: Array) -> void:
	game = ArcadeGame.of(kind)
	game.begin(seed_, skills)


func known(slot: int, i: int, tick: int, what: int) -> void:
	var list: Array = keys[slot]
	var from := tick
	if i < list.size():
		if list[i][0] == tick and list[i][1] == what:
			return
		from = mini(tick, list[i][0])
		list[i] = [tick, what]
	elif i == list.size():
		list.append([tick, what])
	else:
		return
	if from < game.tick:
		_back_to(from)


func _back_to(tick: int) -> void:
	var now := game.tick
	while not _kept.is_empty() and _kept[-1][0] > tick:
		_kept.pop_back()
	if _kept.is_empty():
		return
	game.restore(_kept[-1])
	run_to(now, 99999)


func down(slot: int, tick: int) -> int:
	var out := 0
	for row: Array in keys[slot]:
		if row[0] > tick:
			break
		out = row[1]
	return out


## Plays on until this step. What could be heard on the way, for whoever is near.
func run_to(tick: int, most := AT_ONCE) -> Array[String]:
	var out: Array[String] = []
	tick = mini(tick, ArcadeGame.TOTAL)
	while game.tick < tick and most > 0:
		most -= 1
		if game.tick % KEEP == 0 and (_kept.is_empty() or _kept[-1][0] < game.tick):
			_kept.append(game.state())
		game.step([down(0, game.tick), down(1, game.tick)])
		if game.tick > heard:
			heard = game.tick
			if tick - game.tick < 12:
				for s: String in game.sounds:
					if not out.has(s):
						out.append(s)
	return out
