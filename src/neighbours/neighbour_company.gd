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

const COME := ["Lead the way.", "I'll keep up. Mostly.", "Go on, I'm right behind you."]
const PART := ["I'll find my own way back. Thank you for the walk.", "That was a good walk. Same time tomorrow?",
	"I'll head back now. My feet know the way."]
const LOST_LINES := ["I can't follow you there. I'll be at home.", "I'll wait for you back home."]
const BEDTIME := "It's getting late. I'm off to bed."
const HOME_LINE := "My room. I still look at it twice every time."
## Things they notice on a walk, when they have nothing of their own to say about them.
const REMARKS := {
	"campfire": "A good fire is the best clock. Everybody turns up when it's lit.",
	"fireplace": "I could sit by that fireplace until it sits by me.",
	"aquarium": "I could watch those fish for an afternoon. I might.",
	"planter": "Somebody's been keeping this bed going. I can tell from the edges.",
	"flower_bed": "Those flowers have the best spot on the whole island.",
	"bench": "A bench with a view. I'll remember where this is.",
	"porch_swing": "A swing on a porch. You've thought of everything.",
	"lamp": "I found the lamp before I found the door. That's the right way round.",
	"bed": "That bed looks like it has heard a lot of good sleeps.",
	"duck_house": "The ducks have it better than most of us.",
	"stove": "Something good happens at that stove. I can tell from the pans.",
	"compost_bin": "A compost bin. The garden's savings account.",
	"grow_shelf": "Tomatoes with a lamp of their own. I had to share mine with two brothers.",
	"clam_light": "It leaves its light on for you. That's manners, for a clam.",
	"well": "A well. You can tell a place is staying when it has one of those.",
	"cove_picnic": "Four places at that table. I counted twice, in case one was for me.",
	"deck_bed": "A bed out in the open. I'd only close one eye, for the view.",
	"flower_rail": "Flowers on the railing. Now even the edge is a nice place to be.",
	"rod_holder": "So the rod does the waiting and you do the sitting. Clever.",
	"bait_hut": "I said hello to the little hut. The fish seem to like it better than I do.",
	"flag_post": "I check that flag every morning. It has never once been wrong about the wind.",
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
	return walking.has(id) or greeting.has(id) or neighbours.world.cafe.staff.busy(id)      # at work, or out for a meal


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
	if record.is_empty() or record.leaving or walking.has(id) or with(peer).size() >= MOST or neighbours.world.cafe.staff.busy(id):
		return false
	var job: String = NeighbourPose.read(record.plan).job
	return job not in [NeighbourPose.SLEEP, NeighbourPose.BOAT, NeighbourPose.ARRIVE, NeighbourPose.LEAVE] \
		and record.phase not in ["rowing", "arriving", "sleep"]


func come_along(id: int, p: Player) -> bool:
	if p == null or not can_come(id, p.id):
		return false
	greeting.erase(id)
	walking[id] = {"peer": p.id, "since": Clock.now, "said": {}, "remark": Clock.now, "off": 0.0, "still": INF, "planned": -INF}
	var record: Dictionary = neighbours.homes[id]
	record.erase("chat_until")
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
	if Clock.now / Clock.DAY < float(record.get("chat_until", 0.0)) and neighbours.world.isles.player_pos(p).distance_to(at) < 3.2:
		return
	if not NeighbourPose.finished(plan) and absf(Clock.now - float(row.planned)) < REPLAN:
		return
	var current: Dictionary = plan if int(plan.get("lead", 0)) == p.id else {}
	var next := lead.follow(p, at, with(p.id).find(id), current, NeighbourPose.FOLLOW)
	if not next.is_empty():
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
		if record.leaving or pose.moving or record.phase in ["", "rowing", "arriving", "waiting", "rain", "sleep"] \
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
