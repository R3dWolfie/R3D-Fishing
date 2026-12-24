class_name FindHands
extends Node
## World actions for charts and gear, including from a boat seat.

var hands: Hands
var anchor := Vector3.INF
var drawing := false
var digging := false
var pulling := false
var _pulled_at := 0.0
var _hand := 0
var _float: Node3D
var paper: FindPaper
var chart := ""
var _bait := 0
var _again := 0.0
var _lookup := 0.0
var _spot := -1
var _seen_chart := -1


func begin(delta: float) -> void:
	if paper != null:
		paper.close_chart()
	drawing = false
	digging = false
	pulling = false
	_again -= delta
	_lookup -= delta


func _chart_kind() -> int:
	if not FindData.is_chart(chart) or Save.count(chart) < 1:
		return -1
	var individual := FindData.map_index(chart)
	if individual >= 0:
		return individual
	for i in 4:
		if Save.count(FindData.FOUR + str(i)) < 1:
			return -1
	return FindSites.BIG


func run() -> bool:
	var p := hands.player
	var sea := p.world.finds
	var item := p.held_item
	if sea.key.is_empty() or sea.sites.points.is_empty():
		return false
	if item != "drift_net" and anchor.is_finite():
		sea.use("untie")
		set_anchor(Vector3.INF)
	if p.held == "item" and FindData.is_chart(item):
		_read(sea, item)
		if Controls.held("reel") or Controls.tapped("pick_piece"):
			return true
	if p.held == "bucket" and _dig(sea):
		return true
	var id := sea.views.hovered(p)
	if id >= 0:
		if _at_find(sea, p, id):
			return true
		if not hands.prompt.is_empty():
			return false                     # what's down there comes before lowering another one
	if p.held == "item" and item in FindData.KITS:
		return _deploy(sea, p, item)
	return false


func _map_spot(sea: SeaFinds) -> int:
	var kind := _chart_kind()
	if kind != _seen_chart or _lookup <= 0.0:
		_lookup = 0.38
		_seen_chart = kind
		_spot = sea.locate(kind)
	return _spot


func _read(sea: SeaFinds, item: String) -> void:
	hands.keys = "LMB  Hold up chart    RMB  Next chart"
	if Controls.tapped("pick_piece"):
		var maps := Save.pack.keys().filter(func(key: Variant) -> bool: return key is String and FindData.is_chart(key))
		maps.sort()
		if not maps.is_empty():
			hands.player.hold_item(maps[(maps.find(item) + 1) % maps.size()])
	if not Controls.held("reel"):
		return
	chart = item
	var index := _map_spot(sea)
	var fragment := FindData.quarter(item) if _chart_kind() < 0 else -1
	drawing = true
	if paper == null:
		paper = FindPaper.new()
		hands.player.camera.add_child(paper)
	paper.show_chart(sea, index, fragment)
	hands.prompt = "Take out the bucket at the cross" if index >= 0 else ("" if fragment >= 0 else "The chart's spot is taken today")


func _dig(sea: SeaFinds) -> bool:
	var index := _map_spot(sea)
	if index < 0 or sea._at_spot.has(index):
		return false
	var at := sea.sites.points[index] + Vector3.UP * 0.22
	if not sea.near(hands.player, at, SeaFinds.ARMS, 0.94):
		return false
	digging = true
	hands.prompt = "HIT  Dig here"
	hands.keys = "HIT  Hold to dig"
	if Controls.held("hit") and _again <= 0.0:
		_again = 0.57
		hands.player.swing()
		Sfx.play("brush", -8.0, 0.74)
		sea.use("dig", 0, Vector3.ZERO, chart)
	return true


func _at_find(sea: SeaFinds, p: Player, id: int) -> bool:
	var r: Dictionary = sea.records[id]
	if r.kind in ["pot", "net"] and not sea.mine(r):
		hands.prompt = "%s's %s" % [r.get("who", "Someone else"), "crab pot" if r.kind == "pot" else "net"]
		return false
	match r.kind:
		"pot":
			if float(r.pull) < 1.0:
				var percent := roundi(float(r.pull) * 100.0)
				var status := "  %d%%" % percent if percent > 0 else ("  ·  Ready" if r.catch else "  ·  Soaking")
				hands.prompt = "LMB  Hold to haul" + status
				if Controls.held("reel") and _again <= 0.0:
					_again = 0.51
					_pulled_at = sea.time
					_hand = 1 - _hand
					p.swing()
					Sfx.play("brush", -11.0, lerpf(1.0, 0.62, float(r.pull)))
					sea.use("pull", id)
				pulling = Controls.held("reel")
				return pulling or p.world.shipyard.aboard(p.id) == null
			hands.prompt = "E  Bring pot aboard" if p.world.shipyard.aboard(p.id) != null else "E  Take pot"
		"net":
			var n: int = r.fish.size()
			hands.prompt = "E  Take one fish    X  Bring in net (%d/8)" % n if n else "X  Bring in empty net"
			if Controls.tapped("take_down"):
				sea.use("haul", id)
				return true
			if n == 0 and Controls.tapped("interact"):
				return false
		"chest":
			hands.prompt = "E  Open treasure chest"
		"bottle", "beach_bottle":
			hands.prompt = "E  Pick up bottle"
		"wash":
			hands.prompt = "E  Pick up %s" % Items.name_of(r.item).to_lower()
	if Controls.tapped("interact"):
		sea.use("take", id)
		return true
	var aboard := p.world.shipyard.aboard(p.id) != null
	return not aboard


