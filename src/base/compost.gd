class_name Compost
## What the compost bin says when you look at it, and the heap you see inside it. The
## rules stay in Garden: two scraps start it warming, every two scraps make one compost,
## and compost makes a bed rich for Garden.RICH_HARVESTS harvests.

const FLOOR := 0.24              # the inside bottom of the bin
const TOP := 0.76                # a full heap, just under the rim
const RADIUS := 0.37


## How much compost the scraps in the bin will make.
static func coming(scraps: int) -> int:
	return ceili(float(scraps) / 2.0)


## World time the warming compost will be ready. Older bins only know the days left.
static func due(d: Dictionary) -> float:
	if d.has("compost_due"):
		return float(d.compost_due)
	return Clock.now + float(d.get("compost_left", Garden.COMPOST_DAYS)) * Clock.DAY / maxf(0.1, Rules.much("growth"))


## Host: the moment the second scrap starts the bin warming.
static func started(d: Dictionary) -> void:
	d["compost_due"] = Clock.now + Garden.COMPOST_DAYS * Clock.DAY / maxf(0.1, Rules.much("growth"))


## What's in it and what comes out, when.
static func words(d: Dictionary) -> String:
	var ready: int = d.get("compost_ready", 0)
	var scraps: int = d.get("scraps", 0)
	if ready > 0:
		return "Compost bin, %d compost ready" % ready
	if scraps <= 0:
		return "Compost bin, empty"
	if not d.has("compost_left"):
		return "Compost bin, 1 scrap in. One more starts it"
	var amount := "full" if scraps >= Garden.COMPOST_ROOM else "%d scraps in" % scraps
	return "Compost bin, %s: %d compost %s" % [amount, coming(scraps), GrowWords.when(due(d) - Clock.now)]


## The bin, from the player's side. The host checks every scrap in Garden._bin.
static func use(garden: GardenHands, p: Base.Piece, go: bool) -> void:
	var hands := garden.hands
	var d := p.data
	var item := hands.player.held_item
	var ready: int = d.get("compost_ready", 0)
	var room: bool = ready == 0 and int(d.get("scraps", 0)) < Garden.COMPOST_ROOM
	var first := words(d)
	var more := PackedStringArray()
	if ready > 0:
		first += "    E  Take"
		more.append("Click a bed with it for rich earth")
		if go:
			garden.order(p, 0, "compost")
	elif Garden.compostable(item) and room:
		first += "    " + hands.put_line("Add", true)
		more.append("%s goes in as a scrap" % Items.name_of(item))
		if hands.puts_in(false):
			garden.order(p, 0, "scrap", item)
	elif room:
		var fish := garden._small_fish()
		more.append(hands.put_line("Add a small fish") if fish else "Hold weeds, spare crops or fibre to add them")
		if int(d.get("scraps", 0)) == 0:
			more.append("Two scraps make one compost")
		if fish and hands.puts_in(go):
			garden.order(p, 0, "scrap", fish)
	hands.prompt = "\n".join(PackedStringArray([first]) + more)


# ------------------------------------------------------------------ the heap inside

