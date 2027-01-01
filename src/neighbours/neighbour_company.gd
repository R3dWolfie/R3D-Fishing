class_name NeighbourCompany
extends RefCounted
## Residents who notice you: once a day they come over to say hello, and they walk with
## you when you ask. Only the host decides; plans go out through Neighbours like any errand.

const MOST := 3                   # companions one player can have at a time
const HELLO_REACH := 13.0
const HELLO_STOP := 1.45
const HELLO_LINGER := 8.0         # seconds they stay turned to you after saying hello
const LOST := 34.0                # further away than this and they go back
const WAIT_OFF := 24.0            # seconds they wait where they can't follow
const REMARK_EVERY := 16.0
const SETTLE := 2.2               # seconds standing still before they remark on something
const REPLAN := 0.45              # seconds between new plans while they're still walking one
const HELLO_GAP := 25.0           # seconds between one neighbour's hello and the next, for each player

const COME := ["Where are we going?", "All right. Not too fast.", "Wait, I'll shut the door."]
const PART := ["I'm going home. My feet hurt.", "That was a good walk. Tomorrow again?",
	"I'll go back now. I think I left a pan on."]
const LOST_LINES := ["I can't get over there. I'll be at home.", "I'll wait at home. Bring something back."]
const BEDTIME := "It's getting late. I'll row home."
const HOME_LINE := "Is this where you sleep? It's warm."
## Things they notice on a walk, when they have nothing of their own to say about them.
const REMARKS := {
	"campfire": "Who's got the marshmallows? I'll hold the stick.",
	"fireplace": "Can I put my socks by that fireplace?",
	"aquarium": "That fish is looking at my hat.",
	"planter": "You've watered this. Did you do that corner?",
	"flower_bed": "Can I pick one? Just the bent one.",
	"bench": "A bench. I'll sit for a minute. You go on.",
	"porch_swing": "Does that swing hold two?",
	"lamp": "That's a good lamp. Mine smokes.",
	"bed": "Is that bed taken? I'm only asking.",
	"duck_house": "The ducks have a better roof than I had.",
	"stove": "What's cooking? Is it for anybody?",
	"compost_bin": "Can I throw this in there? It's an apple core. It's an old one.",
	"grow_shelf": "Those tomatoes have their own lamp. I shared mine with two brothers.",
	"clam_light": "Is it alive? It's got a light on.",
	"well": "Is it deep? I dropped a stone in. I'm still listening.",
	"cove_picnic": "There are four places at that table. Where's the food?",
	"deck_bed": "A bed outside. What do you do when it rains?",
	"flower_rail": "Flowers on the railing. I was going to lean there.",
	"rod_holder": "So it holds the rod for you. Can it hold a sandwich?",
	"bait_hut": "It smells in there. Do the fish like that?",
	"flag_post": "The flag says west. I'd better take my washing in.",
}

var neighbours: Neighbours
var lead := NeighbourLead.new()
var walking := {}                 # resident id: {"peer", "since", "said", "remark", "off", "still"}
var greeting := {}                # resident id: {"peer", "tries"}
var _greeted := {}                # "id:peer": day
var _last_hello := {}             # peer: Clock.now of the last hello
var _look := 0.0


func setup(n: Neighbours) -> void:
	neighbours = n
	lead.world = n.world
	lead.walk = n.walk


func reset() -> void:
	walking.clear()
	greeting.clear()
	_greeted.clear()
	_last_hello.clear()
	lead.reset()


func busy(id: int) -> bool:
	return walking.has(id) or greeting.has(id) or neighbours.world.cafe.staff.busy(id) or neighbours.world.hired.busy(id) or neighbours.world.print_shop.holds(id) or neighbours.world.base.stand.buyers.holds(id) or neighbours.world.bay.folk.holds(id)      # at work, out for a meal, or down at the pier


func with(peer: int) -> Array[int]:
	var out: Array[int] = []
	for id: int in walking:
		if int(walking[id].peer) == peer:
			out.append(id)
	out.sort_custom(func(a: int, b: int) -> bool: return float(walking[a].since) < float(walking[b].since))
	return out


## Whether this resident would come along with this player right now.
func can_come(id: int, peer: int) -> bool:
	var record: Dictionary = neighbours.homes.get(id, {})
	if record.is_empty() or record.leaving or walking.has(id) or with(peer).size() >= MOST or neighbours.world.cafe.staff.busy(id) or neighbours.world.hired.busy(id) or neighbours.world.print_shop.holds(id):
		return false
	var job: String = NeighbourPose.read(record.plan).job
	return job not in [NeighbourPose.SLEEP, NeighbourPose.BOAT, NeighbourPose.ARRIVE, NeighbourPose.LEAVE] \
		and record.phase not in ["rowing", "arriving", "sleep", "to_boat", "rowing_home", "home"]


