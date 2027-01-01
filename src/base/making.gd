class_name Making
extends RefCounted
## A local view of the queue. The station still works when nobody is looking.

const REACH := 20.0
const STEP := 1.0 / 24.0
const COOL_FOR := 12.0
const COVER_STEP := 0.23
const SOUND_REACH := 22.0
const SMELTERS := ["kiln", "sunfurnace"]
const SOUND := {
	"sawbench": ["saw", 1.6, -6.0], "winder": ["spin", 2.0, -9.0],
	"lathe": ["spin", 1.5, -9.0], "cnc": ["router", 1.8, -9.0], "printer": ["print", 1.2, -9.0],
}

class Station:
	var piece: Base.Piece
	var look: Display
	var output := {}
	var cast_at := Vector2(-INF, -INF)
	var sound_at := -INF
	var jobs: Array = []
	var recipe := {}
	var dirty := true
	var covered := false
	var spin := 0.0                  # extra turns, so a machine on sparks moves faster too


class Display extends Node3D:
	var slots := {}
	var job := ""
	var model := ""
	var fuel := 0
	var shown_out := {}
	var shown_wait: Array = []
	var work_pose := Transform3D.IDENTITY
	var bounds := AABB()

	func show_mesh(key: String, mesh: Mesh, material: Material) -> MeshInstance3D:
		var node: MeshInstance3D = slots.get(key)
		if node == null:
			node = MeshInstance3D.new()
			node.name = key
			slots[key] = node
			Settings.draw_until(node, REACH)
			add_child(node)
		if node.mesh != mesh:
			node.mesh = mesh
			node.material_override = material
			node.visible = mesh != null
		return node

	func hide_mesh(key: String) -> void:
		if slots.has(key):
			slots[key].visible = false
			slots[key].mesh = null


var stations := {}
var _elapsed := 0.0
var _cover_left := 0.0
var _last_eye := Vector3.INF
var _wood: ShaderMaterial
var _heat: ShaderMaterial
var _steam: ShaderMaterial


static func recipe_at(p: Base.Piece, index := 0) -> Dictionary:
	var q: Array = p.data.get("queue", [])
	if index >= q.size():
		return {}
	var r := StationJobs.recipe_for(q[index])
	return r if r.get("at") == p.kind and r.get("seconds", 0.0) > 0.0 else {}


static func prompt(p: Base.Piece, base: Base) -> String:
	var name_: String = Pieces.LIST[p.kind].name
	var pace := PowerWords.pace(base.power, p) if Power.available() else ""
	if pace.is_empty():
		pace = base.idle(p).get_slice(".", 0).to_lower()
	var r := recipe_at(p)
	if not r.is_empty():
		return "%s, %s%s" % [name_, Items.name_of(r.gives).to_lower(), ", " + pace if pace else ""]
	var ready := 0
	for n: int in p.data.get("out", {}).values():
		ready += n
	if ready:
		return "%s, %d ready" % [name_, ready]
	pace = TidyHands.maker_words(base, p) if p.data.has("wants") else pace
	return name_ + (", " + pace if pace else "")