## The heap rises with every scrap, and turns dark and crumbly with a sprout when it's ready.
## While it's ready the lid rests open, so you can see from across the garden.
static func dress(base: Base, p: Base.Piece) -> void:
	var d := p.data
	var ready: int = d.get("compost_ready", 0)
	var scraps: int = d.get("scraps", 0)
	var fill := clampf(float(ready * 2 if ready > 0 else scraps) / Garden.COMPOST_ROOM, 0.0, 1.0)
	var body: MeshInstance3D = p.parts.get("compost_body")
	var top: MeshInstance3D = p.parts.get("compost_top")
	if body == null:
		body = base._mesh(p.node, GardenLooks.mesh("compost_body"))
		top = base._mesh(p.node, null)
		for part: MeshInstance3D in [body, top]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Settings.draw_until(part, 60.0)
		p.parts["compost_body"] = body
		p.parts["compost_top"] = top
	body.visible = fill > 0.0
	top.visible = fill > 0.0
	var height := lerpf(FLOOR + 0.07, TOP, fill)
	body.scale = Vector3(1.0, maxf(0.01, height - FLOOR), 1.0)
	body.position = Vector3.UP * FLOOR
	var look := "compost_rich" if ready > 0 else "compost_scraps"
	if top.get_meta("look", "") != look:
		top.mesh = GardenLooks.mesh(look)
		top.set_meta("look", look)
	var before := top.position.y
	top.position = Vector3.UP * height
	if top.position.y > before + 0.01 and before > 0.0:
		top.scale = Vector3(0.86, 1.6, 0.86)
		top.create_tween().tween_property(top, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for part: String in ["compost_lid", "compost_worm"]:
		var mi: MeshInstance3D = p.parts.get(part)
		if mi != null:
			mi.set_instance_shader_parameter("ready", ready > 0)


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		"compost_body":
			# Straight sides hidden by the staves, one unit tall: the heap's height is its scale.
			k.rod(Vector3.ZERO, Vector3.UP, RADIUS, RADIUS, 14, Color("6e5039"))
		"compost_scraps":
			_scraps(k)
		"compost_rich":
			_rich(k)
		_:
			return false
	return true


## Fresh scraps: peel, leaves, a carrot top, a bit of potato, all on a brown bed.
static func _scraps(k: MeshKit) -> void:
	k.blob(Vector3(0, -0.012, 0), Vector3(RADIUS, 0.03, RADIUS), Color("7b5a3f"), 5, 14)
	var tints := [Color("8fbf55"), Color("f78143"), Color("c99a5e"), Color("a9b35d"), Color("ee8a2c"), Color("e8d3a8"), Color("6ba552"), Color("9a7350")]
	for i in 11:
		var a := i * 2.39
		var r := 0.05 + 0.27 * sqrt(float(i) / 11.0)
		var at := Vector3(cos(a) * r, 0.018 + 0.012 * (i % 3), sin(a) * r)
		k.blob(at, Vector3(0.062, 0.032, 0.05) * (1.0 + 0.18 * (i % 2)), tints[i % tints.size()], 4, 7)
	for i in 4:
		GardenLooks._leaf(k, Vector3(cos(i * 1.7) * 0.15, 0.03, sin(i * 1.7) * 0.15), i * 1.7 + 0.6, 0.13, 0.04, GardenLooks.GREEN.lightened(0.08 * i))
	# A carrot top poking out.
	GardenLooks._stem(k, Vector3(-0.1, 0.03, 0.12), Vector3(-0.13, 0.12, 0.15), 0.012, GardenLooks.DEEP)
	GardenLooks._leaf(k, Vector3(-0.13, 0.11, 0.15), 0.4, 0.08, 0.025, GardenLooks.GREEN)


## Ready: dark, crumbly and rounded, with a little seedling that came up by itself.
static func _rich(k: MeshKit) -> void:
	var dark := Color("4e3829")
	k.blob(Vector3(0, -0.005, 0), Vector3(RADIUS, 0.06, RADIUS), dark, 6, 14)
	for i in 14:
		var a := i * 2.39
		var r := 0.04 + 0.29 * sqrt(float(i) / 14.0)
		k.blob(Vector3(cos(a) * r, 0.04 - r * 0.1, sin(a) * r), Vector3(0.05, 0.026, 0.045), dark.lightened(0.05 + 0.04 * (i % 3)), 4, 6)
	# Seedlings that came up by themselves: one round-leaved, one just poking through.
	for sprout: Array in [[Vector3(0.05, 0.05, -0.03), 1.0], [Vector3(-0.13, 0.04, 0.1), 0.6]]:
		var foot: Vector3 = sprout[0]
		var size: float = sprout[1]
		var top := foot + Vector3(0.01, 0.13, 0) * size
		GardenLooks._stem(k, foot, top, 0.014 * size, GardenLooks.DEEP)
		for s: float in [0.0, PI]:
			GardenLooks._leaf(k, top - Vector3.UP * 0.01, s + 0.3, 0.12 * size, 0.055 * size, GardenLooks.GREEN.lightened(0.12))
