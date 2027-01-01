class_name Jukebox
extends Node3D
## The jukebox plays the five songs the instruments know, with three or four of them at once. To the
## Band it is a few more players in one song: so somebody with a flute beside it falls into the
## same bar, records and music boxes wait while it plays, and guests move to it. It never starts
## over somebody who plays already, and stops when somebody gets up on a stage.
##   data.juke   {song, since, until}

const KEYS := -2000000              # to the Band: from here down, four for each jukebox
const PARTS := {
	"morning": [PlayThings.PIANO, PlayThings.FLUTE, PlayThings.RATTLE],
	"sailing": [PlayThings.GUITAR, PlayThings.FLUTE, PlayThings.DRUM],
	"slow": [PlayThings.PIANO, PlayThings.FLUTE],
	"merry": [PlayThings.GUITAR, PlayThings.FLUTE, PlayThings.DRUM, PlayThings.RATTLE],
	"lullaby": [PlayThings.PIANO, PlayThings.FLUTE],
}
const SHORT := 34.0                 # a song shorter than this is played twice
const HEARS := 12.0
const DANCES := 9.0
const COIN := Vector2(38.0, 80.0)   # seconds of quiet before a guest puts one in
const PAYS := Vector2i(1, 2)
const HEARTS := 0.25
const LINGERS := 40.0               # a song they heard is still in their feet this long
const MOST := 3                     # guests who get up by themselves
const SOME := 3                     # one in so many feels like it

var lively: Lively
var cafe: Cafe
var pick := 1                       # the song our next click plays
var _synced := {}                   # piece id -> [song, since] the Band knows
var _dancers := {}                  # visit id -> {on, spot, from, yaw, song, t}
var _stand := Stand.new()

static var spots := {}              # key in the Band -> where it stands


func _ready() -> void:
	_stand.of = self
	add_child(_stand)


func reset() -> void:
	for id: int in _synced.keys():
		_hush(id)
	_dancers.clear()


static func is_key(key: int) -> bool:
	return key <= KEYS


static func state(p: Base.Piece) -> Dictionary:
	return p.data.get("juke", {})


static func playing(p: Base.Piece) -> bool:
	var row := state(p)
	return not row.is_empty() and Clock.now < float(row.until) and Clock.now > float(row.since) - 1.0


static func long(song: int) -> float:
	return Tunes.length(song) * (2.0 if Tunes.length(song) < SHORT else 1.0)


## A jukebox that plays and can be heard here, or null.
func heard(at: Vector3, reach := HEARS) -> Base.Piece:
	for p: Base.Piece in lively.pieces(LivelyData.JUKEBOX):
		if playing(p) and p.pos.distance_squared_to(at) < reach * reach:
			return p
	return null


# ------------------------------------------------------------------ one more in the Band, on every computer

func sync() -> void:
	var band := cafe.world.play.band
	var seen := {}
	for p: Base.Piece in lively.pieces(LivelyData.JUKEBOX):
		if not playing(p):
			continue
		seen[p.id] = true
		var row := state(p)
		var now := [int(row.song), float(row.since)]
		if _synced.get(p.id) != now:
			_hush(p.id)
			_synced[p.id] = now
			var list: Array = PARTS[Tunes.SONGS[int(row.song)].id]
			for i in list.size():
				spots[KEYS - p.id * 4 - i] = p.pos + Vector3.UP * 0.3
				band.neighbour(KEYS - p.id * 4 - i, list[i], int(row.song), float(row.since), null)
	for id: int in _synced.keys():
		if not seen.has(id):
			_hush(id)


func _hush(id: int) -> void:
	for i in 4:
		cafe.world.play.band.neighbour_stops(KEYS - id * 4 - i)
		spots.erase(KEYS - id * 4 - i)
	_synced.erase(id)


# ------------------------------------------------------------------ on the host

