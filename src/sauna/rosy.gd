class_name Rosy
## Red cheeks for a while: a soft round spot on either side, over whatever is painted there. The
## steam that still comes off somebody is with the sauna.

static var _spot: ArrayMesh


static func _mesh() -> ArrayMesh:
	if _spot == null:
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3(0.092, 0.064, 0.006), Color("ff9c9e"), Basis.IDENTITY, 11)
		s.ball(Vector3(0.0, -0.002, -0.0022), Vector3(0.070, 0.047, 0.006), Color("ff8588"), Basis.IDENTITY, 10)
		_spot = s.commit()
	return _spot


## 0 takes them off again.
static func cheeks(c: Critter, much: float) -> void:
	if c == null or c.fig == null or c.seen != Critter.Seen.WHOLE:
		return
	var spots: Array = c.get_meta("rosy") if c.has_meta("rosy") else []
	if much <= 0.01:
		for n: Variant in spots:
			if is_instance_valid(n):
				n.queue_free()
		if c.has_meta("rosy"):
			c.remove_meta("rosy")
		return
	var key := hash([c.look.animal, c.look.body])
	if spots.is_empty() or not is_instance_valid(spots[0]) or spots[0].get_meta("for", 0) != key:
		for n: Variant in spots:
			if is_instance_valid(n):
				n.queue_free()
		spots = []
		for i in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh()
			mi.material_override = Critter.felt()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.transform = c.fig.on_head(0.68 * (-1.0 if i == 0 else 1.0), -0.31, 0.011)
			mi.set_meta("home", mi.transform)
			mi.set_meta("for", key)
			c.head.add_child(mi)
			spots.append(mi)
		c.set_meta("rosy", spots)
	var size := smoothstep(0.0, 0.45, much)
	for mi: MeshInstance3D in spots:
		var home: Transform3D = mi.get_meta("home")
		mi.transform = home.scaled_local(Vector3(size, size, 1.0))
