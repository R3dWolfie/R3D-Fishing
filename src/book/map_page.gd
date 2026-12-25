class_name MapPage
## The map, a page of the book, printed over both of its sheets. Beside it stands what's marked on
## it, with the same little squares the compass has. The picture under it has no names
## (tools/make_map.py), they are written here, where there's room for them.

const METRES := 1000.0            # what the picture shows, from edge to edge
const RIM := 474.0                # the sea ends a little behind the last place one can go
const SIDE := 528.0
const AT := Vector2(8, 40)
const WORDS_AT := 548.0
const WORDS_WIDE := 316.0
const PLACES := {"Lantern Trench": Vector2(0, -105), "Kelp Shelf": Vector2(10, 175), "Coral Steps": Vector2(215, -10), "Ferry Flats": Vector2(-165, -250), "Smoker Field": Vector2(245, -285), "The Well": Vector2(10, -395)}
const HALL := Color("ffe9b0")


static func fill(book: BookPage) -> void:
	var world := book.world
	book._write("Map", Vector2(32, BookPage.TOP + 20), 40, BookPage.INK)
	var chart := Chart.new()
	chart.world = world
	chart.position = AT
	chart.size = Vector2.ONE * SIDE
	book.add_child(chart)
	var holder := VBoxContainer.new()
	holder.position = Vector2(WORDS_AT, BookPage.TOP + 22)
	holder.size = Vector2(WORDS_WIDE, BookPage.SIZE.y - BookPage.TOP - 34)
	book.add_child(holder)
	var list := book.panels._list(holder)
	list.add_theme_constant_override("separation", 2)
	sign_row(list, func(on: Control) -> void: Chart.arrow(on, Vector2(11, 14), Vector2.UP, UiKit.CORAL, 0.8), "You", world.zone)
	for m: Array in Gauges.marks(world, world.me):
		var gap := Vector2(m[0].x - world.me.global_position.x, m[0].z - world.me.global_position.z).length()
		sign_row(list, func(on: Control) -> void: Chart.square(on, Vector2(11, 14), m[1]), m[2], "%d m" % roundi(gap) if gap >= 12.0 else "here")
	var friends := FriendView.others(world)
	for p: Player in friends.slice(0, FriendView.NEAR):
		var gap := Vector2(p.global_position.x - world.me.global_position.x, p.global_position.z - world.me.global_position.z).length()
		sign_row(list, func(on: Control) -> void: Chart.arrow(on, Vector2(11, 14), Vector2.UP, FriendView.color(p.id), 0.8), Net.name_of(p.id), "%d m" % roundi(gap) if gap >= 12.0 else "here")
		under(list, FriendView.doing(world, p), BookPage.SOFT)
	if friends.size() > FriendView.NEAR:
		under(list, "and %d more" % (friends.size() - FriendView.NEAR), BookPage.SOFT)
	world.goal.map_note(list)
	sign_row(list, func(on: Control) -> void: _dot(on, Vector2(11, 14), 7.0, HALL), "Caves", "%d of %d" % [Save.halls.size(), world.caves.halls.size()])
	if not Save.springs_found.is_empty():
		sign_row(list, func(on: Control) -> void: _dot(on, Vector2(11, 14), 6.0, WarmSprings.TONES[1]), "Warm springs", "%d of %d" % [Save.springs_found.size(), WarmSprings.LIST.size()])
	if not Save.nights.seen.is_empty():
		sign_row(list, func(on: Control) -> void: Nights.moon(on, Vector2(11, 14)), "Night places", str(Save.nights.seen.size()))
	if not Save.halls.is_empty() or not Save.springs_found.is_empty():
		book._write("Point at a dot to see its name", Vector2(WORDS_AT, BookPage.SIZE.y - 34), 17, BookPage.SOFT)
		holder.size.y -= 26.0


## A sign as it is on the map, what it is, and a word about it at the far end.
static func sign_row(list: Control, sign_: Callable, words: String, more := "") -> void:
	var row := UiKit.row(list, 9)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(22, 28)
	pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.draw.connect(sign_.bind(pic))
	row.add_child(pic)
	var name_ := UiKit.label(words, 21, BookPage.INK, false)
	name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_)
	if more:
		var l := UiKit.label(more, 18, BookPage.SOFT, false)
		l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		l.custom_minimum_size.y = 28
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
	row.add_child(Control.new())              # keeps the words off the scroll bar, when there is one


## A smaller line under a row, in line with its name.
static func under(list: Control, words: String, color: Color) -> void:
	var held := MarginContainer.new()
	held.add_theme_constant_override("margin_left", 31)
	held.add_theme_constant_override("margin_right", 9)
	list.add_child(held)
	var l := UiKit.label(words, 18, color, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -2)
	held.add_child(l)



static func _dot(on: Control, at: Vector2, r: float, color: Color) -> void:
	on.draw_circle(at, r, UiKit.INK, true, -1.0, true)
	on.draw_circle(at, r - 2.0, color, true, -1.0, true)


