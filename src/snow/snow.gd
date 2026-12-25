class_name Snow
extends Node3D
## Winter. Pick up snow and throw it, or roll it into a ball that grows while you push it. One ball on
## another is a snow animal, and what it is comes from what you give it. In spring it melts, slowly.
##
## The host keeps the balls and who has snow in their paws, and works out where a snowball lands.
## Whoever pushes a ball says where it is, and the host checks that and lets it grow.

const REACH := 3.4                   # an arm and a bit
const HANDFULS := 3                  # one grab is this many snowballs
const FIRST_R := 0.15                # a ball in metres of radius when it's put down to roll
const MOST_R := 0.58
const GROWS := 0.034                 # for each metre through snow
const BODY_LEAST := 0.24
const HEAD_LEAST := 0.17
const BALLS_MOST := 40               # in the world
const EACH_MOST := 6                 # single balls of one player
const GONE_AFTER := 2                # days into spring the hats lie about
const SPEED := 13.0                  # a snowball
const FALLS := 9.0
const FLIES := 2.6                   # seconds at most
const EVERY := 0.32
const EVERYONE := 2
const PAIR_ONLY := 1
const NOBODY := 0
const HIT_NOTHING := 0
const HIT_THING := 1
const HIT_PLAYER := 2
const HIT_FOLK := 3
const HIT_NOT_THEM := 4              # they'd rather not, so it comes apart before it's there
const SLOTS := ["hat", "neck"]
const COSTS := {"nose": {"carrot": 1}, "arms": {"wood": 2}, "buttons": {"stone": 3}}
const ROLL_KEYS := "Walk  Roll it    E  Let go"

var outings: Outings
var world: World
var fx := SnowFx.new()
var folk := SnowFolk.new()           # neighbours and islanders: they get hit, laugh and throw back
var sleds := Sleds.new()
var balls := {}                      # id -> row, see _new_row
var views := {}                      # id -> SnowAnimal
var paws := {}                       # peer -> snowballs they hold
var limits := {}                     # peer -> who may throw at them
var _keep := {}                      # host: id -> {makers: tokens, hat: token, neck: token, way: Vector2}
var _next := 1
var _when := {}                      # host: peer -> when they last asked
var _told := -1
var _roster := 0
var _flying: Array = []              # [who, from, way, began, ends, what, whom, at, up, node]
var _swing := {}                     # who -> when they threw
var _held := {}                      # peer -> the snow in their paw, a node
var _mine := 0                       # the ball we push
var _at := Vector3.ZERO              # and where it is
var _send := 0.0
var _slow := 0.0
var _crunch := 0.0
var _aim := 0                        # what we look at
var _ground := Vector3.INF           # snow at our feet, looked at
var _melted := 0.0
var _hot := 0                        # the place of the hotbar that was out when we picked it up


func _init() -> void:
	name = "Snow"


func _ready() -> void:
	world = outings.world
	for part: Node3D in [fx, folk, sleds]:
		part.set("snow", self)
	fx.name = "Fx"
	folk.name = "Folk"
	sleds.name = "Sleds"
	for part: Node3D in [fx, folk, sleds]:
		add_child(part)
	Net.roster_changed.connect(_people_changed)
	Net.left.connect(func(peer: int, _who: String) -> void: _left(peer))


func reset() -> void:
	for id: int in views.keys():
		views[id].queue_free()
	views.clear()
	balls.clear()
	_keep.clear()
	paws.clear()
	limits.clear()
	_when.clear()
	_swing.clear()
	_told = -1
	_roster = 0
	_mine = 0
	_next = 1
	for row: Array in _flying:
		if is_instance_valid(row[9]):
			row[9].queue_free()
	_flying.clear()
	for node: Variant in _held.values():
		if is_instance_valid(node):
			node.queue_free()
	_held.clear()
	fx.clear()
	folk.reset()
	sleds.reset()


func _people_changed() -> void:
	if Net.active and Net.roster.size() > _roster:
		_told = -1                    # somebody new hears what we'd rather not
	_roster = Net.roster.size()
	for list: Dictionary in [paws, limits]:
		for peer: int in list.keys():
			if not Net.roster.has(peer):
				list.erase(peer)


func _left(peer: int) -> void:
	_when.erase(peer)
	if world.hosting:
		for row: Dictionary in balls.values():
			if int(row.by) == peer:
				_let_be(row)


# ------------------------------------------------------------------ where snow lies

## Where there's snow, on the ground or on the pier and decks under the open sky.
func lies(at: Vector3) -> bool:
	return on_ground(at) or on_boards(at)


## On the ground: the same sums as at the end of shaders/terrain.gdshader.
func on_ground(at: Vector3) -> bool:
	var high := world.terrain.height(at.x, at.z)
	return absf(at.y - high) < 0.7 and _white(at.x, at.z, high) > 0.40


## On the pier and on decks it's white from about the same amount on: shaders/deck_skin.gdshader.
func on_boards(at: Vector3) -> bool:
	if SeasonSky.snow < 0.50 or at.y < 0.5 or at.y < world.terrain.height(at.x, at.z) + 0.2 or not world.weather.exposed(at + Vector3.UP * 0.12):
		return false
	if absf(at.y - Scenery.DECK) < 0.25 and absf(at.x) < Scenery.PIER_HALF and at.z < Scenery.PIER_START and at.z > Scenery.PIER_END:
		return true
	# Not on tables or chests: those stay as they are.
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.25, at + Vector3.DOWN * 0.25, World.SOLID))
	if hit.is_empty() or hit.normal.y < 0.8 or not hit.collider.has_meta("piece"):
		return false
	var p: Base.Piece = world.base.pieces.get(hit.collider.get_meta("piece"))
	return p != null and p.kind != "glass_floor" and Pieces.role(p.kind) == "floor"


func _white(x: float, z: float, high: float) -> float:
	var much := SeasonSky.snow
	if high < 0.6 or much < 0.03:
		return 0.0
	var line := lerpf(9.5, 1.4, smoothstep(0.35, 0.9, much))
	var up := cos(atan(world.terrain.slope(x, z)))
	return smoothstep(line - 1.5, line + 1.5, high) * smoothstep(0.02, 0.2, much) * smoothstep(0.5, 0.8, up)


## 0 while it's winter, 1 when it has all melted. The first day of spring does it.
static func melting(at := Clock.now) -> float:
	var day := floori(at / Clock.DAY) + 1
	if Seasons.of(day) == Seasons.WINTER:
		return 0.0
	return 1.0 - Seasons.blend(at).w if Seasons.of(day) == Seasons.SPRING and Seasons.day_in(day) == 1 else 1.0


static func swept(day := Clock.day()) -> bool:
	return Seasons.of(day) != Seasons.WINTER and (Seasons.of(day) != Seasons.SPRING or Seasons.day_in(day) > GONE_AFTER)


