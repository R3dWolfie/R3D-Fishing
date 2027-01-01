class_name HookGame
extends ArcadeGame
## Deep hook. Hold the button and the hook goes down, let go and it comes up. Everything that hangs on
## it at the top counts, and many at once count more. A jellyfish takes them all.

const NAME := "DEEP HOOK"
const SEA := 13                     # where the water begins
const BED := 65
const MOST := 5                     # fish on one hook
const WORTH := [1, 2, 3]
const LAYERS := [[20, 33], [34, 48], [50, 61]]
const WAVES := [0, 1, 2, 3, 3, 3, 2, 1, 0, -1, -2, -3, -3, -3, -2, -1]

const BOAT := ["......n.......", "......nww.....", "......nwww....", "......nwwww...", "......n.......", "nnnnnnnnnnnnnn", ".ossssssssss..", "..ossssssss..."]
const FISH := [
	["..bb..", ".bbbbb", "bwbbb.", ".bbbbb"],
	["..oo...", ".oooo.o", "owoyooo", ".oooo.o", "..oo..."],
	["...y....", "..y.....", ".vvvv..v", "vwvvvvvv", "vvvvvv.v", ".vvvv..."],
]
const JELLY := ["..ppp..", ".wwpppp", "pwppppp", "ppppppp", ".p.p.p.", "p.p.p..", ".p.p.p."]
const HOOK := ["..w", "..w", "w.w", ".w."]

var boat := 48 * 16                 # in sixteenths of a dot
var deep := 17 * 16
var zap := 0
var shown := 0                      # how long the last points stay on the screen
var gain := 0
var fish: Array = []                # [kind, x, y, pace]
var jelly: Array = []               # [x, y, pace, where in its wave]
var line: Array = []                # kinds that hang on the hook


func _set_up() -> void:
	for i in 6:
		fish.append(_new_fish(roll(W)))
	for i in 4:
		jelly.append(_new_jelly(8 + roll(W - 16)))


func _new_fish(x: int) -> Array:
	var kind: int = [0, 0, 0, 1, 1, 1, 2, 2][roll(8)]
	var way := 1 if roll(2) == 0 else -1
	var low: Array = LAYERS[kind]
	return [kind, (x if x >= 0 else (-8 if way > 0 else W + 8)) * 16, (low[0] + roll(low[1] - low[0])) * 16, way * (4 + roll(5) + kind * 2)]


func _new_jelly(x: int) -> Array:
	var way := 1 if roll(2) == 0 else -1
	return [(x if x >= 0 else (-8 if way > 0 else W + 8)) * 16, (24 + roll(32)) * 16, way * (3 + roll(4)), roll(64)]


func state() -> Array:
	return super() + [boat, deep, zap, shown, gain, fish.duplicate(true), jelly.duplicate(true), line.duplicate()]


func restore(s: Array) -> void:
	super(s)
	boat = s[3]
	deep = s[4]
	zap = s[5]
	shown = s[6]
	gain = s[7]
	fish = s[8].duplicate(true)
	jelly = s[9].duplicate(true)
	line = s[10].duplicate()


func _play(keys: Array) -> void:
	var k: int = keys[0]
	shown = maxi(0, shown - 1)
	var heavy := line.size()
	if k & LEFT:
		boat -= 20 - heavy
	if k & RIGHT:
		boat += 20 - heavy
	boat = clampi(boat, 7 * 16, (W - 7) * 16)
	if zap > 0:
		zap -= 1
		deep -= 30
	elif k & (BUTTON | DOWN):
		deep += 15
	else:
		deep -= 20 - heavy * 2
	deep = clampi(deep, 17 * 16, (BED - 3) * 16)
	var t := tick - INTRO
	if t % 450 == 449 and jelly.size() < 7:
		jelly.append(_new_jelly(-1))
	for f: Array in fish:
		f[1] += f[3]
	for j: Array in jelly:
		j[0] += j[2]
		j[3] = (j[3] + 1) % 64
	for i in fish.size():
		if fish[i][1] < -10 * 16 or fish[i][1] > (W + 10) * 16:
			fish[i] = _new_fish(-1)
	for i in jelly.size():
		if jelly[i][0] < -10 * 16 or jelly[i][0] > (W + 10) * 16:
			jelly[i] = _new_jelly(-1)
	if zap == 0:
		for i in fish.size():
			var f: Array = fish[i]
			if line.size() < MOST and absi(f[1] - boat) < 4 * 16 and absi(f[2] - deep) < 3 * 16:
				line.append(f[0])
				fish[i] = _new_fish(-1)
				sounds.append("arcade_catch")
				break
		for j: Array in jelly:
			if absi(j[0] - boat) < 5 * 16 and absi(_jelly_y(j) - deep) < 5 * 16:
				zap = 26
				line.clear()
				sounds.append("arcade_ouch")
				break
	if deep <= 17 * 16 and not line.is_empty():
		gain = line.size() - 1
		for kind: int in line:
			gain += WORTH[kind]
		score[0] += gain
		shown = 36
		line.clear()
		sounds.append("arcade_score")


