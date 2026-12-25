class_name CritterLife
extends Node3D
## How a body moves, for everybody with a Critter: players, neighbours, islanders and guests.
##
## Others say what somebody does (how fast they go, where they face, what their paws are at), and
## write it on `_body`, `head`, `_arms` and `_legs` as they always have. What makes it look alive
## lies on joints of its own in between, which nobody else writes: `sway` under the feet, `neck`
## under the head, `hips` over the legs, `gaze` round the eyes. So the eyes go first, then the head,
## then the body with a few small steps, and ears, tail, belly, hair and cloth come after.
## All of it is springs on where the body really is and how it really turns, never a timer.
##
## Whoever puts paws on something or lays two bodies side by side does that later in the frame and
## says so with `be_still` (ClosePose does it for them): then the body stands exactly where it's put.

## INSIDE is your own body as you see it when you look down: no head, no arms, leaning
## back a little so there's a belly and feet to see. SHADOW is only what the sun makes of you.
enum Seen { WHOLE, INSIDE, SHADOW }
## What hangs, for the shader.
enum Hangs { NOT, HAIR, SKIRT, CAPE, WINGS, BAG, SCARF, TAIL }
## Little things somebody does when there's nothing to do.
enum Act { NOTHING, LOOK, SCRATCH, PAT, YAWN, SIGH, FLICK, ROCK, FEET, STRETCH, SNEEZE }

const LEAN := 0.5
const HELLO := 1.9                 # seconds
const SCALE := 1.15
const SWING := &"swing"
const BELLY := &"belly"
const NECK := Vector3(0, 0.64, 0)
const NAPE := Vector3(0, 0.22, 0)
const CHIN := 0.35                 # less of it looking down, or the chin goes into the chest
const MOST_TURN := 1.05            # a neck goes this far, not further
const COMFORT := 0.60              # and this far for longer. Past it the shoulders come along, then the feet
const BRAKES := 0.20               # seconds it takes to stop for a turn about
const LASTS := {Act.LOOK: 3.0, Act.SCRATCH: 2.0, Act.PAT: 2.2, Act.YAWN: 2.5, Act.SIGH: 2.2, Act.FLICK: 0.9, Act.ROCK: 2.6, Act.FEET: 2.4, Act.STRETCH: 2.7, Act.SNEEZE: 1.5}
## How soft each kind of ear is: long ones flop, small ones hardly move.
const EARS := {"rabbit": 1.0, "half": 1.0, "lop": 1.15, "floppy": 1.1, "side": 0.8, "fox": 0.42, "wolf": 0.42, "cat": 0.36, "fold": 0.3,
	"mouse": 0.30, "round": 0.20, "small": 0.25, "fins": 0.35, "elf": 0.12, "human": 0.0}
const LOOSE_HATS := ["straw_hat", "beanie", "big_bow", "bucket_hat", "party_hat", "witch_hat", "pirate_hat", "manta_hood", "flower_crown", "lantern_hat"]
const NEAR := 8.0                   # metres from the camera where every picture counts
const FAR := 20.0                  # and where every third will do
const CROWD := 10                  # more than this many close by, and only the closest get all of it

## One set for each delta in use, so every spring in the game shares its sums.
class Springs:
	var d := -1.0
	var turn_a := 0.0
	var turn_b := 0.0
	var walk_a := 0.0
	var walk_b := 0.0
	var head_a := 0.0
	var head_b := 0.0
	var lean_a := 0.0
	var lean_b := 0.0
	var squash_a := 0.0
	var squash_b := 0.0
	var belly_a := 0.0
	var belly_b := 0.0
	var arm_a := 0.0
	var arm_b := 0.0
	var stiff_a := 0.0
	var stiff_b := 0.0
	var flop_a := 0.0
	var flop_b := 0.0
	var tail_a := 0.0
	var tail_b := 0.0
	var tip_a := 0.0
	var tip_b := 0.0
	var hair_a := 0.0
	var hair_b := 0.0
	var side_a := 0.0
	var side_b := 0.0
	var sit_a := 0.0
	var sit_b := 0.0
	var k6 := 0.0                  # plain easing, this much of the way
	var k8 := 0.0
	var k12 := 0.0
	var k16 := 0.0
	var k28 := 0.0

	func fit(delta: float) -> void:
		d = delta
		var two: Vector2
		k6 = 1.0 - exp(-6.0 * d)
		k8 = 1.0 - exp(-8.0 * d)
		k12 = 1.0 - exp(-12.0 * d)
		k16 = 1.0 - exp(-16.0 * d)
		k28 = 1.0 - exp(-28.0 * d)
		two = _one(8.4, 0.60)
		turn_a = two.x
		turn_b = two.y
		two = _one(11.5, 0.74)
		walk_a = two.x
		walk_b = two.y
		two = _one(15.0, 0.60)
		head_a = two.x
		head_b = two.y
		two = _one(8.6, 0.40)
		lean_a = two.x
		lean_b = two.y
		two = _one(17.0, 0.34)
		squash_a = two.x
		squash_b = two.y
		two = _one(14.0, 0.20)
		belly_a = two.x
		belly_b = two.y
		two = _one(18.0, 0.46)
		arm_a = two.x
		arm_b = two.y
		two = _one(19.0, 0.24)
		stiff_a = two.x
		stiff_b = two.y
		two = _one(10.5, 0.20)
		flop_a = two.x
		flop_b = two.y
		two = _one(8.5, 0.28)
		tail_a = two.x
		tail_b = two.y
		two = _one(7.0, 0.24)
		tip_a = two.x
		tip_b = two.y
		two = _one(9.5, 0.20)
		hair_a = two.x
		hair_b = two.y
		two = _one(3.1, 0.80)
		side_a = two.x
		side_b = two.y
		two = _one(13.5, 0.56)
		sit_a = two.x
		sit_b = two.y

	## `w` is how quick, `z` how much of a swing it kills. Solved backwards, so nothing flies off at
	## ten pictures a second, and what that damps by itself is taken off, so it looks the same at 144.
	func _one(w: float, z: float) -> Vector2:
		var k := w * w
		var c := maxf(0.0, 2.0 * z * w - k * d)
		var b := 1.0 / (1.0 + c * d + k * d * d)
		return Vector2(k * d * b, b)

static var everybody: Array[CritterLife] = []
static var _voices := {}           # who talks -> when we last heard them
static var _notices: Array = []    # [where, until, how far it's seen]
static var _springs: Array[Springs] = [Springs.new(), Springs.new()]
static var _lively := 1.0          # less with Sway turned down
static var _lively_at := -1
static var _close := 0             # how many are close to the camera, counted once a second
static var _close_was := 0
static var _close_at := -1
static var _last_act := -100.0     # when somebody close by last did a little thing
static var _loose_felt: ShaderMaterial

# What others say.
var head := Node3D.new()
var hand := Node3D.new()
var pace := 0.0          # how fast the legs go
var swimming := false
var floating := false
var gripping := false
var holding := 0.0              # both arms this far up in front, on a bar
var recline := 0.0
var riding := false
var asleep := false
var dozing := false      # eyes shut, sitting up
var sitting := false
var wave := Vector2.ZERO
var world_animation := false
var animation_offset := 0.0
var working := 0.0
var talking := 0.0       # 0 to 1, how far the mouth is open
var seen := Seen.WHOLE
var born := 0                    # who this is, for a rhythm of their own. 0: from how they look
var steered := false             # somebody looks through these eyes, so the head goes where they look
var aims := false                # what's in the paw points somewhere: the body follows closely
var load := 0.0                  # 0 to 1, how heavy what they carry is
var ground: Node3D:              # what they stand on, when that moves too
	set(to):
		if to != ground:
			ground = to
			_within = to != null and to.is_ancestor_of(self)
			_fresh = true
var tilt := Basis.IDENTITY       # how what they sit on leans just now, for a boat on the waves
var blown := 0.0                 # a strong wind lays ears, tail, hair and cloth back, 0 to 1
var blown_way := Vector2(0, -1)  # where it comes from, seen from us: to the side, and behind
var eye_on := Vector3.INF        # the place in the world they look at, if somebody says so
var backrest := INF             # what we lean against while sitting, see BACKRESTS
var hooded := false             # in the hanging chair, with a shell round our head
var snug := {}                  # how they fit under the glass of a small ship, see SubSnug
var moods: CritterMoods          # glad, laughing, falling, shaking the water off
var fig: Figure

# The body itself.
var _body := Node3D.new()
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _ears: Array[Node3D] = []
var _tail := Node3D.new()
var _eyes := Node3D.new()
var _mouth := Node3D.new()
var _back := Node3D.new()       # backpacks, capes and wings, so they can fold in
var _skirt := Node3D.new()      # stands out when you stand, folds in when you swim or lie down
var _slid := 0.0                # how far we moved up for a backrest
var _eye_line := 0.0
var _t := 0.0                    # how far the legs are in their round
var _clock := 0.0
var _blink := 2.0

# The joints in between.
var sway: Node3D
var neck: Node3D
var gaze: Node3D
var hips: Array[Node3D] = []

# Who they are.
var _soft_ears := 0.4
var _wags := false
var _long_skirt := false
var _breath := 2.0
var _phase := 0.0
var _every_act := 10.0
var _zest := 1.0
var _limp := Quaternion.IDENTITY           # turns the right arm from holding to hanging
var _limp_all := Basis.IDENTITY
var _loose_head: MeshInstance3D
var _loose_trunk: Array[MeshInstance3D] = []
var _loose_tail: MeshInstance3D
var _loose_cloth := false                  # something on the trunk hangs, not only the belly