# ------------------------------------------------------------------ saving

static func _new_row(id: int, at: Vector3, r: float, by: int) -> Dictionary:
	return {"id": id, "at": at, "r": r, "by": by, "yaw": 0.0, "head": 0.0, "ears": 0, "nose": false, "arms": false, "buttons": false,
		"hat": [], "neck": [], "names": [], "rolls": false}


func save_state() -> Dictionary:
	var rows: Array = []
	for id: int in balls:
		var row: Dictionary = balls[id].duplicate(true)
		row.by = 0
		row.rolls = false
		rows.append([row, _keep.get(id, {}).get("makers", []), _keep.get(id, {}).get("hat", ""), _keep.get(id, {}).get("neck", "")])
	return {"balls": rows, "next": _next}


func load_state(data: Variant) -> void:
	if data is not Dictionary or data.get("balls") is not Array:
		return
	for packed: Variant in data.balls:
		if packed is not Array or packed.size() != 4 or balls.size() >= BALLS_MOST:
			continue
		var row := tidy(packed[0])
		if row.is_empty() or balls.has(row.id):
			continue
		_keep[row.id] = {"makers": (packed[1] as Array).filter(func(t: Variant) -> bool: return t is String) if packed[1] is Array else [], "hat": str(packed[2]), "neck": str(packed[3]), "way": Vector2.ZERO}
		_ball_is(row.id, row)
		_next = maxi(_next, int(row.id) + 1)


## A row from a file, put right, or {}.
static func tidy(raw: Variant) -> Dictionary:
	if raw is not Dictionary or raw.get("id") is not int or raw.get("at") is not Vector3 or not (raw.at as Vector3).is_finite():
		return {}
	var row := _new_row(raw.id, raw.at, clampf(_number(raw.get("r"), FIRST_R), 0.05, MOST_R), 0)
	row.yaw = wrapf(_number(raw.get("yaw"), 0.0), -PI, PI)
	row.head = clampf(_number(raw.get("head"), 0.0), 0.0, MOST_R)
	row.ears = clampi(int(_number(raw.get("ears"), 0.0)), 0, SnowLooks.EARS.size() - 1)
	for part: String in COSTS:
		row[part] = raw.get(part) is bool and raw[part]
	for slot: String in SLOTS:
		var on: Variant = raw.get(slot)
		if on is Array and on.size() == 3 and on[0] is String and Wardrobe.CLOTHES.get(on[0], {}).get("slot", "") == slot and on[1] is int:
			row[slot] = [on[0], clampi(on[1], 0, Wardrobe.COLORS.size() - 1), str(on[2]).left(16)]
	if raw.get("names") is Array:
		for who: Variant in raw.names.slice(0, 3):
			row.names.append(str(who).left(16))
	return row


static func _number(raw: Variant, otherwise: float) -> float:
	return float(raw) if (raw is int or raw is float) and is_finite(raw) else otherwise


func send_to(peer: int) -> void:
	for id: int in balls:
		_ball_is.rpc_id(peer, id, balls[id])
	for other: int in paws:
		if int(paws[other]) > 0:
			_paws_are.rpc_id(peer, other, paws[other])
	for other: int in limits:
		_limited.rpc_id(peer, other, limits[other])
	sleds.send_to(peer)


# ------------------------------------------------------------------ who may throw at whom

## Everybody has the last word about snow on their own fur. Neighbours only throw at those who like it.
func may(from: int, to: int) -> bool:
	var level := int(limits.get(to, EVERYONE))
	return level >= EVERYONE or level == PAIR_ONLY and from > 0 and world.together.pairs.are(from, to)


@rpc("any_peer", "reliable", "call_local")
func _limit(who: int) -> void:
	if multiplayer.is_server() and Net.active and Net.roster.has(Net.sender()):
		_limited.rpc(Net.sender(), clampi(who, NOBODY, EVERYONE))


@rpc("authority", "reliable", "call_local")
func _limited(peer: int, who: int) -> void:
	limits[peer] = who


# ------------------------------------------------------------------ our own paws

func has_snow(peer: int) -> bool:
	return int(paws.get(peer, 0)) > 0


## Pushing a ball right now?
func rolling() -> bool:
	return _mine != 0


func _free(p: Player) -> bool:
	return not p.swimming and not p.asleep and not p.frozen and not p.climbing and p.riding == null and p.boat() == null and not world.play.busy(p) \
		and (p.companion == null or not p.companion.mounted) and p.angler.state == Angler.State.IDLE


## The snow at our feet that we look at, or INF.
func _look_down(p: Player) -> Vector3:
	if SeasonSky.snow < 0.03 or p.pitch > -0.50 or p.sitting:
		return Vector3.INF
	var eye := p.eye()
	var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + p.look_basis() * Vector3.FORWARD * REACH, World.SOLID))
	if hit.is_empty() or hit.normal.y < 0.5 or not lies(hit.position):
		return Vector3.INF
	return hit.position


## Which ball or animal we look at, 0 for none.
func _look_at(p: Player) -> int:
	if balls.is_empty():
		return 0
	var eye := p.eye()
	var look := p.look_basis() * Vector3.FORWARD
	var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + look * REACH, World.SOLID))
	if not hit.is_empty() and hit.collider.has_meta("snow"):
		return hit.collider.get_meta("snow")
	if _melted < SnowAnimal.FLAT:
		return 0
	# What's left of one lies flat on the ground.
	for id: int in balls:
		var to: Vector3 = balls[id].at + Vector3.UP * 0.1 - eye
		if to.length() < REACH and look.angle_to(to) < 0.30:
			return id
	return 0


## Before friends and everything else: while both paws are on a ball or we sit on a tray.
func first(h: Hands, delta: float) -> bool:
	if sleds.first(h, delta):
		return true
	if _mine == 0:
		return false
	var p := h.player
	h.keys = ROLL_KEYS
	var other := _beside(_mine)
	if other != 0:
		h.prompt = "E  Put one on the other"
	if Controls.tapped("interact"):
		if other != 0:
			_ask_stack.rpc_id(1, _mine, other)
		else:
			_ask_leave.rpc_id(1, _mine, _at)
	elif Controls.tapped("take_down"):
		_ask_leave.rpc_id(1, _mine, _at)
	elif p.held != "hand" or Save.hot != _hot or not _free(p):
		_ask_leave.rpc_id(1, _mine, _at)           # another tool, or into the water
	return true


## A ball close enough to be put on this one, or under it.
func _beside(id: int) -> int:
	var row: Dictionary = balls.get(id, {})
	if row.is_empty():
		return 0
	var at := _at if id == _mine else row.at as Vector3
	for other: int in balls:
		if other != id and not SnowAnimal.built(balls[other]) and int(balls[other].by) == 0 and not balls[other].rolls \
				and (balls[other].at as Vector3).distance_to(at) < float(balls[other].r) + float(row.r) + 0.45:
			return other
	return 0


