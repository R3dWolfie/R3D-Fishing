class_name CafeFresh
extends Node
## Catch of the day. The host remembers what players landed: which kind, how many and who. A
## plate with such a fish is worth a third more, half again when it's today's fish (ShopDay), and
## guests ask who caught it. It's a count, not
## a mark on a fish: every plate that's served uses one up, and then it's an ordinary dish again.
## Traps, helpers and shops never add to it, only a rod in somebody's paws does.

const MORE := 1.0 / 3.0             # what a guest adds for it
const MOST := 0.5                   # and for today's fish, the one everybody asks for, as at the shop
const KEPT := 60                    # of one kind, enough for the longest day
const PULL := 1.6                   # how much sooner guests order it
const ASKS := ["Who caught this?", "Oh, who caught this one?", "Mm, who caught this?"]
const TODAY := "caught by %s today"
const NIGHT := "caught by %s last night"
const COLD := "caught by %s yesterday"          # it lay in a big fridge: src/lively
const NAME_AFTER := 1.5             # seconds from the question to the answer

var cafe: Cafe
## kind id -> [[name, until day, by night, and true when a fridge kept it for a day], ...], the first
## one is used first. Everybody knows this.
var caught := {}
var _keys := {}                     # name -> the player's key, on the host, to find them again
var _stale := false
var _asked := {}                    # name -> the last day somebody asked who caught theirs

static var _spark: ShaderMaterial
static var _spark_mesh: ArrayMesh
static var _hook: ArrayMesh


func reset() -> void:
	caught.clear()
	_keys.clear()
	_asked.clear()
	_stale = false


# ------------------------------------------------------------------ on the host

## The catch of the day is today's fish, the same one the shop and the contest board want, landed
## by somebody here. Any other kind counts as fresh too, only not quite as much.
func of_the_day(kind: String) -> bool:
	var want := ShopDay.wanted(cafe.world)
	return want >= 0 and FishDB.LIST[want].id == kind


## Somebody landed a fish. After the last boat it counts for tomorrow's guests.
func landed(peer: int, species: int) -> void:
	if species < 0 or species >= FishDB.LIST.size():
		return
	var id: String = FishDB.LIST[species].id
	var late := Clock.part() > CafeData.last_boat(cafe.world)
	var list: Array = caught.get_or_add(id, [])
	var name_ := Net.name_of(peer).left(16)
	list.append([name_, Clock.day() + int(late), late])
	while list.size() > KEPT:
		list.pop_front()
	_keys[name_] = Cafe.key_of(peer)
	_stale = true


## Yesterday's fish is only fish.
func tick() -> void:
	for id: String in caught.keys():
		_one_day_more(id)
		var list: Array = caught[id].filter(func(row: Array) -> bool: return int(row[1]) >= Clock.day())
		if list.size() != caught[id].size():
			_stale = true
			caught[id] = list
		if list.is_empty():
			caught.erase(id)
	if _stale:
		_stale = false
		_all.rpc(caught)


## As many of yesterday's as lie in a big fridge that is cold are good for today too, once.
func _one_day_more(id: String) -> void:
	if not caught[id].any(func(row: Array) -> bool: return int(row[1]) < Clock.day()):
		return
	var room: int = cafe.lively.fridge.keeps(id) - caught[id].filter(func(row: Array) -> bool: return int(row[1]) >= Clock.day()).size()
	for i in caught[id].size():
		var row: Array = caught[id][i]
		if int(row[1]) == Clock.day() - 1 and row.size() < 4 and room > 0:
			room -= 1
			caught[id][i] = [row[0], Clock.day(), false, true]
			_stale = true


## A plate is set down in front of a guest. What they pay for it, with a little more when
## somebody here caught what's on it.
func served(v: Dictionary, pay: int) -> int:
	v.erase("fresh")
	var kind := _kind_for(v.dish)
	if kind.is_empty():
		return pay
	var row: Array = caught[kind].pop_front()
	if caught[kind].is_empty():
		caught.erase(kind)
	_stale = true
	v["fresh"] = words(row)
	# Only the first guest of a day asks. The plate says it to whoever looks, and all day long was too much.
	if int(_asked.get(row[0], 0)) != Clock.day():
		_asked[row[0]] = Clock.day()
		cafe._says.rpc(v.id, v.home, CafeWords.pick(ASKS, v.id))
		_answer.rpc(v.id, _peer_of(row[0]), row[0])
	return pay + maxi(1, roundi(pay * (MOST if of_the_day(kind) else MORE)))


