extends Node3D
## A bare floor and some light, to look at how bodies move: turning, starting, stopping, jumping,
## sitting down, waving, talking and standing about. They're moved the way the game moves the
## players of others and the islanders. Every frame becomes a picture.
##   gpurun.sh godot --path . ... res://tests/alive_stage.tscn -- --save=x.json --out=/folder --only=turn,walk --every=1
##   ffmpeg -framerate 60 -i /folder/turn_%04d.jpg turn.mp4

const PEOPLE := {
	"fox": ["fox", {"wear": {"neck": ["scarf", 1], "top": ["short_sweater", 14]}}],
	"rabbit": ["rabbit", {"wear": {"top": ["overalls", 13]}}],
	"human": ["human", {"hair": "ponytail", "wear": {"top": ["tshirt", 7], "bottom": ["pleated_skirt", 5]}}],
	"sheep": ["sheep", {"wear": {"top": ["raincoat", 10], "feet": ["rain_boots", 1]}}],
	"dragon": ["dragon", {"body": "rounder", "wear": {"hat": ["straw_hat", 10], "neck": ["bandana", 1]}}],
	"otter": ["otter", {"body": "ball", "wear": {"hat": ["bucket_hat", 3], "neck": ["scarf", 1]}}],
	"cat": ["cat", {"wear": {"back": ["cape", 9]}}],
	"dog": ["dog", {"wear": {"back": ["backpack", 12]}}],
	"long": ["human", {"hair": "long", "body": "chubby", "wear": {"top": ["raincoat", 3], "bottom": ["long_skirt", 14]}}],
	"twin": ["human", {"hair": "twin", "wear": {"top": ["hoodie", 4]}}],
}

## Moved like the players of other people: a place and a direction now and then, eased in between.
class Puppet:
	extends Node3D
	var critter := Critter.new()
	var folk := false              # an islander or a guest: on a fixed path, turning by itself
	var net := Vector3.ZERO
	var yaw := 0.0
	var pitch := 0.0
	var act := 0
	var act_at := -100.0
	var eased: Array = Gestures.REST
	var glance := 0.0              # where an islander's head goes
	var see := Vector3.INF         # and what they look at
	var walks := false

	func _init(who: String, at: Vector3, turn: float, folk_ := false) -> void:
		var row: Array = PEOPLE[who]
		critter.look = Wardrobe.of_animal(row[0])
		critter.look.merge((row[1] as Dictionary).duplicate(true), true)
		critter.look = Wardrobe.tidy(critter.look)
		folk = folk_
		net = at
		position = at
		yaw = turn
		rotation.y = turn
		if folk:
			critter.scale = Vector3.ONE * 0.83
			critter.world_animation = true
			critter.animation_offset = float(who.hash() % 11) * 0.83
		if "born" in critter:
			critter.born = who.hash()
			critter.steered = not folk
		add_child(critter)

	func gesture(kind: int, t: float) -> void:
		act = kind
		act_at = t

	func step(t: float, delta: float) -> void:
		var before := global_position
		if folk:
			var new_way := "eye_on" in critter
			position = position.lerp(net, 1.0 - exp(-14.0 * delta)) if new_way else net
			rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-(16.0 if new_way else 6.5) * delta))
			critter.pace = 3.4 if walks else 0.0
			if new_way:
				critter.eye_on = see
			else:
				var want := 0.0
				if see.is_finite():
					want = wrapf(atan2(position.x - see.x, position.z - see.z) - rotation.y, -PI, PI)
				critter.head.rotation.y = lerp_angle(critter.head.rotation.y, clampf(want, -1.0, 1.0), 1.0 - exp(-5.0 * delta))
		else:
			position = position.lerp(net, 1.0 - exp(-14.0 * delta))
			rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-14.0 * delta))
			critter.pace = lerpf(critter.pace, Vector2(position.x - before.x, position.z - before.z).length() / delta, 1.0 - exp(-8.0 * delta))
			critter.head.rotation.x = pitch
		if act != 0 or eased != Gestures.REST:
			var want := Gestures.REST
			if act != 0 and t - act_at < float(Gestures.TIMES[act]):
				want = Gestures.shape(act, t - act_at)
			else:
				act = 0
			eased = eased.duplicate()
			for i in eased.size():
				eased[i] = lerp(eased[i], want[i], 1.0 - exp(-16.0 * delta))
			Gestures.apply(critter, eased)

