class_name DiveHands
## Keep gear on the same controls as other held tools.

static func use(hands: Hands, piece: Base.Piece, hit: Dictionary, on_ship: bool) -> bool:
	var p := hands.player
	var dive := p.dive
	var held := p.held
	var use_key := Controls.tapped("interact")
	var click := Controls.tapped("reel")
	if dive.bell == 0 and dive.friend_ring == 0 and dive.line.at_end() and (not on_ship or held == "home_line"):
		hands.prompt = "E  Unclip home line"
		if use_key:
			dive.line.clear()
			Sfx.play("clink", -12.0)
			return true
	if held == "home_line":
		hands.keys = "LMB  Clip home line" if not dive.line.attached() else "Follow the line back to its clip"
		if click and dive.line.clip(piece, hit):
			return true
		if click and not dive.line.attached():
			p.angler.message.emit("Look at a boat, pier, floor or pod to clip the line")
			return true
	if on_ship:
		return false
	if dive.bell != 0:
		hands.prompt = "E  Leave the bench"
		if use_key or Controls.tapped("up") or Controls.move_vector().length_squared() > 0.05:
			dive.leave_bell()
		return true
	if dive.friend_ring != 0:
		hands.prompt = "E  Let go of ring"
		if use_key or Controls.tapped("down"):
			dive.friend_ring = 0
			p.world.diving.ask("leave", 0)
		return true
	if piece != null and piece.kind == "air_bell":
		hands.prompt = "E  Rest in air bell    %d air" % roundi(DiveWorld.air_left(piece))
		if use_key:
			p.world.diving.ask("rest", piece.id)
			return true
	if held == "sea_scooter":
		hands.keys = "LMB  Swim    R  Wind    F  Light    %d s" % ceili(float(Save.dive_gear.spring))
		if piece != null and piece.kind == "scooter_stand":
			hands.prompt = "E  Hold to wind scooter"
			if Controls.held("interact") and hands._crank_wait <= 0.0 and float(Save.dive_gear.spring) < DiveGear.SPRING:
				hands._crank_wait = 0.8
				p.world.diving.ask("stand", piece.id)
				p.swing()
				Sfx.play("reel", -15.0, 1.07)
				return true
		return click
	if p.held_item == "air_bottle":
		var friend := p.world.diving.target(p, false)
		hands.keys = "LMB  Share a breath" if friend else "LMB  Take a breath"
		if click:
			p.world.diving.bottle(friend)
			return true
	if held == "swim_ring":
		hands.keys = "LMB  %s    RMB  %s ring" % ["Take off" if dive.ring else "Float", DiveGear.SHAPES[int(Save.dive_gear.ring)]]
		if Controls.tapped("pick_piece"):
			dive.next_ring()
			return true
		if click:
			dive.use_item()
			return true
	elif DiveGear.WORN.has(held) and held != "home_line":
		var bit: int = DiveGear.WORN[held]
		if held == "weight_belt":
			hands.keys = "LMB  Empty belt" if dive.weighted else "LMB  Fill belt"
		else:
			hands.keys = "LMB  Take off %s" % Items.name_of(held).to_lower() if dive.worn & bit else "LMB  Put on %s" % Items.name_of(held).to_lower()
		if click:
			dive.use_item()
			return true
	if (p.swimming or dive.at_surface()) and piece == null and dive.ring == 0 and not p.building() and p.world.players.size() > 1:
		var friend := p.world.diving.target(p, true)
		if friend:
			hands.prompt = "E  Hold the ring"
			if use_key:
				p.world.diving.ask("ring", friend)
				return true
	return false