func _peer_of(name_: String) -> int:
	for peer: int in cafe.world.players:
		if _keys.get(name_, "?") == Cafe.key_of(peer):
			return peer
	return 0


func send_to(peer: int) -> void:
	_all.rpc_id(peer, caught)


func save_state() -> Dictionary:
	return {"caught": caught, "keys": _keys}


func load_state(data: Variant) -> void:
	reset()
	if data is Dictionary:
		caught = data.get("caught", {})
		_keys = data.get("keys", {})
		_stale = true


@rpc("authority", "reliable", "call_local")
func _all(list: Dictionary) -> void:
	if not multiplayer.is_server():
		caught = list


# ------------------------------------------------------------------ what everybody can see

static func words(row: Array) -> String:
	return (COLD if row.size() > 3 else NIGHT if row[2] and int(row[1]) == Clock.day() else TODAY) % row[0]


## The kind of today's fish that's in a dish, "" when there's none left.
func _kind_for(dish: String) -> String:
	for id: String in CafeMenu.needs(dish):
		if id in [Baking.ANY_FISH, "fish:any"]:
			for kind: String in caught:
				return kind
		elif id.begins_with("catch:") or id.begins_with("fish:"):
			var n := Cookbook.fish_index(id) if id.begins_with("catch:") else id.trim_prefix("fish:").to_int()
			var kind: String = FishDB.LIST[n].id if n >= 0 and n < FishDB.LIST.size() else ""
			if caught.has(kind):
				return kind
	return ""


## How many plates of it are still today's.
func left(dish: String) -> int:
	var kind := _kind_for(dish)
	return caught[kind].size() if not kind.is_empty() else 0


## "caught by Hazel today" for the n-th plate of a dish that waits somewhere, or "".
func said(dish: String, n := 0) -> String:
	var kind := _kind_for(dish)
	return words(caught[kind][n]) if not kind.is_empty() and n < caught[kind].size() else ""


func pull(dish: String) -> float:
	return PULL if left(dish) > 0 else 0.0


## One word for every plate on a pass: who caught what's on it. The first ones in line get it.
func on_pass(p: Base.Piece) -> Array:
	var out: Array = []
	var used := {}
	for row: Dictionary in p.data.get("hot", []):
		var dish := CafeMenu.key_of(row.get("item", "")) if int(row.get("n", 0)) > 0 else ""
		var kind := _kind_for(dish) if not dish.is_empty() else ""
		out.append(said(dish, int(used.get(kind, 0))) if not kind.is_empty() else "")
		if not kind.is_empty():
			used[kind] = int(used.get(kind, 0)) + int(row.n)
	return out


## For the board: a line that has today's fish on it, and for how many plates.
func board_words(dish: String) -> String:
	var n := left(dish)
	if n == 0:
		return "\nToday's fish is in it. Guests ask for that" if CafeMenu.wanted(dish, cafe.world) else ""
	var who := said(dish)
	return "\n%s. %d plate%s of it" % ["Catch of the day, " + who if of_the_day(_kind_for(dish)) else who[0].to_upper() + who.substr(1), n, "" if n == 1 else "s"]


func board_state(menu: Array) -> String:
	return str(menu.map(func(line: Dictionary) -> bool: return left(line.dish) > 0)) if not caught.is_empty() else ""


# ------------------------------------------------------------------ how it looks

static func sparkle() -> ShaderMaterial:
	if _spark == null:
		_spark = ShaderMaterial.new()
		_spark.shader = preload("res://shaders/fresh_sparkle.gdshader")
	return _spark