# How they move just now.
var _fresh := true
var _owed := 0.0
var _skip := 0
var _every := 1
var _until_look := 0
var _counted := -1
var _faced := Vector3.ZERO
var _within := false             # they're part of what they stand on, not only drawn there
var _aloft := 0.0
var _was := Vector3.ZERO
var _v := Vector3.ZERO
var _along := 0.0
var _aside := 0.0
var _yaw := 0.0                  # where the body faces, on the ground they stand on
var _yaw_v := 0.0
var _seen_yaw := 0.0             # where they faced a moment ago
var _turning := false
var _patience := 0.0
var _come := 0.0                 # how far the body has come round after the head
var _crick := 0.0                # how long the neck has been bent too far
var _drift := Vector3.ZERO       # where they were going a moment ago
var _brake := 0.0
var _slip := Vector3.ZERO        # sliding on a little before they turn about
var _slip_v := Vector3.ZERO
var _feet := Vector2.ZERO        # where each foot points
var _foot := -1                  # the one in the air
var _foot_t := 0.0
var _foot_from := 0.0
var _going := 0.0
var _stepped := 0
var _air := 0                    # 0 on the ground, 1 going up, 2 coming down
var _fell := 0.0
var _h := Vector3.ZERO           # the head: up, round, over
var _h_v := Vector3.ZERO
var _lean := Vector2.ZERO        # forward and aside
var _lean_v := Vector2.ZERO
var _squash := 0.0
var _squash_v := 0.0
var _gut := Vector3.ZERO
var _gut_v := Vector3.ZERO
var _a := Vector4.ZERO           # arms: left round and aside, right round and aside
var _a_v := Vector4.ZERO
var _wind := 0.0                 # winding up before a big move of the arm
var _hang := 0.0                 # the right arm, 0 holds and 1 hangs
var _e := Vector4.ZERO           # ears: left back and out, right back and out
var _e_v := Vector4.ZERO
var _w := Vector2.ZERO           # the tail, up and round
var _w_v := Vector2.ZERO
var _tip := Vector3.ZERO         # its end
var _tip_v := Vector3.ZERO
var _hair := Vector4.ZERO
var _hair_v := Vector4.ZERO
var _cloth := Vector4.ZERO
var _cloth_v := Vector4.ZERO
var _side := 0.0                 # which foot they stand on, -1 to 1
var _side_v := 0.0
var _side_to := 1.0
var _side_left := 3.0
var _sit := 0.0
var _sit_v := 0.0
var _legs_told := Vector4.ZERO
var _legs_quiet := 0
var _ears_told := Vector4.INF
var _tail_told := Vector2.INF
var _hair_told := Vector4.INF
var _cloth_told := Vector4.INF
var _gut_told := Vector4.INF
var _tip_told := Vector3.INF
var _twist := 0.0
var _sure_at := -10
var _hello := 0.0                # how long they've been waving
var _posed := 0.0
var _still_at := -10
var _still := 0.0
var _nodded := 0.0
var _nod_at := -10
var _nod := 0.0
var _full := false               # something in the right paw
var _eyes_at := Vector2.ZERO
var _heed := 1.0                 # whether this head is ours to turn
var _notice := 0.0               # until we look for something to look at
var _see := Vector3.INF
var _see_who: CritterLife
var _quiet := 0.0                # how long we've been standing about
var _act := Act.NOTHING
var _act_t := 0.0
var _act_slot := -1
var _act_side := 1.0
var _stretched := false
var _was_talking := 0.0
var _open := 1.0
var _arm_own: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]


# ------------------------------------------------------------------ made and unmade

## The joints, once, when there's a tree to be in.
func _put_together() -> void:
	sway = Node3D.new()
	neck = Node3D.new()
	gaze = Node3D.new()
	add_child(sway)
	sway.add_child(_body)
	_body.add_child(neck)
	neck.add_child(head)
	head.add_child(gaze)
	gaze.add_child(_eyes)
	for i in 2:
		hips.append(Node3D.new())
		_body.add_child(hips[i])


func _enter_tree() -> void:
	everybody.append(self)
	_fresh = true


func _exit_tree() -> void:
	everybody.erase(self)
	_voices.erase(self)


## After every change of clothes: how these ears hang, whose rhythm this is.
func _get_to_know(look: Dictionary, ears: String) -> void:
	_soft_ears = EARS.get(ears, 0.4)
	_wags = look.animal in ["dog", "wolf"]
	_long_skirt = look.wear.get("bottom", [""])[0] == "long_skirt"
	var who := absi(born if born != 0 else hash([look.animal, look.get("fur", 0), look.get("body", ""), look.get("name", "")]))
	_breath = 1.75 + 0.7 * _part(who, 1)
	_phase = 40.0 * _part(who, 2)
	_every_act = 5.0 + 4.0 * _part(who, 3)
	_zest = 0.82 + 0.36 * _part(who, 4)
	var hold := fig.hands[1].normalized()
	var hung := (fig.hands[0] * Vector3(-1, 1, 1)).normalized()
	_limp = Quaternion(hold, hung)
	_limp_all = Basis(_limp)
	_ears_told = Vector4.INF
	_tail_told = Vector2.INF
	_hair_told = Vector4.INF
	_cloth_told = Vector4.INF
	_gut_told = Vector4.INF
	_tip_told = Vector3.INF


static func _part(who: int, n: int) -> float:
	return absi(hash(who * 31 + n * 7919)) % 1000 / 999.0


## Material for what has something hanging on it.
static func loose_felt() -> ShaderMaterial:
	if _loose_felt == null:
		_loose_felt = ShaderMaterial.new()
		_loose_felt.shader = preload("res://shaders/plush_loose.gdshader")
	return _loose_felt


## Before somebody puts on a piece of clothing: how much there is of each part.
static func marks(kits: Dictionary) -> Array[int]:
	return [kits.torso.verts.size(), kits.back.verts.size(), kits.face.verts.size()]


## And after it: what of it hangs.
static func let_hang(slot: String, id: String, kits: Dictionary, was: Array[int]) -> void:
	match slot:
		"top":
			if id in ["raincoat", "big_hoodie"]:
				kits.torso.hang(was[0], Hangs.SKIRT, 0.6)
		"neck":
			if id == "scarf":
				kits.torso.hang(was[0], Hangs.SCARF, 1.0)
		"back":
			kits.back.hang(was[1], Hangs.CAPE if id == "cape" else (Hangs.WINGS if id.ends_with("wings") else Hangs.BAG), 1.0)
		"hat":
			if id in LOOSE_HATS:
				kits.face.hang(was[2], Hangs.HAIR, 0.55 if id in ["bucket_hat", "straw_hat", "pirate_hat", "lantern_hat"] else 0.8)


# ------------------------------------------------------------------ what others may ask

## Somebody has put this body somewhere on purpose, this frame. 1 is exactly there, a half keeps it
## from turning away from what the paws are on.
func be_still(much := 1.0) -> void:
	var frame := Engine.get_process_frames()
	if _still_at != frame:
		_still_at = frame
		_still = 0.0
	_still = maxf(_still, much)


## The same for the head: a kiss lands on the cheek.
func hold_head(much := 1.0) -> void:
	var frame := Engine.get_process_frames()
	if _nod_at != frame:
		_nod_at = frame
		_nod = 0.0
	_nod = maxf(_nod, much)


## These paws have to be somewhere in time: on another paw, round a friend, under a fish.
func sure_paws() -> void:
	_sure_at = Engine.get_process_frames()


## The arm as the body itself holds it this frame.
func own_arm(i: int) -> Basis:
	return _arm_own[i]


## Something happens there: whoever is near and has nothing better to do looks.
static func look_there(at: Vector3, seconds := 1.6, reach := 9.0) -> void:
	if _notices.size() > 12:
		_notices.pop_front()
	_notices.append([at, Time.get_ticks_msec() + int(seconds * 1000.0), reach * reach])


## A paw up and a wave, the way players do it, for somebody who sees a friend coming.
func greet() -> void:
	if _hello <= 0.0:
		_hello = 0.001


func _wave_hello(d: float) -> void:
	_hello += d
	var on := smoothstep(0.0, 0.2, _hello) * (1.0 - smoothstep(1.5, 1.85, _hello))
	wave = Vector2(0.07, -2.13 + 0.42 * sin(_hello * 11.0 * _zest)) * on
	_arms[0].scale = Vector3(1.0 + 0.57 * on, 1.0 + 0.98 * on, 1.0 + 0.57 * on)
	CritterMoods.of(self).be_glad(0.12)
	if _hello >= HELLO:
		_hello = 0.0
		wave = Vector2.ZERO


## A knock: the body gives and swings back. For hits, landings and big surprises.
func jolt(much: float) -> void:
	_squash_v += 3.0 * much
	_shaken(1.4 * much)


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_fresh = true
		return
	_owed += delta
	_skip -= 1
	var frame := Engine.get_process_frames()
	# Whoever turns or is posed can't wait: the joints make up for how the rest is turned.
	if _skip > 0 and frame - _still_at > 5 and frame - _nod_at > 5 and _owed < 0.09 and global_basis.z.is_equal_approx(_faced):
		return
	_until_look -= 1
	if _until_look <= 0:
		_how_far()
	_skip = _every
	var d := _owed
	_owed = 0.0
	if d <= 0.0:
		return
	if d > 0.3:                            # after a pause, or for a photo
		_fresh = true
	if moods != null:
		moods.before(self)
	_live(minf(d, 0.6), frame)
	if moods != null:
		moods.play(self, d)


