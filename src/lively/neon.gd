class_name NeonSign
extends Node3D
## A sign one draws oneself, in glass tubes that glow. The drawing is 22 by 12 dots with two dots in
## a byte, and dots beside each other are one tube. It goes on at dusk with a flicker, and with one
## lit near a restaurant a guest or two more find their way there.
##   data.neon   the drawing. by, name: whose it is
##   data.lit    is it on, and lit_at since when

const WIDE := 22
const HIGH := 12
const BYTES := WIDE * HIGH / 2
const PAINTS := [Color("ff5f8f"), Color("ff9a3d"), Color("ffd84a"), Color("5fe08a"), Color("4fc3ff"), Color("b98bff")]
const DUSK := 0.52                  # share of the day
const OFF := 0.97
const PULL := 0.80                  # of the time between two guests
const NEAR := 24.0

var lively: Lively
var cafe: Cafe

static var _fish := PackedByteArray()


func reset() -> void:
	pass


# ------------------------------------------------------------------ the drawing

static func blank() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(BYTES)
	return out


static func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < WIDE and y < HIGH


static func dot(dots: PackedByteArray, x: int, y: int) -> int:
	if not inside(x, y):
		return 0
	var i := y * WIDE + x
	return dots[i >> 1] >> (4 if i & 1 else 0) & 15


static func set_dot(dots: PackedByteArray, x: int, y: int, paint: int) -> void:
	if inside(x, y):
		var i := y * WIDE + x
		dots[i >> 1] = dots[i >> 1] & 15 | paint << 4 if i & 1 else dots[i >> 1] & 240 | paint


## Whatever somebody sends: as long as a drawing is, and nothing in it but our colours.
static func fits(dots: Variant) -> bool:
	if dots is not PackedByteArray or dots.size() != BYTES:
		return false
	for b: int in dots:
		if b & 15 > PAINTS.size() or b >> 4 > PAINTS.size():
			return false
	return true


static func empty(dots: PackedByteArray) -> bool:
	return dots.count(0) == dots.size()


## One dot after the other from here to there, each touching the last.
static func line(dots: PackedByteArray, from: Vector2i, to: Vector2i, paint: int) -> void:
	var steps := maxi(1, maxi(absi(to.x - from.x), absi(to.y - from.y)))
	for i in steps + 1:
		var at := Vector2(from).lerp(Vector2(to), float(i) / steps).round()
		set_dot(dots, int(at.x), int(at.y), paint)


## What a new sign shows, and one whose drawing somebody would rather not see: a fish.
static func fish() -> PackedByteArray:
	if _fish.is_empty():
		_fish = blank()
		var body := [Vector2i(4, 5), Vector2i(6, 3), Vector2i(8, 2), Vector2i(11, 2), Vector2i(13, 3), Vector2i(15, 5), Vector2i(17, 3), Vector2i(18, 3), Vector2i(18, 8), Vector2i(17, 8), Vector2i(15, 6), Vector2i(13, 8), Vector2i(11, 9), Vector2i(8, 9), Vector2i(6, 8), Vector2i(4, 6), Vector2i(4, 5)]
		for i in body.size() - 1:
			line(_fish, body[i], body[i + 1], 2)
		set_dot(_fish, 7, 5, 5)
		line(_fish, Vector2i(10, 4), Vector2i(10, 7), 1)
		line(_fish, Vector2i(12, 5), Vector2i(12, 6), 1)
		for at: Vector2i in [Vector2i(2, 3), Vector2i(1, 1), Vector2i(3, 0)]:
			set_dot(_fish, at.x, at.y, 5)
	return _fish


## The drawing as this player wants to see it: Settings, Online, Labels.
static func shown(p: Base.Piece) -> PackedByteArray:
	var dots: Variant = p.data.get("neon")
	return dots if fits(dots) and shows(str(p.data.get("by", ""))) else fish()


static func shows(by: String) -> bool:
	match int(Settings.now.labels):
		Companies.NOBODY: return false
		Companies.OWN: return by == Cafe.my_key() or not Companies.mine().is_empty() and Companies.of(by) == Companies.mine()
	return true


# ------------------------------------------------------------------ on the host

static func evening() -> bool:
	return Clock.part() > DUSK and Clock.part() < OFF


func advance(p: Base.Piece) -> bool:
	var on := lively.sparks(p, evening() and not p.data.get("off", false))
	if on == bool(p.data.get("lit", false)):
		return lively.changed(p)
	p.data["lit"] = on
	p.data["lit_at"] = Clock.now
	return true


func write(peer: int, p: Base.Piece, dots: Variant) -> String:
	if not fits(dots):
		return "That drawing didn't come through. Try again"
	if empty(dots):
		return "Draw something first. One line will do"
	p.data["neon"] = dots
	p.data["by"] = Cafe.key_of(peer)
	return ""