## After friends. True when the click or the key was ours.
func hands(h: Hands, delta: float) -> bool:
	var p := h.player
	_ground = Vector3.INF
	_aim = 0
	if sleds.hands(h, delta):
		return true
	var mine := int(paws.get(p.id, 0))
	if mine > 0:
		if p.held != "hand" or Save.hot != _hot or not (_free(p) or p.sitting):
			_ask_drop.rpc_id(1)                       # something else in the paws
			paws.erase(p.id)
			return false
		if Controls.tapped("take_down"):
			_ask_drop.rpc_id(1)
			return true
	if not _free(p) or p.building():
		return false
	_aim = _look_at(p)
	if _aim != 0 and _with(h, _aim, mine):
		return true
	if mine > 0 and Controls.tapped("reel"):
		_ask_throw.rpc_id(1, p.eye(), p.yaw, p.pitch)
		return true
	return false


## Looking at a ball or an animal.
func _with(h: Hands, id: int, mine: int) -> bool:
	var row: Dictionary = balls[id]
	var p := h.player
	var go := Controls.tapped("interact")
	if not SnowAnimal.built(row):
		if _melted > SnowAnimal.LEANS or int(row.by) != 0:
			return false
		h.prompt = "E  Roll it on"
		var other := _beside(id)
		if other != 0:
			h.prompt = "E  Put one on the other"
		if go:
			if other != 0:
				_ask_stack.rpc_id(1, id, other)
			else:
				_ask_push.rpc_id(1, id)
		return go
	var line := _line(p, row, mine)
	var ours := mine == 0 and _made_it(p, row) and _melted < SnowAnimal.FLAT
	var says: String = line[0]
	h.prompt = _title(row)
	if says.begins_with("It's melting"):
		h.prompt += ". It's melting"
		says = says.trim_prefix("It's melting").strip_edges()
	var ways := PackedStringArray([says] if says else [])
	if ours:
		ways.append("X  Take it apart")
	if not ways.is_empty():
		h.prompt += "\n" + "    ".join(ways)
	h.keys = ""
	if (line[1] as String).is_empty():
		pass
	elif line[2] and Controls.tapped("reel") or not line[2] and go:
		_do(p, id, line[1])
		return true
	if line[2]:
		h.cooking.using_kitchen = true
	if ours and Controls.tapped("take_down"):
		_ask_apart.rpc_id(1, id)
		return true
	return true


static func _title(row: Dictionary) -> String:
	var who: Array = row.names
	var name_ := SnowLooks.title(row)
	name_ = name_.left(1).to_upper() + name_.substr(1)
	return name_ + (" by " + " and ".join(PackedStringArray(who.slice(-2))) if not who.is_empty() else "")


func _made_it(p: Player, row: Dictionary) -> bool:
	return Net.name_of(p.id) in row.names or p.id == 1


## [the line under its name, what the key does, whether that key is the left mouse].
func _line(p: Player, row: Dictionary, mine: int) -> Array:
	if _melted >= SnowAnimal.FLAT:
		for slot: String in SLOTS:
			if _is_ours(p, row, slot):
				return ["E  Pick up your %s" % _cloth(row[slot]), "back:" + slot, false]
		var left := _left_over(row)
		return ["E  Pick up %s" % Items.list_text(left).to_lower(), "rest", false] if not left.is_empty() else ["It has melted", "", false]
	if _melted > SnowAnimal.LEANS:
		for slot: String in SLOTS:
			if _is_ours(p, row, slot):
				return ["It's melting\nE  Take your %s back" % _cloth(row[slot]), "back:" + slot, false]
		return ["It's melting", "", false]
	if mine > 0:
		return ["LMB  Give it %s" % ("ears" if int(row.ears) == 0 else "other ears"), "ears", true]
	if p.held == "item":
		if p.held_item == "carrot" and not row.nose:
			return ["LMB  Give it a carrot nose", "nose", true]
		if p.held_item == "wood" and not row.arms:
			return ["LMB  Give it two arms", "arms", true] if Save.count("wood") >= 2 else ["Two pieces of wood would make arms", "", false]
		if p.held_item == "stone" and not row.buttons:
			return ["LMB  Press three buttons in", "buttons", true] if Save.count("stone") >= 3 else ["Three stones would make buttons", "", false]
	var wear: Dictionary = Save.look_of_me.wear
	for slot: String in SLOTS:
		if (row[slot] as Array).is_empty() and wear.has(slot):
			return ["E  Lend it your %s" % _cloth(wear[slot]), "lend:" + slot, false]
	for slot: String in SLOTS:
		if _is_ours(p, row, slot):
			return ["E  Take your %s back" % _cloth(row[slot]), "back:" + slot, false]
	var wants := PackedStringArray()
	if int(row.ears) == 0:
		wants.append("ears of snow")
	if not row.nose:
		wants.append("a carrot")
	if not row.arms:
		wants.append("wood for arms")
	if not row.buttons:
		wants.append("three stones")
	if (row.hat as Array).is_empty():
		wants.append("a hat")
	return ["It could use %s" % (wants[0] if wants.size() == 1 else "%s or %s" % [wants[0], wants[1]]) if not wants.is_empty() else "", "", false]


static func _cloth(worn: Array) -> String:
	return str(Wardrobe.CLOTHES.get(worn[0], {}).get("name", "hat")).to_lower()


static func _is_ours(p: Player, row: Dictionary, slot: String) -> bool:
	return not (row[slot] as Array).is_empty() and row[slot][2] == Net.name_of(p.id).left(16)


## What lies about when it has melted: a carrot, two sticks, three stones.
static func _left_over(row: Dictionary) -> Dictionary:
	var out := {}
	for part: String in COSTS:
		if row[part]:
			out.merge(COSTS[part])
	return out


func _do(p: Player, id: int, what: String) -> void:
	p.swing()
	if COSTS.has(what):
		if Save.take(COSTS[what]):
			_ask_add.rpc_id(1, id, what)
	elif what == "ears":
		_ask_add.rpc_id(1, id, what)
	elif what.begins_with("lend:"):
		var slot := what.trim_prefix("lend:")
		_ask_lend.rpc_id(1, id, slot)
	elif what.begins_with("back:"):
		_ask_back.rpc_id(1, id, what.trim_prefix("back:"))
	elif what == "rest":
		if Save.room_for(_left_over(balls[id])):
			_ask_rest.rpc_id(1, id)
		else:
			p.angler.message.emit("Your pack is full")


