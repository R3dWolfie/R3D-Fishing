class_name IsleWalks
extends Node
## An islander walking with a player around their own island. The host plans from the
## player's steps; everybody plays the plan from the shared clock, like a neighbour's errand.

const STEP := 0.25
const ISLAND := 40.0              # how far from the middle of their island they'll go
const PACE := 1.45                # their usual walking pace, the same as their day
const LOST := 30.0
const READING := 9.0              # they stand still this long for every card you read
const SOON := 15.0                # and if their day has them leave this soon, they put it off
const LANDING := Vector3(0.7, Scenery.DECK, -52.0)   # where a visiting islander ties up

const COME := ["A walk? I'll get my boots. I've got them on.", "All right. Not up the hill, though.",
	"I'll come. I was only sweeping."]
const PART := ["I'm going back. There's a stone in my boot.", "Thanks. I'll go and see if I locked the door.",
	"I'll head back. I left the kettle on."]
const AT_EDGE := ["I'm not getting wet. I'll go home from here.", "I'll stop here. Is that boat safe?"]
const BEDTIME := "I'm off to bed. Good night."

var isles: Isles
var walks := {}                   # isle: {"peer", "plan", "home", "planned", "off"}
var _tick := 0.0


func reset() -> void:
	for isle: int in walks.keys():
		_publish(isle, {})
	walks.clear()


func walking_with(isle: int) -> int:
	return int(walks.get(isle, {}).get("peer", 0)) if not walks.get(isle, {}).get("home", false) else 0


func send_to(peer: int) -> void:
	for isle: int in walks:
		_plan.rpc_id(peer, isle, walks[isle].plan)


## Host: start walking with this player, if the islander is up and about.
func start(isle: int, p: Player) -> bool:
	if p == null or not isles.sites.has(isle) or walking_with(isle) != 0:
		return false
	var actor: IsleResident = isles.sites[isle].actor
	if actor.dining or actor.visiting.is_finite() or actor.schedule(Clock.now).job == 4:
		return false
	var at: Vector3 = actor.schedule(Clock.now).at
	walks[isle] = {"peer": p.id, "plan": NeighbourPose.still(at, NeighbourPose.FOLLOW, 0, isles.player_pos(p) - at),
		"home": false, "planned": -INF, "off": 0.0, "hold": Clock.now + NeighbourLead.FIRST_WORDS, "fresh": true, "nose": NeighbourLead.PATIENCE}
	walks[isle].plan.lead = p.id
	_publish(isle, walks[isle].plan)
	_say.rpc(isle, COME[posmod(Clock.day() + isle, COME.size())])
	return true


## Host: whoever is being talked to stands still for it, also when their day would have them walk off
## in the middle of a sentence. They go on with it once the talk is over.
func hold(isle: int, p: Player, seconds := READING) -> void:
	if walks.has(isle) and not walks[isle].home:
		walks[isle].hold = Clock.now + seconds
		return
	var actor: IsleResident = isles.sites[isle].actor
	if seconds <= 0.0 or p == null or actor.dining or actor.visiting.is_finite():
		return
	var day := actor.day_pose(Clock.now)
	if not walks.has(isle) and (day.move as Vector3).is_zero_approx() and actor.day_pose(Clock.now + SOON).job == day.job:
		return
	var at: Vector3 = actor.schedule(Clock.now).at
	walks[isle] = {"peer": 0, "plan": NeighbourPose.still(at, NeighbourPose.FOLLOW, 0, isles.player_pos(p) - at),
		"home": false, "hold": Clock.now + seconds, "talking": true}
	_publish(isle, walks[isle].plan)


## Host: they walk back to wherever their day has got to, then carry on with it.
func stop(isle: int, words := "") -> void:
	var row: Dictionary = walks.get(isle, {})
	if row.is_empty() or row.home:
		return
	var actor: IsleResident = isles.sites[isle].actor
	var at: Vector3 = NeighbourPose.read(row.plan).at
	# Aim for where the day will have them by the time they get there.
	var ahead := 0.0
	var to: Vector3 = actor.day_pose(Clock.now).at
	for i in 3:
		ahead = at.distance_to(to) / PACE
		to = actor.day_pose(Clock.now + ahead).at
	var plan := NeighbourPose.make({"points": PackedVector3Array([at, to]), "doors": {}}, NeighbourPose.FOLLOW, 0, to - at, PACE)
	row.home = true
	row.plan = plan
	_publish(isle, plan)
	if not words.is_empty():
		_say.rpc(isle, words)


