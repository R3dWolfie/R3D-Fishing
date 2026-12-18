class_name BeeWear
## The bee suit: a puffy top, a veiled hat, mittens and boots, sewn once and kept in the
## wardrobe. Bees leave whoever wears the suit or the veil alone, and now and then one
## rests on the hat. How it looks is drawn here, on the same seams as Clothes.

const TROPHY := "bee_keeper"
const FOLDED := "bee_suit_folded"
const SUIT := "bee_suit"
const HAT := "bee_hat"
const CLOTHES := {
	"bee_suit": {"name": "Bee suit", "slot": "top", "trophy": TROPHY, "dye": 23},
	"bee_hat": {"name": "Veiled bee hat", "slot": "hat", "trophy": TROPHY, "dye": 23},
	"bee_mittens": {"name": "Bee mittens", "slot": "hands", "trophy": TROPHY, "dye": 35},
	"bee_boots": {"name": "Bee boots", "slot": "feet", "trophy": TROPHY, "dye": 35},
}
const TROPHIES := {
	"bee_keeper": {"name": "Dressed for the bees", "about": "Sew a bee suit at the sewing table", "count": "bee_suit", "goal": 1},
}
const ITEMS := {
	"bee_suit_folded": {"name": "Bee suit", "hold": true, "about": "Hold it and left click to put it on. It stays in your wardrobe"},
}
## Appended after every other recipe, so older recipe numbers keep their meaning.
const RECIPES := [
	{"at": "sewing", "gives": "bee_suit_folded", "legacy": false, "cost": {"beeswax": 2, "fibre": 8, "rope": 1}, "seconds": 14.0},
]
const POCKET := Color("ffd36b")
const STRIPE := Color("3b2b2e")
const NET := Color("eee6d6")
const WING := Color("e7efcd")
## Seconds between visits to a veiled hat, and how long a bee stays.
const REST_EVERY := 38.0
const REST_FOR := 9.0
const REMARKS := [
	"That suit is very round. The bees must think you're one of them.",
	"I like the little veil. You look like you're on your way to a very gentle wedding.",
	"A bee was sitting on your hat a moment ago. It looked quite settled.",
	"Is that a bee on the pocket? It suits you. The whole thing suits you.",
]


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)


static func dress_up(clothes: Dictionary, trophies: Dictionary) -> void:
	clothes.merge(CLOTHES)
	trophies.merge(TROPHIES)


static func _worn(look: Dictionary, slot: String) -> String:
	var wear: Variant = look.get("wear", {})
	if wear is not Dictionary:
		return ""
	var piece: Variant = wear.get(slot)
	return piece[0] if piece is Array and not piece.is_empty() and piece[0] is String else ""


## Bees leave you alone in the suit or under the veil.
static func dressed(look: Dictionary) -> bool:
	return _worn(look, "top") == SUIT or _worn(look, "hat") == HAT


static func veiled(look: Dictionary) -> bool:
	return _worn(look, "hat") == HAT


static func look_of(who: Player) -> Dictionary:
	return Save.look_of_me if who.local else Net.character_of(Net.roster.get(who.id, {}))


## Whether a bee is sitting on this hat right now: the same answer on every computer.
static func resting(id: int, now: float) -> bool:
	return fposmod(now + posmod(id * 7919, 997) * 0.37, REST_EVERY) < REST_FOR


static func remark(turn: int) -> String:
	return REMARKS[posmod(Clock.day() + turn, REMARKS.size())]


# ------------------------------------------------------------------ in the paw

static func keys(item: String) -> String:
	return "LMB  Put it on" if item == FOLDED else ""


## Left click with the folded suit: into the wardrobe and on.
static func use_held(hands: Hands) -> bool:
	var who := hands.player
	if who.held != "item" or who.held_item != FOLDED or not Controls.tapped("reel"):
		return false
	hands._say(put_on())
	return true


static func put_on() -> String:
	var had := Save.trophies.has(TROPHY)
	if not had:
		if not Save.take({FOLDED: 1}):
			return "It is no longer in your pack"
		Save.tally_up("bee_suit")
	var next: Dictionary = Save.look_of_me.duplicate(true)
	for id: String in CLOTHES:
		var piece: Dictionary = CLOTHES[id]
		next.wear[piece.slot] = [id, piece.dye]
	Save.set_look(next)
	return "The bee suit is in your wardrobe too" if not had else "You put the bee suit back on. It was in your wardrobe already"