## Far away and behind the camera half as often, or less, looks the same.
func _how_far() -> void:
	_until_look = 14 + randi() % 6
	_ears_told = Vector4.INF              # somebody else may have moved them
	_tail_told = Vector2.INF
	if _lively_at != Engine.get_process_frames():
		_lively_at = Engine.get_process_frames()
		_lively = lerpf(0.45, 1.0, clampf(float(Settings.now.get("sway", 1.0)), 0.0, 1.0))
	_every = 1
	var cam := get_viewport().get_camera_3d()
	if cam == null or seen == Seen.INSIDE:
		return
	var to := global_position - cam.global_position
	var gap := to.length() * cam.fov / 75.0
	var second := int(Clock.now)
	if second != _close_at:
		_close_at = second
		_close_was = _close
		_close = 0
	if gap < NEAR and _counted != second:
		_counted = second
		_close += 1
	if gap > FAR * 2.0:
		_every = 5
	elif gap > FAR or gap > 5.0 and to.dot(-cam.global_basis.z) < 0.0:
		_every = 3
	elif gap > (NEAR if _close_was <= CROWD else NEAR * 0.5):
		_every = 2


func _live(d: float, frame: int) -> void:
	var p := _springs[0]
	if p.d != d:
		p = _springs[1]
		if p.d != d:
			p = _springs[0 if _every == 1 else 1]
			p.fit(d)
	_clock = Clock.now + animation_offset if world_animation else _clock + d
	if seen == Seen.INSIDE:
		_from_above(d, p)
		return
	if _hello > 0.0:
		_wave_hello(d)
	var still := not swimming and not riding and not asleep and not sitting and not floating
	var free := not asleep and not riding and not floating and snug.is_empty()
	var stands := still and free

	# ------------------------------ where the body is, and how it gets there
	var at := global_transform
	_faced = at.basis.z
	if ground != null:
		if is_instance_valid(ground):
			at = (ground.global_transform if _within else ground.get_global_transform_interpolated()).affine_inverse() * at
		else:
			ground = null
	var yaw := atan2(at.basis.z.x, at.basis.z.z)
	if at.basis.y.y < 0.35 * scale.y and not _fresh:
		yaw = _turned_over(at.basis)
	_seen_yaw = yaw
	var moved := at.origin - _was
	_was = at.origin
	if _fresh or moved.length_squared() > 6.0:
		_begin(yaw)
		moved = Vector3.ZERO
	_v += (moved / d - _v) * p.k16
	var speed := Vector2(_v.x, _v.z).length()

	# Whoever poses this body wants it exactly where they put it.
	var want_still := _still if frame - _still_at <= 1 + _every else 0.0
	_posed = move_toward(_posed, want_still, d * (15.0 if want_still > _posed else 3.0))        # most come to it gently themselves
	var want_nod := _nod if frame - _nod_at <= 1 + _every else 0.0
	_nodded = move_toward(_nodded, want_nod, d * (15.0 if want_nod > _nodded else 3.0))
	var loose := (1.0 - _posed) * _lively

	# ------------------------------ which way: the head first, then the body, then the feet
	var goes := stands and pace > 0.45
	var before := _yaw
	var busy := aims or gripping or holding > 0.0
	if _come != 0.0 and (not stands or goes or busy or _posed > 0.05 or working != 0.0):
		_come = 0.0
	var to_yaw := yaw + _come
	var off := wrapf(to_yaw - _yaw, -PI, PI)
	if stands and _air == 0:
		_brakes(d, p, speed, off, goes)
	else:
		_brake = 0.0
	if stands and _posed < 0.5:
		var most := 0.12 if busy else (0.36 if _full else 0.72)
		if goes:
			_turning = true
		elif absf(off) > most:
			_patience += d
			_turning = _turning or _patience > 0.09
		elif absf(off) > 0.10:             # crooked for a while: they put themselves straight
			_patience += d * 0.08
			_turning = _turning or _patience > 0.09
		else:
			_patience = 0.0
		if _turning:
			if _brake > 0.0:                    # first they stop
				_yaw_v *= p.walk_b
			else:
				_yaw_v = clampf(_yaw_v * (p.walk_b if goes or busy else p.turn_b) + off * (p.walk_a if goes or busy else p.turn_a), -9.5, 9.5)
			if not goes and absf(off) < 0.03 and absf(_yaw_v) < 0.2:
				_turning = false
				_patience = 0.0
		else:
			_yaw_v *= p.turn_b
	elif swimming and free:
		_yaw_v = clampf(_yaw_v * p.walk_b + off * p.walk_a, -9.0, 9.0)
	else:
		_yaw = lerp_angle(_yaw, yaw, p.k16)
		_yaw_v = 0.0
		_turning = false
		_patience = 0.0
	_yaw += _yaw_v * d
	var turned := wrapf(_yaw - before, -PI, PI)
	var rest := wrapf(_yaw - yaw, -PI, PI)           # how far the body still is from where it's told
	if absf(rest) > 2.6 and not _turning:
		_yaw = yaw
		rest = 0.0
	var spin := _yaw_v

	# How fast that is, forward and to the side, as the body sees it.
	var s := sin(_yaw)
	var c := cos(_yaw)
	var along := -(_v.x * s + _v.z * c)
	var aside := _v.x * c - _v.z * s
	if goes and speed < 0.3:                 # walking on the spot, or on something that carries them
		along = pace
		aside = 0.0
	var push := along - _along
	var shove := aside - _aside
	_along = along
	_aside = aside

	# ------------------------------ up and down again
	if stands:
		if _air == 0:
			if _v.y > 3.0 or _v.y < -4.2:
				_air = 1 if _v.y > 0.0 else 2
				_fell = 0.0
				if _air == 1:
					_squash_v -= 3.0 * loose
				_foot = -1
		else:
			_fell = minf(_fell, _v.y)
			_aloft = _aloft + d if absf(_v.y) < 0.3 else 0.0
			if _air == 1 and _v.y < 0.0 or _aloft > 0.12:              # or it was a ladder, and they're up
				_air = 2
			if _air == 2 and _v.y > maxf(_fell * 0.55, -1.2):
				var hard := clampf(-_fell / 6.0, 0.25, 1.6)
				_air = 0
				_squash_v += 6.2 * hard * loose
				_lean_v.x += 1.1 * hard * loose
				_h_v.x -= 2.2 * hard * loose
				_shaken(2.4 * hard)
				_stepped = -1
	else:
		_air = 0
	var up := 1.0 if _air != 0 else 0.0

	# ------------------------------ legs
	_going += ((clampf(pace / 4.0, 0.0, 1.0) if stands and _air == 0 and _brake <= 0.0 else 0.0) - _going) * (p.k12 if _brake <= 0.0 else p.k28)
	if _going < 0.004:
		_going = 0.0
	var runs := clampf((pace - 3.7) / 2.0, 0.0, 1.0)
	var heavy := load
	_t += d * ((4.0 + pace * 2.2) * (1.0 + 0.25 * heavy) if goes or swimming else (4.0 if not stands else 6.5 * signf(_going)))
	var beat := sin(_t)
	var off_beat := cos(_t)
	if _going > 0.12 and stands:
		var steps := floori((_t - PI * 0.5) / PI)
		if steps != _stepped:
			# A foot comes down: everything above it gives a little.
			if _stepped != -1:
				_squash_v += (0.75 + 0.75 * runs + 0.5 * heavy) * _going * loose
				_shaken(0.55 + 0.6 * runs)
				_gut_v.y -= (0.16 + 0.12 * runs) * _going * loose
			_stepped = steps
	var forward := 1.0
	var sidle := 0.0
	if speed > 0.4:
		forward = clampf(along / speed, -1.0, 1.0)
		sidle = clampf(aside / speed, -1.0, 1.0)
	if goes or not stands or _air != 0 or _going > 0.15:
		_feet = Vector2(_yaw, _yaw)
		_foot = -1
	elif _turning or _foot >= 0 or absf(_feet.x - _yaw) + absf(_feet.y - _yaw) > 0.03:
		_step(d, to_yaw, spin, loose)

	# ------------------------------ leaning into it, and swinging past the end of it
	var lean_to := Vector2(-(along * 0.026 + 0.05 * runs * _going) + 0.13 * heavy, clampf(-spin * (0.018 + 0.012 * speed), -0.20, 0.20)) if stands else Vector2.ZERO
	if stands and _air == 0:
		lean_to.x += minf(0.0, head.rotation.x + 0.35) * 0.36        # to see their own feet they bend a little
	if _brake > 0.0:
		lean_to.x = 0.30
	if blown > 0.0 and stands:
		lean_to += Vector2(blown_way.y, -blown_way.x) * 0.10 * blown           # against it
	if _air != 0:
		lean_to.x = -0.05 * signf(along) * minf(absf(along), 1.0)
	if _brake <= 0.0:
		_lean_v.x -= absf(push) * 0.46 * signf(along + 0.001) * loose
	_lean_v.y -= shove * 0.25 * loose
	_lean_v = _lean_v * p.lean_b + (lean_to - _lean) * p.lean_a
	_lean += _lean_v * d
	_lean = _lean.clamp(Vector2(-0.42, -0.32), Vector2(0.34, 0.32))
	_quiet = _quiet + d if stands and not goes and _air == 0 and absf(spin) < 0.3 and _posed < 0.2 else 0.0

	# From one foot to the other, when it feels like it.
	_side_left -= d
	if _side_left <= 0.0:
		_side_left = randf_range(2.2, 6.0) / _zest
		_side_to = -signf(_side_to) * randf_range(0.55, 1.0) if randf() > 0.12 else 0.0
	_side_v = _side_v * p.side_b + ((_side_to if _quiet > 0.5 else 0.0) - _side) * p.side_a
	_side += _side_v * d
	var stood := _side * loose

	# ------------------------------ squash and stretch
	var tall := 0.07 if _brake > 0.0 else 0.0
	if _air != 0:
		tall = -0.12 if _v.y > 0.5 else -0.05
	var act := _what_they_do(d, frame, stands, loose)       # yawns, scratches and so on
	_squash_v = _squash_v * p.squash_b + (tall * loose + act.press - _squash) * p.squash_a
	_squash = clampf(_squash + _squash_v * d, -0.26, 0.30)

	# ------------------------------ sitting down with a plop, and up again
	var sat := 1.0 if sitting or riding else 0.0
	if _sit_v == 0.0 and absf(sat - _sit) > 0.5:
		_squash_v += 3.6 * loose if sat > 0.5 else -2.6 * loose
		_h_v.x -= 2.4 * loose * (1.0 if sat > 0.5 else -0.5)
		_shaken(1.5)
	if sat != _sit or _sit_v != 0.0:
		_sit_v = _sit_v * p.sit_b + (sat - _sit) * p.sit_a
		_sit += _sit_v * d
		if absf(sat - _sit) < 0.002 and absf(_sit_v) < 0.02:
			_sit = sat
			_sit_v = 0.0

	# ------------------------------ the body goes where all that puts it
	var lean := -0.92 if riding else (-1.15 if swimming else (1.5 if asleep else 0.0))
	if floating:
		lean = 0.22 + recline * 0.69 + sin(Clock.now * 1.9) * 0.06
	if swimming and free:
		lean += clampf(-_v.y * 0.05, -0.2, 0.25)
	var turn := _body.rotation
	if turn.x != lean or turn.z != 0.0:
		turn.x = lerp_angle(turn.x, lean, p.k8) if absf(turn.x - lean) > 0.0002 else lean
		turn.z = lerpf(turn.z, 0.0, p.k8) if absf(turn.z) > 0.0002 else 0.0
		_body.rotation = turn
	var rise := 0.04 if riding else (0.5 + 0.03 * sin(_clock * _breath * 0.8) if swimming else 0.0)
	if floating:
		_body.position.y = 0.49 - recline * 0.21 + sin(Clock.now * 1.9) * 0.037
	else:
		var high := _body.position.y
		if absf(high - rise) > 0.0003:
			_body.position.y = lerpf(high, rise, p.k12)
	if sitting or _slid > 0.0:
		_move_up(p.k12)
	var bob := _going * lerpf(0.030 * absf(off_beat), 0.082 * absf(beat), runs) if stands else 0.0
	var waddle := -0.070 * off_beat * _going * (1.0 + 0.5 * heavy) if stands else 0.0
	var roll := waddle - 0.058 * stood + _lean.y + act.roll
	var pitch := (_lean.x + act.pitch) * (0.35 if busy and not aims else 1.0)       # not into the plates they carry
	var shift := (0.022 * off_beat * _going + 0.046 * stood + act.shift) if stands else 0.0
	if swimming and free:
		roll = clampf(-spin * 0.16, -0.5, 0.5) + 0.10 * beat
	var hold := 1.0 - _posed
	var tipped := Vector3.ZERO
	var round_ := rest * (1.0 - minf(1.0, _posed * 2.0)) if stands or swimming or sitting else 0.0
	if stands or swimming and free:
		# First leaning, then turning, all of it over the feet.
		sway.transform = Transform3D(Basis.from_euler(Vector3(pitch * hold, 0.0, roll * hold)).rotated(Vector3.UP, round_), Vector3(cos(round_) * shift * hold, bob * (1.0 - _posed * 0.7), -sin(round_) * shift * hold))
		if _slip != Vector3.ZERO:
			sway.position += _slip.rotated(Vector3.UP, -yaw) / scale.x * loose
	elif sitting and free:
		var on := Basis.from_euler(Vector3(pitch * 0.5 * hold, 0.0, roll * 0.5 * hold))
		if tilt != Basis.IDENTITY:
			var root := global_basis.orthonormalized()
			var with := root.inverse() * tilt * root
			on = with * on
			tipped = with.get_euler()
		sway.transform = Transform3D(on.rotated(Vector3.UP, round_), Vector3.ZERO)
	elif sway.transform != Transform3D.IDENTITY:
		sway.transform = sway.transform.interpolate_with(Transform3D.IDENTITY, p.k12)
		if sway.transform.origin.length_squared() < 0.00001 and sway.transform.basis.x.x > 0.99999 and sway.transform.basis.y.y > 0.99999:
			sway.transform = Transform3D.IDENTITY
	var breath := sin(_clock * (1.3 if asleep else _breath) + _phase) * (0.02 if asleep else 0.012) + act.chest
	var flat := clampf(_squash, -0.24, 0.26)
	_body.scale = Vector3(1.0 + breath * 0.6 + flat * 0.55, 1.0 + breath - flat, 1.0 + breath * 0.6 + flat * 0.55) * SCALE

	_walk_legs(p, stands, forward, sidle, beat, off_beat, runs, heavy, up, pitch * hold, roll * hold, shift * hold, act)

	# ------------------------------ the head
	var wish := head.rotation
	if moods != null:
		wish -= moods.on_head(self)
	var face := Vector2.ZERO
	if free or sitting:
		face = _look_about(d, at.origin, yaw, wish, stands and not goes and working == 0.0 and _posed <= 0.05 and not busy, act)
	var neck_to := clampf(wrapf(wish.y + face.y - round_, -PI, PI), -MOST_TURN, MOST_TURN)
	_h.y -= turned if stands or sitting or swimming and free else 0.0        # the body turns under it
	var target := Vector3(wish.x + face.x, neck_to, act.tilt - 0.07 * stood - (0.10 if _hello > 0.0 and _hello < 1.5 else 0.0))
	_h_v = _h_v * p.head_b + (target - _h) * p.head_a
	_h += _h_v * d
	_h.y = clampf(_h.y, -MOST_TURN - 0.1, MOST_TURN + 0.1)
	_h.x = clampf(_h.x, minf(-0.75, target.x - 0.1), maxf(0.75, target.x + 0.1))
	var own := 1.0 - _nodded
	# Whatever the body does under it, the head keeps calmer.
	var over := Vector3(clampf(_h.x - wish.x - pitch * 0.72 - tipped.x * 0.6, -0.7, 0.7), _h.y - wish.y, clampf(_h.z - roll * 0.72 - spin * 0.018 - tipped.z * 0.6, -0.5, 0.5)) * own
	var nods := Basis.from_euler(over)
	# Up and down they nod about the middle of the head, more than about its foot, or the neck opens.
	var about := NAPE * (1.0 if wish.x + over.x > 0.0 else CHIN)
	var nape := about - nods * (Basis.from_euler(wish) * about)
	neck.transform = Transform3D(nods, NECK - nods * NECK + nape * own + Vector3(0.0, -bob * 0.45 - minf(flat, 0.0) * 0.05, 0.0))

	_see_and_say(d, p, Vector2(target.x - _h.x, target.y - _h.y), act)
	_swing_arms(d, p, stands, beat, runs, up, loose, act)
	_trail(d, p, stands, push, shove, spin, turned, beat, loose, act, speed)


