class_name SeaGuests
## What bees are to a garden, a seahorse is to a sea bed. On some days one moves into a
## bed that is tidy and growing well, and everything picked there gives one more. Which
## bed and which day everybody works out alike, so nothing is sent or saved.

const CHANCE := 0.55
const ENOUGH := 3                 # plants past the first leaves


## Is there one in this bed today?
static func here(base: Base, p: Base.Piece) -> bool:
	if not Garden.bed(p.kind) or SeaAnimals.roll(p.id, SeaAnimals.today(), 77) >= CHANCE or not base.is_wet(p.pos + Garden.WET_OFFSET):
		return false
	var plants := 0
	for plot: Dictionary in p.data.get("plots", []):
		if plot.get("weed", false):
			return false
		plants += int(SeaCrops.CROPS.has(plot.get("crop", "")) and float(plot.get("grown", 0.0)) >= 0.25)
	return plants >= ENOUGH


## Host: one more of what was picked, never of the seeds.
static func improve(base: Base, p: Base.Piece, got: Dictionary) -> void:
	for item: String in got:
		if SeaCrops.CROPS.has(item) and here(base, p):
			got[item] = int(got[item]) + 1
			return


static func dress(base: Base, p: Base.Piece) -> void:
	var guest: MeshInstance3D = p.parts.get("guest")
	if not here(base, p):
		if guest != null:
			guest.queue_free()
			p.parts.erase("guest")
		return
	if guest != null:
		return
	guest = base._mesh(p.node, SeaFarmLooks.seahorse(), SeaFarmLooks.material(SeaFarmLooks.Mode.GUEST))
	var size := Base.size_of(p.kind, p.data)
	guest.position = Vector3(0, Garden.center(0, p.kind).y + 0.3, 0)
	guest.extra_cull_margin = 1.2
	Settings.draw_until(guest, 40.0)
	guest.set_instance_shader_parameter("sea", Vector4(size.x * 0.5 + 0.16, size.z * 0.5 + 0.16, fposmod(p.id * 0.77, 6.0), 0))
	p.parts["guest"] = guest