func come_along(id: int, p: Player) -> bool:
	if p == null or not can_come(id, p.id):
		return false
	greeting.erase(id)
	neighbours.world.bay.folk.let_go(id)
	walking[id] = {"peer": p.id, "since": Clock.now, "said": {}, "remark": Clock.now, "off": 0.0, "still": INF, "planned": -INF, "fresh": true, "nose": NeighbourLead.PATIENCE}
	var record: Dictionary = neighbours.homes[id]
	record.chat_until = (Clock.now + NeighbourLead.FIRST_WORDS) / Clock.DAY
	record.phase = ""
	lead.track(p)
	_keep_up(id, 0.0)
	return true


func send_home(id: int, words := "") -> void:
	walking.erase(id)
	greeting.erase(id)
	var record: Dictionary = neighbours.homes.get(id, {})
	if record.is_empty():
		return
	record.phase = ""
	record.erase("chat_until")
	if not words.is_empty():
		neighbours._greet.rpc(id, words)


func forget(peer: int) -> void:
	for id: int in walking.keys():
		if int(walking[id].peer) == peer:
			send_home(id)
	for id: int in greeting.keys():
		if int(greeting[id].peer) == peer:
			send_home(id)
	lead.forget(peer)


## Host, every neighbour tick.
func tick(delta: float) -> void:
	for id: int in walking.keys():
		_keep_up(id, delta)
	for id: int in greeting.keys():
		_approach(id)
	_look -= delta
	if _look <= 0.0:
		_look = 0.9
		_notice()


func _keep_up(id: int, delta: float) -> void:
	var row: Dictionary = walking[id]
	var record: Dictionary = neighbours.homes.get(id, {})
	var p: Player = neighbours.world.players.get(int(row.peer))
	if record.is_empty() or record.leaving or p == null or p.frozen:
		send_home(id)
		return
	if p.asleep or neighbours._stage(neighbours.home_room(record)) == "sleep":
		send_home(id, BEDTIME)
		return
	lead.track(p)
	var plan: Dictionary = record.plan
	var at: Vector3 = NeighbourPose.read(plan).at
	if at.distance_to(neighbours.world.isles.player_pos(p)) > LOST:
		send_home(id, LOST_LINES[posmod(id, LOST_LINES.size())])
		return
	if Clock.now / Clock.DAY < float(record.get("chat_until", 0.0)) and neighbours.world.isles.player_pos(p).distance_to(at) < NeighbourLead.GAP + 1.2 \
			or lead.making_way(plan, at, p):
		return
	# Having said yes they stand right in front of you: first round to your side.
	var next := lead.give_way(p, at, row, NeighbourPose.FOLLOW, NeighbourLead.GAP + 1.2 if row.has("fresh") else NeighbourLead.ROOM)
	if next.is_empty() and not NeighbourPose.finished(plan) and absf(Clock.now - float(row.planned)) < REPLAN:
		return
	var current: Dictionary = plan if int(plan.get("lead", 0)) == p.id else {}
	if next.is_empty():
		next = lead.follow(p, at, with(p.id).find(id), current, NeighbourPose.FOLLOW)
	if not next.is_empty():
		row.erase("fresh")
		next.lead = p.id
		row.off = 0.0
		row.still = INF
		row.planned = Clock.now
		neighbours._set_plan(id, next)
		return
	if not NeighbourPose.finished(plan):
		return
	row.still = minf(float(row.still), Clock.now)
	# Sitting down is fine: they wait beside you. A boat or the sea is somewhere they can't follow.
	if not lead.footing(p).is_finite() and not p.sitting or at.distance_to(neighbours.world.isles.player_pos(p)) > 6.0:
		row.off = float(row.off) + delta
		if row.off > WAIT_OFF:
			send_home(id, LOST_LINES[posmod(id + 1, LOST_LINES.size())])
		return
	if Clock.now - float(row.still) > SETTLE and Clock.now - float(row.remark) > REMARK_EVERY:
		var words := _remark(id, record, row, neighbours.world.isles.player_pos(p))
		row.remark = Clock.now
		if not words.is_empty():
			neighbours._greet.rpc(id, words)