# ------------------------------------------------------------------ the parts of it

## From nothing: no swing left over from wherever they were.
func _begin(yaw: float) -> void:
	_fresh = false
	_yaw = yaw
	_yaw_v = 0.0
	_v = Vector3.ZERO
	_along = 0.0
	_aside = 0.0
	_turning = false
	_patience = 0.0
	_come = 0.0
	_crick = 0.0
	_drift = Vector3.ZERO
	_brake = 0.0
	_slip = Vector3.ZERO
	_slip_v = Vector3.ZERO
	_feet = Vector2(yaw, yaw)
	_foot = -1
	_air = 0
	_stepped = -1
	_h = Vector3(head.rotation.x, head.rotation.y, 0.0)
	_h_v = Vector3.ZERO
	_lean = Vector2.ZERO
	_lean_v = Vector2.ZERO
	_squash = 0.0
	_squash_v = 0.0
	_gut = Vector3.ZERO
	_gut_v = Vector3.ZERO
	_sit = 1.0 if sitting or riding else 0.0
	_sit_v = 0.0
	_going = clampf(pace / 4.0, 0.0, 1.0)
	_a = Vector4(-wave.x * 1.68, wave.y, -working, 0.0)
	_a_v = Vector4.ZERO
	_full = _paw_full()
	_hang = 0.0 if _full else 1.0
	_e = Vector4.ZERO
	_e_v = Vector4.ZERO
	_w = Vector2.ZERO
	_w_v = Vector2.ZERO
	_tip = Vector3.ZERO
	_tip_v = Vector3.ZERO
	_hair = Vector4.ZERO
	_hair_v = Vector4.ZERO
	_cloth = Vector4.ZERO
	_cloth_v = Vector4.ZERO
	_quiet = 0.0
	_act = Act.NOTHING
	_side_left = randf_range(0.5, 5.0)


func _paw_full() -> bool:
	for thing: Node in hand.get_children():
		if thing is Node3D and (thing as Node3D).visible and not (thing is MeshInstance3D and (thing as MeshInstance3D).mesh == null):
			return true
	return false