## The chart itself. Whoever draws on it says with mark() where something is, and with word() what
## it's called. The names are written last, each where it lies on nothing else.
class Chart extends Control:
	var world: World
	var _taken: Array[Rect2] = []
	var _words: Array = []           # [how much it matters, order, where, room round it, text, size, colour]
	var names := {}                  # what was written where, for the tests
	var _over := ""                  # the name of the dot under the pointer
	var _over_at := Vector2.ZERO

	func _ready() -> void:
		mouse_exited.connect(queue_redraw)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			queue_redraw()

	func spot(x: float, z: float) -> Vector2:
		return Vector2(x + METRES * 0.5, z + METRES * 0.5) / METRES * size

	## Something is drawn here: names keep off it. With a title, pointing at it says that.
	func mark(at: Vector2, r: float, title := "") -> void:
		_taken.append(Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0))
		if title and at.distance_to(get_local_mouse_position()) < minf(r + 7.0, 16.0) and (_over.is_empty() or at.distance_to(get_local_mouse_position()) < _over_at.distance_to(get_local_mouse_position())):
			_over = title
			_over_at = at

	## A name for what's at `at`. 0 is written for sure, the others only where there's room.
	func word(at: Vector2, r: float, text: String, px := 18, color := UiKit.FOAM, matters := 2) -> void:
		_words.append([matters, _words.size(), at, r, text, px, color])

	static func arrow(on: Control, at: Vector2, ahead: Vector2, color: Color, big := 1.0) -> void:
		var side := ahead.orthogonal()
		on.draw_colored_polygon(PackedVector2Array([at + ahead * 14.0 * big, at - ahead * 8.0 * big + side * 9.0 * big, at - ahead * 8.0 * big - side * 9.0 * big]), UiKit.INK)
		on.draw_colored_polygon(PackedVector2Array([at + ahead * 9.0 * big, at - ahead * 5.0 * big + side * 5.5 * big, at - ahead * 5.0 * big - side * 5.5 * big]), color)

	static func square(on: Control, at: Vector2, color: Color) -> void:
		on.draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), UiKit.INK)
		on.draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), color)

	func _draw() -> void:
		_taken.clear()
		_words.clear()
		names.clear()
		_over = ""
		_sea()
		for p: Base.Piece in world.base.pieces.values():
			if Pieces.LIST[p.kind].slot in ["plane", "volume"]:
				var at := p.at()
				draw_rect(Rect2(spot(at.x, at.z) - Vector2(1.5, 1.5), Vector2(3, 3)), UiKit.GOLD)
		for h: Dictionary in world.caves.halls:
			if Save.halls.has(h.name):
				var at := spot(h.at.x, h.at.z)
				MapPage._dot(self, at, 6.5, HALL)
				mark(at, 6.5, h.name)
		world.springs.draw_on(self)
		world.nights.draw_on(self)
		IsleLetters.chart(world.isles, self)
		world.goal.draw_on(self)
		world.crumpet.draw_on(self)
		var marks := Gauges.marks(world, world.me)
		_ships(marks)
		var here: Array[Vector2] = []
		for p: Player in world.players.values():
			here.append(_who(p))
		_squares(marks, here)
		_people()
		for name_: String in PLACES:
			_words.append([1, _words.size(), spot(PLACES[name_].x, PLACES[name_].y), -1.0, name_, 20, UiKit.FOAM])
		_write()

	## The sea is round, and the fold of the book goes through it.
	func _sea() -> void:
		var middle := size * 0.5
		var r := RIM / METRES * size.x
		var around := PackedVector2Array()
		var uv := PackedVector2Array()
		for i in 96:
			var way := Vector2.from_angle(TAU * i / 96.0)
			around.append(middle + way * r)
			uv.append(Vector2(0.5, 0.5) + way * RIM / METRES)
		draw_colored_polygon(around, Color.WHITE, uv, preload("res://assets/map/chart.png"))
		var fold := BookPage.SIZE.x * 0.5 - position.x
		for i in 18:
			for s: float in [-1.0, 1.0]:
				var x := fold + s * i
				var high := sqrt(maxf(0.0, r * r - (x - middle.x) * (x - middle.x)))
				draw_line(Vector2(x, middle.y - high), Vector2(x, middle.y + high), Color(0.03, 0.06, 0.12, 0.20 * pow(1.0 - i / 18.0, 1.6)), 1.0)
		draw_arc(middle, r, 0.0, TAU, 96, UiKit.INK, 4.0, true)

	func _ships(marks: Array) -> void:
		var ours: Array = marks.filter(func(m: Array) -> bool: return m[1] == Gauges.SHIP).map(func(m: Array) -> Vector3: return m[0])
		for ship: Ship in world.shipyard.ships.values():
			# A little hull with the bow where it points.
			var at := spot(ship.global_position.x, ship.global_position.z)
			var bow := Vector2(-sin(ship.rotation.y), -cos(ship.rotation.y))
			var beam := bow.orthogonal()
			var color := Gauges.SHIP if ship.global_position in ours or is_same(ship, world.shipyard.latest) else Color("8fd0c8")
			if ship is Balloon:                      # seen from above it's round
				draw_circle(at, 9.0, UiKit.INK)
				draw_circle(at, 6.0, UiKit.CORAL)
				draw_circle(at, 2.5, color)
			for big: float in ([] if ship is Balloon else [1.0, 0.62]):
				var hull := PackedVector2Array([at + bow * 11.0 * big, at + beam * 5.5 * big + bow * 2.0 * big, at + beam * 4.5 * big - bow * 8.0 * big, at - beam * 4.5 * big - bow * 8.0 * big, at - beam * 5.5 * big + bow * 2.0 * big])
				draw_colored_polygon(hull, UiKit.INK if big == 1.0 else color)
			mark(at, 9.0, ship.title)
			word(at, 9.0, ship.title, 17, Gauges.SHIP)

	## The places on the compass. Home, shop and the player are often in one spot: then they stand side by side.
	func _squares(marks: Array, here: Array[Vector2]) -> void:
		var there := here.duplicate()
		for m: Array in marks:
			if m[3]:
				continue
			var at := spot(m[0].x, m[0].z)
			for again in 4:
				for other: Vector2 in there:
					if at.distance_to(other) < 17.0:
						at = other + (at - other).normalized() * 17.0 if at.distance_to(other) > 0.5 else other + Vector2(-17, 0)
			there.append(at)
			square(self, at, m[1])
			mark(at, 8.0, m[2])
			if m[1] != Gauges.QUEST:                 # a whole sentence, beside the map there's room for it
				word(at, 8.0, m[2], 19, UiKit.FOAM, 0)

	func _people() -> void:
		var everybody := FriendView.others(world)
		everybody.append(world.me)                   # on top of the others
		for p: Player in everybody:
			var at := _who(p)
			arrow(self, at, Vector2(-sin(p.yaw), -cos(p.yaw)), UiKit.CORAL if p.local else FriendView.color(p.id))
			mark(at, 11.0, "You" if p.local else Net.name_of(p.id))
		FriendView.chart(world, self)

	## On the chart whatever happens.
	func _who(p: Player) -> Vector2:
		return spot(p.global_position.x, p.global_position.z).clamp(Vector2.ZERO, size)

	func _write() -> void:
		if _over:
			_words.append([-1, 0, _over_at, 9.0, _over, 19, HALL])
			_words = _words.filter(func(w: Array) -> bool: return w[0] < 0 or w[4] != _over)
		_words.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
		for w: Array in _words:
			var box := UiKit.FONT.get_string_size(w[4], HORIZONTAL_ALIGNMENT_LEFT, -1, w[5])
			box.y = w[5] * 0.74                      # these letters have no long tails
			var best := Rect2()
			var least := INF
			for at: Vector2 in _ways(w[2], w[3], box):
				var place := Rect2(at, box)
				var bad := 0.0
				for other: Rect2 in _taken:
					bad += place.grow(2.0).intersection(other).get_area()
				for corner: Vector2 in [place.position, place.end, Vector2(place.end.x, place.position.y), Vector2(place.position.x, place.end.y)]:
					bad += maxf(0.0, corner.distance_to(size * 0.5) - RIM / METRES * size.x + 5.0) * box.y
				if bad < least - 0.5:
					least = bad
					best = place
			if w[0] > 0 and least > box.x * box.y * 0.12:
				continue                             # its dot still says it when it's pointed at
			_taken.append(best)
			names[w[4]] = best
			var foot := Vector2(best.position.x, best.end.y)
			draw_string_outline(UiKit.FONT, foot, w[4], HORIZONTAL_ALIGNMENT_LEFT, -1, w[5], 7, UiKit.INK)
			draw_string(UiKit.FONT, foot, w[4], HORIZONTAL_ALIGNMENT_LEFT, -1, w[5], w[6])

	## Where a name could stand, the best places first: beside its mark, or for a whole stretch of sea in its middle.
	static func _ways(at: Vector2, r: float, box: Vector2) -> Array[Vector2]:
		var out: Array[Vector2] = []
		if r < 0.0:
			for far: float in [0.0, 14.0, 24.0, 34.0, 46.0]:
				for way: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(-1.4, 0), Vector2(1.4, 0), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					out.append(at - box * 0.5 + way * far)
			return out
		var gap := r + 5.0
		for y: float in [0.0, -0.7, 0.7]:
			out.append(at + Vector2(gap, box.y * (y - 0.5)))
			out.append(at + Vector2(-gap - box.x, box.y * (y - 0.5)))
		for x: float in [0.5, 0.1, 0.9]:
			out.append(at + Vector2(-box.x * x, gap))
			out.append(at + Vector2(-box.x * x, -gap - box.y))
		for more: float in [12.0, 22.0]:
			out.append(at + Vector2(-box.x * 0.5, gap + more))
			out.append(at + Vector2(-box.x * 0.5, -gap - box.y - more))
		return out
