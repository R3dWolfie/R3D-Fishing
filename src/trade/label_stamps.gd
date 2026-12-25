class_name LabelStamps
extends RefCounted
## Three stamps to begin with: a fish, a heart and your own animal's face. Each is a little grid of paints:
## '#' is the paint on the brush, a digit is that paint, '-' is paper, and a space leaves what's there.

const FISH := [
	"      ###      ",
	"    ######   ##",
	"  ########## ##",
	" ##--##########",
	" ##1-######### ",
	"###############",
	" #############  ",
	"  ########## ##",
	"    ######   ##",
	"      ##       "]
const HEART := [
	"  ###   ###  ",
	" ##### ##### ",
	"##--#########",
	"#--##########",
	"#-###########",
	"#############",
	" ########### ",
	"  #########  ",
	"   #######   ",
	"    #####    ",
	"     ###     ",
	"      #      "]
const NAMES := ["Fish", "Heart", "You"]


## [[x, y, paint], ...] round the middle, for this stamp.
static func dots(which: int, paint: int, look := {}) -> Array:
	return face(look) if which == 2 else _read(FISH if which == 0 else HEART, maxi(1, paint))


static func _read(rows: Array, paint: int) -> Array:
	var out: Array = []
	var wide := 0
	for line: String in rows:
		wide = maxi(wide, line.length())
	for y in rows.size():
		for x in String(rows[y]).length():
			var c: String = rows[y][x]
			if c != " ":
				out.append([x - wide / 2, y - rows.size() / 2, paint if c == "#" else (0 if c == "-" else c.to_int())])
	return out


## The paint nearest to a colour. Greys and creams stay bare paper, dark ones are brown: nobody is black all
## over, or the eyes are gone.
static func paint_for(c: Color) -> int:
	if c.s < 0.30 and c.v > 0.5 or c.v > 0.92 and c.s < 0.36 and c.h > 0.03 and c.h < 0.2:
		return 0
	if c.v < 0.55 and (c.h < 0.12 or c.h > 0.9 or c.s < 0.3):
		return 2
	var best := 2
	var gap := INF
	for i in range(1, GoodsLabel.PAINTS.size()):
		var p: Color = GoodsLabel.PAINTS[i]
		var d := absf(wrapf(c.h - p.h, -0.5, 0.5)) * 4.0 + absf(c.s - p.s) * 0.7 + absf(c.v - p.v) * 0.9
		if d < gap:
			gap = d
			best = i + 1
	return best


## Your own animal, front on: its ears, its fur, cheeks and a nose, with a line round it all.
static func face(look: Dictionary) -> Array:
	var animal := str(look.get("animal", "otter"))
	var known: Dictionary = Wardrobe.ANIMALS.get(animal, Wardrobe.ANIMALS.otter)
	var fur := paint_for(Wardrobe.color(int(look.get("fur", known.fur))))
	var mark := paint_for(Wardrobe.color(int(look.get("mark", known.mark))))
	if mark == fur or fur == 0 and mark in [3, 8]:
		mark = 0 if fur != 0 else 2
	var grid := {}
	var put := func(cx: float, cy: float, rx: float, ry: float, paint: int) -> void:
		for y in range(-12, 13):
			for x in range(-12, 13):
				if pow((x - cx) / rx, 2.0) + pow((y - cy) / ry, 2.0) <= 1.0:
					grid[Vector2i(x, y)] = paint
	for s: float in [-1.0, 1.0]:
		match animal:
			"rabbit":
				put.call(s * 3.0, -7.5, 1.9, 4.8, fur)
				put.call(s * 3.0, -7.0, 0.9, 3.0, 8)
			"cat", "fox", "wolf", "coyote":
				for step in 5:
					put.call(s * (4.6 + 0.25 * step), -4.5 - step, 2.7 - 0.5 * step, 1.0, fur)
				put.call(s * 4.9, -5.0, 1.0, 1.5, mark if animal != "cat" else 8)
			"dog":
				put.call(s * 6.6, -0.5, 2.2, 4.4, mark if mark != 0 else 2)
			"sheep":
				put.call(s * 7.0, 0.0, 2.4, 1.5, mark)
			"rhino":
				put.call(s * 5.0, -5.0, 1.6, 2.2, fur)
			"dragon":
				for step in 4:
					put.call(s * (4.0 + 0.4 * step), -5.5 - step, 1.7 - 0.4 * step, 1.0, 5)
			_:
				put.call(s * 5.2, -4.6, 2.3, 2.3, fur)
	if animal == "lion":
		put.call(0.0, 0.0, 8.6, 8.2, 2)
	put.call(0.0, 0.5, 7.0, 6.1, fur)
	if animal == "sheep":
		for i in 5:
			put.call(-4.0 + 2.0 * i, -4.6 - (0.8 if i in [1, 2, 3] else 0.0), 1.9, 1.8, 0)
	if animal == "rhino":
		put.call(0.0, 1.0, 1.0, 2.4, 0)
	put.call(0.0, 3.6, 3.7, 2.4, mark if animal != "cheetah" else 0)
	for s: float in [-1.0, 1.0]:
		for y in 3:
			grid[Vector2i(int(s * 3.0), y - 1)] = 1
			grid[Vector2i(int(s * 4.0), y - 1)] = 1
		grid[Vector2i(-4 if s < 0 else 3, -1)] = 0
		put.call(s * 5.0, 2.7, 1.15, 0.9, 8 if fur != 8 else 3)
	put.call(0.0, 2.4, 1.35, 0.8, 1)
	grid[Vector2i(0, 4)] = 1
	grid[Vector2i(-1, 5)] = 1
	grid[Vector2i(1, 5)] = 1
	var out: Array = []
	for at: Vector2i in grid:
		out.append([at.x, at.y, grid[at]])
	# The line round it.
	var line := {}
	for at: Vector2i in grid:
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not grid.has(at + d):
				line[at + d] = true
	for at: Vector2i in line:
		out.append([at.x, at.y, 1])
	return out
