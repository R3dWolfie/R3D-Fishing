class_name PlayPose
## How somebody holds an instrument and plays it, whatever animal they are and whatever they wear.
## All of it is put on top of what the critter did by itself this frame, and let go again after.
## Places are in the body's own space (feet at the origin, facing -Z), so they fit a small
## neighbour and somebody on a chair as well.

const REST_REACH := 2.45                 # an arm longer than this looks like rubber

static var _bellies := {}
static var _straps := {}


## How far the front of somebody sticks out where an instrument leans on it, with what they wear.
static func belly(c: Critter) -> float:
	var key := hash([c.look, c.dive_bits])
	if _bellies.has(key):
		return _bellies[key]
	var out := c.fig.girth(0.40).y
	for mi in ClosePose._worn_on(c, c._body):
		var points: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, points.size(), 2):
			var p := points[i]
			if absf(p.x) < 0.17 and p.y > 0.29 and p.y < 0.50:
				out = maxf(out, -p.z)
	out = minf(out, c.fig.girth(0.40).y + 0.10)       # a scarf's end lies over it, it isn't pushed away by one
	if _bellies.size() > 200:
		_bellies.clear()
	_bellies[key] = out
	return out


## The mouthpiece, in head space: just under the nose, at the tip of the snout.
static func mouth(c: Critter) -> Vector3:
	var nose: Vector3 = ClosePose.size_of(c).nose
	if Critter.shape_of(c.look, "horns") == "nose":
		return Vector3(0, nose.y - 0.165, nose.z + 0.055)        # a horn sits on the tip of it
	return Vector3(0, nose.y - (0.088 if c.look.animal != "human" else 0.066), nose.z + 0.014)


## What moves with the music this moment. `t` is the time in the song, `bump` how hard the last
## stroke was and how long ago.
static func _beat(t: float, every: float) -> float:
	return fposmod(t, every) / every


## Puts the instrument where it belongs and the paws on it.
## on: 0 in the paw, 1 at the mouth or ready to play. going: 0 quiet, 1 playing.
static func hold(c: Critter, node: Node3D, item: String, on: float, going: float, song: int, t: float, note: int, left_free: bool) -> void:
	var body := c._body.global_transform
	var beat := float(Tunes.SONGS[song].beat)
	var front := belly(c)
	var fat := body.basis.get_scale().x
	match item:
		PlayThings.PIANO:
			for i in 2:
				if i == 1 or not left_free:
					ClosePose.arm_to(c, i, node.global_transform * (GrandLooks.key(i, t, beat, going, note) + Vector3(0, 0.03, -0.05)), on)
		PlayThings.GUITAR:
			var lie := Transform3D(Basis(Vector3.BACK, -0.30 if not c.sitting else -0.66) * Basis(Vector3.UP, 0.10) * Basis(Vector3.RIGHT, 0.12) * Basis.from_scale(Vector3.ONE * 1.22), Vector3(0.060, 0.385, -(front + 0.078)))
			node.global_transform = body * lie
			# Down on the beat, up between, a little slower than the notes themselves.
			var stroke := sin(_beat(t, beat) * TAU) * 0.052 * going
			var at := lie * Vector3(0.062, -0.004 + stroke, -0.090)
			ClosePose.arm_to(c, 1, body * at, on)
			var fret := -0.262 - 0.055 * (float(note) / Tunes.NOTES if note >= 0 else 0.5 + 0.5 * sin(floorf(t / (beat * 2.0)) * 2.4)) * maxf(going, 0.3)
			if not left_free:
				ClosePose.arm_to(c, 0, body * (lie * Vector3(fret, -0.030, -0.045)), on)
		PlayThings.FLUTE:
			var up := c.head.global_transform * Transform3D(Basis(Vector3.RIGHT, -0.30), mouth(c))
			var down := c.hand.global_transform * Transform3D(Basis(Vector3.RIGHT, -0.55) * Basis(Vector3.BACK, 0.35) * Basis.from_scale(Vector3.ONE * Critter.SCALE), Vector3(0.0, 0.17, 0.035))
			node.global_transform = down.interpolate_with(up, on)
			var tap := 0.010 * going * signf(sin(t / beat * PI * 2.0))
			var lift := 0.010 * going * signf(sin(t / beat * PI * 1.0 + 0.6))
			ClosePose.arm_to(c, 1, node.global_transform * Vector3(0.074, -0.330 + tap, 0.012), on)
			if not left_free:
				ClosePose.arm_to(c, 0, node.global_transform * Vector3(-0.076, -0.205 + lift, 0.012), on)
		PlayThings.DRUM:
			var stand := Transform3D(Basis(Vector3.RIGHT, 0.16) * Basis.from_scale(Vector3.ONE * 0.90), Vector3(0, 0.420, -(front + 0.175)))
			node.global_transform = body * stand
			_dress_strap(c, node, stand, front)
			# One paw and then the other. Both rest on the leaf when it's quiet.
			for i in 2:
				if i == 0 and left_free:
					continue
				var s := -1.0 if i == 0 else 1.0
				var part := _beat(t + (beat if i == 0 else 0.0), beat * 2.0)
				var up := (0.13 * sin(PI * smoothstep(0.42, 1.0, part)) + 0.006) * going
				ClosePose.arm_to(c, i, body * (stand * Vector3(0.085 * s, 0.082 + up, 0.022 - 0.03 * going)), on)
		PlayThings.RATTLE:
			var shake := sin(_beat(t, beat) * TAU * (1.0 if beat > 0.36 else 0.5))
			var paw := Vector3(c.fig.shoulders[1].x + 0.075, 0.50 + 0.045 * shake * going, -0.30 - 0.05 * absf(shake) * going)
			var rest := body.affine_inverse() * c.hand.global_position
			paw = rest.lerp(paw, on)
			var lean := Basis(Vector3.RIGHT, -0.30 - 0.42 * shake * going) * Basis(Vector3.BACK, -0.22)
			node.global_transform = body * Transform3D(lean, paw + lean * Vector3(0, 0.030, -0.030))
			ClosePose.arm_to(c, 1, body * paw, on)
			if not left_free and going > 0.0:
				# The other paw keeps time against the belly.
				var pat := maxf(0.0, sin(_beat(t, beat * 2.0) * TAU))
				ClosePose.arm_to(c, 0, body * Vector3(-0.13, 0.42, -(front + 0.075 + 0.05 * pat)), going)
	if absf(fat) < 0.01:
		return