func furnish(base: Base, p: Base.Piece, root: Node3D) -> void:
	match p.kind:
		"sunfurnace":
			var tilt := Node3D.new()
			tilt.position = Vector3(0, 1.95, -0.1)
			root.add_child(tilt)
			base._mesh(tilt, Pieces.plain("sun_lens"))
			base._mesh(tilt, Pieces.plain("sun_glass"), base._glass)
			tilt.rotation.x = -PI / 2 + 0.09
			p.parts["beam"] = base._mesh(root, Pieces.plain("sun_beam"), MakingModels.beam_material())
			p.parts.beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.parts["beam"].position = Vector3(0, 1.95, -0.1)
			p.parts["beam"].hide()
			p.parts["light"] = base._glow(root, Vector3(0, 0.9, 0), Color("ffd98a"), 2.8, 1.4)
			p.parts.light.hide()
		"winder":
			p.parts["spin"] = base._mesh(root, MakingModels.cached("empty_spool", MakingModels.spool_core))
			p.parts["spin"].position = Vector3(0.42, 0.98, 0)
		"printer":
			p.parts["bed"] = base._mesh(root, Pieces.plain("printer_bed"))
			p.parts["bed"].position = Vector3(0, 0.78, 0.04)
			p.parts["arm"] = base._mesh(root, Pieces.plain("printer_arm"))
			p.parts["head"] = base._mesh(root, Pieces.plain("printer_head"))
			p.parts["light"] = base._glow(root, Vector3(0, 1.1, 0.8), Color("ffd9ec"), 2.6, 0.35)
		"cnc":
			p.parts["gantry"] = base._mesh(root, Pieces.plain("cnc_gantry"))
			p.parts["gantry"].position.y = 0.86
			p.parts["spindle"] = base._mesh(p.parts.gantry, Pieces.plain("cnc_spindle"))
			p.parts["spindle"].position.y = 0.42
		"campfire":
			p.parts["fire"] = base._mesh(root, MakingModels.cached("flames", MakingModels.flames))
			p.parts["fire"].position.y = 0.12
			p.parts["light"] = base._glow(root, Vector3(0, 0.44, 0.02), Color("ffb064"), 6.0, 0.8)
		"kiln":
			p.parts["fire"] = base._mesh(root, MakingModels.cached("flames", MakingModels.flames))
			p.parts["fire"].position = Vector3(0, 0.245, 0.37)
			p.parts["light"] = base._glow(root, Vector3(0, 0.44, 0.77), Color("ff9e5a"), 4.1, 0.8)
		"sawbench":
			p.parts["blade"] = base._mesh(root, Pieces.plain("blade"))
			p.parts["blade"].position = Vector3(0, 0.88, 0)


func dress(base: Base, p: Base.Piece) -> void:
	if p.kind in ["campfire", "kiln"]:
		var busy: bool = not p.data.get("queue", []).is_empty()
		var lit := busy or p.kind == "campfire"
		p.parts.fire.visible = lit
		p.parts.fire.scale = Vector3.ONE * (1.0 if busy else 0.45)
		p.parts.light.visible = lit
		p.parts.light.light_energy = 0.78 if busy else 0.32
		base._smoke_emit(p, lit)
	sync(p)


func sync(p: Base.Piece) -> void:
	if Net.dedicated:
		return
	if p.data.has("made"):                     # made by hand just now: src/brass draws it
		forget(p.id)
		return
	var q: Array = p.data.get("queue", [])
	var out: Dictionary = p.data.get("out", {})
	if q.is_empty() and out.is_empty() and p.kind != "campfire":
		forget(p.id)
		_park(p)
		return
	var station: Station = stations.get(p.id)
	if station == null:
		station = Station.new()
		station.piece = p
		stations[p.id] = station
	elif p.kind in SMELTERS:
		if out.get("copper", 0) > station.output.get("copper", 0):
			station.cast_at.x = Clock.now
		if out.get("glass", 0) > station.output.get("glass", 0):
			station.cast_at.y = Clock.now
	var jobs := q.slice(0, 3)
	if station.jobs != jobs or station.output != out:
		station.jobs = jobs
		station.recipe = recipe_at(p)
		station.output = out.duplicate()
		station.dirty = true
	if q.is_empty():
		_park(p)


func forget(id: int) -> void:
	var station: Station = stations.get(id)
	if station != null:
		_drop(station)
		stations.erase(id)


func clear() -> void:
	# The pieces own their display nodes and free them when the world closes.
	stations.clear()
	_elapsed = 0.0
	_cover_left = 0.0
	_last_eye = Vector3.INF


func _drop(station: Station) -> void:
	if is_instance_valid(station.look):
		station.look.hide()
		station.look.queue_free()
		station.look = null


static func _park(p: Base.Piece) -> void:
	match p.kind:
		"sunfurnace":
			p.parts.beam.hide()
			p.parts.light.hide()
		"printer":
			p.parts.bed.position.z = 0.04
			p.parts.arm.position = Vector3(0, 1.50, 0)
			p.parts.head.position = Vector3(-0.26, 1.50, 0.04)
		"cnc":
			p.parts.gantry.position.x = -0.82


