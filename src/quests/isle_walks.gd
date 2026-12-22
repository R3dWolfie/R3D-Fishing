class_name IsleWalks
extends Node
## An islander walking with a player around their own island. The host plans from the
## player's steps; everybody plays the plan from the shared clock, like a neighbour's errand.

const STEP := 0.25
const ISLAND := 40.0              # how far from the middle of their island they'll go
const PACE := 1.45                # their usual walking pace, the same as their day
const LOST := 30.0
const LANDING := Vector3(0.7, Scenery.DECK, -52.0)   # where a visiting islander ties up

const COME := ["A walk. My legs were hoping you'd ask.", "Lead on. I know every stone, but show me anyway.",
	"I'll come. The work will still be there, sulking."]
const PART := ["Thank you for the walk. I'll get back to it.", "That was nice. Same again some time.",
	"I'll head back. Come and find me tomorrow."]
const AT_EDGE := ["This is as far as I go. Come back soon.", "I'll stop at the water. Wave from the boat."]
const BEDTIME := "Time I was in my bedroll. Good night."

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
	if actor.visiting.is_finite() or actor.schedule(Clock.now).job == 4:
		return false
	var at: Vector3 = actor.schedule(Clock.now).at
	walks[isle] = {"peer": p.id, "plan": NeighbourPose.still(at, NeighbourPose.FOLLOW, 0, isles.player_pos(p) - at),
		"home": false, "planned": -INF, "off": 0.0}
	_publish(isle, walks[isle].plan)
	_say.rpc(isle, COME[posmod(Clock.day() + isle, COME.size())])
	return true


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
	if not NeighbourPose.finished(plan) and absf(Clock.now - float(row.planned)) < 0.45:
		return
	var current: Dictionary = plan if int(plan.get("lead", 0)) == p.id else {}
	var next := lead.follow(p, at, 0, current, NeighbourPose.FOLLOW)
	if next.is_empty():
		return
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
