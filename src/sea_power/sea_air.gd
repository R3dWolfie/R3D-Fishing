class_name SeaAir
extends Node3D
## One rule for the whole sea: where bubbles rise, there is air. The streams between the
## corals, warm springs, the warm water over the smokers, bubble fish and whatever else
## blows a steady column all fill your lungs while your head is in it or right beside it.
## They give seconds of the tank, so a breath is worth less the deeper you are, like all
## air down there, and wild ones fill less of the tank in the deep. Air belongs to each player's own computer, so nothing is sent.
##
## Something that moves or can be switched off says so itself: put() while it blows,
## drop() when it stops. A bubble fish does, and a submarine's fitting can.

const STREAM := 6.5                  # seconds of the tank for each second in wild bubbles
const MAKER := 16.0                  # and beside something made to blow them
const WIDE := 1.35                   # how far from the middle of a thin stream still counts
const NEAR := 60.0                   # the gauge knows streams this close
const CELL := 20.0
const LOOK := 0.12
const LOOK_AROUND := 0.5
const SIP := 0.95                    # between two gulps
const COLUMNS := 8
const COLUMN_FAR := 42.0
const FIRST := "bubble_air"          # in Save.tally: this player knows the rule

var world: World
var filling := 0.0                   # 0 to 1, for the shimmer in the air bar
var _wild := {}                      # Vector2i of CELL -> streams
var _count := 0
var _made := {}                      # key -> stream
var _here: Stream
var _around: Stream
var _look_left := 0.0
var _around_left := 0.0
var _sip_left := 0.0
var _on := false
var _snout: MultiMeshInstance3D
var _columns: Array[MultiMeshInstance3D] = []      # round bubbles for the reef streams close by
var _columns_left := 0.0


## A column of bubbles: from its foot straight up, and how far around it counts.
class Stream:
	var foot := Vector3.ZERO
	var high := 0.0
	var wide := 0.0
	var each := 0.0
	var to := "to the bubbles"
	var spring := -1
	var reef := false
	var checked := Vector2i(-1, -1)
	var open := true

	## Metres from here to where it can be breathed, 0 inside.
	func gap(at: Vector3) -> float:
		var up := clampf(at.y - foot.y, 0.0, high)
		return maxf(0.0, at.distance_to(foot + Vector3.UP * up) - wide)


func reset() -> void:
	_wild.clear()
	_count = 0
	_made.clear()
	_here = null
	_around = null
	filling = 0.0


## Something that blows bubbles for people, from now on or from its new place.
func put(key: String, foot: Vector3, high: float, wide: float, each := MAKER, to := "to the bubbles") -> void:
	var s: Stream = _made.get(key)
	if s == null:
		s = Stream.new()
		_made[key] = s
	s.foot = foot
	s.high = high
	s.wide = wide
	s.each = each
	s.to = to


func drop(key: String) -> void:
	_made.erase(key)


func has(key: String) -> bool:
	return _made.has(key)


## From Player._breathe, while our own head is under water. True when this breath is on
## the bubbles, and then the tank fills instead of running down.
func fills(p: Player, delta: float) -> bool:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK
		_here = stream_at(p.eye())
	if _here == null:
		return false
	var full := Save.tank_seconds() * (fills_to(p.depth) if _here.each < MAKER else 1.0)
	var short := p.oxygen < full - 0.4
	if p.oxygen < full:
		p.dive.give_air(minf(_here.each * delta, full - p.oxygen))
	if short:
		_on = true
		_sip_left -= delta
		if _sip_left <= 0.0:
			_sip_left = SIP * randf_range(0.9, 1.15)
			Sfx.play("gulp", -13.0, randf_range(0.92, 1.12))
		if not Save.tally.has(FIRST):
			Save.tally_up(FIRST)
			p.angler.message.emit("Bubbles are air. Where they rise, you can breathe")
	return true


## How much of the tank wild bubbles fill at that depth. All of it on the reef; from 30 m
## down they get small and thin, and at 100 m and more it's a third, so a bigger tank and a
## ship still decide how far anybody gets.
static func fills_to(deep: float) -> float:
	return lerpf(1.0, 0.33, smoothstep(30.0, 100.0, deep))


## The best stream to breathe from at this very spot, or null.
func stream_at(at: Vector3) -> Stream:
	var best: Stream = null
	for s: Stream in _made.values():
		if (best == null or s.each > best.each) and s.gap(at) <= 0.0:
			best = s
	if best != null:
		return best
	_gather()
	var c := _cell(at)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for s: Stream in _wild.get(c + Vector2i(x, z), []):
				if s.gap(at) <= 0.0 and _is_open(s):
					return s
	return null


## The nearest one we could swim to: {"gap": metres, "deep": how deep its middle is, "to"}.
## Asked every frame by the gauge, looked for twice a second.
func nearest(at: Vector3, delta := 0.016) -> Dictionary:
	_around_left -= delta
	if _around_left <= 0.0:
		_around_left = LOOK_AROUND
		_around = _find(at)
	if _around == null:
		return {}
	var up := clampf(at.y - _around.foot.y, 0.0, _around.high)
	return {"gap": _around.gap(at), "deep": -(_around.foot.y + up), "to": _around.to}


