class_name CrabGame
extends ArcadeGame
## Crab castle. Two crabs on a sand castle, and the button is a shove. Whoever falls in the sea gives
## the other one a point. The tide takes a bit of the castle every now and then.

const NAME := "CRAB CASTLE"
const TOP := 45
const WIDE := [31, 27, 23, 18]      # half of the castle, smaller every fifteen seconds
const HALF := 5                     # of a crab
const SHOVE := 7                    # ticks it lasts
const REST := 20                    # and until the next one

const CRAB := ["r..r...r..r", "rr.w...w.rr", ".r.kr.rk.r.", "..rrrrrrr..", ".rrrrrrrrr.", "..rrwwwrr..", ".r.r...r.r."]
const CRAB_TWO := ["r..r...r..r", "rr.w...w.rr", ".r.kr.rk.r.", "..rrrrrrr..", ".rrrrrrrrr.", "..rrwwwrr..", "r.r.....r.r"]
const FLAG := ["nyy.", "nyyy", "nyy.", "n...", "n..."]
const SWAP := [{}, {"r": "t"}]

# Each crab: [x, y, pace, up and down, which way, shove left, rest left, out for, last touched]
var crabs: Array = []


func _set_up() -> void:
	crabs = [_fresh(34, 1), _fresh(62, -1)]


func _fresh(x: int, way: int) -> Array:
	return [x * 16, (TOP - HALF) * 16, 0, 0, way, 0, 0, 0, 0]


func state() -> Array:
	return super() + [crabs.duplicate(true)]


func restore(s: Array) -> void:
	super(s)
	crabs = s[3].duplicate(true)


func half() -> int:
	return WIDE[clampi((tick - INTRO) / 450, 0, 3)]


func _play(keys: Array) -> void:
	var wide := half()
	if (tick - INTRO) % 450 == 0 and tick > INTRO:
		sounds.append("arcade_wave")
	for i in 2:
		var c: Array = crabs[i]
		if c[7] > 0:                         # a gull brings them back
			c[7] -= 1
			c[0] = (48 + (i * 2 - 1) * 6) * 16
			c[1] = 8 * 16
			c[2] = 0
			c[3] = 0
			continue
		var k: int = keys[i]
		var ground: bool = c[1] >= (TOP - HALF) * 16 and absi(c[0] - 48 * 16) < (wide + 3) * 16 and c[1] < (TOP + 2) * 16
		c[8] = maxi(0, c[8] - 1)
		c[6] = maxi(0, c[6] - 1)
		if c[5] > 0:
			c[5] -= 1
			c[2] = c[4] * 28
		elif c[8] < 40:                     # still tumbling after a shove before that
			var want := (int(k & RIGHT != 0) - int(k & LEFT != 0)) * 15
			c[2] += clampi(want - c[2], -3, 3) if ground else clampi(want - c[2], -1, 1)
			if want != 0:
				c[4] = signi(want)
			if k & BUTTON and c[6] == 0:
				c[5] = SHOVE
				c[6] = REST + SHOVE
				sounds.append("arcade_shove")
		if k & UP and ground and c[3] >= 0 and c[8] < 44:
			c[3] = -40
			sounds.append("arcade_hop")
		c[3] += 3
		c[0] = clampi(c[0] + c[2], 4 * 16, (W - 4) * 16)
		c[1] += c[3]
		if absi(c[0] - 48 * 16) < (wide + 3) * 16 and c[1] >= (TOP - HALF) * 16 and c[1] - c[3] <= (TOP - HALF + 3) * 16:
			c[1] = (TOP - HALF) * 16
			c[3] = 0
		if c[1] > (H + 2) * 16:
			c[7] = 34
			c[8] = 0
			c[5] = 0
			score[1 - i] += 1
			sounds.append("arcade_splash")
	var a: Array = crabs[0]
	var b: Array = crabs[1]
	if a[7] > 0 or b[7] > 0 or absi(a[0] - b[0]) >= HALF * 2 * 16 or absi(a[1] - b[1]) >= 7 * 16:
		return
	var side := signi(b[0] - a[0]) if b[0] != a[0] else 1
	var hit := [b[5] > 0 and b[4] == -side, a[5] > 0 and a[4] == side]
	for i in 2:
		if hit[i]:
			var c: Array = crabs[i]
			c[2] = (side if i == 1 else -side) * (22 if hit[1 - i] else 31)
			c[3] = -18
			c[8] = 54
			c[5] = 0
			if not hit[1 - i]:
				crabs[1 - i][5] = 0
				crabs[1 - i][2] = 0
	if hit[0] or hit[1]:
		sounds.append("arcade_bump")
	# They never stand in each other.
	var deep := HALF * 2 * 16 - absi(a[0] - b[0])
	a[0] -= side * (deep / 2)
	b[0] += side * (deep / 2)


