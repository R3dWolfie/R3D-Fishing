class_name NeighbourBook

const FIELDS := ["neighbour_book", "neighbour_payment", "neighbour_deliveries"]
const LIMIT := 10


static func tidy(raw: Variant) -> Dictionary:
	var clean := {}
	if raw is not Dictionary:
		return clean
	for who: String in NeighbourPeople.PEOPLE:
		var n: Variant = raw.get(who)
		if (n is int or n is float) and is_finite(float(n)):
			clean[who] = clampi(int(n), 0, LIMIT)
	return clean


static func tidy_receipts(raw: Variant, payments: bool) -> Dictionary:
	var clean := {}
	if raw is not Dictionary:
		return clean
	for key: Variant in raw:
		if key is not String or key.length() != 24 or not key.is_valid_hex_number():
			continue
		var row: Variant = raw[key]
		if row is not Dictionary or row.get("item") is not String or row.item.length() > 96:
			continue
		if payments:
			var receipt: Variant = row.get("id")
			if receipt is String and receipt.length() == 24 and receipt.is_valid_hex_number():
				clean[key] = {"id": receipt, "item": row.item}
		else:
			var serial: Variant = row.get("serial")
			if (serial is int or serial is float) and is_finite(float(serial)) and serial > 0 and serial < 2_000_000_000:
				clean[key] = {"serial": int(serial), "item": row.item}
	return clean