func advance(p: Base.Piece) -> bool:
	lively.sparks(p, playing(p))
	if playing(p) and p.data.get("low", false):
		p.data.juke.until = Clock.now
		lively.changed(p)
		return true
	return lively.changed(p)


func start(p: Base.Piece, song: int) -> void:
	var since := Tunes.start(song, Clock.now + 0.15)
	p.data["juke"] = {"song": song, "since": since, "until": since + long(song)}


## Somebody with an instrument near by whose song is another one, or a second jukebox.
func _taken(p: Base.Piece) -> bool:
	for it: Band.Player_ in cafe.world.play.band.on.values():
		if is_key(it.key) and (KEYS - it.key) / 4 == p.id or cafe.world.play.band.where(it).distance_to(p.pos) > Band.JOIN:
			continue
		if not playing(p) or it.song != int(state(p).song) or it.since != float(state(p).since):
			return true
	return false


func choose(p: Base.Piece, song: Variant) -> String:
	if not Tunes.known(song):
		return "-"
	var no := Lively.why(cafe.world.base.power, p)
	if not no.is_empty():
		return "The jukebox is dark. " + no
	if not playing(p) and _taken(p):
		return "Somebody is playing already"
	start(p, song)
	return ""


func stop(p: Base.Piece) -> String:
	if not playing(p):
		return "-"
	p.data.juke.until = Clock.now
	return ""


func tick(_delta: float) -> void:
	var band := cafe.world.play.band
	for p: Base.Piece in lively.pieces(LivelyData.JUKEBOX):
		var id := cafe.place_of(p)
		if playing(p):
			p.parts["heard_at"] = Clock.now
			p.parts["next"] = Clock.now + randf_range(COIN.x, COIN.y)
			var mine: Band.Player_ = band.on.get(KEYS - p.id * 4)
			if mine != null and _synced.has(p.id) and (mine.song != int(state(p).song) or mine.since != float(state(p).since)):
				# Somebody who plays along took up another song: it goes with them.
				p.data["juke"] = {"song": mine.song, "since": mine.since, "until": mine.since + long(mine.song)}
				cafe.world.base._tell(p)
			elif id > 0 and cafe.show.playing(id):
				p.data.juke.until = Clock.now
				cafe.world.base._tell(p)
			continue
		if not p.parts.has("next") or float(p.parts.next) > Clock.now + COIN.y * 2.0:
			p.parts["next"] = Clock.now + randf_range(COIN.x, COIN.y) * 0.5
		if Clock.now < float(p.parts.next) or not cafe.places.get(id, {}).get("open", false):
			continue
		p.parts["next"] = Clock.now + 6.0
		var who := cafe.of_place(id).filter(func(v: Dictionary) -> bool:
			return v.phase in ["waiting", "eating", "enjoying"] and not v.has("party") and v.plan.has("rest") and cafe.guests.head_of(v).distance_to(p.pos) < HEARS)
		if who.is_empty() or not Lively.why(cafe.world.base.power, p).is_empty() or _taken(p) or cafe.show.playing(id):
			continue
		var v: Dictionary = who[randi() % who.size()]
		cafe._settle_into(cafe.places[id], {"pay": randi_range(PAYS.x, PAYS.y), "tip": 0, "by": "", "server": "", "gift": ""})
		cafe.tell(id)
		start(p, posmod(int(state(p).get("song", randi() % 5)) + randi_range(1, Tunes.SONGS.size() - 1), Tunes.SONGS.size()))
		cafe.world.base._tell(p)
		_coin.rpc(p.id, int(v.id))


## Music with dinner.
func hearts(v: Dictionary) -> float:
	for p: Base.Piece in lively.pieces(LivelyData.JUKEBOX):
		var ago := Clock.now - float(p.parts.get("heard_at", -999.0))
		if ago >= 0.0 and ago < LINGERS and cafe.guests.head_of(v).distance_to(p.pos) < HEARS:
			return HEARTS
	return 0.0