## The very last thing Hands asks: nothing else is here, so it may be the snow we look at.
func ground(h: Hands) -> bool:
	var p := h.player
	if not _free(p) or _aim != 0 or p.building() or p.held in ["bucket", "brush", "paper_roller"]:
		return false
	_ground = _look_down(p)
	if not _ground.is_finite():
		return false
	if not on_ground(_ground):
		# Up on boards there's a handful to pick up, but sitting on the edge goes first, and big balls want the ground.
		if world.together.snug.edge_hands(h):
			return true
		if has_snow(p.id):
			return false
	if has_snow(p.id):
		h.prompt = "E  Roll a big ball"
		if Controls.tapped("interact"):
			_ask_roll.rpc_id(1, _ground)
			return true
	else:
		h.prompt = "E  Pick up snow"
		if Controls.tapped("interact"):
			p.rest_paws()
			_hot = Save.hot
			_ask_scoop.rpc_id(1, _ground)
			return true
	return false


func keys(p: Player) -> String:
	var n := int(paws.get(p.id, 0))
	return "LMB  Throw it, %d left    X  Drop it" % n if n > 0 else sleds.keys(p)


## Pushing is slower than walking, and the ball doesn't go through walls.
func steer(p: Player, move: Vector2, _delta: float) -> Vector2:
	if _mine == 0 or not balls.has(_mine):
		return move
	var r: float = balls[_mine].r
	var heavy := lerpf(0.80, 0.50, clampf((r - FIRST_R) / (MOST_R - FIRST_R), 0.0, 1.0))
	var ahead := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	var gap := ((_at - p.global_position) * Vector3(1, 0, 1)).dot(ahead)
	if gap < r + 0.20:
		move.y = maxf(move.y, 0.0)                    # it's stuck on something
	return move * heavy


# ------------------------------------------------------------------ every tick

func _physics_process(delta: float) -> void:
	if not Net.active:
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.25
		_melted = melting()
		if world.hosting:
			_sweep()
		if not Net.dedicated and int(Settings.now.snowballs) != _told:
			_told = int(Settings.now.snowballs)
			_limit.rpc_id(1, _told)
		var me := world.me
		if me != null and Settings.now.tips and SeasonSky.snow > 0.3 and float(Save.tally.get("snow_tip", 0)) < 1.0 and me.is_on_floor() and lies(me.global_position):
			Save.tally_most("snow_tip", 1.0)
			world.together.told.emit("Snow. Look down at it and press E")
	if world.hosting:
		_roll_by_themselves(delta)
	if _mine != 0:
		_push_on(delta)


func _surface(at: Vector3, from: float) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, from + 0.75, at.z), Vector3(at.x, from - 3.0, at.z), World.SOLID, _own_bodies()))
	return hit.position.y if not hit.is_empty() else world.terrain.height(at.x, at.z)


func _own_bodies() -> Array[RID]:
	var out: Array[RID] = []
	if world.me != null:
		out.append(world.me.get_rid())
	return out


## How far a ball gets from here to there before something solid is in the way. 0 to 1.
func _clear(at: Vector3, go: Vector3, r: float) -> float:
	var ball := SphereShape3D.new()
	ball.radius = r * 0.86
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * (r + 0.10))
	ask.motion = go
	ask.collision_mask = 1
	ask.exclude = _own_bodies()
	var part := get_world_3d().direct_space_state.cast_motion(ask)
	return part[0] if part.size() > 0 else 1.0


func _push_on(delta: float) -> void:
	var p := world.me
	var row: Dictionary = balls.get(_mine, {})
	if p == null or row.is_empty() or int(row.by) != p.id:
		_mine = 0
		if p != null:
			p.take_up_again()
		return
	var r: float = row.r
	var goal := p.global_position + Basis(Vector3.UP, p.yaw) * Vector3.FORWARD * (r + 0.40)
	var go := ((goal - _at) * Vector3(1, 0, 1)).limit_length(6.0 * delta)
	var ahead := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	go -= ahead * minf(0.0, go.dot(ahead))            # it's pushed, never pulled
	var next := _at + go
	if world.terrain.height(next.x, next.z) < 0.18 and world.base.is_wet(Vector3(next.x, 0.0, next.z)):
		go = Vector3.ZERO                             # not into the sea
	elif go.length() > 0.001:
		go *= _clear(_at, go, r)
	_at += go
	_at.y = _surface(_at, p.global_position.y)
	_crunch += go.length()
	if _crunch > 0.42:
		_crunch = 0.0
		Sfx.play_at("snow_roll", _at, -10.0, randf_range(0.85, 1.05) * lerpf(1.15, 0.8, r / MOST_R), 26.0)
	if ((p.global_position - _at) * Vector3(1, 0, 1)).length() > r + 1.25 or absf(_at.y - p.global_position.y) > 1.1:
		_ask_leave.rpc_id(1, _mine, _at)
		_mine = 0
		p.take_up_again()
		return
	_send -= delta
	if _send <= 0.0:
		_send = 0.07
		_push.rpc_id(1, _mine, _at)


# ------------------------------------------------------------------ the host

func _soon(peer: int, seconds := 0.12) -> bool:
	if Clock.now < float(_when.get(peer, -99.0)) + seconds and Clock.now >= float(_when.get(peer, -99.0)):
		return true
	_when[peer] = Clock.now
	return false


## Somebody who can do things here, or null.
func _who(peer: int, at := Vector3.INF, reach := REACH + 1.2) -> Player:
	if not multiplayer.is_server() or not Net.active:
		return null
	var p: Player = world.players.get(peer)
	if p == null or p.frozen or p.asleep or p.swimming:
		return null
	return p if not at.is_finite() or Together.where(p).distance_to(at) < reach else null


func _maker(id: int, peer: int) -> void:
	var tokens: Array = _keep[id].makers
	var token := Pets.owner_token(peer)
	if not token in tokens:
		tokens.append(token)
	var who := Net.name_of(peer).left(16)
	if not who in balls[id].names:
		balls[id].names.append(who)
	while balls[id].names.size() > 3:
		balls[id].names.pop_front()


func _tell(id: int) -> void:
	_ball_is.rpc(id, balls.get(id, {}))


@rpc("any_peer", "reliable", "call_local")
func _ask_scoop(at: Vector3) -> void:
	var peer := Net.sender()
	if not at.is_finite() or _who(peer, at) == null or not lies(at):
		if multiplayer.is_server():
			_paws_are.rpc_id(peer, peer, 0)
		return
	_paws_are.rpc(peer, HANDFULS)


@rpc("any_peer", "reliable", "call_local")
func _ask_drop() -> void:
	if multiplayer.is_server() and has_snow(Net.sender()):
		_paws_are.rpc(Net.sender(), 0)