static func _dress_strap(c: Critter, node: Node3D, stand: Transform3D, front: float) -> void:
	var strap: MeshInstance3D = node.get_node_or_null("Strap")
	if strap == null:
		return
	var key := hash([c.look.body, snappedf(front, 0.01)])
	if strap.get_meta("fits", 0) == key:
		return
	strap.set_meta("fits", key)
	if not _straps.has(key):
		var x := c.fig.girth(0.58).x * 0.72
		var top := stand.affine_inverse() * Vector3(x, 0.605, -c.fig.girth(0.585).y * 0.62)
		_straps[key] = PlayLooks.strap(Vector3(0.160, -0.030, 0.045), top, 0.055)
	strap.mesh = _straps[key]


## The head nods, the body sways and a foot taps. `much` is 1 for somebody who plays, less for one
## who only listens. Standing or sitting still. `looks` is how far up they look by themselves.
static func groove(c: Critter, song: int, t: float, much: float, playing: String, moves: bool, looks: float) -> void:
	var every := Tunes.tap(song)
	var part := _beat(t, every)
	var hit := pow(1.0 - part, 3.0)                              # down on the beat, slowly up again
	var sway := sin(t / every * PI)
	var feel: String = Tunes.SONGS[song].feel
	var calm := 0.55 if feel == "slow" else 1.0
	var nod := (0.115 * hit - 0.045) * much * calm
	if playing == PlayThings.FLUTE:
		nod *= 0.45                                             # it hangs on the lips
	c.hold_head(much)
	c.be_still(0.5 * much)
	c.head.rotation.x = looks - nod
	c.head.rotation.z = (0.075 if feel != "slow" else 0.105) * sway * much
	if moves:
		c._legs[1].position.z = 0.0
		return
	# One foot stays, the toes of the other go up between the beats.
	var foot := 0.34 * sin(PI * smoothstep(0.35, 1.0, part)) * much * calm
	if not c.sitting:
		c._legs[1].rotation.x += foot
		c._legs[1].position.z = 0.03 * sin(PI * smoothstep(0.35, 1.0, part)) * much * calm
	else:
		c._legs[1].rotation.x += foot * 0.7


## Somebody who dances where they stand: the whole body, both arms and the tail.
static func dance(c: Critter, song: int, t: float, on: float, who: int) -> void:
	var every := Tunes.tap(song)
	var feel: String = Tunes.SONGS[song].feel
	var part := _beat(t, every)
	var sway := sin(t / every * PI + who % 2 * PI)
	var lift := c._body
	c.be_still(on)
	c.hold_head(on)
	c.head.rotation.x = (0.04 - 0.10 * pow(1.0 - part, 3.0)) * on
	if c.sitting:
		c.head.rotation.z = 0.10 * sway * on
		lift.rotation.z = 0.05 * sway * on
		return
	if feel == "dance":
		var hop := absf(sin(t / every * PI))
		lift.position.y = 0.13 * hop * on
		lift.rotation.z = 0.13 * sway * on
		lift.rotation.y = (0.50 * sin(t / every * PI * 0.5 + who)) * on
		c.head.rotation.z = -0.10 * sway * on
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			# Up in the air, one a little higher than the other and then the other way round.
			var up := 0.80 + 0.13 * sin(t / every * PI + i * PI)
			ClosePose.arm_to(c, i, lift.global_transform * Vector3((c.fig.shoulders[1].x + 0.27) * s, up, -0.14), on)
			c._legs[i].rotation.x += 0.55 * maxf(0.0, sin(t / every * PI + i * PI)) * on
	else:
		var wide := 0.085 if feel == "slow" else 0.065
		lift.rotation.z = wide * sway * on
		lift.position.y = 0.016 * absf(sway) * on
		lift.rotation.y = 0.16 * sway * on
		c.head.rotation.z = 0.09 * sway * on
		var front := belly(c)
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			# Paws together in front, clapping softly to a song that isn't slow.
			var gap := 0.055 + (0.10 * sin(PI * smoothstep(0.25, 1.0, part)) if feel != "slow" else 0.0)
			ClosePose.arm_to(c, i, lift.global_transform * Vector3(gap * s, 0.44, -(front + 0.095)), on)


