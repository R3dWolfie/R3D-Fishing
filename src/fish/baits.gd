class_name Baits
## Reusable lures. The list order is also the wire number of each lure.

const LIST := {
	"bread_bead": ["Bread bead", "Sprat and Butterbelly, 1 to 9 m", "workbench", {"fibre": 2, "potato": 1}, Color("e4ac68"), ["sprat", "butterbelly"], Vector2(1, 9), "any", "beads"],
	"shell_spinner": ["Shell spinner", "Twain and Lampion, 3 to 15 m", "workbench", {"sand": 3, "copper": 1}, Color("fbc0ae"), ["twain", "lampion"], Vector2(3, 15), "any", "spoon"],
	"reef_shrimp": ["Reef shrimp", "Grumpfish and Beadle, 11 to 30 m", "workbench", {"fibre": 3, "rope": 1, "poppy": 1}, Color("f38b71"), ["grumpfish", "beadle"], Vector2(11, 30), "any", "shrimp"],
	"silk_worm": ["Silk worm", "Noodle Eel and Blind Loach, 12 m or more", "workbench", {"fibre": 5, "copper": 1}, Color("b3c668"), ["noodle_eel", "blind_loach"], Vector2(12, 220), "any", "worm"],
	"sun_minnow": ["Sun minnow", "Butterbelly and Beadle near sunrise", "lathe", {"plank": 2, "copper": 1}, Color("ffc653"), ["butterbelly", "beadle"], Vector2(0, 32), "dawn", "minnow"],
	"moon_moth": ["Moon moth", "Nightbloom and Twain after dark", "lathe", {"plank": 1, "lavender": 2, "glass": 1}, Color("c6bfff"), ["nightbloom", "twain"], Vector2(4, 26), "night", "moth"],
	"prism_fry": ["Prism fry", "Prismit and Lantern Gob, 22 to 48 m", "printer", {"filament": 2, "glass": 1, "crystal": 1}, Color("7ce1d6"), ["prismit", "lantern_gob"], Vector2(22, 48), "any", "minnow"],
	"trench_bell": ["Trench bell", "Moonjaw and Echo, 44 m or more", "printer", {"filament": 3, "copper": 2, "crystal": 1}, Color("8abaff"), ["moonjaw", "echo"], Vector2(44, 135), "any", "bell"],
}
static var _ids := LIST.keys()


static func code(id: String) -> int:
	return _ids.find(id) + 1


static func item(code_value: int) -> String:
	return _ids[code_value - 1] if code_value > 0 and code_value <= _ids.size() else ""


static func targets(code_value: int, depth: float) -> Array:
	var id := item(code_value)
	if id.is_empty():
		return []
	var bait: Array = LIST[id]
	var band: Vector2 = bait[6]
	if depth < band.x or depth > band.y:
		return []
	if bait[7] == "dawn" and Clock.part() >= 0.16 or bait[7] == "night" and not Clock.is_night():
		return []
	return bait[5]


static func mesh(id: String) -> ArrayMesh:
	var k := MeshKit.new()
	var spec: Array = LIST[id]
	var color: Color = spec[4]
	var cream := Color("fff0ca")
	var metal := Color("929ead")
	match spec[8]:
		"beads":
			for i in 4:
				var at := Vector3(-0.29 + 0.17 * i, sin(i * 0.8) * 0.13, 0.0)
				k.blob(at, Vector3.ONE * (0.17 - 0.025 * i), color.lightened(i * 0.12), 4, 7)
		"spoon":
			k.blob(Vector3.ZERO, Vector3(0.36, 0.19, 0.075), color, 5, 8, 0.0, null, cream)
			k.blob(Vector3(0.04, 0.03, 0.065), Vector3(0.22, 0.09, 0.025), Color("ffe0a1"), 4, 7)
		"shrimp", "worm":
			for i in 6:
				var at := Vector3(sin(i * 0.65) * 0.23, 0.31 - 0.095 * i, 0)
				k.blob(at, Vector3(0.14, 0.11, 0.11) * (1.0 - 0.065 * i), color.lerp(cream, 0.08 * i), 4, 6)
			if spec[8] == "shrimp":
				for x: float in [-1.0, 1.0]:
					k.rod(Vector3(0, 0.32, 0), Vector3(x * 0.22, 0.48, 0.05), 0.023, 0.008, 5, color)
		"minnow":
			k.blob(Vector3(-0.06, 0.03, 0), Vector3(0.31, 0.16, 0.105), color, 5, 8, 0.0, null, cream)
			k.fin(Vector3(0.18, 0.01, 0), Vector3(0.39, 0.14, 0), Vector3(0.36, -0.12, 0), color.darkened(0.16))
			k.blob(Vector3(-0.25, 0.07, 0.083), Vector3.ONE * 0.045, Color("322a48"), 3, 6)
		"moth":
			k.blob(Vector3.ZERO, Vector3(0.085, 0.26, 0.085), cream, 4, 7)
			for x: float in [-1.0, 1.0]:
				k.blob(Vector3(x * 0.17, 0.05, 0), Vector3(0.19, 0.2, 0.055), color, 4, 7)
				k.blob(Vector3(x * 0.19, 0.09, 0.046), Vector3.ONE * 0.053, cream, 3, 6)
		"bell":
			k.blob(Vector3(0, 0.06, 0), Vector3(0.19, 0.27, 0.16), color, 5, 8)
			k.rod(Vector3(0, -0.2, 0), Vector3(0, -0.14, 0), 0.21, 0.19, 10, cream)
			k.blob(Vector3(0, 0.24, 0), Vector3.ONE * 0.11, MeshKit.glow(color.lightened(0.42), 0.5), 4, 7)
	for i in 8:
		var a := PI * 0.88 + i * 0.38
		var p := Vector2.from_angle(a) * 0.11 + Vector2(0.055, -0.26)
		var q := Vector2.from_angle(a + 0.38) * 0.11 + Vector2(0.055, -0.26)
		k.rod(Vector3(p.x, p.y, 0), Vector3(q.x, q.y, 0), 0.018, 0.017, 5, metal)
	return k.commit()


## Lures are appended after mod recipes so old jobs keep their numbers.
## New lure jobs save by ID because the number of mods can change.
static func save_queue(data: Dictionary, recipes: Array) -> Dictionary:
	var raw: Variant = data.get("queue")
	if raw is not Array or raw.is_empty():
		return data
	var queue: Array = raw
	var saved: Array = []
	var changed := false
	for number: Variant in queue:
		if number is int and number >= 0 and number < recipes.size():
			var item_id: String = recipes[number].gives
			if LIST.has(item_id):
				saved.append(item_id)
				changed = true
				continue
		saved.append(number)
	if not changed:
		return data
	var out := data.duplicate()
	out.queue = saved
	return out


static func load_queue(station: String, data: Dictionary, recipes: Array) -> Dictionary:
	var raw: Variant = data.get("queue")
	if raw is not Array or raw.is_empty():
		return data
	var queue: Array = raw
	if not queue.any(func(job: Variant) -> bool: return job is String):
		return data
	var out := data.duplicate()
	var restored: Array = []
	for job: Variant in queue:
		if job is int:
			restored.append(job)
		elif LIST.has(job):
			var index := recipes.find_custom(func(r: Dictionary) -> bool: return r.gives == job and r.at == station)
			if index >= 0:
				restored.append(index)
	out.queue = restored
	return out