static func _jelly_y(j: Array) -> int:
	return j[1] + WAVES[j[3] / 4] * 16


## Goes for the nearest fish it can reach, and looks out for jellyfish as well as it can.
func _think(_i: int) -> int:
	var care: int = [3, 6, 8, 9][clampi(skill[0], 0, 3)]
	var full: int = [1, 2, 3, 4][clampi(skill[0], 0, 3)]
	var keys := 0
	for j: Array in jelly:
		var dx: int = (j[0] + j[2] * 8 - boat) / 16
		var dy: int = (_jelly_y(j) - deep) / 16
		if absi(dx) < care and absi(dy) < care:
			if dy <= 0:
				keys |= BUTTON                # it is above: wait under it
			return keys | (LEFT if dx > 0 else RIGHT)
	if line.size() >= full:
		return 0
	var best := 9999
	var to: Array = []
	for f: Array in fish:
		var gap: int = absi(f[1] + f[3] * 20 - boat) / 16 + absi(f[2] - deep) / 24 - WORTH[f[0]] * 3 * clampi(skill[0], 0, 3)
		if f[1] > 0 and f[1] < W * 16 and gap < best:
			best = gap
			to = f
	if to.is_empty():
		return 0
	var off: int = (to[1] + to[3] * 10 - boat) / 16
	if absi(off) > 2:
		keys |= LEFT if off < 0 else RIGHT
	if deep < to[2] - 8 and absi(off) < 22:
		keys |= BUTTON
	elif absi(deep - to[2]) <= 16 and tick % 2 == 0:
		keys |= BUTTON
	return keys


func _draw(img: Image) -> void:
	img.fill(Color("f9c98a"))
	img.fill_rect(Rect2i(0, 7, W, 6), Color("fbdcae"))
	for i in 6:
		img.fill_rect(Rect2i(0, SEA + i * 9, W, 9), [Color("4fa9b4"), Color("3f95a8"), Color("35809a"), Color("2c6b8a"), Color("265878"), Color("204866")][i])
	for x in range(0, W, 4):
		img.fill_rect(Rect2i(x, SEA - 1 + (x / 4 + tick / 12) % 2, 2, 1), Pixels.INK.c)
	img.fill_rect(Rect2i(0, BED, W, H - BED), Color("d9ab6c"))
	for x in range(3, W, 11):
		img.fill_rect(Rect2i(x, BED + 2 + x % 3, 2, 1), Color("b98a55"))
		var weed := 3 + x % 4
		for y in weed:
			img.set_pixel(clampi(x + 5 + ((y + tick / 14 + x) / 2) % 2, 0, W - 1), BED - 1 - y, Pixels.INK.g)
	for f: Array in fish:
		var pic := Pixels.figure(FISH[f[0]], f[3] > 0)
		Pixels.put(img, pic, f[1] / 16 - pic.get_width() / 2, f[2] / 16 - pic.get_height() / 2)
	for j: Array in jelly:
		var pic := Pixels.figure(JELLY, (tick / 10) % 2 == 0)
		Pixels.put(img, pic, j[0] / 16 - 3, _jelly_y(j) / 16 - 3)
	var x := boat / 16
	var y := deep / 16
	img.fill_rect(Rect2i(x, 11, 1, maxi(1, y - 12)), Pixels.INK.w)
	Pixels.put(img, Pixels.figure(HOOK), x - 2, y - 2)
	for i in line.size():
		var pic := Pixels.figure(FISH[line[i]], i % 2 == 0)
		Pixels.put(img, pic, x - pic.get_width() / 2 + (i % 2 * 2 - 1) * 2, y + 1 + i * 3)
	if zap > 0 and (not Settings.now.flashes or tick % 14 < 9):
		img.fill_rect(Rect2i(x - 4, y - 1, 9, 1), Pixels.INK.y)
		img.fill_rect(Rect2i(x, y - 5, 1, 9), Pixels.INK.y)
	Pixels.put(img, Pixels.figure(BOAT), x - 7, 5 + (tick / 20) % 2)
	if shown > 0:
		Pixels.write(img, "+%d" % gain, clampi(x + 8, 1, W - 16), 15 - (36 - shown) / 9, Pixels.INK.y)
	Pixels.write(img, str(score[0]), 2, 1, Pixels.INK.k)
	var t := str(left())
	Pixels.write(img, t, W - 1 - Pixels.wide(t), 1, Pixels.INK.k if left() > 10 else Pixels.INK.d)