# ------------------------------------------------------------------ paws

func hands(h: Hands, p: Base.Piece) -> void:
	var no := Lively.why(cafe.world.base.power, p)
	var on := playing(p)
	if not on and not no.is_empty():
		h.prompt = "The jukebox is dark. " + no
		return
	if on and pick == int(state(p).song):
		pick = (pick + 1) % Tunes.SONGS.size()
	h.prompt = "“%s” is playing" % Tunes.SONGS[int(state(p).song)].name if on else "Jukebox"
	h.keys = "LMB  Play “%s”    RMB  Another song" % Tunes.SONGS[pick].name + ("    E  Stop it" if on else "")
	if Controls.tapped("reel"):
		lively.ask(p.id, "song", pick)
		h.player.swing()
		Sfx.play_at("fit_click", p.pos + Vector3.UP, -10.0, 1.2, 12.0)
	elif Controls.tapped("pick_piece"):
		pick = (pick + 1) % Tunes.SONGS.size()
		Sfx.play("click", -10.0, 1.2)
	elif on and Controls.tapped("interact"):
		lively.ask(p.id, "hush")


# ------------------------------------------------------------------ how it looks

func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var base := cafe.world.base
	base._mesh(root, LivelyLooks.cached("jukebox_body", JukeboxLooks.body))
	var tubes := base._mesh(root, LivelyLooks.cached("jukebox_tubes", JukeboxLooks.tubes), LivelyLooks.lamps())
	tubes.set_instance_shader_parameter("bubble", 1.0)
	var disc := base._mesh(root, LivelyLooks.cached("jukebox_disc", JukeboxLooks.disc))
	disc.position = JukeboxLooks.DISC
	disc.basis = Basis(Vector3.RIGHT, JukeboxLooks.LEAN)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = LivelyLooks.cached("jukebox_bubble", func(k: MeshKit) -> void: k.blob(Vector3.ZERO, Vector3.ONE * 0.011, MeshKit.glow(Color("fffbe8"), 0.85), 4, 7))
	many.instance_count = 16
	var bubbles := MultiMeshInstance3D.new()
	bubbles.multimesh = many
	bubbles.material_override = LivelyLooks.lamps()
	bubbles.custom_aabb = AABB(Vector3(-0.6, 0, -0.5), Vector3(1.2, 1.7, 1.0))
	bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(bubbles, 20.0)
	root.add_child(bubbles)
	var glass := base._mesh(root, LivelyLooks.cached("jukebox_glass", JukeboxLooks.glass), LivelyLooks.glass())
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.parts.merge({"tubes": tubes, "disc": disc, "bubbles": bubbles, "light": base._glow(root, Vector3(0, 0.95, 0.62), Color("ffb27a"), 4.2, 0.0)}, true)
	base._block(body, Vector3(0, 0.60, 0), Vector3(0.96, 1.20, 0.60))
	base._block(body, Vector3(0, 1.36, 0), Vector3(0.72, 0.40, 0.56))


func dress(_p: Base.Piece, _was: Dictionary) -> void:
	pass


