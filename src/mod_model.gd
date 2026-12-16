class_name ModModel
## Models written as a list of simple shapes, so mods can add things without
## files that could do harm:
##   {"box": [x, y, z], "size": [w, h, d], "color": "#e2604f", "turn": [0, 45, 0]}
##   {"blob": [x, y, z], "size": [rx, ry, rz], "color": "..."}
##   {"rod": [x, y, z], "to": [x, y, z], "r": [from, to], "sides": 6, "color": "..."}
##   {"flower": "poppy", "at": [x, y, z], "size": 1}
## "glow": 0..1 makes any of them shine.

const MOST := 300


static func vec(v: Variant, other := Vector3.ZERO) -> Vector3:
	if v is Array and v.size() == 3 and v.all(func(n: Variant) -> bool: return n is float or n is int):
		return Vector3(v[0], v[1], v[2]).clamp(Vector3.ONE * -20.0, Vector3.ONE * 20.0)
	return other


static func num(v: Variant, other: float, low := -1000.0, high := 1000.0) -> float:
	return clampf(float(v), low, high) if v is float or v is int else other


static func build(parts: Array) -> ArrayMesh:
	var k := MeshKit.new()
	add(k, parts)
	if k.verts.is_empty():
		k.box(Vector3(0, 0.25, 0), Vector3.ONE * 0.5, Color("f58fb0"))
	return k.commit()


static func add(k: MeshKit, parts: Array) -> void:
	for p: Variant in parts.slice(0, MOST):
		if p is not Dictionary:
			continue
		var c := Color.from_string(str(p.get("color", "#c4986a")), Color("c4986a"))
		c.a = 1.0
		if p.has("glow"):
			c = MeshKit.glow(c, num(p.glow, 0.5, 0.0, 1.0))
		if p.has("box"):
			k.box(vec(p.box), vec(p.get("size"), Vector3.ONE * 0.3), c, Basis.from_euler(vec(p.get("turn")) * PI / 180.0))
		elif p.has("blob"):
			k.blob(vec(p.blob), vec(p.get("size"), Vector3.ONE * 0.2), c, 5, 8)
		elif p.has("rod"):
			var r: Variant = p.get("r", [0.05, 0.05])
			if r is not Array or r.size() != 2:
				r = [0.05, 0.05]
			var to := vec(p.get("to"), vec(p.rod) + Vector3(0, 0.5, 0))
			if to.distance_to(vec(p.rod)) > 0.001:
				k.rod(vec(p.rod), to, num(r[0], 0.05, 0.0, 10.0), num(r[1], 0.05, 0.0, 10.0), int(num(p.get("sides"), 6, 3, 16)), c)
		elif p.has("flower") and p.flower in Items.FLOWERS:
			Plants.flower(k, p.flower, vec(p.get("at")), num(p.get("size"), 1.0, 0.1, 20.0))