@rpc("any_peer", "reliable", "call_local")
func _ask_roll(at: Vector3) -> void:
	var peer := Net.sender()
	if not at.is_finite() or _who(peer, at) == null or not has_snow(peer) or not on_ground(at):
		return
	var token := Pets.owner_token(peer)
	var own := balls.keys().filter(func(id: int) -> bool: return not SnowAnimal.built(balls[id]) and token in _keep[id].makers).size()
	if balls.size() >= BALLS_MOST or own >= EACH_MOST:
		_note.rpc_id(peer, "There are enough snowballs lying about")
		return
	_paws_are.rpc(peer, 0)
	var id := _next
	_next += 1
	balls[id] = _new_row(id, Vector3(at.x, world.terrain.height(at.x, at.z), at.z), FIRST_R, peer)
	_keep[id] = {"makers": [], "hat": "", "neck": "", "way": Vector2.ZERO}
	_maker(id, peer)
	_tell(id)


@rpc("any_peer", "reliable", "call_local")
func _ask_push(id: int) -> void:
	var peer := Net.sender()
	var row: Dictionary = balls.get(id, {})
	if row.is_empty() or _who(peer, row.at) == null or SnowAnimal.built(row) or int(row.by) != 0 or row.rolls:
		return
	if balls.values().any(func(other: Dictionary) -> bool: return int(other.by) == peer):
		return
	row.by = peer
	_maker(id, peer)
	_paws_are.rpc(peer, 0)
	_tell(id)


## Where the one who pushes it says it is.
@rpc("any_peer", "unreliable_ordered", "call_local")
func _push(id: int, at: Vector3) -> void:
	var peer := Net.sender()
	var row: Dictionary = balls.get(id, {})
	if not at.is_finite() or row.is_empty() or int(row.by) != peer:
		return
	var p := _who(peer, at, float(row.r) + 2.2)
	if p == null:
		return
	var moved := minf(((at - row.at) * Vector3(1, 0, 1)).length(), 1.2)
	at.y = clampf(at.y, minf(world.terrain.height(at.x, at.z), Together.where(p).y) - 0.3, Together.where(p).y + 1.0)
	if lies(at):
		row.r = minf(MOST_R, float(row.r) + moved * GROWS)
	row.at = at
	_rolled.rpc(id, at, row.r)


@rpc("any_peer", "reliable", "call_local")
func _ask_leave(id: int, at: Vector3) -> void:
	var peer := Net.sender()
	var row: Dictionary = balls.get(id, {})
	if not multiplayer.is_server() or row.is_empty() or int(row.by) != peer:
		return
	var p: Player = world.players.get(peer)
	if at.is_finite() and p != null and at.distance_to(row.at) < 1.5:
		row.at = Vector3(at.x, clampf(at.y, row.at.y - 1.0, row.at.y + 1.0), at.z)
	_let_be(row)


## Nobody pushes it any more. On a slope it goes on by itself.
func _let_be(row: Dictionary) -> void:
	row.by = 0
	_keep[row.id].way = Vector2.ZERO
	row.rolls = _downhill(row.at).length() > 0.26 and absf(row.at.y - world.terrain.height(row.at.x, row.at.z)) < 0.25
	_tell(row.id)


func _downhill(at: Vector3) -> Vector2:
	var t := world.terrain
	return Vector2(t.height(at.x - 0.8, at.z) - t.height(at.x + 0.8, at.z), t.height(at.x, at.z - 0.8) - t.height(at.x, at.z + 0.8)) / 1.6


func _roll_by_themselves(delta: float) -> void:
	for id: int in balls:
		var row: Dictionary = balls[id]
		if not row.rolls:
			continue
		var way: Vector2 = _keep[id].way
		var at: Vector3 = row.at
		way += _downhill(at) * 6.0 * delta
		way = way.move_toward(Vector2.ZERO, (0.9 if lies(at) else 2.4) * delta).limit_length(6.5)
		var go := Vector3(way.x, 0, way.y) * delta
		var free := _clear(at, go, row.r)
		var next := at + go * free
		next.y = world.terrain.height(next.x, next.z)
		if lies(next):
			row.r = minf(MOST_R, float(row.r) + go.length() * free * GROWS)
		row.at = next
		_keep[id].way = way
		var stops := free < 0.98 or way.length() < 0.25 and _downhill(next).length() < 0.24 or next.y < 0.35
		# In front of somebody it stops too. Nobody is rolled over.
		for p: Player in world.players.values():
			var to := (Together.where(p) - next) * Vector3(1, 0, 1)
			stops = stops or to.length() < float(row.r) + 0.55 and to.dot(go) > 0.0 and absf(Together.where(p).y - next.y) < 1.4
		if stops:
			row.rolls = false
			_tell(id)
		elif Engine.get_physics_frames() % 4 == 0:
			_rolled.rpc(id, next, row.r)


@rpc("any_peer", "reliable", "call_local")
func _ask_stack(id: int, other: int) -> void:
	var peer := Net.sender()
	var a: Dictionary = balls.get(id, {})
	var c: Dictionary = balls.get(other, {})
	if a.is_empty() or c.is_empty() or id == other or _who(peer, a.at) == null or SnowAnimal.built(a) or SnowAnimal.built(c) or int(a.by) not in [0, peer] or int(c.by) != 0 \
			or (a.at as Vector3).distance_to(c.at) > float(a.r) + float(c.r) + 1.0:
		return
	# The smaller one goes on top, whichever you were pushing.
	var low: Dictionary = c if float(c.r) >= float(a.r) else a
	var top: Dictionary = a if low == c else c
	if float(low.r) < BODY_LEAST or float(top.r) < HEAD_LEAST:
		_note.rpc_id(peer, "Roll them a bit bigger first")
		return
	for id_: int in [top.id, low.id]:
		_maker(id_, peer)
	for who: String in top.names:
		if not who in low.names:
			low.names.push_front(who)
	while low.names.size() > 3:
		low.names.pop_front()
	for token: String in _keep[top.id].makers:
		if not token in _keep[low.id].makers:
			_keep[low.id].makers.append(token)
	low.by = 0
	low.rolls = false
	low.head = clampf(float(top.r), HEAD_LEAST, float(low.r) * 0.88)
	var to := Together.where(world.players[peer]) - low.at as Vector3
	low.yaw = atan2(-to.x, -to.z)
	balls.erase(top.id)
	_keep.erase(top.id)
	_ball_is.rpc(top.id, {})
	_tell(low.id)
	_made.rpc(low.id, peer)


@rpc("any_peer", "reliable", "call_local")
func _ask_add(id: int, what: String) -> void:
	var peer := Net.sender()
	if not multiplayer.is_server():
		return
	var row: Dictionary = balls.get(id, {})
	var fine := not row.is_empty() and _who(peer, row.at) != null and SnowAnimal.built(row) and melting() <= SnowAnimal.LEANS
	if what == "ears":
		if fine and has_snow(peer):
			row.ears = (int(row.ears) + 1) % SnowLooks.EARS.size()
			_paws_are.rpc(peer, paws[peer] - 1)
			_tell(id)
			_patted.rpc(id, 1.0)
		return
	if not COSTS.has(what):
		return
	if not fine or row[what]:
		_keep_it.rpc_id(peer, COSTS[what])
		return
	row[what] = true
	_tell(id)
	_patted.rpc(id, 1.2)