var out := ""
var every := 1
var cam := Camera3D.new()
var cast := {}
var props: Array[Node] = []
var small := 720


func _ready() -> void:
	var only := "turn,walk,jump,sit,wave,talk,group"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		elif arg.begins_with("--every="):
			every = arg.trim_prefix("--every=").to_int()
	_light()
	add_child(cam)
	cam.make_current()
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().msaa_3d = Viewport.MSAA_4X
	for part: String in only.split(",", false):
		seed(7)
		await _play(part)
	print("RESULT ok")
	get_tree().quit()


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.1
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("bfe3ea")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("dfeef5")
	env.environment.ambient_light_energy = 0.75
	add_child(env)
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = "shader_type spatial;\nvarying vec3 at;\nvoid vertex(){at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}\nvoid fragment(){vec2 c=floor(at.xz*2.0);ALBEDO=mix(vec3(0.78,0.68,0.48),vec3(0.72,0.61,0.42),mod(c.x+c.y,2.0));ROUGHNESS=1.0;}"
	floor_.material_override = mat
	add_child(floor_)


func box(at: Vector3, size: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mi.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	props.append(mi)


func put(title: String, who: String, at: Vector3, turn := PI, folk := false) -> Puppet:
	var p := Puppet.new(who, at, turn, folk)
	cast[title] = p
	add_child(p)
	return p


func view(from: Vector3, to: Vector3, fov := 40.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)


func _play(part: String) -> void:
	for p: Node in cast.values():
		p.queue_free()
	for p in props:
		p.queue_free()
	cast.clear()
	props.clear()
	await get_tree().process_frame
	Clock.now = 1000.0
	var seconds: float = call("_set_" + part)
	var frames := roundi(seconds * 60.0)
	for i in 40:                          # a run-up on the spot
		for p: Puppet in cast.values():
			p.step(-1.0, 1.0 / 60.0)
		await get_tree().process_frame
	for frame in frames:
		var t := frame / 60.0
		Clock.now = 1000.0 + t
		call("_run_" + part, t)
		for p: Puppet in cast.values():
			p.step(t, 1.0 / 60.0)
		await RenderingServer.frame_post_draw
		if out and frame % every == 0 and DisplayServer.get_name() != "headless":
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [out, part, frame / every], 0.93)
		await get_tree().process_frame
	print("NOTE  %s, %d frames" % [part, frames])


# ------------------------------------------------------------------ what they do

func _set_turn() -> float:
	put("a", "fox", Vector3(-1.5, 0, 0))
	put("b", "human", Vector3(0, 0, 0))
	put("c", "rabbit", Vector3(1.5, 0, 0), PI, true)
	view(Vector3(0, 1.75, 5.6), Vector3(0, 0.85, 0), 38.0)
	return 6.0


func _run_turn(t: float) -> void:
	var yaw := PI
	if t > 0.5:
		yaw = PI + 1.45
	if t > 2.0:
		yaw = PI + 1.45 - PI
	if t > 3.6:
		yaw = PI
	if t > 4.8:
		yaw = PI + 0.5
	for p: Puppet in cast.values():
		p.yaw = yaw


## Walks there, turns about, runs back.
func _set_walk() -> float:
	put("a", "fox", Vector3(-2.6, 0, 0.6), PI * 0.8)
	put("b", "human", Vector3(-1.0, 0, -0.2), PI * 0.8)
	put("c", "dog", Vector3(-4.1, 0, -0.2), PI * 0.8, true)
	for p: Puppet in cast.values():
		p.set_meta("x", p.position.x)
	view(Vector3(-2.6, 1.3, 6.4), Vector3(-2.6, 0.75, 0), 38.0)
	return 6.6