## Something about where you've stopped, said once per walk.
func _remark(id: int, record: Dictionary, row: Dictionary, near: Vector3) -> String:
	var said: Dictionary = row.said
	var room := neighbours.home_room(record)
	var at: Vector3 = NeighbourPose.read(record.plan).at
	if room.why.is_empty() and room.cells.has(NeighbourRoom.cell_at(at)) and not said.has("home"):
		said.home = true
		return HOME_LINE
	var mine: Dictionary = NeighbourWords.LINES.get(record.who, {})
	var best := ""
	var gap := 4.8 ** 2
	for kind: String in REMARKS:
		if said.has(kind):
			continue
		for p: Base.Piece in neighbours.rooms.kinds.get(kind, []):
			var d := p.at().distance_squared_to(near)
			if d < gap:
				gap = d
				best = kind
	if best.is_empty():
		return ""
	said[best] = true
	return NeighbourWords.line(record.who, best, "", id) if mine.has(best) else String(REMARKS[best])


## Once a day each resident walks over to each player who comes near.
func _notice() -> void:
	var day := Clock.day()
	for id: int in neighbours.homes:
		if busy(id):
			continue
		var record: Dictionary = neighbours.homes[id]
		var pose := NeighbourPose.read(record.plan)
		if record.leaving or pose.moving or record.phase in ["", "rowing", "arriving", "waiting", "rain", "sleep", "to_boat", "rowing_home", "home"] \
			or pose.job in [NeighbourPose.SLEEP, NeighbourPose.FISH, NeighbourPose.BOAT, NeighbourPose.WATER] \
			or Clock.now / Clock.DAY < float(record.get("chat_until", 0.0)):
			continue
		var at: Vector3 = pose.at
		for p: Player in neighbours.world.players.values():
			var key := "%d:%d" % [id, p.id]
			if int(_greeted.get(key, 0)) == day or p.asleep or p.frozen or with(p.id).size() >= MOST \
				or Clock.now - float(_last_hello.get(p.id, -INF)) < HELLO_GAP:
				continue
			var foot := lead.footing(p)
			if not foot.is_finite() or foot.distance_to(at) > HELLO_REACH or absf(foot.y - at.y) > 2.0:
				continue
			_greeted[key] = day
			_last_hello[p.id] = Clock.now
			if foot.distance_to(at) < HELLO_STOP + 1.2:
				_hello(id, record, at, foot)
				return
			var route := neighbours.walk.route(at, foot)
			if route.is_empty():
				continue
			route = NeighbourLead.short_of(route, HELLO_STOP)
			var points: PackedVector3Array = route.points
			var plan := NeighbourPose.make(route, NeighbourPose.FOLLOW, 0, (foot - points[-1]).slide(Vector3.UP))
			plan.lead = p.id
			greeting[id] = {"peer": p.id, "tries": 0}
			record.phase = ""
			neighbours._set_plan(id, plan)
			# One at a time, so a whole street doesn't set off at once.
			return


func _approach(id: int) -> void:
	var row: Dictionary = greeting[id]
	var record: Dictionary = neighbours.homes.get(id, {})
	var p: Player = neighbours.world.players.get(int(row.peer))
	if record.is_empty() or record.leaving or p == null or p.asleep or p.frozen:
		send_home(id)
		return
	var plan: Dictionary = record.plan
	var at: Vector3 = NeighbourPose.read(plan).at
	var lead_at := neighbours.world.isles.player_pos(p)
	var points: PackedVector3Array = plan.points
	if lead_at.distance_to(points[-1]) > HELLO_STOP + 2.4:
		row.tries = int(row.tries) + 1
		var route := neighbours.walk.route(at, lead.footing(p)) if row.tries < 4 else {}
		if route.is_empty():
			send_home(id)
			return
		route = NeighbourLead.short_of(route, HELLO_STOP)
		var ends: PackedVector3Array = route.points
		var next := NeighbourPose.make(route, NeighbourPose.FOLLOW, 0, (lead_at - ends[-1]).slide(Vector3.UP))
		next.lead = p.id
		neighbours._set_plan(id, next)
		return
	if NeighbourPose.finished(plan):
		greeting.erase(id)
		_hello(id, record, at, lead_at)


func _hello(id: int, record: Dictionary, at: Vector3, to: Vector3) -> void:
	var part := Clock.part()
	var cue := "morning" if part < 0.19 else ("evening" if part > 0.53 else "day")
	record.phase = ""
	neighbours._set_plan(id, NeighbourPose.still(at, NeighbourPose.FOLLOW, 0, (to - at).slide(Vector3.UP)))
	record.chat_until = Clock.now / Clock.DAY + HELLO_LINGER / Clock.DAY
	neighbours._greet.rpc(id, NeighbourWords.line(record.who, cue, "", Clock.day()))