func _deploy(sea: SeaFinds, p: Player, item: String) -> bool:
	var pot := item == "crab_pot"
	if not pot and anchor.is_finite() and Controls.tapped("take_down"):
		sea.use("untie")
		set_anchor(Vector3.INF)
		return true
	var bait := _choose_bait()
	var at := FindGear.aim_water(p.world, p)
	if pot:
		if Controls.tapped("pick_piece"):
			_bait = (_bait + 1) % FindGear.BAITS.size()
			bait = _choose_bait()
		var count := 0
		if not bait.id.is_empty():
			count = 1 if bait.weight > 0 else Save.count(bait.id)
		hands.keys = "LMB  Lower pot    RMB  Bait  ·  %s" % bait.label
		if at.is_finite():
			hands.prompt = "LMB  Lower baited pot" if count > 0 else "Find weed, spoiled fish or a small fish"
		if Controls.tapped("reel"):
			if count > 0 and at.is_finite() and _again <= 0.0:
				_again = 0.54
				p.swing()
				sea.use("pot", 0, at, "", bait.id, bait.weight)
			return true
		return Controls.tapped("pick_piece")
	hands.keys = "LMB  Tie first buoy" if not anchor.is_finite() else "LMB  Tie second buoy    X  Untie"
	if at.is_finite() and anchor.is_finite():
		hands.prompt = "%.1f / 12 m between buoys" % anchor.distance_to(at)
	if Controls.tapped("reel"):
		if at.is_finite() and _again <= 0.0:
			_again = 0.37
			p.swing()
			sea.use("net" if anchor.is_finite() else "tie", 0, at)
		return true
	return false


func _choose_bait() -> Dictionary:
	var kind: String = FindGear.BAITS[_bait]
	if kind != "fish":
		return {"id": kind, "label": Items.name_of(kind), "weight": 0.0}
	var smallest := {}
	for f: Dictionary in Save.bag:
		if FindData.is_small_fish(int(f.species), float(f.weight)) and (smallest.is_empty() or f.weight < smallest.weight):
			smallest = f
	if smallest.is_empty():
		return {"id": "", "label": "Small fish", "weight": 0.0}
	return {"id": FishDB.LIST[int(smallest.species)].id, "label": FishDB.LIST[int(smallest.species)].name, "weight": float(smallest.weight)}



func grip(side: int) -> Vector3:
	if drawing:
		return paper.transform * Vector3(-0.50 if side == 0 else 0.50, -0.30, 0.035)
	var t := clampf((hands.player.world.finds.time - _pulled_at) / 0.51, 0.0, 1.0)
	var pull := t if side == _hand else 1.0 - t
	var across := -1.0 if side == 0 else 1.0
	return Vector3(across * lerpf(0.13, 0.24, pull), lerpf(-0.15, -0.49, pull), lerpf(-0.76, -0.41, pull))



func set_anchor(at: Vector3) -> void:
	anchor = at
	if DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(_float) and at.is_finite():
		var shade: Color = FindViews.BUOY[posmod(Save.color, FindViews.BUOY.size())]
		_float = FindLooks.mesh(FindLooks.cached("buoy_%d" % posmod(Save.color, FindViews.BUOY.size()), func(k: MeshKit) -> void:
			FindLooks.buoy(k, shade)), hands.player.world.finds.views)
	if is_instance_valid(_float):
		_float.visible = at.is_finite()
	if is_instance_valid(_float) and _float.visible:
		_float.global_position = SeaFinds.float_at(at, 0.05)


func _process(_delta: float) -> void:
	if anchor.is_finite() and is_instance_valid(_float):
		_float.global_position = SeaFinds.float_at(anchor, 0.05)
		_float.rotation.z = sin(Clock.now * 1.4 + anchor.x) * 0.14