func _run_walk(t: float) -> void:
	for p: Puppet in cast.values():
		var x := -2.6
		p.walks = false
		p.yaw = PI * 0.8
		if t > 0.5:
			p.yaw = -PI / 2
			x = -2.6 + minf((t - 0.5) * 2.9, 5.2)
			p.walks = x < 2.6
		if t > 3.4:
			p.yaw = PI / 2
			x = 2.6 - minf((t - 3.4) * 4.6, 5.2)
			p.walks = x > -2.6
		if t > 5.2:
			p.yaw = PI
		if p == cast.a:                       # the camera comes along, a step behind
			var beside := clampf(p.position.x, cam.position.x - 0.5, cam.position.x + 0.5)
			view(Vector3(beside, 1.3, 6.4), Vector3(beside, 0.75, 0), 38.0)
		p.net.x = x + 2.6 + float(p.get_meta("x"))


func _set_jump() -> float:
	put("a", "fox", Vector3(-1.4, 0, 0), PI * 0.75)
	put("b", "human", Vector3(0.1, 0, 0), PI * 0.75)
	put("c", "rabbit", Vector3(1.6, 0, 0), PI * 0.75)
	view(Vector3(0, 1.8, 6.4), Vector3(0, 1.1, 0), 42.0)
	return 3.6


func _run_jump(t: float) -> void:
	for p: Puppet in cast.values():
		p.net.y = 0.0
		for at: float in [0.5, 2.1]:
			var s := t - at
			if s > 0.0 and s < 2.0 * 6.2 / 16.0:
				p.net.y = 6.2 * s - 8.0 * s * s
				if at > 1.0:
					p.net.x += 2.4 / 60.0


func _set_sit() -> float:
	box(Vector3(0, 0.17, -0.15), Vector3(3.6, 0.34, 0.6), Color("a87b52"))
	put("a", "fox", Vector3(-1.0, 0, 0.7))
	put("b", "human", Vector3(0.2, 0, 0.7))
	put("c", "otter", Vector3(1.3, 0, 0.7), PI, true)
	view(Vector3(1.6, 1.6, 5.4), Vector3(0, 0.8, 0), 38.0)
	return 4.4


func _run_sit(t: float) -> void:
	for p: Puppet in cast.values():
		var sits := t > 0.7 and t < 3.0
		p.critter.sitting = sits
		p.net = Vector3(p.net.x, 0.11 if sits else 0.0, 0.0 if sits else 0.7)


func _set_wave() -> float:
	put("a", "fox", Vector3(-1.5, 0, 0))
	put("b", "human", Vector3(0, 0, 0))
	put("c", "rabbit", Vector3(1.5, 0, 0), PI, true)
	view(Vector3(0, 1.7, 5.6), Vector3(0, 0.95, 0), 38.0)
	return 5.0


func _run_wave(t: float) -> void:
	for p: Puppet in cast.values():
		if p.folk:                       # as an islander does when you come near
			if p.critter.has_method("greet"):
				if is_equal_approx(t, 0.5):
					p.critter.greet()
			else:
				var up := sin(clampf((t - 0.5) / 1.2, 0.0, 1.0) * PI)
				p.critter.wave = Vector2(up, (0.62 + 0.36 * sin((t - 0.5) * 17.0)) * up)
			continue
		if is_equal_approx(t, 0.5):
			p.gesture(Gestures.WAVE, t)
		if is_equal_approx(t, 3.0):
			p.gesture(Gestures.CLAP if p != cast.b else Gestures.PAW, t)


func _set_talk() -> float:
	put("a", "cat", Vector3(-0.7, 0, 0), -PI / 2, true)
	put("b", "sheep", Vector3(0.7, 0, 0.1), PI / 2, true)
	put("c", "twin", Vector3(0.1, 0, -1.2), PI, false)
	view(Vector3(0.2, 1.6, 4.6), Vector3(0, 0.85, 0), 38.0)
	return 8.0


func _run_talk(t: float) -> void:
	var a: Puppet = cast.a
	var b: Puppet = cast.b
	a.critter.talking = absf(sin(t * 14.0)) * 0.8 if fposmod(t, 4.0) < 1.8 and t > 0.3 else 0.0
	b.critter.talking = absf(sin(t * 12.0)) * 0.8 if fposmod(t, 4.0) > 2.2 else 0.0
	a.see = b.position + Vector3.UP * 1.3
	b.see = a.position + Vector3.UP * 1.3