func pull(s: CafeSite) -> float:
	if s == null or s is CafeDeck or not evening():
		return 1.0
	for p: Base.Piece in lively.pieces(LivelyData.NEON):
		if p.data.get("lit", false) and p.pos.distance_squared_to(s.sign_piece.pos) < NEAR * NEAR:
			return PULL
	return 1.0


# ------------------------------------------------------------------ paws

func hands(h: Hands, p: Base.Piece) -> void:
	var off: bool = p.data.get("off", false)
	var no := Lively.why(cafe.world.base.power, p)
	h.prompt = "Neon sign, " + ("switched off" if off else ("lit" if p.data.get("lit", false) else "it goes on at dusk"))
	if not no.is_empty() and not off and not p.data.get("lit", false):
		h.prompt = "The sign stays dark. " + no
	h.keys = "LMB  Draw it    E  Turn it %s" % ("on" if off else "off")
	if Controls.tapped("reel"):
		NeonPage.begin(p)
		h.wants_panel.emit(NeonPage.KIND, p.id)
	elif Controls.tapped("interact"):
		lively.ask(p.id, "switch")
		Sfx.play("click", -10.0, 0.9)


# ------------------------------------------------------------------ how it looks

func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var base := cafe.world.base
	var hung := WallSnap.on_wall(base, p)
	p.parts["hung"] = hung
	base._mesh(root, LivelyLooks.cached("neon_board%s" % hung, func(k: MeshKit) -> void: NeonLooks.board(k, not hung)))
	var at := NeonLooks.face(not hung)
	var tubes := base._mesh(root, null, LivelyLooks.lamps())
	tubes.position = at
	tubes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.parts["tubes"] = tubes
	p.parts["glow"] = base._glow(root, at + Vector3(0, 0, 0.42), Color.WHITE, 5.0, 0.0)
	base._block(body, at - Vector3(0, 0, 0.05), Vector3(1.58, 0.96, 0.10))
	if not hung:
		for s: float in [-1.0, 1.0]:
			base._block(body, Vector3(s * NeonLooks.LEG, 0.5, 0), Vector3(0.12, 1.0, 0.30))


func dress(p: Base.Piece, was: Dictionary) -> void:
	if not p.parts.has("tubes") or Net.dedicated:
		return
	var dots := shown(p)
	if p.parts.get("dots") != dots:
		p.parts["dots"] = dots
		(p.parts.tubes as MeshInstance3D).mesh = NeonLooks.tubes(dots)
		(p.parts.glow as OmniLight3D).light_color = NeonLooks.tint(dots)
		if not was.is_empty():
			Sfx.play_at("fit_click", p.pos + Vector3.UP * 1.4, -12.0, 1.3, 14.0)
	if not was.is_empty() and p.data.get("lit", false) and not was.get("lit", false):
		Sfx.play_at("bee_hum", p.pos + Vector3.UP * 1.4, -23.0, 1.9, 12.0)


func redraw_all() -> void:
	for p: Base.Piece in lively.pieces(LivelyData.NEON):
		dress(p, {})


func view(eye: Vector3, delta: float) -> void:
	for p: Base.Piece in lively.pieces(LivelyData.NEON):
		if p.node == null or not p.parts.has("tubes") or p.pos.distance_squared_to(eye) > 90.0 ** 2:
			continue
		var on: bool = p.data.get("lit", false)
		var was: float = p.parts.get("bright", 1.0 if on else 0.0)
		var now := strength(Clock.now - float(p.data.get("lit_at", 0.0)), p.id) if on else move_toward(was, 0.0, delta * 6.0)
		if absf(now - was) < 0.001 and p.parts.has("bright"):
			continue
		p.parts["bright"] = now
		(p.parts.tubes as MeshInstance3D).set_instance_shader_parameter("lit", now)
		var light: OmniLight3D = p.parts.glow
		light.light_energy = 2.0 * now
		light.visible = now > 0.01


## How bright it is so long after it went on: it stutters once, then it hums along.
static func strength(t: float, n := 0) -> float:
	if not Settings.now.flashes:
		return clampf(t / 1.2, 0.0, 1.0)
	if t < 1.15:
		for row: Array in [[0.09, 0.9], [0.22, 0.05], [0.33, 0.7], [0.55, 0.08], [0.68, 1.0], [0.78, 0.25], [1.15, 0.95]]:
			if t < row[0]:
				return row[1]
	# Now and then it blinks for a moment.
	var blink := fposmod(t + n * 7.3, 41.0)
	return (0.45 if blink > 40.88 else 1.0) * (0.97 + 0.03 * sin(t * 31.0))
