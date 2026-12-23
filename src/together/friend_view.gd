class_name FriendView
## Where your friends are and what they're doing, in the few words the compass and the map have room for.

const HEART := Color("ff7f98")
const NEAR := 7                    # on the compass and beside the map at most this many
const WAYS := ["north", "north east", "east", "south east", "south", "south west", "west", "north west"]


## Everybody else, nearest first.
static func others(world: World) -> Array[Player]:
	var out: Array[Player] = []
	for p: Player in world.players.values():
		if p != world.me:
			out.append(p)
	if world.me != null:
		var at := world.me.global_position
		out.sort_custom(func(a: Player, b: Player) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	return out


## Their fur, a little stronger, so it reads on the water and on paper.
static func color(peer: int) -> Color:
	var c := Wardrobe.color(int(Net.roster.get(peer, {}).get("color", 0)))
	return Color.from_hsv(c.h, clampf(c.s * 1.15 + 0.06, 0.0, 0.9), clampf(c.v, 0.62, 1.0))


static func way(from: Vector3, to: Vector3) -> String:
	return WAYS[posmod(roundi(atan2(to.x - from.x, -(to.z - from.z)) / (PI / 4.0)), 8)]


## "12 m north east", or "right here".
static func far(from: Vector3, to: Vector3) -> String:
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	if flat < 4.0:
		return "%d m down" % roundi(from.y - to.y) if from.y - to.y > 5.0 else "right here"
	return "%d m %s" % [roundi(flat / (5.0 if flat > 60.0 else 1.0)) * (5 if flat > 60.0 else 1), way(from, to)]


static func doing(world: World, p: Player) -> String:
	if p.asleep:
		return "asleep"
	match world.together.signs.kind_of(p.id):
		BusySigns.WRITING: return "writing"
		BusySigns.READING: return "in their pack"
		BusySigns.CRANKING: return "turning a crank"
	var ship := world.shipyard.aboard(p.id)
	match p.line:
		Player.Line.FIGHT: return "has a fish on"
		Player.Line.OUT, Player.Line.BITE:
			return "fishing %d m down" % maxi(1, roundi(-p.hook.y)) + (" from %s" % ship.title if ship != null else "")
	if ship != null:
		return ("steering %s" if ship.crew[0] == p.id else "aboard %s") % ship.title
	if p.companion != null and p.companion.mounted:
		return "riding %s" % str(p.companion.data.get("name", "")) if p.companion.data.get("name", "") else "riding along"
	if p.dive.ring > 0:
		return "drifting on a ring"
	if p.swimming:
		var deep := -p.eye().y
		return "diving %d m down" % roundi(deep) if deep > 1.5 else "swimming"
	if world.cover_at(p.eye()) > 0.6:
		return "in a cave"
	if p.sitting:
		return "sitting down"
	match p.held:
		"hammer": return "building"
		"hoe", "can": return "in the garden"
		"axe", "pick": return "gathering"
		"brush", "paper_roller": return "decorating"
	return "walking about" if not p.local and p._critter.pace > 1.0 else "standing about"


## Whoever lies in bed wants to know who's still up.
static func asleep(world: World, lying: int, needed: int) -> String:
	var line := "%d of %d asleep" % [lying, needed]
	var up := others(world).filter(func(p: Player) -> bool: return not p.asleep)
	if world.me == null or not world.me.asleep or up.is_empty() or up.size() > needed - lying:
		return line
	var first: Player = up[0]
	return "%s. %s" % [line, "%s is %s, %s" % [Net.name_of(first.id), doing(world, first), far(world.me.global_position, first.global_position)] if up.size() == 1 else "%d friends are still up" % up.size()]


## A small heart, for the one you belong with.
static func heart(on: CanvasItem, at: Vector2, size: float, c: Color) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in Soft.outline(Soft.HEART):
		points.append(at + Vector2(p.x, -p.y) * size)
	on.draw_colored_polygon(points, c)


# ------------------------------------------------------------------ the compass

static func compass(g: Gauges, at: Vector2, half: float, me: Player) -> void:
	var world := me.world
	if world.players.size() < 2:
		return
	var here := me.global_position
	var close := 0.16
	var ahead: Player = null
	var under := at.x
	var list := others(world).slice(0, NEAR)
	var mate: Player = world.players.get(world.together.pairs.mate())
	if mate != null and mate not in list:
		list.append(mate)             # never too far to be on it
	list.reverse()                    # the nearest goes on top
	for p: Player in list:
		var to := p.global_position - here
		if Vector2(to.x, to.z).length() < 5.0:
			continue
		var off := wrapf(me.yaw - atan2(-to.x, -to.z), -PI, PI)
		var spot := at + Vector2(clampf(off / 1.1, -1.08, 1.08) * half, 17)
		var beat := 1.0 + 0.35 * absf(sin(Clock.now * 5.0)) if world.together.gestures.kind_of(p.id) in [Gestures.WAVE, Gestures.POINT] else 1.0
		if p == mate:
			heart(g, spot, 11.5 * beat, UiKit.INK)
			heart(g, spot, 8.0 * beat, HEART)
		else:
			g.draw_circle(spot, 9.0 * beat, UiKit.INK, true, -1.0, true)
			g.draw_circle(spot, 6.0 * beat, color(p.id), true, -1.0, true)
		if absf(off) < close:
			close = absf(off)
			ahead = p
			under = spot.x
	if ahead != null:
		var gap := roundi(ahead.global_position.distance_to(here))
		g._text(Vector2(under - 150, at.y + 46), "%s, %d m" % [Net.name_of(ahead.id), gap], 17, UiKit.FOAM, HORIZONTAL_ALIGNMENT_CENTER, 300)
	for peer: int in world.together.gestures.acts:
		if peer == me.id or world.together.gestures.kind_of(peer) != Gestures.POINT:
			continue
		# Where they point: a little drop.
		var to: Vector3 = world.together.gestures.acts[peer].at - here
		var off := wrapf(me.yaw - atan2(-to.x, -to.z), -PI, PI)
		var tip := at + Vector2(clampf(off / 1.1, -1.08, 1.08) * half, 31)
		g.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-8, -14), tip + Vector2(8, -14)]), UiKit.INK)
		g.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -4), tip + Vector2(-4, -12), tip + Vector2(4, -12)]), color(peer))