## A few soft little stars over a plate. They come and go by themselves.
static func dress(plate: Node3D) -> void:
	if _spark_mesh == null:
		var k := MeshKit.new()
		k.parts = true
		var spots := [Vector3(-0.15, 0.10, 0.07), Vector3(0.14, 0.12, -0.05), Vector3(0.02, 0.16, 0.10), Vector3(0.10, 0.08, 0.15), Vector3(-0.08, 0.15, -0.10), Vector3(-0.02, 0.09, -0.16)]
		for i in spots.size():
			k.away = spots[i]
			k.part = i / float(spots.size())
			_star(k, spots[i], 0.046 - 0.006 * (i % 3))
		_spark_mesh = k.commit()
	var m := MeshInstance3D.new()
	m.name = "Fresh"
	m.mesh = _spark_mesh
	m.material_override = sparkle()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 18.0
	plate.add_child(m)


## Four round points, thick in the middle, from every side.
static func _star(k: MeshKit, at: Vector3, r: float) -> void:
	var col := MeshKit.glow(Color("ffd979"), 0.85)
	k.blob(at, Vector3.ONE * r * 0.42, MeshKit.glow(Color("fff6d2"), 0.85), 5, 8)
	for dir: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		k.rod(at, at + dir * r, r * 0.30, r * 0.05, 6, col)


## A chalk fish hook for the board.
static func chalk_hook() -> ArrayMesh:
	if _hook == null:
		var k := MeshKit.new()
		var col := MeshKit.glow(Color("ffd98a"), 0.30)
		var line: Array[Vector3] = []
		for i in 13:
			var a := -PI * i / 12.0
			line.append(Vector3(0.016 * cos(a) - 0.0, -0.014 + 0.019 * sin(a), 0))
		line.push_front(Vector3(0.016, 0.030, 0))
		Homely._path(k, line, 0.0034, col)
		Homely._hoop(k, Vector3(0.016, 0.036, 0), 0.0065, 0.0027, col, Basis(Vector3.RIGHT, PI * 0.5), 10)
		k.rod(Vector3(-0.016, -0.014, 0), Vector3(-0.0165, 0.004, 0), 0.0034, 0.0015, 6, col)
		k.rod(Vector3(-0.0162, 0.002, 0), Vector3(-0.0075, -0.008, 0), 0.0032, 0.0016, 6, col)
		_hook = k.commit()
	return _hook


## "Who caught this?" and the name floats up over whoever it was, or over the plate when they're away.
@rpc("authority", "reliable", "call_local")
func _answer(visit: int, peer: int, name_: String) -> void:
	if Net.dedicated or cafe.world.me == null:
		return
	await get_tree().create_timer(NAME_AFTER, false).timeout
	var v: Dictionary = cafe.visits.get(visit, {})
	if not is_inside_tree() or not Net.active or cafe.world.me == null or v.is_empty():
		return
	var at := CafeBelt.out(cafe.site(v.place), cafe.guests.head_of(v))
	var me := cafe.world.me
	if at.distance_squared_to(me.global_position) > 26.0 ** 2:
		return
	if peer == Net.my_id():
		# Nobody sees over their own head.
		cafe.world.base.said.emit("%s asks who caught it. You did" % CafePeople.name_of(v.who))
		Sfx.play("shell_chime", -12.0, 1.35)
		return
	var who: Player = cafe.world.players.get(peer)
	var near := who != null and who.global_position.distance_squared_to(at) < 24.0 ** 2
	float_name(who if near else null, at + Vector3.UP * 0.5, name_)


## Their own name tag may hang there already, so the answer goes up from above it.
func float_name(over: Node3D, at: Vector3, name_: String) -> void:
	var l := Label3D.new()
	l.text = "%s did" % name_
	l.font = UiKit.FONT
	l.font_size = 64
	l.pixel_size = 0.0032
	l.modulate = Color("fff0bd")
	l.outline_size = 18
	l.outline_modulate = Color("5b4a63")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.name = "Caught"
	add_child(l)
	var from := over.global_position + Vector3.UP * 2.05 if over != null else at
	l.global_position = from
	l.scale = Vector3.ONE * 0.2
	Sfx.play_at("shell_chime", from, -10.0, 1.35, 20.0)
	var t := l.create_tween()
	t.tween_property(l, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "global_position", from + Vector3.UP * 0.55, 2.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	t.tween_property(l, "modulate:a", 0.0, 0.5)
	t.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.5)
	t.tween_callback(l.queue_free)
