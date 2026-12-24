class_name FishLook
## A stand-in for the real one in the fish branch, only so that LandedFish runs in this folder.
## When the branches are joined, take the fish branch's file.


static func skin(_glow := 3.0, _dry := false) -> ShaderMaterial:
	var body := ShaderMaterial.new()
	body.shader = preload("res://shaders/fish.gdshader")
	return body


static func wild(_close: bool) -> ShaderMaterial:
	return skin()