# ------------------------------------------------------------------ the cloth

static func trim(named: String, c: Color, fig: Figure, kits: Dictionary, look: Dictionary) -> void:
	if not CLOTHES.has(named):
		return
	match named:
		SUIT: _suit(kits, fig, c)
		HAT: _hat(kits.face, fig, look, c)
		"bee_mittens":
			for i in 2:
				var k: Soft = kits["arm%d" % i]
				var end: Vector3 = fig.hands[i]
				var along := end.normalized()
				k.ball(end * 1.07, Vector3(0.118, 0.112, 0.122), c)
				k.ball(end * 1.0 + Vector3(0.078 if i == 0 else -0.078, 0.035, -0.03), Vector3.ONE * 0.045, c, Basis.IDENTITY, 6)
				k.limb(end - along * 0.07, end - along * 0.02, 0.112, 0.118, c.lightened(0.18), false)
		"bee_boots":
			for leg: Soft in [kits.leg0, kits.leg1]:
				leg.ball(Vector3(0, -0.155, -0.05), Vector3(0.138, 0.1, 0.178), c)
				leg.ball(Vector3(0, -0.215, -0.05), Vector3(0.143, 0.036, 0.184), c.darkened(0.28))
				leg.limb(Vector3(0, -0.16, 0), Vector3(0, -0.03, 0), 0.128, 0.134, c, false)
				leg.ring(Vector3(0, -0.03, 0), Vector2.ONE * 0.136, 0.024, c.lightened(0.22))
				leg.ball(Vector3(0, -0.13, -0.205), Vector3(0.05, 0.03, 0.02), c.lightened(0.25), Basis.IDENTITY, 5)


static func _suit(kits: Dictionary, fig: Figure, c: Color) -> void:
	var k: Soft = kits.torso
	var seam := c.darkened(0.07)
	# Quilted, so it puffs out between the seams.
	Clothes._wrap(k, fig, 0.13, 0.64, 0.05, func(i: int, _j: int) -> Color: return seam if i % 3 == 0 else c, 0.035, 9)
	Clothes._hem(k, fig, 0.135, 0.085, 0.026, seam)
	for i in 3:
		Clothes._hem(k, fig, 0.24 + i * 0.12, 0.05, 0.012, seam)
	k.ring(Vector3(0, 0.615, 0), fig.girth(0.615) + Vector2.ONE * 0.03, 0.04, c.lightened(0.08))
	Clothes._sleeves(kits, fig, 0.98, 0.05, c, c.lightened(0.12))
	for i in 2:
		var arm: Soft = kits["arm%d" % i]
		var end: Vector3 = fig.hands[i]
		arm.ball(end * 0.5, Vector3.ONE * (0.142), c, Basis.IDENTITY, 7)
	for leg: String in ["leg0", "leg1"]:
		kits[leg].limb(Vector3(0, 0.04, 0), Vector3(0, -0.1, 0), 0.148, 0.142, c, false)
		kits[leg].ring(Vector3(0, -0.1, 0), Vector2.ONE * 0.146, 0.02, c.lightened(0.12))
	# A zip down the front, a soft pocket and a round bee patch.
	k.limb(fig.body_at(0, 0.6, 0.058), fig.body_at(0, 0.2, 0.06), 0.008, 0.008, Color("c9c2b8"), true, 5)
	k.ball(fig.body_at(0, 0.58, 0.07), Vector3(0.022, 0.03, 0.014), Color("c9c2b8"), Basis.IDENTITY, 5)
	Clothes._patch(k, fig, Vector2(-0.42, 0.43), Vector2(0.2, 0.1), 0.06, POCKET)
	Clothes._patch(k, fig, Vector2(-0.42, 0.475), Vector2(0.2, 0.026), 0.066, POCKET.darkened(0.12))
	var patch := fig.body_at(0.44, 0.47, 0.062)
	var out := (patch - Vector3(0, patch.y, 0)).normalized()
	var face := Basis.looking_at(-out, Vector3.UP)
	k.ball(patch, Vector3(0.072, 0.072, 0.016), Color("fff7e4"), face, 7)
	k.ring(patch + out * 0.004, Vector2.ONE * 0.07, 0.01, POCKET.darkened(0.2), face * Basis(Vector3.RIGHT, PI / 2))
	_little_bee(k, patch + out * 0.016, face, 0.62)