func view(eye: Vector3, delta: float) -> void:
	for p: Base.Piece in lively.pieces(LivelyData.JUKEBOX):
		if p.node == null or not p.parts.has("tubes") or p.pos.distance_squared_to(eye) > 45.0 ** 2:
			continue
		var on := playing(p)
		var want := 1.0 if on else (0.38 if Lively.why(cafe.world.base.power, p).is_empty() else 0.0)
		var lit: float = move_toward(float(p.parts.get("lit", want)), want, delta * 1.3)
		p.parts["lit"] = lit
		var beat := 0.0
		if on:
			beat = pow(1.0 - fposmod((Clock.now - float(state(p).since)) / Tunes.tap(int(state(p).song)), 1.0), 2.0)
			p.parts["turn"] = fmod(float(p.parts.get("turn", 0.0)) + delta * 2.6, TAU)
			(p.parts.disc as Node3D).basis = Basis(Vector3.RIGHT, JukeboxLooks.LEAN) * Basis(Vector3.UP, p.parts.turn)
		var tubes: MeshInstance3D = p.parts.tubes
		tubes.set_instance_shader_parameter("lit", lit * (0.86 + 0.30 * beat))
		tubes.set_instance_shader_parameter("since", Clock.now if on else Clock.now * 0.3)
		var light: OmniLight3D = p.parts.light
		light.visible = lit > 0.01
		light.light_energy = lit * (0.75 + 0.40 * beat)
		light.light_color = Color("ffb27a").lerp(Color("ff8fc0"), 0.5 + 0.5 * sin(Clock.now * 0.7))
		var bubbles: MultiMeshInstance3D = p.parts.bubbles
		bubbles.visible = lit > 0.05
		bubbles.set_instance_shader_parameter("lit", lit)
		for i in 16:
			var t := fposmod(Clock.now * (0.10 + 0.05 * float(on)) * (1.0 + 0.3 * (i % 3)) + i * 0.618, 1.0)
			bubbles.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.6 + 0.5 * fposmod(i * 0.37, 1.0)) * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.95, 1.0, t))), JukeboxLooks.up_the_tube(-1.0 if i % 2 else 1.0, t) + Vector3(0.007 * sin(Clock.now * 4.0 + i), 0, 0.030)))
	_who_dances(delta)
	_dance()


@rpc("authority", "unreliable", "call_local")
func _coin(id: int, visit: int) -> void:
	var p: Base.Piece = cafe.world.base.pieces.get(id)
	if p == null or p.node == null or Net.dedicated or not cafe.visits.has(visit):
		return
	var from := cafe.guests.head_of(cafe.visits[visit]) - Vector3.UP * 0.2
	var to: Vector3 = p.node.to_global(JukeboxLooks.SLOT)
	var m := MeshInstance3D.new()
	m.mesh = CafeLooks.coin()
	m.material_override = Scenery.material()
	add_child(m)
	var tw := m.create_tween()
	tw.tween_method(func(t: float) -> void:
		m.global_position = from.lerp(to, t) + Vector3.UP * 0.8 * sin(PI * t)
		m.rotation = Vector3(t * 11.0, t * 7.0, 0), 0.0, 1.0, 0.8)
	tw.tween_callback(func() -> void:
		Sfx.play_at("coin", to, -13.0, 1.3, 14.0)
		m.queue_free())


# ------------------------------------------------------------------ guests who get up

## Somebody who waits or has eaten, now and then by themselves, and everybody near when a player
## dances. Only for the eye: they are still at their table, and sit down when the plate comes.
func _who_dances(delta: float) -> void:
	var up := {}
	var many := {}
	for p: Base.Piece in lively.pieces(LivelyData.JUKEBOX):
		if not playing(p) or Clock.now - float(state(p).since) < 1.5 or float(state(p).until) - Clock.now < 1.0:
			continue
		var called := cafe.world.players.values().any(func(q: Player) -> bool:
			return cafe.world.together.gestures.kind_of(q.id) == Gestures.DANCE and Together.where(q).distance_to(p.pos) < DANCES)
		for v: Dictionary in cafe.visits.values():
			if up.has(v.id) or v.has("on") or not v.phase in ["waiting", "enjoying", "listening"] or not v.plan.has("rest") or not NeighbourPose.finished(v.plan) or (v.plan.rest as Vector3).distance_to(p.pos) > DANCES:
				continue
			var feels: bool = posmod(int(v.id) * 7 + int(state(p).since), SOME) == 0 and int(many.get(p.id, 0)) < MOST
			if called or feels:
				many[p.id] = int(many.get(p.id, 0)) + 1
				up[v.id] = p
	for id: int in up:
		if not _dancers.has(id):
			var spot := _beside(cafe.visits[id])
			if spot.is_finite():
				_dancers[id] = {"on": 0.0, "spot": spot, "p": up[id]}
		else:
			_dancers[id].p = up[id]
	for id: int in _dancers.keys():
		var row: Dictionary = _dancers[id]
		row.on = move_toward(row.on, 1.0 if up.has(id) else 0.0, delta / 0.65)
		if row.on <= 0.0 and not up.has(id) or not cafe.visits.has(id):
			var actor := cafe.view._body(cafe.visits[id]) if cafe.visits.has(id) else null
			if actor != null and actor.critter != null:
				PlayPose.let_go(actor.critter)
			_dancers.erase(id)


