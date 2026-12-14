class_name NumberFormat
extends RefCounted

## Formatação compacta para créditos e dano em runs longas.

const UNITS := ["", "K", "M", "B", "T", "Qa", "Qi"]


static func compact(value: float) -> String:
	var sign := ""
	if value < 0.0:
		sign = "-"
		value = absf(value)
	if value < 1000.0:
		return sign + str(roundi(value))

	var unit_index := 0
	while value >= 1000.0 and unit_index < UNITS.size() - 1:
		value /= 1000.0
		unit_index += 1

	var decimals := 0 if value >= 100.0 else 1
	return "%s%s%s" % [sign, String.num(value, decimals), UNITS[unit_index]]


static func credits(value: int) -> String:
	return compact(float(value))