@rpc("any_peer", "reliable", "call_local")
func _ask_lend(id: int, slot: String) -> void:
	var peer := Net.sender()
	var row: Dictionary = balls.get(id, {})
	if row.is_empty() or not slot in SLOTS or _who(peer, row.at) == null or not SnowAnimal.built(row) or not (row[slot] as Array).is_empty() or melting() > SnowAnimal.LEANS:
		return
	# What they wear, as everybody sees it.
	var worn: Variant = Net.character_of(Net.roster.get(peer, {})).wear.get(slot)
	if worn is not Array:
		return
	row[slot] = [worn[0], worn[1], Net.name_of(peer).left(16)]
	_keep[id][slot] = Pets.owner_token(peer)
	_tell(id)
	_patted.rpc(id, 0.8)
	_lent.rpc_id(peer, slot, worn[0])


@rpc("any_peer", "reliable", "call_local")
func _ask_back(id: int, slot: String) -> void:
	var peer := Net.sender()
	var row: Dictionary = balls.get(id, {})
	if row.is_empty() or not slot in SLOTS or _who(peer, row.at) == null or (row[slot] as Array).is_empty() or _keep[id][slot] != Pets.owner_token(peer):
		return
	_goes_home.rpc_id(peer, slot, row[slot][0], row[slot][1], "")
	row[slot] = []
	_keep[id][slot] = ""
	_tell(id)


## Whoever comes by may take the carrot and the sticks when it has melted.
@rpc("any_peer", "reliable", "call_local")
func _ask_rest(id: int) -> void:
	var peer := Net.sender()
	var row: Dictionary = balls.get(id, {})
	if row.is_empty() or _who(peer, row.at) == null or melting() < SnowAnimal.FLAT:
		return
	var left := _left_over(row)
	if left.is_empty():
		return
	for part: String in COSTS:
		row[part] = false
	_keep_it.rpc_id(peer, left)
	_tell(id)


## Whoever made it, or the host, takes it apart. Everything goes back to where it's from.
@rpc("any_peer", "reliable", "call_local")
func _ask_apart(id: int) -> void:
	var peer := Net.sender()
	var row: Dictionary = balls.get(id, {})
	if row.is_empty() or _who(peer, row.at) == null or not SnowAnimal.built(row) or not Pets.owner_token(peer) in _keep[id].makers and peer != 1:
		return
	var left := _left_over(row)
	if not left.is_empty():
		_keep_it.rpc_id(peer, left)
	_clothes_home(row, "")
	balls.erase(id)
	_keep.erase(id)
	_ball_is.rpc(id, {})
	_fell_apart.rpc(row.at, row.r)


## Hats and scarves were never out of anybody's wardrobe, so nothing can get lost. Whoever plays is
## told, and has it on again if nothing else is there.
func _clothes_home(row: Dictionary, why: String) -> void:
	for slot: String in SLOTS:
		if (row[slot] as Array).is_empty():
			continue
		for peer: int in Net.roster:
			if Pets.owner_token(peer) == _keep[row.id][slot]:
				_goes_home.rpc_id(peer, slot, row[slot][0], row[slot][1], why)


func _sweep() -> void:
	for id: int in balls.keys():
		var row: Dictionary = balls[id]
		if int(row.by) != 0:
			var p: Player = world.players.get(int(row.by))
			if p == null or p.frozen or p.asleep or p.swimming or Together.where(p).distance_to(row.at) > float(row.r) + 3.0:
				_let_be(row)
		var bare := not SnowAnimal.built(row)
		if swept() or _melted >= SnowAnimal.FLAT and (bare or _left_over(row).is_empty() and (row.hat as Array).is_empty() and (row.neck as Array).is_empty()):
			_clothes_home(row, SnowLooks.title(row))
			balls.erase(id)
			_keep.erase(id)
			_ball_is.rpc(id, {})


# ------------------------------------------------------------------ snowballs, on the host

@rpc("any_peer", "reliable", "call_local")
func _ask_throw(eye: Vector3, yaw: float, pitch: float) -> void:
	var peer := Net.sender()
	if not eye.is_finite() or not is_finite(yaw) or not is_finite(pitch) or not has_snow(peer) or _soon(peer, EVERY * 0.8):
		return
	var p: Player = world.players.get(peer)
	if not multiplayer.is_server() or p == null or p.frozen or p.asleep or p.swimming or eye.distance_to(Together.where(p) + Vector3.UP * Player.EYE) > 2.5:
		return
	_paws_are.rpc(peer, paws[peer] - 1)
	var turn := Basis(Vector3.UP, wrapf(yaw, -PI, PI))
	var look := turn * Basis(Vector3.RIGHT, clampf(pitch, -1.5, 1.5)) * Vector3.FORWARD
	throw(peer, eye + turn * Vector3(0.24, -0.16, -0.35), look * SPEED + Vector3.UP * 1.3)


## Works out where it ends and tells everybody. `who` is a player, or a neighbour below zero.
func throw(who: int, from: Vector3, way: Vector3) -> void:
	var end := land(who, from, way)
	_thrown.rpc(who, from, way, Clock.now, end.t, end.what, end.whom, end.at, end.up)
	if end.what == HIT_FOLK:
		folk.hit(end.whom, who, end.t)


## {t, what, whom, at, up}
func land(who: int, from: Vector3, way: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var people: Array = []             # [what, id, foot, how high]
	for p: Player in world.players.values():
		if p.id != who and not p.asleep and not p.frozen:
			people.append([HIT_PLAYER if may(who, p.id) else HIT_NOT_THEM, p.id, Together.where(p), 0.95 if p.sitting else 1.35])
	for row: Array in folk.around(from, SPEED * FLIES + 4.0):
		if row[0] != who:
			people.append([HIT_FOLK, row[0], row[1], 1.1])
	var at := from
	var t := 0.0
	const STEP := 1.0 / 40.0
	while t < FLIES:
		var next := at_time(from, way, t + STEP)
		for row: Array in people:
			var foot: Vector3 = row[2]
			var near := Geometry3D.get_closest_points_between_segments(at, next, foot + Vector3.UP * 0.25, foot + Vector3.UP * float(row[3]))
			var wide := 1.15 if row[0] == HIT_NOT_THEM else 0.46
			if near[0].distance_to(near[1]) < wide:
				var out := (near[0] - near[1]).normalized()
				return {"t": t + STEP * 0.5, "what": row[0], "whom": row[1], "at": near[0] if row[0] == HIT_NOT_THEM else near[1] + out * 0.38, "up": out}
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, next, World.SOLID))
		if not hit.is_empty():
			var on: int = hit.collider.get_meta("snow", 0) if hit.collider is Node else 0
			return {"t": t + STEP * 0.5, "what": HIT_THING, "whom": on, "at": hit.position, "up": hit.normal}
		if next.y < 0.0 and world.base.is_wet(next):
			return {"t": t + STEP, "what": HIT_NOTHING, "whom": 0, "at": Vector3(next.x, 0, next.z), "up": Vector3.UP}
		at = next
		t += STEP
	return {"t": FLIES, "what": HIT_NOTHING, "whom": 0, "at": at, "up": Vector3.UP}


