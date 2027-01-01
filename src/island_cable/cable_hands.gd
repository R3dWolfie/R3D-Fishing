class_name CableHands
extends RefCounted
## Paws on the cable house, on the drum that waits somewhere, and on the posts of the islands.

const LOOK := 0.93

var cable: IslandCable


func _looks_at(p: Player, at: Vector3, reach: float, tight := LOOK) -> bool:
	var to := at - p.eye()
	return to.length() < reach and (p.look_basis() * Vector3.FORWARD).dot(to.normalized()) > tight


## Out in the world, on foot, in the water and from a boat. True when it used the keys.
func world_hands(h: Hands) -> bool:
	var p := h.player
	if cable.house() == null or p.sitting and cable.world.shipyard.aboard(p.id) == null:
		return false
	var go := Controls.tapped("interact")
	var waits := cable.left_at()
	if waits.is_finite() and p.global_position.distance_squared_to(waits) < 49.0 and _looks_at(p, cable.view.drum_at() if cable.view.drum_at().is_finite() else waits, IslandCable.REACH + 0.6, 0.90):
		h.prompt = "E  Take the cable drum"
		if go:
			cable.ask("take")
		return true
	for isle: int in cable.world.isles.sites:
		var at := cable.post_at(isle)
		if p.global_position.distance_squared_to(at) > 64.0 or not _looks_at(p, at + Vector3.UP * 0.85, IslandCable.REACH + 0.4, 0.91):
			continue
		if cable.carrier() == p.id and isle in cable.waiting():
			h.prompt = "E  Plug in the cable"
			if go:
				cable.ask("plug", isle)
			return true
		if cable.world.shipyard.aboard(p.id) != null or not _looks_at(p, at + Vector3.UP * 0.85, 3.4, 0.975):
			return false                         # only words, so whatever else is there comes first
		h.prompt = CableWords.post(cable, isle)
		return true
	return false


## The house. True when it used the keys.
func piece(h: Hands, p: Base.Piece, go: bool) -> bool:
	if h.player.held == "hammer" and not go or h.player.held in ["brush", "bucket", "paper_roller"]:
		return false
	h.keys = ""
	var mine := CableData.in_tin(p, Cafe.my_key())
	var act := ""
	var says := "Cable house"
	var lay := CableData.lay(p)
	var who := cable.carrier()
	if mine > 0:
		act = "tin"
		says = "E  Take $%d from the tin" % mine
	elif CableData.rests(p) and p.data.owner != Cafe.my_key() and not cable.world.players.keys().any(func(peer: int) -> bool: return Net.name_of(peer).left(16) == p.data.owner_name):
		act = "mind"
		says = "E  Look after it while %s is away" % p.data.owner_name
	elif not lay.is_empty():
		if who in [0, h.player.id]:
			act = "back"
			says = "E  Put the drum back" if who == h.player.id else "E  Wind the cable in again"
		else:
			says = "%s has the drum" % Net.name_of(who)
	elif not cable.waiting().is_empty():
		act = "drum"
		says = "E  Take the cable drum"
	if mine <= 0 and act != "mind" and CableData.in_tin(p) > 0 and p.data.owner != Cafe.my_key():
		says += "    $%d for %s" % [CableData.in_tin(p), p.data.owner_name]
	h.prompt = says + "\n" + CableWords.reading(cable, p)
	if go and not act.is_empty():
		cable.ask(act)
	return true