## Running, and turning about without a stop.
func _set_about() -> float:
	put("a", "sheep", Vector3(-2.6, 0, 0.6), -PI / 2)
	put("b", "human", Vector3(-1.0, 0, -0.4), -PI / 2)
	put("c", "dog", Vector3(-4.1, 0, -0.4), -PI / 2, true)
	view(Vector3(0, 1.4, 7.0), Vector3(0, 0.75, 0), 44.0)
	return 4.6


func _run_about(t: float) -> void:
	for p: Puppet in cast.values():
		var x := fposmod(t, 2.6)
		p.walks = t < 4.0
		p.yaw = -PI / 2 if x < 1.3 else PI / 2
		if p.walks:
			p.net.x += 4.4 / 60.0 * (1.0 if x < 1.3 else -1.0)


## Off an edge: once over forward, once backward, and a roll. As plunge.gd turns them.
func _set_over() -> float:
	put("a", "fox", Vector3(-2.0, 0, 0), PI * 0.62)
	put("b", "human", Vector3(0.0, 0, 0), PI * 0.62)
	put("c", "sheep", Vector3(2.0, 0, 0), PI * 0.62)
	view(Vector3(0, 1.8, 7.6), Vector3(0, 1.5, 0), 42.0)
	return 2.4


func _run_over(t: float) -> void:
	for p: Puppet in cast.values():
		var s := t - 0.5
		var far := 2.0 * 6.6 / 12.0
		p.net.y = maxf(0.0, 6.6 * s - 6.0 * s * s) if s > 0.0 else 0.0
		var gone := smoothstep(0.10, 0.96, clampf(s / far, 0.0, 1.0)) * TAU
		var by: float = {"a": -gone, "b": gone, "c": -gone}[cast.find_key(p)]
		p.critter.rotation.x = by
		var off := Vector3.UP * 0.75 - Basis(Vector3.RIGHT, by) * (Vector3.UP * 0.75)
		p.critter.position = Vector3(0, off.y, off.z)


## Everything somebody can have in their paws or on their face, while they look up, down and round,
## walk on the spot, lean and turn.
func _set_props() -> float:
	var things := ["lemon_tea", "catch:grumpfish", "present", PlayThings.GUITAR, PlayThings.FLUTE, PlayThings.DRUM, "plates", "fish", "tray"]
	var who := ["fox", "human", "rabbit", "dragon", "cat", "dog", "sheep", "otter", "twin"]
	for i in things.size():
		var p := put(things[i], who[i], Vector3((i % 5 - 2) * 1.75 + (0.85 if i >= 5 else 0.0), 0, 0.0 if i < 5 else -2.4))
		p.set_meta("thing", things[i])
		var node := MeshInstance3D.new()
		node.material_override = Scenery.material()
		match things[i]:
			PlayThings.GUITAR, PlayThings.FLUTE, PlayThings.DRUM:
				node.queue_free()
				node = Band.new()._instrument(things[i], false)
				p.critter.add_child(node)
			"plates":
				node.mesh = Items.mesh_of("lemon_tea")
				node.position = Vector3(0, 0.62, -0.50)
				(p.critter.get("sway") if "sway" in p.critter else p.critter).add_child(node)
			"tray":
				node.mesh = CafeLooks.tray()
				node.scale = Vector3.ONE * 0.52
				node.position = Vector3(0, 0.62, -0.46)
				(p.critter.get("sway") if "sway" in p.critter else p.critter).add_child(node)
			"fish":
				node.mesh = FishMesh.get_mesh(7)
				node.scale = Vector3.ONE * 1.2 / node.mesh.get_aabb().get_longest_axis_size()
				node.position = Vector3(0, 1.72, -0.05)
				node.rotation.y = PI * 0.5
				(p.critter.get("sway") if "sway" in p.critter else p.critter).add_child(node)
			_:
				var id: String = Present.BOX if things[i] == "present" else things[i]
				node.mesh = Items.mesh_of(id)
				if node.mesh != null and node.mesh.get_surface_count() > 0:
					node.rotation_degrees = Vector3(-25, 90, 0)
					node.scale = Vector3.ONE * 0.42 / maxf(node.mesh.get_aabb().get_longest_axis_size(), 0.01)
				p.critter.hand.add_child(node)
		p.set_meta("node", node)
	view(Vector3(0, 2.0, 8.0), Vector3(0, 0.7, -0.8), 46.0)
	return 8.0