func _find(at: Vector3) -> Stream:
	_gather()
	var best: Stream = null
	var far := NEAR
	for s: Stream in _made.values():
		var gap := s.gap(at)
		if gap < far:
			far = gap
			best = s
	var c := _cell(at)
	var reach := ceili(NEAR / CELL)
	for x in range(-reach, reach + 1):
		for z in range(-reach, reach + 1):
			for s: Stream in _wild.get(c + Vector2i(x, z), []):
				var gap := s.gap(at)
				if gap < far and _is_open(s):
					far = gap
					best = s
	return best


static func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))


## The sea's own streams never move, so they're collected once, when somebody first dives.
func _gather() -> void:
	if _count > 0:
		return
	for row: Array in world.reef.bubble_streams():
		var high := _under_rock(row[0], row[1])
		if high < 1.4:
			continue                   # it would only bubble into the foot of an arch
		var stream := _add_wild(row[0], high, WIDE)
		if stream != null:
			stream.reef = true
	for i in world.springs.spots.size():
		var foot := world.springs.spots[i]
		var s := _add_wild(foot, world.springs.column(i), 1.7)
		if s != null:
			s.spring = i
	for mouth in world.deep.plumes:
		_add_wild(mouth, 16.0, 1.9)
	_count = maxi(_count, 1)


## Bubbles stop under an arch instead of going through it. What people built doesn't count,
## that can go again.
func _under_rock(foot: Vector3, high: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.4, foot + Vector3.UP * (high + 0.4), World.SOLID)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider.has_meta("piece"):
		return high
	return hit.position.y - foot.y - 0.35


func _add_wild(foot: Vector3, high: float, wide: float) -> Stream:
	if world.terrain.height(foot.x, foot.z) > foot.y + 0.8 and not world.caves.is_open(foot + Vector3.UP * 0.5):
		return null                    # an island rose over it
	var s := Stream.new()
	s.foot = foot
	s.high = high
	s.wide = wide
	s.each = STREAM
	_wild.get_or_add(_cell(foot), []).append(s)
	_count += 1
	return s


func wild_count() -> int:
	_gather()
	return _count


## A stream somebody built over is gone, as you can see. Asking every piece of a big base
## takes a while, so it's asked again only after something was built or taken down.
func _is_open(s: Stream) -> bool:
	var stamp := Vector2i(world.base.pieces.size(), world.base._next_id)
	if s.checked != stamp:
		s.checked = stamp
		s.open = world.springs.blows(s.spring) if s.spring >= 0 else not world.base.covers(s.foot + Vector3.UP * 0.2, 0.0)
		if s.spring >= 0:
			s.high = SeaPower.clear_above(world.base, s.foot, world.springs.column(s.spring))      # up to a room over it
	return s.open


# ------------------------------------------------------------------ how it looks and feels

## The reef's own bubbles were six dull lumps to a stream. The nearest few streams get a
## proper column of round ones instead, so you can tell from a swim away that there's air.
func _dress_reef() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.y > 2.0:
		for node in _columns:
			node.visible = false
		return
	_gather()
	var eye := cam.global_position
	var close: Array[Stream] = []
	var c := _cell(eye)
	for x in range(-2, 3):
		for z in range(-2, 3):
			for s: Stream in _wild.get(c + Vector2i(x, z), []):
				if s.reef and s.gap(eye) < COLUMN_FAR and _is_open(s):
					close.append(s)
	close.sort_custom(func(a: Stream, b: Stream) -> bool: return a.gap(eye) < b.gap(eye))
	for i in COLUMNS:
		if _columns.size() <= i:
			if i >= close.size():
				break
			_columns.append(SeaLooks.wild_bubbles(self))
		_columns[i].visible = i < close.size()
		if i < close.size() and _columns[i].position != close[i].foot:
			_columns[i].position = close[i].foot
			_columns[i].scale = Vector3(1.0, close[i].high / 5.6, 1.0)

func _process(delta: float) -> void:
	filling = move_toward(filling, 1.0 if _on else 0.0, delta * (4.0 if _on else 1.6))
	_on = false
	if DisplayServer.get_name() == "headless":
		return
	var me := world.me
	_columns_left -= delta
	if _columns_left <= 0.0 and me != null:
		_columns_left = 0.6
		_dress_reef()
	if filling <= 0.0 or me == null or not me.camera.current:
		if _snout != null:
			_snout.visible = false
		return
	if _snout == null:
		_snout = SeaLooks.snout_bubbles(self)
	_snout.visible = true
	_snout.set_instance_shader_parameter("flow", filling)
	# A few of them catch under the snout and slide up past it.
	_snout.global_position = me.camera.global_transform * Vector3(0.0, -0.33, -0.62)
