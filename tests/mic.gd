extends Bot
## When is the microphone open? Prints marks; the caller watches the sound server.


func _ready() -> void:
	await start()
	print("MARK menu"); await wait(2.0)
	Net.host({"port": 29977})
	await wait(0.5)
	Net.roster[77] = {"name": "Friend", "color": 1}
	print("MARK playing"); await wait(2.0)
	press("voice")
	print("MARK talking"); await wait(2.0)
	press("voice", false)
	Settings.put("voice_mode", 0)
	print("MARK off"); await wait(2.0)
	finish()
