extends "res://tests/shots.gd"
## Looks for hard vertical lines in the picture of plain ground.


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	await start()
	b = world.base
	Net.play_solo()
	world.lurker._calm = 999.0
	Save.tools = ["rod", "hammer"]
	main.hud.visible = false
	Save.pack = {"plank": 40}
	var n := 0
	for lit: bool in [false, true]:
		for ghost: bool in [false, true]:
			for turn in 5:
				Clock.now = Clock.DAY * 0.35
				me().teleport(Vector3(-0.6, 1.4, -27.0 - turn * 0.9))
				me().hold("hammer")
				me().lamp = lit
				me().hands.builder.choose("floor" if ghost else "")
				face(Vector3(-5.0 + turn, 0.2, -22.0))
				await wait(0.5)
				await snap("seam_%d_%s%s" % [turn, "lamp" if lit else "dark", "_ghost" if ghost else ""])
				n += 1
	finish()