static func at_time(from: Vector3, way: Vector3, t: float) -> Vector3:
	return from + way * t + Vector3.DOWN * 0.5 * FALLS * t * t


## How to throw from here so that it comes down there.
static func aimed(from: Vector3, to: Vector3) -> Vector3:
	var t := clampf(from.distance_to(to) / 10.5, 0.30, 1.6)
	return (to - from) / t + Vector3.UP * 0.5 * FALLS * t


# ------------------------------------------------------------------ everybody hears

@rpc("authority", "reliable", "call_local")
func _paws_are(peer: int, n: int) -> void:
	var before := int(paws.get(peer, 0))
	if n > 0:
		paws[peer] = clampi(n, 0, HANDFULS)
	else:
		paws.erase(peer)
	var me := world.me
	var p: Player = world.players.get(peer)
	if p == null:
		return
	if n > before and not Net.dedicated:
		Sfx.play_at("snow_pick", p.global_position + Vector3.UP * 0.3, -6.0, randf_range(0.95, 1.08), 22.0)
		fx.puff(p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0.12, -0.75), 7, Vector3.UP * 0.8, 0.9, 0.030)
	if me != null and peer == me.id and n <= 0 and before > 0 and _mine == 0:
		me.take_up_again()


@rpc("authority", "reliable", "call_local")
func _ball_is(id: int, row: Dictionary) -> void:
	if row.is_empty():
		balls.erase(id)
		if views.has(id):
			views[id].queue_free()
			views.erase(id)
		if id == _mine:
			_mine = 0
			if world.me != null:
				world.me.take_up_again()
		return
	if not world.hosting or not balls.has(id):
		balls[id] = row
	var view: SnowAnimal = views.get(id)
	if view == null:
		view = SnowAnimal.new()
		view.id = id
		view.position = row.at
		add_child(view)
		views[id] = view
	if absf(row.at.y - world.terrain.height(row.at.x, row.at.z)) < 0.2:
		view.ground = world.terrain.lean(row.at.x, row.at.z, maxf(0.25, float(row.r)))
	view.dress(balls[id])
	view.melt(melting())
	var me := world.me
	if me == null:
		return
	if int(row.by) == me.id and _mine != id:
		_mine = id
		_at = row.at
		_hot = Save.hot
		me.rest_paws()
	elif int(row.by) != me.id and _mine == id:
		_mine = 0
		me.take_up_again()


@rpc("authority", "unreliable_ordered", "call_local")
func _rolled(id: int, at: Vector3, r: float) -> void:
	var row: Dictionary = balls.get(id, {})
	if row.is_empty() or not at.is_finite():
		return
	if not world.hosting:
		row.r = r
		row.at = at


@rpc("authority", "reliable", "call_local")
func _made(id: int, peer: int) -> void:
	if Net.dedicated or not balls.has(id):
		return
	var row: Dictionary = balls[id]
	Sfx.play_at("snow_pat", row.at, -3.0, 0.8, 26.0)
	fx.puff((row.at as Vector3) + Vector3.UP * SnowAnimal.neck_at(row), 16, Vector3.UP * 0.6, 1.4, 0.035)
	if world.me != null and peer == world.me.id:
		Save.tally_up("snow_animals")
		world.together.noted.emit("Now ears, a nose and a hat")


@rpc("authority", "reliable", "call_local")
func _patted(id: int, pitch: float) -> void:
	if Net.dedicated or not balls.has(id):
		return
	var row: Dictionary = balls[id]
	Sfx.play_at("snow_pat", row.at, -5.0, pitch, 24.0)
	fx.puff((row.at as Vector3) + Vector3.UP * SnowAnimal.head_at(row), 7, Vector3.UP * 0.5, 0.9, 0.028)


@rpc("authority", "reliable", "call_local")
func _fell_apart(at: Vector3, r: float) -> void:
	if Net.dedicated:
		return
	Sfx.play_at("snow_puff", at, -3.0, 0.75, 26.0)
	fx.puff(at + Vector3.UP * r, 40, Vector3.UP * 0.7, 2.2, 0.075)


@rpc("authority", "reliable", "call_local")
func _keep_it(items: Dictionary) -> void:
	Save.give(items)
	Sfx.play("pickup", -8.0)


@rpc("authority", "reliable", "call_local")
func _note(line: String) -> void:
	world.together.noted.emit(line)


## The snow animal has it now, so it's off our own head.
@rpc("authority", "reliable", "call_local")
func _lent(slot: String, id: String) -> void:
	var worn: Variant = Save.look_of_me.wear.get(slot)
	if worn is not Array or worn[0] != id:
		return
	var look: Dictionary = Save.look_of_me.duplicate(true)
	look.wear.erase(slot)
	Save.set_look(look)
	world.together.noted.emit("It keeps your %s until spring" % _cloth(worn))


@rpc("authority", "reliable", "call_local")
func _goes_home(slot: String, id: String, dye: int, melted: String) -> void:
	if not slot in SLOTS or not Save.can_wear(id):
		return
	var name_ := _cloth([id])
	if not Save.look_of_me.wear.has(slot):
		var look: Dictionary = Save.look_of_me.duplicate(true)
		look.wear[slot] = [id, dye]
		Save.set_look(look)
	Sfx.play("pickup", -8.0, 0.9)
	world.together.noted.emit("The %s has melted. Your %s is back" % [melted, name_] if melted else "Your %s is back" % name_)


@rpc("authority", "reliable", "call_local")
func _thrown(who: int, from: Vector3, way: Vector3, began: float, ends: float, what: int, whom: int, at: Vector3, up: Vector3) -> void:
	_swing[who] = Clock.now
	if world.me != null and who == world.me.id:
		world.me.swing()
		Sfx.play("cast", -13.0, 1.45)
		Save.tally_up("snowballs")
	elif not Net.dedicated:
		Sfx.play_at("cast", from, -12.0, 1.45, 18.0)
	if Net.dedicated or world.me == null or world.me.global_position.distance_to(from) > 90.0:
		return
	var node := MeshInstance3D.new()
	node.mesh = SnowLooks.handful()
	node.material_override = SnowLooks.skin()
	node.position = from
	add_child(node)
	_flying.append([who, from, way, began, ends, what, whom, at, up, node])