## What hangs gets a knock from below.
func _shaken(much: float) -> void:
	var m := much * _lively
	_e_v += Vector4(-1.5, 0.7, -1.5, -0.7) * m * _soft_ears
	_w_v.x += 0.9 * m
	_tip_v.y -= 0.35 * m
	_hair_v.y -= 0.42 * m
	_cloth_v.y -= 0.30 * m


## Who turns about while going fast stops first: heels down, leaning back, sliding a little, and
## only then round and off.
func _brakes(d: float, p: Springs, speed: float, off: float, goes: bool) -> void:
	var flat := Vector3(_v.x, 0.0, _v.z)
	var fast := _drift.length()
	if _brake > 0.0:
		_brake -= d
		if _brake <= 0.0:
			_brake = 0.0
			_drift = flat
			_lean_v.x -= 2.4 * _lively
			_squash_v -= 2.4 * _lively
			_stepped = -1
	elif goes and fast > 2.0 and absf(off) > 0.9 and flat.dot(_drift) < 0.5 * fast * fast and speed < fast + 1.0:
		_brake = BRAKES
		_slip_v += _drift * 1.1
		_shaken(1.2)
	else:
		_drift += (flat - _drift) * p.k6
	if _slip_v != Vector3.ZERO:
		var b := 1.0 / (1.0 + 20.0 * d + 100.0 * d * d)
		_slip_v = (_slip_v - _slip * 100.0 * d) * b
		_slip += _slip_v * d
		if _slip.length_squared() < 0.000004 and _slip_v.length_squared() < 0.0001:
			_slip = Vector3.ZERO
			_slip_v = Vector3.ZERO


## On the spot a turn is made of small steps, the foot on that side first.
func _step(d: float, yaw: float, spin: float, loose: float) -> void:
	var to := yaw if _turning else _yaw
	if _foot < 0:
		var a := wrapf(to - _feet.x, -PI, PI)
		var b := wrapf(to - _feet.y, -PI, PI)
		var which := 0 if absf(a) > absf(b) + 0.03 or absf(absf(a) - absf(b)) <= 0.03 and a > 0.0 else 1
		var worst := a if which == 0 else b
		if absf(worst) > (0.34 if _turning else 0.09) and (_turning and absf(spin) > 0.5 or not _turning):
			_foot = which
			_foot_t = 0.0
			_foot_from = _feet[which]
	if _foot >= 0:
		_foot_t += d / 0.17
		var far := clampf(wrapf(to - _foot_from, -PI, PI), -1.25, 1.25)
		_feet[_foot] = _foot_from + far * smoothstep(0.0, 1.0, _foot_t)
		if _foot_t >= 1.0:
			_foot = -1
			_squash_v += 0.85 * loose
			_shaken(0.4)
	for i in 2:                             # a foot can't stay behind for ever
		_feet[i] = _yaw + clampf(wrapf(_feet[i] - _yaw, -PI, PI), -0.95, 0.95)


func _walk_legs(p: Springs, stands: bool, forward: float, sidle: float, beat: float, off_beat: float, runs: float, heavy: float, up: float, pitch: float, roll: float, shift: float, act: Doing) -> void:
	if stands:
		if _going == 0.0 and _foot < 0 and _brake <= 0.0 and up == 0.0 and act.leg < 0 and _sit == 0.0:
			var told := Vector4(pitch, roll, shift, _side + _feet.x - _yaw)
			if _legs_quiet > 6 and (told - _legs_told).length_squared() < 0.000004:
				return
			_legs_told = told
			_legs_quiet += 1
		else:
			_legs_quiet = 0
		# The lean is only for what's above: feet stay flat on the ground.
		var flat := Basis.from_euler(Vector3(pitch, 0.0, roll)).transposed()
		var back := flat * Vector3(-shift / SCALE, 0.0, 0.0)
		var long := (0.095 + 0.065 * runs) * _going * (1.0 - 0.45 * heavy)
		var high := (0.060 + 0.055 * runs) * _going
		for i in 2:
			var way := 1.0 if i == 0 else -1.0
			var lift := maxf(0.0, off_beat * way) * high
			var out := beat * way * long
			var pad := wrapf(_feet[i] - _yaw, -PI, PI)
			var tip := 0.0
			if _foot == i:
				var part := sin(PI * minf(_foot_t, 1.0))
				lift += 0.075 * part
				tip = -0.22 * part
			if up > 0.0:
				lift += 0.05
				tip += 0.45 + 0.18 * way
			if _brake > 0.0:
				var dig := sin(PI * clampf(_brake / BRAKES, 0.0, 1.0))
				out += 0.13 * dig + 0.03 * way
				tip += 0.34 * dig
			if i == act.leg:
				lift += act.foot.y
				tip += act.foot.x
				pad += act.foot.z
			if _side != 0.0 and _going < 0.05:         # the foot nobody stands on lies easy
				pad += 0.20 * way * clampf(_side * way, 0.0, 1.0) * (1.0 - _posed)
			hips[i].transform = Transform3D(flat * Basis(Vector3.UP, pad), back + flat * Vector3(out * sidle, lift, -out * forward))
			_legs[i].rotation = Vector3(beat * way * (0.42 + 0.22 * runs) * _going * forward + tip + 1.45 * _sit, lerpf(_legs[i].rotation.y, 0.0, p.k8), 0.0)
		return
	_legs_quiet = 0
	for i in 2:
		if hips[i].transform != Transform3D.IDENTITY:
			hips[i].transform = Transform3D.IDENTITY
		var way := 1.0 if i == 0 else -1.0
		var turn := _legs[i].rotation
		turn.x = 1.45 * _sit if _sit > 0.002 else beat * way * (0.6 if swimming else 0.0)
		if sitting and i == act.leg:
			turn.x += act.foot.x
		turn.y = lerpf(turn.y, 0.22 * way if sitting else 0.0, p.k8)
		_legs[i].rotation = turn


## Where somebody faces who is head over heels, or rolling about: the way they did before. Turning
## over, front is behind for a moment and points at nothing in between, so ask the axis they turn
## about, and of its two ends the one that fits.
func _turned_over(by: Basis) -> float:
	var ahead := Vector2(by.z.x, by.z.z)
	var side := Vector2(-by.x.z, by.x.x)
	var of := side if side.length_squared() > ahead.length_squared() else ahead
	var found := atan2(of.x, of.y)
	return found if absf(wrapf(found - _seen_yaw, -PI, PI)) < PI * 0.5 else wrapf(found + PI, -PI, PI)


## A round belly needs room in front of a backrest.
func _move_up(k: float) -> void:
	var room := clampf(fig.girth(0.41).y * SCALE - backrest, 0.0, 0.24) if sitting and backrest < INF else 0.0
	if sitting and hooded:
		room = maxf(room, minf(ClosePose.hood(self), 0.32))        # a wide hat comes out in front, not through the shell
	if room > 0.0 or _slid > 0.0:
		_slid = lerpf(_slid, room, k) if absf(_slid - room) > 0.001 else room
		_body.position.z = -_slid


## The eyes are there first. Then a blink, as everybody does who looks somewhere else.
func _see_and_say(d: float, p: Springs, to: Vector2, act: Doing) -> void:
	if seen != Seen.WHOLE:
		return
	var ahead := Vector2(clampf(to.x * 0.30, -0.07, 0.07), clampf(to.y * 0.32, -0.15, 0.15))
	ahead += act.eyes
	if ahead.distance_squared_to(_eyes_at) > 0.0000025:
		_eyes_at += (ahead - _eyes_at) * p.k28
		var turn := Basis.from_euler(Vector3(_eyes_at.x, _eyes_at.y, 0.0))
		gaze.transform = Transform3D(turn, Figure.HEAD - turn * Figure.HEAD)
	if absf(_h_v.y) > 3.6 and _blink > 0.6 and randf() < d * 9.0:
		_blink = randf_range(0.0, 0.08)
	_blink -= d
	if _blink < -0.14:
		_blink = randf_range(1.6, 6.5) / _zest if randf() > 0.18 else 0.12
	var open := 0.08 if asleep or dozing else (1.0 if _blink > 0.0 else maxf(0.08, absf(_blink + 0.07) / 0.07))
	open = maxf(0.08, open * (1.0 - act.shut))
	if open != _open or _eyes.scale.y != open:
		_open = open
		_eyes.scale.y = open
		_eyes.position.y = _eye_line * (1.0 - open)
	var mouth := maxf(talking, act.mouth)
	if mouth > 0.05:
		_mouth.visible = true
		_mouth.scale = Vector3(0.85 + 0.15 * mouth, mouth, 1.0)
	elif _mouth.visible:
		_mouth.visible = false
	# Whoever talks moves with their words.
	if talking > 0.05:
		_voices[self] = Clock.now
		if talking > 0.32 and _was_talking <= 0.32 and randf() < 0.55:
			_h_v += Vector3(randf_range(-1.5, 0.5), 0.0, randf_range(-1.0, 1.0)) * _lively
			_gut_v.y += 0.05
	_was_talking = talking