## Host: a visitor comes up from the pier to where they'll wait, instead of appearing there.
func arrive(isle: int, to: Vector3) -> void:
	if walks.has(isle) or not to.is_finite():
		return
	var route := isles.world.neighbours.walk.route(LANDING, to)
	if route.is_empty():
		return
	var plan := NeighbourPose.make(route, NeighbourPose.FOLLOW, 0, Vector3.BACK, PACE)
	walks[isle] = {"peer": 0, "plan": plan, "home": true, "planned": Clock.now, "off": 0.0}
	_publish(isle, plan)


func _process(delta: float) -> void:
	if walks.is_empty() or not Net.active or not multiplayer.is_server():
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = STEP
	for isle: int in walks.keys():
		_keep_up(isle)


func _keep_up(isle: int) -> void:
	var row: Dictionary = walks[isle]
	var plan: Dictionary = row.plan
	isles.world.neighbours._plan_doors(plan, NeighbourPose.read(plan).at)
	if row.home:
		if NeighbourPose.finished(plan):
			walks.erase(isle)
			_publish(isle, {})
		return
	if row.has("talking"):
		if Clock.now > float(row.hold):
			stop(isle)
		return
	var site: IsleSite = isles.sites[isle]
	var p: Player = isles.world.players.get(int(row.peer))
	if p == null or p.frozen:
		stop(isle)
		return
	if p.asleep or site.actor.day_pose(Clock.now).job == 4:
		stop(isle, BEDTIME)
		return
	var lead: NeighbourLead = isles.world.neighbours.company.lead
	lead.track(p)
	var at: Vector3 = NeighbourPose.read(plan).at
	var you := isles.player_pos(p)
	var center := Vector3(site.center.x, 0, site.center.y)
	if at.distance_to(you) > LOST or not lead.footing(p).is_finite() and Vector2(you.x - center.x, you.z - center.z).length() > ISLAND - 6.0:
		row.off = float(row.off) + STEP
		if row.off > 3.0:
			stop(isle, AT_EDGE[posmod(Clock.day() + isle, AT_EDGE.size())])
		return
	row.off = 0.0
	if Clock.now < float(row.hold) and at.distance_to(you) < NeighbourLead.GAP + 1.2 or lead.making_way(plan, at, p):
		return
	# Having said yes they stand right in front of you: first round to your side.
	var next := lead.give_way(p, at, row, NeighbourPose.FOLLOW, NeighbourLead.GAP + 1.2 if row.has("fresh") else NeighbourLead.ROOM)
	if next.is_empty() and not NeighbourPose.finished(plan) and absf(Clock.now - float(row.planned)) < 0.45:
		return
	var current: Dictionary = plan if int(plan.get("lead", 0)) == p.id else {}
	if next.is_empty():
		next = lead.follow(p, at, 0, current, NeighbourPose.FOLLOW)
	if next.is_empty():
		return
	row.erase("fresh")
	var points: PackedVector3Array = next.points
	for point: Vector3 in points:
		if Vector2(point.x - center.x, point.z - center.z).length() > ISLAND:
			stop(isle, AT_EDGE[posmod(Clock.day() + isle, AT_EDGE.size())])
			return
	next.lead = p.id
	row.plan = next
	row.planned = Clock.now
	_publish(isle, next)


func _publish(isle: int, plan: Dictionary) -> void:
	_plan.rpc(isle, plan)


@rpc("authority", "reliable", "call_local")
func _plan(isle: int, plan: Dictionary) -> void:
	if isles.sites.has(isle):
		isles.sites[isle].actor.walk_plan = plan


@rpc("authority", "reliable", "call_local")
func _say(isle: int, words: String) -> void:
	var me := isles.world.me
	if isles.sites.has(isle) and me != null and me.global_position.distance_squared_to(isles.sites[isle].actor.position) < 16.0 ** 2:
		isles.sites[isle].actor.say(words)