func update(base: Base, delta: float) -> void:
	if stations.is_empty():
		return
	_elapsed += delta
	if _elapsed < STEP:
		return
	var step := _elapsed
	_elapsed = 0.0
	var host := base.multiplayer.is_server()
	var cam := base.get_viewport().get_camera_3d()
	var planes: Array[Plane] = cam.get_frustum() if cam != null else []
	var eye := cam.global_position if cam != null else Vector3.INF
	var reach := REACH * float(Settings.now.distance)
	_cover_left -= step
	var cover := cam != null and (_cover_left <= 0.0 or eye.distance_squared_to(_last_eye) > 1.44)
	var space: PhysicsDirectSpaceState3D
	if cover:
		_cover_left = COVER_STEP
		_last_eye = eye
		space = base.get_world_3d().direct_space_state
	for station: Station in stations.values():
		var p := station.piece
		var r := station.recipe
		var at := p.node.global_position
		var in_view := cam != null and _near_view(at, eye, reach, planes)
		if space != null and in_view:
			station.covered = _covered(base, p, at, eye, cam.global_basis.x, space)
		in_view = in_view and not station.covered
		var can_hear := SOUND.has(p.kind) and at.distance_squared_to(eye) < SOUND_REACH * SOUND_REACH
		var working := not r.is_empty() and (in_view or can_hear or not host) and base.idle(p).is_empty()
		if can_hear:
			_sound(station, working)
		var rate := (base.power.speed(p) if Power.available() else 1.0) * Rules.much("growth") if working else 0.0
		if rate > 1.0:
			station.spin += step * (rate - 1.0)
		if not host and rate > 0.0:
			p.data.left = maxf(0.0, p.data.get("left", r.seconds) - step * rate)
		if not in_view:
			_drop(station)
			if p.kind == "sunfurnace" and p.parts.beam.visible:
				_park(p)
			continue
		var done := 0.0
		if not r.is_empty():
			var left: float = p.data.get("left", r.seconds)
			# Fill in between the host's half-second machine ticks.
			if host and rate > 0.0:
				left -= (0.5 - clampf(base._tick_left, 0.0, 0.5)) * rate
			done = clampf(1.0 - left / r.seconds, 0.0, 1.0)
		render(station, r, done, working, Clock.now)


static func _near_view(at: Vector3, eye: Vector3, reach: float, planes: Array[Plane]) -> bool:
	var center := at + Vector3.UP * 0.85
	if center.distance_squared_to(eye) > reach * reach:
		return false
	for side: Plane in planes:
		if side.distance_to(center) > 1.32:
			return false
	return true