func _swing_arms(d: float, p: Springs, stands: bool, beat: float, runs: float, up: float, loose: float, act: Doing) -> void:
	_hang = move_toward(_hang, 0.0 if _full or working != 0.0 or gripping or holding > 0.0 or swimming or riding or sitting and _posed > 0.0 else 1.0, d * (7.0 if _full or working != 0.0 or holding > 0.0 or gripping else 3.0))
	var swing := (0.6 if swimming else (0.62 + 0.30 * runs) * _going) if stands or swimming else 0.0
	var want := Vector4(-beat * swing - wave.x * 1.68, wave.y - 0.10 * _going, -working, 0.0)
	want.z += beat * swing * lerpf(0.12, 1.0, _hang)
	want.w = 0.10 * _going * _hang
	if up > 0.0:
		var air := clampf(0.35 - _v.y * 0.13, -0.15, 1.15) * loose
		want.y -= air
		want.w += air * _hang
	if _brake > 0.0:
		want += Vector4(0.8, -0.5, 0.8 * _hang, 0.5 * _hang) * loose
	if talking > 0.05 and _hang > 0.5 and wave == Vector2.ZERO and not steered:
		want.x += (0.35 + 0.45 * maxf(0.0, sin(_clock * 3.1 * _zest + _phase))) * smoothstep(0.2, 0.7, 0.5 + 0.5 * sin(_clock * 0.8 + _phase))
	# Winding up: before a big swing the arm goes a bit the other way.
	if just_asked(_sure_at):
		_wind = 0.0
	elif _wind <= 0.0 and Vector2(want.x - _a.x, want.y - _a.y).length() > 0.95 and Vector2(_a_v.x, _a_v.y).length() < 1.5 and _posed < 0.3 and _air == 0:
		_wind = 0.10
		_squash_v += 0.9 * loose
	if _wind > 0.02:
		_wind -= d
		var away := Vector2(want.x - _a.x, want.y - _a.y).normalized() * 0.35
		want.x = _a.x - away.x
		want.y = _a.y - away.y
	elif _wind > 0.0:
		_wind = 0.0
		_a_v.x += (want.x - _a.x) * 2.0
		_a_v.y += (want.y - _a.y) * 2.0
	if just_asked(_sure_at):
		_a_v = Vector4.ZERO
		_a += (want - _a) * p.k28
	else:
		_a_v = _a_v * p.arm_b + (want - _a) * p.arm_a
		_a += _a_v * d
	var ear := minf(-2.36, wave.y) if just_asked(_sure_at) else -2.36
	if _a.y < ear:                            # beside the ear, not into it
		_a_v.y = maxf(_a_v.y, 0.0)
	_a = _a.clamp(Vector4(-2.6, ear, -2.6, -2.4), Vector4(2.6, 1.6, 2.6, 2.4))
	if gripping or holding > 0.0:
		var at := holding if holding > 0.0 else -0.95
		_a.x = at
		_a.z = at
	var breath := sin(_clock * _breath + _phase - 0.5) * 0.025
	var left := Vector3(_a.x + breath, 0.0, _a.y - 0.03 * absf(_side) * (1.0 - _posed))
	_arm_own[0] = Basis.from_euler(left)
	_arms[0].rotation = left
	if _hang > 0.0:
		var limp := _limp_all if _hang >= 1.0 else Basis(Quaternion.IDENTITY.slerp(_limp, smoothstep(0.0, 1.0, _hang)))
		_arm_own[1] = Basis.from_euler(Vector3(_a.z - breath * _hang, 0.0, _a.w)) * limp
		_arms[1].basis = _arm_own[1]
	else:
		_arms[1].rotation = Vector3(_a.z, _arms[1].rotation.y, _a.w)
		_arm_own[1] = Basis.from_euler(Vector3(_a.z, 0.0, 0.0))
	if act.paw > 0.0:
		_reach(0, act.paw_at, act.paw)
		if act.both:
			_reach(1, act.paw_at * Vector3(-1, 1, 1), act.paw)
		_stretched = true
	elif _stretched:
		_stretched = false
		_arms[0].scale = Vector3.ONE
		_arms[1].scale = Vector3.ONE


## A paw to a place on their own body, in the body's own space.
func _reach(i: int, to: Vector3, on: float) -> void:
	var arm := _arms[i]
	var rest: Vector3 = fig.hands[i] * 1.06
	var way := to - arm.position
	var own := _arm_own[i]
	var turn := Quaternion((own * rest).normalized(), way.normalized())
	var long := lerpf(1.0, clampf(way.length() / rest.length(), 0.5, 2.3), on)
	var fat := lerpf(1.0, clampf(sqrt(long), 0.95, 1.2), on)
	arm.basis = Basis(Quaternion.IDENTITY.slerp(turn, on)) * own * ClosePose._stretch(rest.normalized(), long, fat)


## Ears, tail, belly, hair and cloth: each its own spring, moved by what the body did.
func _trail(d: float, p: Springs, stands: bool, push: float, shove: float, spin: float, turned: float, beat: float, loose: float, act: Doing, speed: float) -> void:
	var head_spin := clampf(_h_v.y + (turned / d), -12.0, 12.0)
	var glad := moods.joy() if moods != null else 0.0
	var folded: float = snug.get("ears", 0.0)
	if _soft_ears > 0.0:
		var a := lerpf(p.stiff_a, p.flop_a, clampf(_soft_ears, 0.0, 1.0))
		var b := lerpf(p.stiff_b, p.flop_b, clampf(_soft_ears, 0.0, 1.0))
		var q := _soft_ears * _lively
		# Back in the wind, up in a fall, and out to the side the head came from.
		var back := (clampf(_along * 0.045, -0.1, 0.32) + clampf(_v.y * 0.05, -0.35, 0.35) * float(_air != 0)) * q - act.ears * 0.4
		var to := Vector4(back, -head_spin * 0.045 * q, back, -head_spin * 0.045 * q)
		if blown > 0.0:
			var flap := blown * minf(1.0, 0.35 + q)
			to += Vector4(-1.15 * blown_way.y, 0.75 * blown_way.x, -1.15 * blown_way.y, 0.75 * blown_way.x) * flap
			_e_v += Vector4(randf() - 0.5, randf() - 0.5, randf() - 0.5, randf() - 0.5) * flap * 260.0 * d
		_e_v += Vector4(push * 0.50, -shove * 0.4, push * 0.50, -shove * 0.4) * q
		_e_v.x += head_spin * d * 3.0 * q
		_e_v.z -= head_spin * d * 3.0 * q
		if randf() < d * 0.10 * _zest:                    # a fly, or nothing at all
			if randf() < 0.5:
				_e_v += Vector4(0.0, 5.5, 0.0, 0.0) * (0.35 if not snug.is_empty() else 1.0)
			else:
				_e_v += Vector4(0.0, 0.0, 0.0, -5.5) * (0.35 if not snug.is_empty() else 1.0)
		_e_v = _e_v * b + (to - _e) * a
		_e += _e_v * d
		_e = _e.clamp(Vector4(-0.9, -0.75, -0.9, -0.75), Vector4(1.25, 0.75, 1.25, 0.75))
	var ears := Vector4(_e.x + folded, _e.y, _e.z + folded, _e.w)
	if _posed > 0.0 or (ears - _ears_told).length_squared() > 0.000009:
		_ears_told = ears
		_ears[0].rotation = Vector3(ears.x, 0.0, ears.y)
		_ears[1].rotation = Vector3(ears.z, 0.0, ears.w)

	# The tail: behind the hips when they turn, side to side when they walk, wagging when glad.
	var wag := 0.10 * sin(_clock * 0.9 * _zest + _phase) + act.wag
	var merry := maxf(glad, (0.35 + 0.3 * sin(_clock * 0.37 + _phase)) if _wags else 0.0)
	if merry > 0.05:
		wag += sin(_clock * (13.0 if _wags else 9.0)) * 0.42 * merry
	var tail_to := Vector2(0.05 * sin(_clock * 1.1 + _phase) - clampf(_along * 0.03, -0.1, 0.16) - _v.y * 0.06 * float(_air != 0), wag - spin * 0.11 + (0.26 * beat * _going if stands else 0.35 * beat * float(swimming)))
	if blown > 0.0:
		tail_to += Vector2(-0.45 * blown_way.y, 0.4 * blown_way.x) * blown
		_w_v += Vector2(randf() - 0.5, randf() - 0.5) * blown * 150.0 * d
	_w_v += Vector2(push * 0.35, shove * 0.5) * loose
	_w_v = _w_v * p.tail_b + (tail_to - _w) * p.tail_a
	_w += _w_v * d
	_w = _w.clamp(Vector2(-0.7, -1.1), Vector2(0.7, 1.1))
	var fits := 0.25 if not snug.is_empty() else 1.0
	if _w.distance_squared_to(_tail_told) > 0.000009:
		_tail_told = _w
		_tail.rotation = Vector3(_w.x * fits, _w.y * fits, 0.0)
	var folded_skirt := Vector3(0.84, 1.0, 0.72) if asleep else (Vector3(0.8, 1.0, 0.72) if swimming or riding else Vector3.ONE)
	if sitting and _long_skirt:
		folded_skirt.y = 0.5                       # gathered up in the lap, or it hangs down through the seat
	if not _skirt.scale.is_equal_approx(folded_skirt):
		_skirt.scale = _skirt.scale.lerp(folded_skirt, p.k6)
		_skirt.position.y = 0.37 * (1.0 - _skirt.scale.y)       # it hangs from the waist
	if _every > 2:
		return

	var calm := loose * (1.0 if snug.is_empty() else 0.2)
	_tip_v += Vector3(-_w_v.y * 0.35 * d, _w_v.x * 0.30 * d, push * 0.10)
	_tip_v = _tip_v * p.tip_b + (Vector3(-_w_v.y * 0.055, -0.01 - _v.y * 0.03 * float(_air != 0), clampf(-absf(speed) * 0.004, -0.05, 0.0)) - _tip) * p.tip_a
	_tip += _tip_v * d
	_tip = _tip.clamp(Vector3(-0.30, -0.22, -0.10), Vector3(0.30, 0.22, 0.10))
	_gut_v += Vector3(-shove * 0.09, 0.0, push * 0.10) * calm
	_gut_v = _gut_v * p.belly_b + (Vector3(-spin * 0.0016, _squash * -0.04, 0.0) - _gut) * p.belly_a
	_gut += _gut_v * d
	_gut = _gut.clamp(Vector3(-0.045, -0.04, -0.045), Vector3(0.045, 0.04, 0.045))
	var twist := (0.50 * beat * _going * (0.8 + 0.4 * runs_of()) + 0.10 * _side * (1.0 - _posed) - clampf(spin * 0.045, -0.35, 0.35) + 0.8 * clampf(_h.y, -0.8, 0.8)) * calm if stands else 0.0
	var wind := Vector4.ZERO
	if blown > 0.0:
		wind = Vector4(-blown_way.x * 0.085, 0.025, -blown_way.y * 0.10, 0.0) * blown * (0.8 + 0.2 * sin(_clock * 6.1 + _phase) + 0.12 * sin(_clock * 15.7))
	if _loose_head != null:
		_hair_v += Vector4(-shove * 0.20, 0.0, push * 0.20, 0.0) * calm
		_hair_v.w -= head_spin * d * 1.2
		_hair_v = _hair_v * p.hair_b + (wind + Vector4(0.0, -_v.y * 0.020 * float(_air != 0), clampf(_along * 0.012, -0.02, 0.07), -head_spin * 0.035) - _hair) * p.hair_a
		_hair += _hair_v * d
		_hair = _hair.clamp(Vector4(-0.10, -0.07, -0.05, -0.5), Vector4(0.10, 0.14, 0.12, 0.5))
		if (_hair - _hair_told).length_squared() > 0.0000015:
			_hair_told = _hair
			_loose_head.set_instance_shader_parameter(SWING, _hair * _lively)
	if _loose_trunk.size() > 0:
		_cloth_v += Vector4(-shove * 0.16, 0.0, push * 0.16, 0.0) * calm
		_cloth_v.w -= spin * d * 1.3
		_cloth_v = _cloth_v * p.hair_b + (wind + Vector4(-0.018 * cos(_t) * _going, -_v.y * 0.018 * float(_air != 0), clampf(_along * 0.014, -0.02, 0.08), -spin * 0.045) - _cloth) * p.hair_a
		_cloth += _cloth_v * d
		_cloth = _cloth.clamp(Vector4(-0.10, -0.05, -0.05, -0.55), Vector4(0.10, 0.14, 0.13, 0.55))
		var gut := Vector4(_gut.x, _gut.y, _gut.z, twist)
		if (gut - _gut_told).length_squared() > 0.0000015:
			_gut_told = gut
			for part in _loose_trunk:
				part.set_instance_shader_parameter(BELLY, gut)
		if _loose_cloth and (_cloth - _cloth_told).length_squared() > 0.0000015:
			_cloth_told = _cloth
			for part in _loose_trunk:
				part.set_instance_shader_parameter(SWING, _cloth * calm)
	if _loose_tail != null and _tip.distance_squared_to(_tip_told) > 0.000002:
		_tip_told = _tip
		_loose_tail.set_instance_shader_parameter(SWING, Vector4(_tip.x, _tip.y, _tip.z, 0.0) * calm)
	# Shoulders go against the hips, and the arms hang on them.
	if absf(twist - _twist) + absf(act.chest) > 0.001:
		_twist = twist
		for i in 2:
			_arms[i].position = fig.shoulders[i].rotated(Vector3.UP, twist * 0.2) + Vector3(0.0, act.chest * 0.6, 0.0)