func _run_props(t: float) -> void:
	for p: Puppet in cast.values():
		p.pitch = 0.85 * sin(t * 1.7)
		p.yaw = PI + (0.0 if t < 3.0 else (1.0 * signf(sin(t * 2.0))))
		p.critter.pace = 0.0
		var c := p.critter
		var node: MeshInstance3D = p.get_meta("node")
		match p.get_meta("thing"):
			PlayThings.GUITAR, PlayThings.FLUTE, PlayThings.DRUM:
				if not c.is_inside_tree():
					continue
				PlayPose.hold.call_deferred(c, node, p.get_meta("thing"), 1.0, 1.0, 0, t, 0, false)
			"plates":
				c.holding = 1.15
			"tray":
				c.working = 0.95
				c.wave = Vector2(0.56, 0.0)
			"fish":
				p.gesture(Gestures.CHEER, t - 1.0)


## Masks, helmets and glasses, and what the eyes do behind them.
func _set_masks() -> float:
	var who := ["fox", "human", "rabbit", "dragon", "cat", "dog", "sheep", "otter"]
	for i in who.size():
		var p := put(who[i], who[i], Vector3((i % 4 - 1.5) * 1.5, 0, 0.0 if i < 4 else -1.9), PI, i % 2 == 1)
		if i < 4:
			p.critter.dress_dive(DiveGear.MASK | (DiveGear.SNORKEL if i % 2 else 0) | (DiveGear.HEAD_LAMP if i == 2 else 0) | DiveGear.SUIT)
		else:
			var look: Dictionary = p.critter.look.duplicate(true)
			look.wear["hat"] = [["diving_helmet", 11], ["headphones", 4], ["straw_hat", 10], ["witch_hat", 6]][i - 4]
			look.wear["face"] = [["round_glasses", 6], ["sunglasses", 6], ["heart_glasses", 1], ["eye_patch", 6]][i - 4]
			p.critter.dress(look)
	view(Vector3(0, 1.8, 5.6), Vector3(0, 0.95, -0.6), 44.0)
	return 5.0


func _run_masks(t: float) -> void:
	for p: Puppet in cast.values():
		p.pitch = 0.6 * sin(t * 2.3)
		p.yaw = PI + 1.1 * signf(sin(t * 2.6 + p.position.x))
		p.see = Vector3(3.0 * sin(t * 2.0), 1.0, 3.0)


## Long hair and wide skirts, close by, at their wildest: round and round, off and about, up and down.
func _set_wild() -> float:
	put("a", "human", Vector3(-1.1, 0, 0))
	put("b", "long", Vector3(0.1, 0, 0))
	put("c", "twin", Vector3(1.3, 0, 0))
	view(Vector3(0, 1.5, 4.4), Vector3(0, 0.85, 0), 42.0)
	return 7.0


func _run_wild(t: float) -> void:
	for p: Puppet in cast.values():
		if t < 2.0:
			p.yaw = PI + 2.6 * sin(t * TAU * 0.8)
		elif t < 4.6:
			var x := fposmod(t - 2.0, 1.3)
			p.yaw = -PI / 2 if x < 0.65 else PI / 2
			p.net.x += 4.6 / 60.0 * (1.0 if x < 0.65 else -1.0)
		else:
			p.yaw = PI
			var s := fposmod(t - 4.8, 1.1)
			p.net.y = maxf(0.0, 6.2 * s - 8.0 * s * s) if t > 4.8 else 0.0


func _set_group() -> float:
	put("a", "fox", Vector3(-2.0, 0, 0.2), PI + 0.5, true)
	put("b", "dragon", Vector3(-0.9, 0, -0.7), PI + 0.2)
	put("c", "human", Vector3(0.2, 0, -0.9), PI)
	put("d", "cat", Vector3(1.3, 0, -0.5), PI - 0.3, true)
	put("e", "dog", Vector3(2.2, 0, 0.4), PI - 0.6)
	view(Vector3(0, 1.9, 6.6), Vector3(0, 0.8, 0), 42.0)
	return 14.0


func _run_group(_t: float) -> void:
	pass