# ------------------------------------------------------------------ the map

## Names beside the marks. The marks themselves are drawn by the map.
static func chart(world: World, chart_: Control, spot: Callable) -> void:
	for p: Player in others(world):
		var at: Vector2 = spot.call(p.global_position)
		var title := Net.name_of(p.id)
		var wide := UiKit.FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		if world.together.pairs.are(Net.my_id(), p.id):
			heart(chart_, at + Vector2(0, -17), 9.0, UiKit.INK)
			heart(chart_, at + Vector2(0, -17), 6.0, HEART)
		var by := at + Vector2(14, 6)
		if by.x + wide > chart_.size.x - 6.0:
			by.x = at.x - 14.0 - wide
		chart_.draw_string_outline(UiKit.FONT, by, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 7, UiKit.INK)
		chart_.draw_string(UiKit.FONT, by, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, color(p.id).lerp(UiKit.FOAM, 0.62))


## Who's here, what they're up to and how far they are.
static func fill(world: World, side: Control) -> void:
	var list := others(world)
	if list.is_empty():
		side.add_child(UiKit.label(Net.name_of(Net.my_id()), 22, UiKit.INK, false))
		return
	for p: Player in list.slice(0, NEAR):
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", -4)
		side.add_child(words)
		words.add_child(UiKit.label(Net.name_of(p.id), 22, color(p.id).darkened(0.45), false))
		words.add_child(UiKit.label("%s, %s" % [doing(world, p), far(world.me.global_position, p.global_position)], 17, UiKit.INK.lightened(0.15), false))
	if list.size() > NEAR:
		side.add_child(UiKit.label("and %d more" % (list.size() - NEAR), 17, UiKit.INK.lightened(0.15), false))