## Whether somebody asked for it in the frame just before this one.
func just_asked(at: int) -> bool:
	return Engine.get_process_frames() - at <= _every


func runs_of() -> float:
	return clampf((pace - 3.7) / 2.0, 0.0, 1.0)


# ------------------------------------------------------------------ what they look at

## [up, round] on top of where the head is told to look.
func _look_about(d: float, at: Vector3, yaw: float, wish: Vector3, could_turn: bool, act: Doing) -> Vector2:
	_notice -= d
	if _notice <= 0.0:
		_notice = randf_range(0.28, 0.5)
		_full = _paw_full()
		_choose(yaw)
	if _nodded > 0.3 or asleep or dozing:
		return Vector2.ZERO
	var out := act.look
	var to := Vector3.INF
	if eye_on.is_finite():
		to = eye_on
	elif _see_who != null:
		if is_instance_valid(_see_who) and _see_who.is_inside_tree():
			to = _see_who.global_position + Vector3.UP * (0.75 if _see_who.sitting else 1.12) * _see_who.scale.y
		else:
			_see_who = null
	elif _see.is_finite():
		to = _see
	if to.is_finite() and act.look == Vector2.ZERO:
		if ground != null:
			to = ground.to_local(to)
		var gap := to - at - Vector3.UP * (0.80 if sitting else 1.12) * scale.y
		var round_ := wrapf(atan2(-gap.x, -gap.z) - yaw, -PI, PI)
		if absf(round_) < 2.3:
			var far := 2.3 if eye_on.is_finite() or _see_who == null or _voices.has(_see_who) else 1.15
			out = Vector2(clampf(atan2(gap.y, Vector2(gap.x, gap.z).length()), -0.5, 0.5), clampf(round_, -far, far))
	if steered:
		# Where a player looks is where they look. Only once they've stood about for a while do they
		# glance aside a little.
		var idle := smoothstep(2.0, 3.5, _quiet)
		out = Vector2(clampf(out.x, -0.16, 0.16), clampf(out.y, -0.50, 0.50)) * idle
	elif pace > 0.4:                            # going somewhere, they look where they go
		out.y = clampf(out.y, -0.65, 0.65)
	if not steered:                             # somebody else may turn this head, for a plate or a book
		_heed = move_toward(_heed, 0.0 if absf(wish.y) > 0.06 or absf(wish.x) > 0.16 else 1.0, d * 2.5)
		out *= _heed
	# A head that stays turned takes the shoulders along, and then the feet.
	var bend := wrapf(yaw + out.y - _yaw, -PI, PI)
	if could_turn and absf(bend) > COMFORT:
		_crick += d
		if _crick > 0.5:
			_come = clampf(out.y - signf(bend) * 0.26, -1.5, 1.5)
			_turning = true
			_crick = 0.0
	elif could_turn and _come != 0.0 and absf(out.y) < 0.30:
		_crick += d
		if _crick > 1.3:                         # nothing there any more: back to where they stood
			_come = 0.0
			_turning = true
			_crick = 0.0
	else:
		_crick = 0.0
	return out


## Who talks, what just jumped or is held up, whoever stands beside us, and now and then nothing.
func _choose(yaw: float) -> void:
	_see = Vector3.INF
	_see_who = null
	if eye_on.is_finite():
		if talking <= 0.05 and randf() < 0.08:
			_h_v.x -= 1.7 * _lively                  # a nod
		return
	var me := global_position
	var now := Time.get_ticks_msec()
	for i in range(_notices.size() - 1, -1, -1):
		var it: Array = _notices[i]
		if now > int(it[1]):
			_notices.remove_at(i)
		elif me.distance_squared_to(it[0]) < float(it[2]):
			_see = it[0]
			return
	var slot := floori((Clock.now + _phase) / (3.1 + _zest))
	var mood := _part(slot, int(_phase * 100.0))
	var nearest := 42.0
	for who: Variant in _voices.keys():
		if not is_instance_valid(who) or Clock.now - float(_voices[who]) > 1.2 or float(_voices[who]) > Clock.now + 1.0:
			_voices.erase(who)
			continue
		var gap := me.distance_squared_to((who).global_position)
		if who != self and gap < nearest and mood < 0.86:
			nearest = gap
			_see_who = who
	if _see_who != null:
		if talking <= 0.05 and randf() < 0.13:
			_h_v.x -= 1.9 * _lively
		return
	# Nobody says anything.
	if talking <= 0.05 and (mood > (0.62 if pace < 0.4 else 0.12) or slot % 2 == 0):       # a glance now and then, no staring
		return
	nearest = 16.0
	for who in everybody:
		if who == self or who.seen != Seen.WHOLE or not who.visible:
			continue
		var gap := me.distance_squared_to(who.global_position)
		if gap < nearest and gap > 0.04:
			var to := who.global_position - me
			if ground == null and absf(wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI)) > 1.7:
				continue
			nearest = gap
			_see_who = who


# ------------------------------------------------------------------ what they do about nothing

## What one of the little things adds to the body this frame.
class Doing:
	var press := 0.0               # squash, or stretch
	var pitch := 0.0
	var roll := 0.0
	var shift := 0.0
	var tilt := 0.0
	var chest := 0.0
	var look := Vector2.ZERO
	var eyes := Vector2.ZERO
	var shut := 0.0
	var mouth := 0.0
	var ears := 0.0
	var wag := 0.0
	var paw := 0.0
	var paw_at := Vector3.ZERO
	var both := false
	var leg := -1
	var foot := Vector3.ZERO       # round, up, out

static var _nothing := Doing.new()
var _doing: Doing


