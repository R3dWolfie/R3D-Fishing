class_name HomeLine
extends RefCounted
## Leave a point only when the string needs a corner. Retracing a route reels it in.

const REACH := 3.6
const MAX_POINTS := 384
var player: Player
var ship_id := 0
var piece := 0
var end := Vector3.INF
var route := PackedVector3Array()
var tugged := false
var lines: MeshInstance3D
var mesh := ImmediateMesh.new()
var _last := Vector3.INF
var _next_picture := 0.0


func _init(who: Player) -> void:
	player = who


func attached() -> bool:
	return end.is_finite()


func anchor() -> Vector3:
	if not attached():
		return Vector3.INF
	var ship: Ship = player.world.shipyard.ships.get(ship_id)
	if ship != null:
		return ship.to_global(end)
	return end


func available(p: Base.Piece, hit: Dictionary) -> bool:
	if player.world.shipyard.aboard(player.id) != null or player.world.shipyard.aimed(player) != null:
		return true
	if hit.is_empty():
		return false
	if p != null:
		return Pieces.role(p.kind) in ["pod", "floor", "hatch"] or ShipDock.is_dock(p.kind)
	var at: Vector3 = hit.position
	return absf(at.y - Scenery.DECK) < 0.33 and Reef.pier_distance(Vector2(at.x, at.z)) < 0.45


func clip(p: Base.Piece, hit: Dictionary) -> bool:
	if attached() or not available(p, hit):
		return false
	var ship := player.world.shipyard.aboard(player.id)
	if ship == null:
		ship = player.world.shipyard.aimed(player)
	if ship != null:
		ship_id = ship.id
		var side := ship.to_local(player.eye())
		end = Vector3(clampf(side.x, -0.66, 0.66), 0.69, clampf(side.z, -0.80, 0.80))
	else:
		end = hit.position + hit.normal * 0.09
		piece = p.id if p != null else 0
	tugged = false
	_next_picture = 0.0
	Sfx.play("clink", -11.0, 1.35)
	return true


func clear() -> void:
	end = Vector3.INF
	_last = end
	piece = 0
	ship_id = 0
	route.clear()
	if lines != null:
		lines.visible = false


func first() -> Vector3:
	return route[-1] if not route.is_empty() else anchor()


func at_end() -> bool:
	if not attached():
		return false
	var ship := player.world.shipyard.aboard(player.id)
	if ship != null and ship.id == ship_id:
		return true
	var to := anchor() - player.eye()
	return to.length() < REACH and (to.length() < 0.4 or to.normalized().dot(player.look_basis() * Vector3.FORWARD) > 0.62) and not _blocked(player.eye(), anchor())


func _blocked(a: Vector3, b: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(a, b, player.collision_mask)
	return not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func step() -> void:
	if not attached():
		return
	if (ship_id != 0 and not player.world.shipyard.ships.has(ship_id)) or (piece != 0 and not player.world.base.pieces.has(piece)):
		clear()
		return
	var at := player.eye() - Vector3.UP * 0.30
	if not _last.is_finite():
		_last = at
	if _last.distance_to(at) < 0.34:
		return
	if at.distance_to(first()) < 0.75 and route.size() > 0:
		route.resize(route.size() - 1)
	if _blocked(first(), at) or first().distance_to(at) > 12.0:
		if route.size() < MAX_POINTS:
			route.append(_last)
	if route.size() > 0:
		var before := route[-2] if route.size() > 1 else anchor()
		if at.distance_to(before) < 12.0 and not _blocked(before, at):
			route.resize(route.size() - 1)
	_last = at


func picture() -> void:
	if not attached() or Clock.now < _next_picture or DisplayServer.get_name() == "headless":
		return
	_next_picture = Clock.now + 0.067
	if lines == null:
		lines = MeshInstance3D.new()
		lines.top_level = true
		lines.mesh = mesh
		lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lines.material_override = mat
		player.add_child(lines)
		lines.global_transform = Transform3D.IDENTITY
	lines.visible = true
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := anchor()
	var travelled := 0.0
	for i in route.size() + 1:
		var at := route[i] if i < route.size() else player.eye() + player.look_basis() * Vector3(-0.43, -0.62, -0.28)
		var length := last.distance_to(at)
		if length < 0.015:
			continue
		var across := (at - last).cross(player.camera.global_position - last).normalized() * 0.0075
		if across.length_squared() < 0.00001:
			across = Vector3.RIGHT * 0.007
		var n := clampi(ceili(length / 1.2), 1, 24)
		for j in n:
			var a := last.lerp(at, float(j) / n)
			var b := last.lerp(at, float(j + 1) / n)
			travelled += a.distance_to(b)
			var glow := 0.62 + 0.35 * pow(0.5 + 0.5 * sin(travelled * 1.8 + Clock.now * 2.25), 5.0)
			mesh.surface_set_color(Color(0.82, 0.97, 0.55, glow))
			for v: Vector3 in [a - across, a + across, b + across, a - across, b + across, b - across,
				a - across, b + across, a + across, a - across, b - across, b + across]:
				mesh.surface_add_vertex(v)
		last = at
	mesh.surface_end()