## A plump bee sitting on a patch, facing sideways, `face` looking out of the cloth.
static func _little_bee(k: Soft, at: Vector3, face: Basis, size: float) -> void:
	var side := face * Vector3.RIGHT
	var up := face * Vector3.UP
	var turn := Basis(side, up, side.cross(up))
	k.ball(at, Vector3(0.06, 0.045, 0.03) * size, POCKET, turn, 6)
	for x: float in [-0.018, 0.012]:
		k.ball(at + side * x * size, Vector3(0.011, 0.046, 0.032) * size, STRIPE, turn, 5)
	k.ball(at + side * 0.058 * size, Vector3.ONE * 0.03 * size, STRIPE, turn, 5)
	for s: float in [-1.0, 1.0]:
		k.ball(at + up * 0.045 * size + side * 0.012 * s * size, Vector3(0.026, 0.036, 0.012) * size, WING, turn * Basis(Vector3.BACK, 0.4 * s), 5)


static func _hat(k: Soft, fig: Figure, look: Dictionary, c: Color) -> void:
	var hair := Critter.shape_of(look, "hair")
	var puff := 0.1 if hair in ["wool", "curls"] else (0.078 if hair in ["bob", "long", "ponytail", "twin", "braid", "buns", "spiky", "fringe"] else 0.03)
	var pitch := 0.6
	var wide := 0.15
	Critter.cap(k, fig, func(_yaw: float) -> float: return pitch, puff, c, 7, 26, true)
	# The brim: round, a little soft at the edge.
	var rows: Array = []
	var edge: Array[Vector3] = []
	for i in 4:
		var row: Array[Vector3] = []
		for j in 30:
			var a := TAU * j / 30.0
			var t := i / 3.0
			var p := fig.head_at(a, pitch, puff) + Vector3(sin(a), 0, -cos(a)) * wide * t + Vector3(0, -0.03 * t * t, 0)
			row.append(p)
			if i == 3:
				edge.append(p)
		rows.append(row)
	k.sheet(rows, func(i: int, _j: int) -> Color: return c.darkened(0.05) if i == 2 else c, Vector3(0, -2, 0), true, true)
	var band := fig.head_at(PI / 2, pitch + 0.05, puff)
	k.ring(Vector3(0, band.y, 0), Vector2(band.x, -fig.head_at(0, pitch + 0.05, puff).z), 0.034, POCKET)
	var front := fig.on_head(0.45, pitch + 0.12, puff + 0.03)
	_little_bee(k, front.origin, front.basis, 0.8)
	# The veil: a fine round net from the brim to under the chin. The face shows through.
	var low := Figure.HEAD.y - fig.skull.y * 0.9
	var tuck := fig.skull.x * 0.74
	var rings := 5
	var strands := 16
	var net: Array = []
	for i in rings + 1:
		var t := float(i) / rings
		var row: Array[Vector3] = []
		for j in strands:
			var a := TAU * j / strands
			var top: Vector3 = edge[j * 30 / strands]
			var r0 := Vector2(top.x, top.z).length()
			var r := lerpf(r0, tuck, pow(t, 1.6)) + 0.02 * sin(PI * t)
			row.append(Vector3(sin(a) * r, lerpf(top.y, low, t), -cos(a) * r))
		net.append(row)
	for i in range(1, rings + 1):
		var row: Array = net[i]
		var y: float = row[0].y
		k.ring(Vector3(0, y, 0), Vector2(Vector2(row[strands / 4].x, row[strands / 4].z).length(), Vector2(row[0].x, row[0].z).length()), 0.0042 if i < rings else 0.016, NET if i < rings else c)
	for j in strands:
		var line: Array = []
		var thick: Array = []
		for i in rings + 1:
			line.append(net[i][j])
			thick.append(0.003)
		k.chain(line, thick, func(_i: int) -> Color: return NET)


# ------------------------------------------------------------------ a bee on the hat

static var _rest_mat: ShaderMaterial