func _what_they_do(d: float, _frame: int, stands: bool, loose: float) -> Doing:
	var idle := (_quiet > 1.6 or sitting and snug.is_empty() and _sit_v == 0.0) and talking <= 0.05 and wave == Vector2.ZERO and working == 0.0 and holding == 0.0 \
		and _posed < 0.05 and not dozing and not asleep and _air == 0 and (moods == null or moods.joy() <= 0.0)
	if _act == Act.NOTHING:
		if not idle or not (stands or sitting):
			return _nothing
		var slot := floori((Clock.now + _phase * 3.0) / _every_act)
		if slot == _act_slot or absf(Clock.now - _last_act) < 1.3:         # one after the other, never two at once
			return _nothing
		var first := _act_slot < 0
		_act_slot = slot
		if first:
			return _nothing
		_act = _which(slot)
		_act_t = 0.0
		if _act == Act.NOTHING:
			return _nothing
		if _every == 1:
			_last_act = Clock.now
		if _doing == null:
			_doing = Doing.new()
	if not idle:
		_act_t = maxf(_act_t, float(LASTS[_act]) - 0.25)          # something came up
	_act_t += d
	var all: float = LASTS[_act]
	var o := _doing
	o.press = 0.0
	o.pitch = 0.0
	o.roll = 0.0
	o.shift = 0.0
	o.tilt = 0.0
	o.chest = 0.0
	o.look = Vector2.ZERO
	o.eyes = Vector2.ZERO
	o.shut = 0.0
	o.mouth = 0.0
	o.ears = 0.0
	o.wag = 0.0
	o.paw = 0.0
	o.both = false
	o.leg = -1
	o.foot = Vector3.ZERO
	if _act_t >= all:
		_act = Act.NOTHING
		return o
	var t := _act_t
	var on := smoothstep(0.0, 0.28, t) * (1.0 - smoothstep(all - 0.35, all, t)) * loose
	var way := _act_side
	match _act:
		Act.LOOK:
			# Eyes, head, and then a second look the other way or a longer one.
			var first := t < all * 0.52
			o.look = Vector2(0.05, (0.62 if first else -0.40) * way) * on
			o.shift = 0.012 * way * on
		Act.SCRATCH:
			o.paw = on
			o.paw_at = Vector3(-0.36 - 0.02 * sin(t * 24.0), 0.93 + 0.035 * sin(t * 24.0), -0.10)
			o.tilt = 0.20 * on + 0.02 * sin(t * 24.0) * on
			o.shut = 0.55 * on
			o.look = Vector2(-0.06, 0.0) * on
		Act.PAT:
			var pat := absf(sin(t * 6.5))
			o.paw = on
			o.both = true
			o.paw_at = Vector3(-0.12, 0.36, -(fig.round + 0.06 + 0.05 * pat))
			o.look = Vector2(-0.30, 0.0) * on
			o.press = 0.02 * (1.0 - pat) * on
		Act.YAWN:
			var wide := smoothstep(0.35, 0.95, t) * (1.0 - smoothstep(1.65, 2.1, t)) * loose
			o.look = Vector2(0.30 * wide, 0.0)
			o.mouth = wide * 1.05
			o.shut = wide
			o.press = -0.05 * wide
			o.chest = 0.03 * wide
			o.paw = smoothstep(0.7, 1.05, t) * (1.0 - smoothstep(1.7, 2.1, t)) * loose * 0.9
			o.paw_at = Vector3(-0.13, 0.80, -0.56)
			o.ears = wide
		Act.SIGH:
			var full := smoothstep(0.0, 0.9, t) * (1.0 - smoothstep(1.0, 1.35, t))
			var empty := smoothstep(1.05, 1.4, t) * (1.0 - smoothstep(1.7, all, t))
			o.chest = (0.045 * full - 0.02 * empty) * loose
			o.press = 0.045 * empty * loose
			o.look = Vector2(0.10 * full - 0.20 * empty, 0.0) * loose
			o.ears = empty * 0.6
		Act.FLICK:
			o.wag = 0.95 * way * sin(t * 12.0) * on
		Act.ROCK:
			# Heels, toes, heels.
			var rock := sin(t * TAU / 1.3) * on
			o.pitch = -0.055 * rock
			o.press = -0.025 * absf(rock)
			o.look = Vector2(0.07 * rock, 0.0)
		Act.FEET:
			o.look = Vector2(-0.52, 0.16 * way) * on
			o.leg = 0 if way > 0.0 else 1
			o.foot = Vector3(0.38 * absf(sin(t * 5.5)) * on, 0.012 * on, 0.22 * way * on)
		Act.STRETCH:
			var high := smoothstep(0.25, 0.9, t) * (1.0 - smoothstep(1.75, 2.15, t)) * loose
			o.paw = high
			o.both = true
			o.paw_at = Vector3(-0.56, 1.02, 0.02)
			o.press = 0.05 * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.25, 0.5, t)) - 0.10 * high
			o.shut = high
			o.pitch = 0.07 * high
			o.look = Vector2(0.18 * high, 0.0)
			o.ears = high * 0.6
		Act.SNEEZE:
			var up := smoothstep(0.0, 0.75, t) * (1.0 - smoothstep(0.78, 0.86, t))
			var out := smoothstep(0.78, 0.86, t) * (1.0 - smoothstep(0.95, 1.4, t))
			o.look = Vector2(0.34 * up - 0.42 * out, 0.0) * loose
			o.shut = maxf(up, out)
			o.mouth = maxf(0.4 * up, 0.5 * out)
			o.press = (-0.05 * up + 0.10 * out) * loose
			o.pitch = (0.05 * up - 0.12 * out) * loose
			o.ears = up - 1.6 * out
	return o


## The same for everybody who sees them: it follows from the hour and from who they are. Each has
## things they do more often, and much of the time it's nothing.
func _which(slot: int) -> Act:
	var roll := absi(hash(slot * 131 + int(_phase * 1000.0)))
	_act_side = 1.0 if roll % 2 == 0 else -1.0
	var habit := int(_phase * 7.0) % 5
	var pick := roll / 7 % 100
	if pick < 20:
		return Act.NOTHING
	if pick < 42:
		return Act.LOOK
	if pick < 66:
		return [Act.SCRATCH, Act.PAT, Act.ROCK, Act.FEET, Act.FLICK][habit] if not sitting else [Act.SCRATCH, Act.FLICK, Act.SIGH, Act.FEET, Act.FLICK][habit]
	var rest: Array = [Act.SIGH, Act.FLICK, Act.SCRATCH, Act.YAWN, Act.SNEEZE] if sitting or _full else [Act.SIGH, Act.FLICK, Act.ROCK, Act.STRETCH, Act.YAWN, Act.FEET, Act.SCRATCH, Act.SNEEZE]
	return rest[roll / 700 % rest.size()]


# ------------------------------------------------------------------ from above

## Your own body under your own eyes: legs that go, and nothing that could make you seasick.
func _from_above(d: float, p: Springs) -> void:
	_t += d * (4.0 + pace * 2.2)
	var going := clampf(pace / 4.0, 0.0, 1.0)
	var lean := -0.92 if riding else (-1.15 if swimming else (1.5 if asleep else LEAN))
	if floating:
		lean = 0.22 + recline * 0.69 + sin(Clock.now * 1.9) * 0.06
	_body.rotation.x = lerp_angle(_body.rotation.x, lean, p.k8)
	var still := not swimming and not riding and not asleep and not sitting and not floating
	_body.position.y = lerpf(_body.position.y, 0.04 if riding else (0.5 if swimming else (absf(sin(_t)) * 0.07 * going if still else 0.0)), p.k12)
	if floating:
		_body.position.y = 0.49 - recline * 0.21 + sin(Clock.now * 1.9) * 0.037
	_move_up(p.k12)
	_body.rotation.z = lerpf(_body.rotation.z, sin(_t) * 0.085 * going if still else 0.0, p.k8)
	var breath := sin(_clock * (1.3 if asleep else _breath)) * (0.02 if asleep else 0.011)
	_body.scale = Vector3(1.0 + breath * 0.6, 1.0 + breath, 1.0 + breath * 0.6) * SCALE
	var swing := 0.6 if swimming else 0.8 * going
	for i in 2:
		var way := 1.0 if i == 0 else -1.0
		_legs[i].rotation = Vector3((1.45 if sitting or riding else sin(_t) * swing * way) + 0.25 - LEAN, lerpf(_legs[i].rotation.y, 0.22 * way if sitting else 0.0, p.k8), 0.0)
	var folded := Vector3(0.84, 1.0, 0.72) if asleep else (Vector3(0.8, 1.0, 0.72) if swimming or riding else Vector3.ONE)
	if sitting and _long_skirt:
		folded.y = 0.5
	_skirt.scale = _skirt.scale.lerp(folded, p.k6)
	_skirt.position.y = 0.37 * (1.0 - _skirt.scale.y)
	_w.y = lerpf(_w.y, sin(_t * 0.6) * 0.3, p.k8)
	_tail.rotation = Vector3(sin(_clock * 1.1) * 0.08, _w.y * (0.25 if not snug.is_empty() else 1.0), 0.0)
	if sitting and tilt != Basis.IDENTITY:
		var root := global_basis.orthonormalized()
		var how := (root.inverse() * tilt * root).orthonormalized().get_euler()
		sway.transform = Transform3D(Basis.from_euler(Vector3(clampf(how.x, 0.0, 0.5), 0.0, clampf(how.z, -0.2, 0.2))), Vector3.ZERO)       # back with the bow, never forward into our eyes
	elif sway.transform != Transform3D.IDENTITY:
		sway.transform = Transform3D.IDENTITY