## Everything we turned goes back. The critter sets the rest of it by itself each frame.
static func let_go(c: Critter) -> void:
	if not is_instance_valid(c) or c._arms.is_empty():
		return
	for i in 2:
		c._arms[i].basis = Basis.IDENTITY
	if c.fig != null and c.seen != Critter.Seen.INSIDE:
		c._legs[1].position.z = 0.0
	c.head.rotation.z = 0.0
	c.head.rotation.x = 0.0                  # players set theirs again every frame
	c._body.rotation.y = 0.0


# ------------------------------------------------------------------ our own two paws

## The instrument as we see it ourselves, in the space of our view.
static func own(item: String, on: float, going: float, song: int, t: float, note: int) -> Transform3D:
	var beat := float(Tunes.SONGS[song].beat)
	var bob := 0.004 * sin(t / Tunes.tap(song) * TAU) * going
	match item:
		PlayThings.GUITAR:
			return Transform3D(Basis(Vector3.BACK, -0.17) * Basis(Vector3.RIGHT, 2.02) * Basis.from_scale(Vector3.ONE * 0.95), Vector3(0.095, -0.300 + bob, -0.62))
		PlayThings.FLUTE:
			var low := Transform3D(Basis(Vector3.RIGHT, 0.15) * Basis(Vector3.BACK, -0.5) * Basis.from_scale(Vector3.ONE * 0.95), Vector3(0.22, -0.11, -0.66))
			var high := Transform3D(Basis(Vector3.UP, 0.10) * Basis(Vector3.RIGHT, 1.62) * Basis.from_scale(Vector3.ONE * 0.95), Vector3(0.020, -0.255 + bob, -0.33))
			return low.interpolate_with(high, on)
		PlayThings.DRUM:
			return Transform3D(Basis(Vector3.RIGHT, 0.34) * Basis.from_scale(Vector3.ONE * 0.92), Vector3(0, -0.36 + bob, -0.66))
	var shake := sin(_beat(t, beat) * TAU * (1.0 if beat > 0.36 else 0.5)) * going
	return Transform3D(Basis(Vector3.RIGHT, -0.18 - 0.30 * shake) * Basis(Vector3.BACK, -0.16) * Basis.from_scale(Vector3.ONE * 0.80), Vector3(0.25, -0.21 + 0.020 * shake, -0.60))


static func own_paws(item: String, at: Transform3D, on: float, going: float, song: int, t: float, note: int, want: Array[Vector3], sure: Array) -> void:
	var beat := float(Tunes.SONGS[song].beat)
	match item:
		PlayThings.PIANO:
			for i in 2:
				want[i] = at * (GrandLooks.key(i, t, beat, going, note) + Vector3(0, 0.02, -0.03))
				sure[i] = going > 0.5
		PlayThings.GUITAR:
			var fret := -0.262 - 0.055 * (float(note) / Tunes.NOTES if note >= 0 else 0.5 + 0.5 * sin(floorf(t / (beat * 2.0)) * 2.4))
			want[0] = at * Vector3(fret, 0.050, -0.010)
			want[1] = at * Vector3(0.060, 0.035 + sin(_beat(t, beat) * TAU) * 0.045 * going, -0.075)
			sure[1] = going > 0.5
		PlayThings.FLUTE:
			want[1] = at * Vector3(0.050, -0.318 + 0.008 * going * signf(sin(t / beat * TAU)), 0.040)
			if on > 0.3:
				want[0] = at * Vector3(-0.050, -0.196, 0.042)
		PlayThings.DRUM:
			for i in 2:
				var s := -1.0 if i == 0 else 1.0
				var part := _beat(t + (beat if i == 0 else 0.0), beat * 2.0)
				want[i] = at * Vector3(0.085 * s, 0.055 + (0.14 * sin(PI * smoothstep(0.42, 1.0, part))) * going, 0.03)
				sure[i] = going > 0.5
		PlayThings.RATTLE:
			want[1] = at * Vector3(0, -0.02, 0.02)
			sure[1] = going > 0.5