## Every few tenths of a second, on each screen: a bee comes to rest on veiled hats near a
## working hive, at the same moments for everyone.
static func refresh_rests(world: World, animals: Animals, flying: bool, now: float) -> void:
	for who: Player in world.players.values():
		if who.local or who._critter == null:
			continue
		var bee: MeshInstance3D = who._critter.head.get_node_or_null("RestingBee")
		var look: Dictionary = who._critter.look
		var start := now - fposmod(now + posmod(who.id * 7919, 997) * 0.37, REST_EVERY)
		var show := flying and veiled(look) and now < start + REST_FOR and _near_hive(animals, who.global_position)
		if not show:
			if bee != null:
				bee.hide()
			continue
		rest_on(who._critter, start)


## Puts the bee on this hat for a visit starting at `start`.
static func rest_on(critter: Critter, start: float) -> void:
	var bee: MeshInstance3D = critter.head.get_node_or_null("RestingBee")
	if bee == null:
		bee = MeshInstance3D.new()
		bee.name = "RestingBee"
		bee.mesh = AnimalModels.mesh("bee", AnimalModels.bee, true)
		if _rest_mat == null:
			_rest_mat = ShaderMaterial.new()
			_rest_mat.shader = preload("res://shaders/bee_rest.gdshader")
		bee.material_override = _rest_mat
		bee.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bee.extra_cull_margin = 0.5
		critter.head.add_child(bee)
	bee.position = hat_top(critter.look, critter.fig) + Vector3(0.07, 0.03, 0.02)
	bee.rotation.y = 0.9
	bee.scale = Vector3.ONE * 1.25
	bee.set_instance_shader_parameter("visit", Vector2(start, start + REST_FOR))
	bee.show()


static func _near_hive(animals: Animals, at: Vector3) -> bool:
	for hive: Base.Piece in animals.nearby(at, AnimalFlowers.REACH, AnimalHome.HIVES):
		if hive.data.get("flower_count", 0) > 0:
			return true
	return false


## The top of the veiled hat, in head space.
static func hat_top(look: Dictionary, fig: Figure) -> Vector3:
	var hair := Critter.shape_of(look, "hair")
	var puff := 0.1 if hair in ["wool", "curls"] else (0.078 if hair in ["bob", "long", "ponytail", "twin", "braid", "buns", "spiky", "fringe"] else 0.03)
	return fig.head_at(0, PI / 2 - 0.001, puff)


## The folded suit in the pack: a soft cream bundle with the pocket and patch, the hat on top.
static func item(k: MeshKit, id: String) -> bool:
	if id != FOLDED:
		return false
	var cream := Wardrobe.color(23)
	k.blob(Vector3(0, -0.2, 0), Vector3(0.42, 0.16, 0.34), cream.darkened(0.04), 6, 14)
	k.blob(Vector3(0, -0.07, 0.01), Vector3(0.4, 0.13, 0.32), cream, 6, 14)
	k.rod(Vector3(-0.4, -0.13, 0.0), Vector3(0.4, -0.13, 0.0), 0.012, 0.012, 5, cream.darkened(0.12))
	k.blob(Vector3(-0.16, -0.08, 0.3), Vector3(0.11, 0.07, 0.035), POCKET, 4, 10)
	k.blob(Vector3(0.18, -0.08, 0.31), Vector3(0.08, 0.08, 0.025), Color("fff7e4"), 4, 10)
	k.blob(Vector3(0.18, -0.08, 0.335), Vector3(0.045, 0.032, 0.02), POCKET, 4, 8)
	for x: float in [0.165, 0.19]:
		k.blob(Vector3(x, -0.08, 0.345), Vector3(0.007, 0.033, 0.018), STRIPE, 3, 6)
	# The hat, with its veil gathered round the brim.
	k.blob(Vector3(0, 0.08, -0.02), Vector3(0.36, 0.04, 0.3), cream.lightened(0.05), 4, 16)
	k.blob(Vector3(0, 0.17, -0.02), Vector3(0.2, 0.12, 0.18), cream, 6, 14)
	k.rod(Vector3(0, 0.12, -0.02), Vector3(0, 0.155, -0.02), 0.205, 0.19, 16, POCKET)
	for i in 14:
		var a := i * TAU / 14.0
		var at := Vector3(cos(a) * 0.33, 0.06, sin(a) * 0.27 - 0.02)
		k.rod(at, at + Vector3(cos(a) * 0.03, -0.1, sin(a) * 0.03), 0.008, 0.008, 4, NET)
	return true