## It keeps to the middle and shoves when you're in reach. The better it is, the less it waits.
func _think(i: int) -> int:
	var me: Array = crabs[i]
	var you: Array = crabs[1 - i]
	var good := clampi(skill[i], 0, 3)
	var x: int = me[0] / 16 - 48
	var gap: int = (you[0] - me[0]) / 16
	var keys := 0
	if you[7] > 0 or me[7] > 0:
		return LEFT if x > 3 else (RIGHT if x < -3 else 0)
	if roll(10) < [6, 4, 2, 0][good]:                # somebody new looks where the button is
		return 0
	if absi(x) > half() - 6 - good:                 # mind the edge
		keys = LEFT if x > 0 else RIGHT
		if me[1] > (TOP - HALF) * 16 + 8:
			keys |= UP
		if signi(gap) == (-1 if x > 0 else 1) and absi(gap) < 15 and roll(5 - good) == 0:
			keys |= BUTTON
		return keys
	if you[5] > 0 and absi(gap) < 20 and roll(6 - good) == 0:
		return UP
	if absi(gap) < 14 + good * 2:
		if signi(gap) != me[4]:
			return RIGHT if gap > 0 else LEFT
		var over: int = x + me[4] * 13
		return BUTTON if roll(14 - good * 4) == 0 and absi(over) < half() - 1 else 0
	if roll(3 + good) > 0:
		keys = RIGHT if gap > 0 else LEFT
	return keys


func _draw(img: Image) -> void:
	img.fill(Color("8fd0dc"))
	img.fill_rect(Rect2i(0, 24, W, 20), Color("b9e4e2"))
	img.fill_rect(Rect2i(0, 40, W, 6), Color("f6e3b6"))
	img.fill_rect(Rect2i(74, 8, 9, 9), Color("fff0b8"))
	img.fill_rect(Rect2i(73, 10, 11, 5), Color("fff0b8"))
	for x in [10, 52]:
		var at := posmod(x + tick / 8, W + 20) - 10
		img.fill_rect(Rect2i(at, 9 + x / 8, 12, 2), Color.WHITE)
		img.fill_rect(Rect2i(at + 2, 7 + x / 8, 7, 2), Color.WHITE)
	# The castle: a top with teeth, and two towers below it that the sea eats at.
	var wide := half()
	var sand := Color("e9c27c")
	var dark := Color("c99a5c")
	img.fill_rect(Rect2i(48 - wide, TOP, wide * 2, 5), sand)
	for x in range(-wide, wide - 2, 6):
		img.fill_rect(Rect2i(48 + x, TOP + 5, 4, 2), sand)
	img.fill_rect(Rect2i(48 - wide + 5, TOP + 7, wide * 2 - 10, H - TOP), dark)
	for x in range(-wide + 9, wide - 10, 9):
		img.fill_rect(Rect2i(48 + x, TOP + 11, 3, 5), Color("8d6440"))
	Pixels.put(img, Pixels.figure(FLAG, (tick / 15) % 2 == 0 and false), 47, TOP - 5)
	for i in 2:
		var c: Array = crabs[i]
		if c[7] > 0:
			continue
		var walks: bool = c[2] != 0 and (tick / 4) % 2 == 0
		var pic := Pixels.figure(CRAB_TWO if walks else CRAB, false, SWAP[i])
		Pixels.put(img, pic, c[0] / 16 - 5 + (c[4] * 2 if c[5] > 0 else 0), c[1] / 16 - 2)
		if c[8] > 40:
			Pixels.write(img, "'", c[0] / 16 - 4, c[1] / 16 - 8, Pixels.INK.y)
			Pixels.write(img, "'", c[0] / 16 + 3, c[1] / 16 - 8, Pixels.INK.y)
	img.fill_rect(Rect2i(0, H - 8, W, 8), Color("3f95a8"))
	for x in range(0, W, 6):
		img.fill_rect(Rect2i(x + (tick / 10) % 6, H - 9 + (x / 6 + tick / 14) % 2, 3, 1), Pixels.INK.c)
	Pixels.write(img, str(score[0]), 3, 2, Pixels.INK.d, 2)
	var two := str(score[1])
	Pixels.write(img, two, W - 2 - Pixels.wide(two) * 2, 2, Color("2f7f78"), 2)
	Pixels.middle(img, str(left()), 2, Pixels.INK.k)