static func _covered(base: Base, p: Base.Piece, at: Vector3, eye: Vector3, across: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	# Check the middle and both shoulders so a post can't hide the whole station.
	var body: StaticBody3D = p.parts.get("body")
	var mask := base.world.me.collision_mask if base.world != null and base.world.me != null else World.SOLID
	var ray := PhysicsRayQueryParameters3D.create(eye, at, mask)
	if body != null:
		ray.exclude = [body.get_rid()]
	var size: Vector3 = Pieces.LIST[p.kind].size
	var middle := at + Vector3.UP * minf(size.y * 0.71, 1.32)
	var edge := across * clampf(maxf(size.x, size.z) * 0.34, 0.29, 0.52)
	for sample: Vector3 in [middle, middle + edge, middle - edge + Vector3.UP * 0.24]:
		ray.to = sample
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			return false
		if hit.collider.has_meta("piece"):
			var obstacle: Base.Piece = base.pieces.get(hit.collider.get_meta("piece"))
			if obstacle == null or Pieces.role(obstacle.kind) not in ["wall", "door", "floor", "roof", "hatch", "dug", "pod"]:
				return false
	return true


func _sound(station: Station, working: bool) -> void:
	var p := station.piece
	if not working:
		return
	var sound: Array = SOUND[p.kind]
	var seconds: float = sound[1]
	if Clock.now < station.sound_at and Clock.now > station.sound_at - seconds * 2.0:
		return
	station.sound_at = Clock.now + seconds
	Sfx.play_at(sound[0], p.at() + Vector3.UP, sound[2], 1.0, SOUND_REACH)


func render(station: Station, r: Dictionary, done: float, working: bool, now: float) -> void:
	var p := station.piece
	var t := now + p.id * 0.231 + station.spin
	_machine(p, r, done, working, t)
	if r.is_empty() and station.output.is_empty():
		_drop(station)
		return
	if _wood == null:
		_wood = Scenery.material()
		_heat = ShaderMaterial.new()
		_heat.shader = preload("res://shaders/making_surface.gdshader")
		_steam = ShaderMaterial.new()
		_steam.shader = preload("res://shaders/making_steam.gdshader")
	if not is_instance_valid(station.look):
		station.look = Display.new()
		station.look.name = "Making"
		p.node.add_child(station.look)
		station.dirty = true
	var show := station.look
	if station.dirty:
		station.dirty = false
		var job := "" if r.is_empty() else str(station.jobs[0])
		if show.job != job:
			_job(show, p, r, job)
		if show.shown_out != station.output:
			_outputs(show, p, station.output)
			show.shown_out = station.output
		if p.kind == "campfire" and show.shown_wait != station.jobs:
			_waiting(show, p, station.jobs.size())
			show.shown_wait = station.jobs
	if show.job:
		_progress(show, p, r, done, working, t)
	if p.kind in SMELTERS and show.slots.has("Ready"):
		var cool := Vector2.ONE - ((Vector2.ONE * now - station.cast_at) / COOL_FOR).clamp(Vector2.ZERO, Vector2.ONE)
		show.slots.Ready.set_instance_shader_parameter("cooling", cool * 0.82)


static func _machine(p: Base.Piece, r: Dictionary, done: float, working: bool, t: float) -> void:
	match p.kind:
		"campfire", "kiln":
			var busy := not r.is_empty()
			var rise := (0.55 if MakingModels.SOUP.has(r.get("gives", "")) else 1.13) if busy else 0.52
			if p.kind == "kiln":
				rise = 0.19 + done * 0.17
			p.parts.fire.scale.y = rise * (0.92 + 0.10 * sin(t * 11.0) + 0.055 * cos(t * 16.0))
		"sunfurnace":
			p.parts.beam.visible = working
			p.parts.light.visible = working
			if working:
				var beam: MeshInstance3D = p.parts.beam
				var target := MakingModels.SUN_CUP + Vector3.UP * lerpf(0.148, 0.069, smoothstep(0.10, 0.80, done))
				var ray := target - beam.position
				var width := 0.91 + 0.064 * sin(t * 6.0)
				beam.basis = Basis(Quaternion(Vector3.DOWN, ray.normalized())) * Basis.from_scale(Vector3(width, ray.length(), width))
				p.parts.light.position = target
				p.parts.light.light_energy = 0.35 + 0.49 * done
		"sawbench":
			if working:
				p.parts.blade.rotation.z = -t * 14.0
		"winder":
			if working:
				p.parts.spin.rotation.z = t * 2.5
		"cnc":
			if working:
				p.parts.gantry.position.x = sin(t * 1.3) * 0.44
				p.parts.spindle.position.z = sin(t * 2.7) * 0.28
		"printer":
			if not r.is_empty():
				p.parts.bed.position.z = 0.04 + (sin(t * 3.1) * 0.08 if working else 0.0)


func _job(show: Display, p: Base.Piece, r: Dictionary, job: String) -> void:
	for key: String in ["Work", "Stock", "Tool", "Steam", "Fuel"]:
		show.hide_mesh(key)
	show.job = job
	show.fuel = 0
	if job.is_empty():
		return
	var item: String = r.gives
	show.model = item
	var fit := _worktop(p)
	var mesh: Mesh = Items.mesh_of(item)
	var mat := _wood
	match p.kind:
		"campfire":
			if item == "grilled_fish":
				mesh = Items.mesh_of(_fish(r))
				mat = _heat
			elif item == "baked_potato":
				mesh = MakingModels.cached("leaf_wrap", MakingModels.leaf_wrap)
				mat = _heat
			elif item == "glowcap_skewer":
				mesh = MakingModels.cached("mushrooms", MakingModels.mushrooms)
				mat = _heat
			elif MakingModels.SOUP.has(item):
				mesh = MakingModels.cached(item, MakingModels.soup.bind(item))
				show.show_mesh("Tool", MakingModels.cached("pot", MakingModels.hanging_pot), _wood)
				var steam := show.show_mesh("Steam", MakingModels.cached(item + "_steam", MakingModels.simmer.bind(item)), _steam)
				steam.extra_cull_margin = 0.75
				steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				fit = Vector3(0, 0.68, 0.07)
		"kiln", "sunfurnace":
			if item in ["copper", "glass"]:
				mesh = MakingModels.cached("melt_" + item, MakingModels.melt.bind(item == "glass"))
				var raw: Mesh = Items.mesh_of("copper_ore") if item == "copper" else MakingModels.cached("sand", MakingModels.sand)
				show.show_mesh("Stock", raw, _wood)
				mat = _heat
			if p.kind == "kiln":
				var door := show.show_mesh("Steam", MakingModels.cached("kiln_glow", MakingModels.kiln_glow), _heat)
				door.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"sawbench":
			if item == "plank":
				mesh = MakingModels.cached("saw_log", func(k: MeshKit) -> void:
					MakingModels.log_piece(k, Vector3(-0.44, 0, 0), Vector3(0.44, 0, 0), 0.14, Pieces.WOOD.darkened(0.18)))
				var fresh := show.show_mesh("Stock", MakingModels.cached("plank", MakingModels.plank), _wood)
				fresh.position = Vector3(0.47, 0.899, 0.12)
				show.show_mesh("Tool", MakingModels.cached("shavings", MakingModels.shavings), _wood)
		"winder":
			if item == "filament":
				mesh = MakingModels.cached("thread", MakingModels.thread)
		"cnc":
			var stock := show.show_mesh("Stock", MakingModels.cached("router_blank", func(k: MeshKit) -> void:
				k.box(Vector3.ZERO, Vector3(1.13, 0.114, 0.74), Color("a97555"))
				for i in 4:
					k.rod(Vector3(-0.52, 0.058, -0.29 + i * 0.18), Vector3(0.52, 0.058, -0.29 + i * 0.18), 0.007, 0.007, 6, Color("d6ac79"))
				for s: float in [-1.0, 1.0]:
					k.blob(Vector3(s * 0.51, 0.039, 0), Vector3(0.073, 0.064, 0.36), Color("bd936f"), 4, 8)), _wood)
			stock.position = Vector3(0, 0.88, 0)
		"lathe":
			var stock := show.show_mesh("Stock", MakingModels.cached("lathe_blank", MakingModels.lathe_stock), _heat)
			stock.position = Vector3(0, 1.02, 0)
		"sewing":
			var tool := show.show_mesh("Tool", MakingModels.cached("needle", MakingModels.needle), _wood)
			tool.position = Vector3(-0.20, 0.91, 0.064)
			show.show_mesh("Stock", MakingModels.cached("cloth", MakingModels.cloth), _wood)
		"solder_bench":
			var tool := show.show_mesh("Tool", MakingModels.cached("iron", _iron), _heat)
			tool.position = Vector3(0.06, 1.06, 0.12)
	var work := show.show_mesh("Work", mesh, mat)
	if mat == _wood:
		work.set_instance_shader_parameter("cut", 1000.0)
	else:
		work.set_instance_shader_parameter("roast", 0.0)
		work.set_instance_shader_parameter("warmth", 0.0)
	show.bounds = mesh.get_aabb()
	var width: float = {"printer": 0.51, "cnc": 0.85, "lathe": 0.65, "campfire": 0.49, "solder_bench": 0.38, "sewing": 0.37}.get(p.kind, 0.54)
	var high := 0.49 if p.kind == "printer" else 0.45 if p.kind == "cnc" else 0.37
	show.work_pose = MakingModels.fit(mesh, fit, width, Basis.IDENTITY, false, high)
	work.transform = show.work_pose


static func _fish(r: Dictionary) -> String:
	for ingredient: String in r.cost:
		if ingredient.begins_with("fish:") and ingredient != "fish:any":
			var fish := ingredient.trim_prefix("fish:")
			var id := fish.to_int() if fish.is_valid_int() else FishDB.ids().find(fish)
			if id >= 0 and id < FishDB.LIST.size():
				return "fish:%d" % id
	return "fish:any"


static func _worktop(p: Base.Piece) -> Vector3:
	var top: Dictionary = {
		"campfire": Vector3(0, 0.71, 0), "kiln": MakingModels.KILN_CUP, "sunfurnace": MakingModels.SUN_CUP,
		"sawbench": Vector3(0, 0.85, 0.1), "solder_bench": Vector3(0.06, 0.956, 0.09),
		"winder": Vector3(0.41, 0.58, 0.04), "printer": Vector3(0, 0.807, 0),
		"cnc": Vector3(0, 0.849, 0), "lathe": Vector3(0, 0.883, 0),
		"sewing": Vector3(-0.14, 0.91, 0.10),
	}
	return top.get(p.kind, Vector3.UP * float(Pieces.LIST[p.kind].size.y))


static func _progress(show: Display, p: Base.Piece, r: Dictionary, done: float, working: bool, t: float) -> void:
	var work: MeshInstance3D = show.slots.Work
	var stock: MeshInstance3D = show.slots.get("Stock")
	var item: String = r.gives
	var motion := t if working else 0.0
	match p.kind:
		"campfire":
			_cook(show, work, item, done, motion)
		"kiln", "sunfurnace":
			if p.kind == "kiln":
				show.slots.Steam.set_instance_shader_parameter("warmth", 0.29 + done * 0.28 + 0.056 * sin(t * 9.0))
				var q: Array = p.data.queue
				var logs := clampi(ceili((q.size() - done) * 2.9), 1, 6)
				if show.fuel != logs:
					show.fuel = logs
					var fuel := show.show_mesh("Fuel", MakingModels.cached("logs_%d" % logs, MakingModels.woodpile.bind(logs)), show.slots.Steam.material_override)
					fuel.position = Vector3(-0.84, 0, 0.54)
			if item in ["copper", "glass"]:
				_smelt(p, work, stock, item, done, motion)
			else:
				_pulse(show, work, done, motion)
		"sawbench":
			if item == "plank":
				work.position = Vector3(lerpf(-0.57, 0.56, done), 0.990, -0.035)
				work.scale = Vector3(1.0 - 0.50 * done, 1.0 - 0.27 * done, 1.0 - 0.27 * done)
				stock.visible = done > 0.32
				stock.scale = Vector3(lerpf(0.20, 0.86, smoothstep(0.32, 0.87, done)), 1, 0.8)
				show.slots.Tool.visible = done > 0.25
			else:
				_pulse(show, work, done, motion)
		"winder":
			if item == "filament":
				var width := lerpf(0.38, 1.0, done)
				work.position = p.parts.spin.position
				work.rotation.z = p.parts.spin.rotation.z
				work.scale = Vector3(width, width, 1.0)
			else:
				_pulse(show, work, done, motion)
		"printer":
			var bound := show.bounds
			var layers := maxf(0.038, floorf(done * 24.0) / 24.0)
			work.position.z = show.work_pose.origin.z + p.parts.bed.position.z
			work.set_instance_shader_parameter("cut", lerpf(bound.position.y, bound.end.y, layers) + 0.001)
			var up := 0.807 + bound.size.y * show.work_pose.basis.y.length() * layers
			p.parts.arm.position.y = up + 0.14
			p.parts.head.position = Vector3(sin(motion * 5.0) * 0.17, up + 0.14, 0.04)
		"cnc":
			var trimmed := smoothstep(0.19, 0.93, done)
			stock.visible = trimmed < 0.99
			stock.scale = Vector3(1.0 - 0.45 * trimmed, 1.0 - 0.85 * trimmed, 1.0 - 0.63 * trimmed)
			stock.position.z = -trimmed * 0.28
			_grow(show, work, 0.56 + 0.44 * smoothstep(0.22, 0.93, done))
			work.visible = done > 0.24
			work.position.z += 0.23 * (1.0 - trimmed)
		"lathe":
			stock.rotation.x = motion * 17.0
			stock.set_instance_shader_parameter("turning", smoothstep(0.0, 0.79, done))
			stock.visible = done < 0.89
			_grow(show, work, 0.36 + 0.64 * smoothstep(0.47, 0.95, done))
			work.visible = done > 0.47
			work.position.z += 0.21
		"sewing":
			stock.position = Vector3(-0.19 + 0.058 * sin(motion * 2.7), 0.917, lerpf(0.12, 0.21, done))
			show.slots.Tool.position.y = 0.91 + 0.062 * (0.5 + 0.5 * sin(motion * 19.0))
			_grow(show, work, 0.35 + 0.65 * smoothstep(0.22, 0.96, done))
			work.visible = done > 0.22
			work.position += Vector3(0.15, 0.016, 0.095)
		"solder_bench":
			var tool: MeshInstance3D = show.slots.Tool
			tool.position = Vector3(0.05 + sin(motion * 3.4) * 0.105, 1.01 + 0.042 * pow(sin(motion * 3.5), 2), 0.11)
			tool.set_instance_shader_parameter("warmth", 0.29 + 0.15 * sin(motion * 8.0))
			_pulse(show, work, done, motion)
		_:
			_pulse(show, work, done, motion)


static func _cook(show: Display, work: MeshInstance3D, item: String, done: float, t: float) -> void:
	match item:
		"grilled_fish":
			var roll := Basis(Vector3.RIGHT, t * 0.87) * Basis(Vector3.UP, PI / 2)
			var size := show.bounds.size
			var ratio := minf(0.72 / maxf(0.01, size.z), 0.36 / maxf(0.01, maxf(size.x, size.y)))
			roll = roll.scaled(Vector3.ONE * ratio)
			work.transform = Transform3D(roll, Vector3(0, 0.82, 0.018) - roll * show.bounds.get_center())
			work.set_instance_shader_parameter("roast", 1.0 - pow(1.0 - done, 2.1))
		"baked_potato":
			work.position = Vector3(0.32, 0.164 + 0.006 * sin(t * 3.5), 0.245)
			work.rotation = Vector3(0, -0.42, 0.20 * sin(t * 1.6))
			work.set_instance_shader_parameter("roast", done * 0.72)
		"glowcap_skewer":
			work.position = Vector3(0, 0.83, 0)
			work.rotation.x = t * 0.92
			work.set_instance_shader_parameter("roast", done * 0.63)
		_:
			if MakingModels.SOUP.has(item):
				work.transform = Transform3D.IDENTITY
				work.position.y = 0.004 * sin(t * 3.0)
				work.set_instance_shader_parameter("roast", 0.0)
				show.slots.Steam.set_instance_shader_parameter("simmer", done)
			else:
				_pulse(show, work, done, t)


static func _smelt(p: Base.Piece, work: MeshInstance3D, stock: MeshInstance3D, item: String, done: float, t: float) -> void:
	var cup := MakingModels.KILN_CUP if p.kind == "kiln" else MakingModels.SUN_CUP
	var melted := smoothstep(0.08, 0.95, done)
	var scale_ := lerpf(0.47, 1.0, melted)
	work.position = cup + Vector3.UP * (0.013 + 0.014 * sin(t * 3.4) * melted)
	work.rotation.y = 0.17 * sin(t * 2.2)
	work.scale = Vector3(scale_, smoothstep(0.0, 0.64, done) * 0.61 + 0.13, scale_)
	work.visible = done > 0.07
	work.set_instance_shader_parameter("warmth", 0.19 + 0.70 * done + 0.048 * sin(t * 8.0))
	var raw_pose := MakingModels.fit(stock.mesh, cup - Vector3.UP * 0.012, (0.30 if item == "copper" else 0.34) * (1.0 - 0.59 * melted), Basis(Vector3.UP, 0.32), false, 0.15)
	stock.transform = raw_pose
	stock.rotation.z = sin(t * 1.9) * 0.055 * melted
	stock.position.y -= melted * 0.062
	stock.visible = done < 0.87


static func _grow(show: Display, work: MeshInstance3D, which: float) -> void:
	var pose := show.work_pose
	pose.origin += pose.basis * Vector3(show.bounds.get_center().x, show.bounds.position.y, show.bounds.get_center().z) * (1.0 - which)
	pose.basis = pose.basis.scaled(Vector3.ONE * which)
	work.transform = pose


static func _pulse(show: Display, work: MeshInstance3D, done: float, t: float) -> void:
	_grow(show, work, 0.77 + 0.23 * done)
	work.position.y += 0.006 * sin(t * 4.7)


static func _iron(k: MeshKit) -> void:
	k.rod(Vector3(0.035, 0.09, -0.02), Vector3(0.12, 0.19, -0.08), 0.027, 0.034, 8, Color("584760"))
	k.rod(Vector3(0.035, 0.09, -0.02), Vector3(0, 0, 0), 0.014, 0.005, 7, Color("b7957e"))
	k.blob(Vector3.ZERO, Vector3.ONE * 0.012, MeshKit.glow(Color("ffb65d"), 0.85), 4, 7)


func _waiting(show: Display, p: Base.Piece, jobs: int) -> void:
	var k := MeshKit.new()
	for i in range(1, jobs):
		var r := recipe_at(p, i)
		if r.is_empty():
			continue
		var item: String = r.cost.keys().front() if not r.cost.is_empty() else r.gives
		if item.begins_with("fish:"):
			item = _fish(r)
		var mesh := Items.mesh_of(item)
		var at := MakingModels.WAIT_STONE + Vector3(0.015, 0.006, (i - 1.5) * 0.202 if jobs > 2 else 0.0)
		var turn := Basis(Vector3.UP, 1.15 if item.begins_with("fish:") else 0.2 * i)
		if item.begins_with("fish:"):
			turn *= Basis(Vector3.FORWARD, 0.91)
		MakingModels.plate(k, at - Vector3.UP * 0.014, 0.098, Color("a97b56"))
		MakingModels.append(k, mesh, MakingModels.fit(mesh, at, 0.23, turn, false, 0.13))
	if k.verts.is_empty():
		show.hide_mesh("Waiting")
	else:
		show.show_mesh("Waiting", k.commit(), _wood)


func _outputs(show: Display, p: Base.Piece, out: Dictionary) -> void:
	var slots := _landing(p)
	var room := slots.size()
	var items := _display_items(out, room + 2)
	if items.is_empty():
		show.hide_mesh("Ready")
		return
	var k := MeshKit.new()
	var cast := p.kind in SMELTERS
	k.parts = cast
	var spacing := 0.0
	var cast_seen := {}
	for i in items.size():
		var item := items[i]
		var tier := maxi(0, i - room + 1)
		var at: Vector3 = slots[mini(i, room - 1)]
		at += Vector3(-tier * 0.017, spacing if tier > 0 else 0.0, tier * 0.013)
		var width: float = {"campfire": 0.345, "kiln": 0.24, "sunfurnace": 0.26, "sawbench": 0.64, "cnc": 0.42, "printer": 0.36}.get(p.kind, 0.34)
		var turn := Basis(Vector3.UP, -0.22 + 0.18 * (i % 3))
		var mesh := Items.mesh_of(item)
		var tag := 0.0
		if p.kind == "campfire" and item in ["grilled_fish", "baked_potato", "glowcap_skewer"]:
			var dish := item
			mesh = MakingModels.cached("served_" + dish, MakingModels.served.bind(dish))
		elif cast and item == "copper":
			mesh = MakingModels.cached("copper_bar", MakingModels.cast_bar)
			tag = 0.0 if cast_seen.has(item) else 1.0
		elif cast and item == "glass":
			turn *= Basis(Vector3.RIGHT, -1.01)
			tag = 0.0 if cast_seen.has(item) else 2.0
		elif p.kind == "sawbench" and item == "plank":
			mesh = MakingModels.cached("plank", MakingModels.plank)
			turn = Basis(Vector3.UP, 0.07 * (i % 3) - 0.10)
		var pose := MakingModels.fit(mesh, at, width, turn, false, 0.30 if not cast else 0.155)
		if i >= room - 1:
			spacing += minf(0.21, (pose * mesh.get_aabb()).size.y) + 0.013
		MakingModels.append(k, mesh, pose, tag)
		if tag > 0.0:
			cast_seen[item] = true
	if k.verts.is_empty():
		show.hide_mesh("Ready")
	else:
		show.show_mesh("Ready", k.commit(), _heat if cast else _wood)


static func _display_items(out: Dictionary, limit: int) -> Array[String]:
	var kinds: Array[String] = []
	for item: String in out:
		if out[item] > 0 and (Items.LIST.has(item) or Items.TOOLS.has(item)):
			kinds.append(item)
	kinds.sort()
	var items: Array[String] = []
	for tier in limit:
		for item in kinds:
			if int(out[item]) > tier:
				items.append(item)
				if items.size() == limit:
					return items
	return items


static func _landing(p: Base.Piece) -> Array:
	match p.kind:
		"campfire":
			return MakingModels.FIRE_PLATES
		"kiln":
			return [Vector3(0.64, 0.717, 0.29), Vector3(0.87, 0.717, 0.35), Vector3(0.77, 0.717, 0.13)]
		"sunfurnace":
			return [Vector3(0.66, 0.575, 0.44), Vector3(0.88, 0.575, 0.48), Vector3(0.775, 0.575, 0.28)]
		"sawbench":
			return [Vector3(0.60, 0.982, 0.306)]
		"solder_bench":
			return [Vector3(0.58, 0.905, 0.207), Vector3(0.50, 0.905, -0.12)]
		"winder":
			return [Vector3(-0.10, 0.548, 0.20), Vector3(-0.44, 0.548, 0.21)]
		"printer":
			return [Vector3(0.29, 0.667, 0.48), Vector3(0.05, 0.667, 0.445)]
		"cnc":
			return [Vector3(0.84, 0.886, 0.77), Vector3(0.67, 0.886, 0.70)]
		"lathe":
			return [Vector3(0.66, 0.81, 0.37), Vector3(0.42, 0.81, 0.34)]
		"sewing":
			return [Vector3(0.53, 0.806, 0.20), Vector3(0.49, 0.806, -0.17)]
	var size: Vector3 = Pieces.LIST[p.kind].size
	return [Vector3(size.x * 0.3, size.y, size.z * 0.26), Vector3(-size.x * 0.3, size.y, size.z * 0.26)]