## A free place on the floor right beside their chair.
func _beside(v: Dictionary) -> Vector3:
	var s := cafe.site(v.place)
	var row := s.place(v.key) if s != null else {}
	if row.is_empty():
		return Vector3.INF
	for at: Vector3 in s.sides(s.piece(row.seat), row.rest):
		if at.distance_to(row.rest) > 1.45 or _dancers.values().any(func(o: Dictionary) -> bool: return (o.spot as Vector3).distance_to(at) < 0.8):
			continue
		if s.places.any(func(o: Dictionary) -> bool: return o.key != row.key and (o.rest as Vector3).slide(Vector3.UP).distance_to(at.slide(Vector3.UP)) < 0.6):
			continue
		if cafe.world.players.values().any(func(q: Player) -> bool: return Together.where(q).distance_to(at) < 0.7):
			continue
		return at
	return Vector3.INF


## How far from their chair somebody dances, for whoever looks at them.
func shift(id: int) -> Vector3:
	if _dancers.is_empty() or not _dancers.has(id) or not cafe.visits.has(id) or not cafe.visits[id].plan.has("rest"):
		return Vector3.ZERO
	return ((_dancers[id].spot as Vector3) + Vector3.UP * 0.12 - (cafe.visits[id].plan.rest as Vector3)) * smoothstep(0.0, 1.0, _dancers[id].on)


func dancing() -> int:
	return _dancers.values().filter(func(row: Dictionary) -> bool: return row.on > 0.9).size()


## Up from the chair and round to the music. Before the critter moves, so it stands on its feet.
func _get_up() -> void:
	for id: int in _dancers:
		var v: Dictionary = cafe.visits.get(id, {})
		var actor := cafe.view._body(v) if not v.is_empty() else null
		if actor == null or actor.critter == null or not actor.visible or not v.plan.has("rest"):
			continue
		var row: Dictionary = _dancers[id]
		var t := smoothstep(0.0, 1.0, row.on)
		var to: Vector3 = row.p.pos - row.spot if is_instance_valid(row.p.node) else Vector3.FORWARD
		actor.position = actor.position.lerp(row.spot, t) + Vector3.UP * 0.30 * sin(PI * t)
		actor.rotation.y = lerp_angle(actor.rotation.y, atan2(-to.x, -to.z), t)
		if t > 0.45:
			actor.critter.sitting = false
			actor.critter.lean_on("")


func _dance() -> void:
	for id: int in _dancers:
		var v: Dictionary = cafe.visits.get(id, {})
		var actor := cafe.view._body(v) if not v.is_empty() else null
		var row: Dictionary = _dancers[id]
		if actor == null or actor.critter == null or not actor.visible or row.on < 0.5 or state(row.p).is_empty():
			continue
		var song := int(state(row.p).song)
		PlayPose.dance(actor.critter, song, fposmod(Clock.now - float(state(row.p).since), Tunes.length(song)), smoothstep(0.5, 1.0, row.on), id)


class Stand extends Node:
	var of: Jukebox

	func _init() -> void:
		process_priority = 10          # after the guests know where they are, before they move

	func _process(_delta: float) -> void:
		if not Net.dedicated and Net.active and not of._dancers.is_empty():
			of._get_up()