# ------------------------------------------------------------------ what it looks like

func pose(delta: float) -> void:
	for row: Array in _flying.duplicate():
		var t := Clock.now - float(row[3])
		var node: MeshInstance3D = row[9]
		if t >= float(row[4]) or t < -1.0:
			node.queue_free()
			_flying.erase(row)
			_lands(row)
			continue
		node.global_position = at_time(row[1], row[2], maxf(t, 0.0))
		node.rotation = Vector3(t * 9.0, t * 4.0, 0)
	for id: int in views:
		_show_ball(views[id], delta)
	_show_paws()
	folk.pose(delta)
	sleds.pose(delta)


func _show_ball(view: SnowAnimal, delta: float) -> void:
	view.melt(_melted)
	var row := view.row
	if int(row.by) == 0 and not row.rolls:
		if view.position.distance_squared_to(row.at) > 0.0001:
			view.position = view.position.lerp(row.at, 1.0 - exp(-12.0 * delta))
		return
	var goal: Vector3 = _at if view.id == _mine else row.at
	var before := view.position
	view.position = view.position.lerp(goal, 1.0 - exp(-(24.0 if view.id == _mine else 13.0) * delta)) if before.distance_to(goal) < 3.0 else goal
	var go := (view.position - before) * Vector3(1, 0, 1)
	var r := float(row.r)
	if go.length() > 0.0005:
		view.turn = (Basis(go.normalized().cross(Vector3.DOWN).normalized(), go.length() / r) * view.turn).orthonormalized()
	view._body.position.y = r * 0.92
	view._body.basis = view.turn.scaled_local(Vector3.ONE * r)
	var went := float(view.get_meta("went", 0.0)) + go.length()
	if went > 0.24:
		went = 0.0
		fx.groove(view.position, go, Vector2(maxf(0.16, r * 1.15), 0.62), 0.85)
		if randf() < 0.5:
			fx.puff(view.position + go.normalized() * r * 0.4 + Vector3.UP * 0.05, 2, go.normalized() * 0.5 + Vector3.UP * 0.5, 0.6, 0.028)
	view.set_meta("went", went)


func _lands(row: Array) -> void:
	var at: Vector3 = row[7]
	var up: Vector3 = row[8]
	var what: int = row[5]
	if Clock.now - float(row[3]) > float(row[4]) + 1.5:
		return                                    # we only just came
	if what == HIT_NOTHING:
		if at.y <= 0.05:
			Sfx.play_at("plop", at, -16.0, 1.6, 22.0)
		return
	Sfx.play_at("snow_puff", at, -5.0 if what != HIT_NOT_THEM else -14.0, randf_range(0.92, 1.12), 32.0)
	fx.puff(at, 18, up * 1.1, 1.9, 0.040)
	match what:
		HIT_THING:
			var on: SnowAnimal = views.get(row[6])
			if on == null and up.length() > 0.5:
				fx.mark(at, up, Vector3.UP if absf(up.y) < 0.8 else Vector3.RIGHT, Vector2(0.42, 0.42), 2, 0.9)
		HIT_PLAYER:
			var p: Player = world.players.get(row[6])
			if p == null:
				return
			fx.dab(p._critter, at)
			if p.local:
				fx.dab(p._shadow, at)
				if at.y > p.global_position.y + 0.85:
					fx.in_our_eyes(p.camera)
				if Settings.now.captions:
					Sfx.captioned.emit("a soft thud of snow")
		HIT_FOLK:
			fx.dab(folk.body(row[6]), at)


## Snow in the paw: our own at the edge of the view, the others' on their paw.
func _show_paws() -> void:
	for peer: int in _held.keys():
		if not has_snow(peer) or not world.players.has(peer) or not is_instance_valid(_held[peer]):
			if is_instance_valid(_held[peer]):
				_held[peer].queue_free()
			_held.erase(peer)
	for peer: int in paws:
		var p: Player = world.players.get(peer)
		if p == null:
			continue
		if not _held.has(peer):
			var node := MeshInstance3D.new()
			node.mesh = SnowLooks.handful()
			node.material_override = SnowLooks.skin()
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if p.local:
				node.layers = RodModel.HELD_LAYER
				p._grip.add_child(node)
			else:
				p._critter.hand.add_child(node)
				node.position = Vector3(0, 0.07, -0.03)
				node.scale = Vector3.ONE * 1.35
			_held[peer] = node
		var mine: MeshInstance3D = _held[peer]
		if p.local:
			mine.visible = not Controls.clean
			mine.transform = Transform3D(Basis.from_scale(Vector3.ONE * (0.95 + 0.10 * int(paws[peer]))), _own_paw() + Vector3(-0.015, 0.075, -0.045))


func _own_paw() -> Vector3:
	var t := Clock.now - float(_swing.get(Net.my_id(), -9.0))
	var s := sin(clampf(t / 0.30, 0.0, 1.0) * PI) if t >= 0.0 else 0.0
	return Vector3(0.27, -0.27, -0.60) + Vector3(-0.10, 0.12, -0.22) * s


## The tool in the paw is hidden while there's snow in it.
func draws(p: Player) -> bool:
	return has_snow(p.id) or balls.values().any(func(row: Dictionary) -> bool: return int(row.by) == p.id)


func paws_at(who: Player, want: Array[Vector3], sure: Array) -> void:
	if has_snow(who.id):
		want[1] = _own_paw()
		sure[1] = true
	if _mine != 0 and views.has(_mine):
		var view: SnowAnimal = views[_mine]
		var r := float(view.row.r)
		var turn := Basis(Vector3.UP, who.yaw)
		var middle := view.global_position + Vector3.UP * r
		var push := sin(_stroke(view)) * 0.05
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			var on := middle + turn * Vector3(s * minf(0.17, r * 0.7), maxf(0.10, r * 0.55) + push * s, r * 0.72)
			want[i] = who._paws.to_local(on).limit_length(0.92)
			sure[i] = true


static func _stroke(view: SnowAnimal) -> float:
	return view.position.x * 3.0 + view.position.z * 3.0


## Both arms of whoever pushes one. Their critter has moved already.
func arms() -> void:
	for id: int in balls:
		var row: Dictionary = balls[id]
		var p: Player = world.players.get(int(row.by))
		if p == null or not views.has(id):
			continue
		var r := float(row.r)
		var middle: Vector3 = views[id].global_position + Vector3.UP * r
		var c: Critter = p._shadow if p.local else p._critter
		var turn := Basis(Vector3.UP, p.yaw)
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			ClosePose.arm_to(c, i, middle + turn * Vector3(s * minf(0.20, r * 0.8), r * 0.45 + 0.03 * s * sin(_stroke(views[id])), r * 0.80), 1.0)
