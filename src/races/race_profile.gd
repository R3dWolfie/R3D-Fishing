class_name RaceProfile

const FIELDS := ["race_bests", "contest_receipts", "contest_ribbons"]
const MAX_TRACES := 256
const MAX_POINTS := 128


static func trace(points: PackedVector3Array) -> String:
	# Six bytes per point, in eighths of a metre.
	var bytes := PackedByteArray()
	bytes.resize(points.size() * 6)
	for i in points.size():
		for axis in 3:
			bytes.encode_s16(i * 6 + axis * 2, roundi(points[i][axis] * 8.0))
	return Marshalls.raw_to_base64(bytes)


static func points(encoded: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	if encoded.length() > MAX_POINTS * 8:
		return out
	var bytes := Marshalls.base64_to_raw(encoded)
	if bytes.size() % 6 != 0:
		return out
	for i in range(0, bytes.size(), 6):
		out.append(Vector3(bytes.decode_s16(i), bytes.decode_s16(i + 2), bytes.decode_s16(i + 4)) / 8.0)
	return out


static func keep(key: String, seconds: float, stride: float, path: PackedVector3Array) -> void:
	var old: Dictionary = Save.race_bests.get(key, {})
	if seconds >= float(old.get("seconds", INF)):
		return
	Save.race_bests.erase(key)
	Save.race_bests[key] = {"seconds": seconds, "stride": stride, "path": trace(path)}
	while Save.race_bests.size() > MAX_TRACES:
		Save.race_bests.erase(Save.race_bests.keys()[0])
	Save.touch()


static func tidy(data: Dictionary) -> void:
	var raw: Variant = data.get("race_bests")
	var clean := {}
	if raw is Dictionary:
		for key: Variant in raw.keys().slice(-MAX_TRACES):
			var entry: Variant = raw[key]
			if key is not String or key.length() > 90 or entry is not Dictionary or entry.get("path") is not String:
				continue
			var seconds: Variant = entry.get("seconds")
			var stride: Variant = entry.get("stride")
			if (seconds is float or seconds is int) and (stride is float or stride is int) and seconds > 0.0 and seconds <= 680.0 and stride >= 0.8 and stride <= 6.4 and entry.path.length() <= MAX_POINTS * 8:
				clean[key] = {"seconds": seconds, "stride": stride, "path": entry.path}
	data["race_bests"] = clean
	var receipts: Variant = data.get("contest_receipts")
	var ledgers := {}
	if receipts is Dictionary:
		for key: Variant in receipts:
			var row: Variant = receipts[key]
			if key is String and key.length() == 24 and key.is_valid_hex_number() and row is Array and row.size() == 2:
				if _whole(row[0]) and _whole(row[1]):
					ledgers[key] = [int(row[0]), int(row[1])]
	data["contest_receipts"] = ledgers
	var labels: Variant = data.get("contest_ribbons")
	var ribbons := {}
	if labels is Dictionary:
		for kind: String in RacePieces.RIBBONS:
			var tags: Variant = labels.get(kind)
			if tags is Array:
				ribbons[kind] = tags.filter(func(tag: Variant) -> bool: return tag is String and tag.length() <= 80)
	data["contest_ribbons"] = ribbons


static func _whole(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= 0 and value <= 1_000_000_000 and float(value) == floorf(value)
