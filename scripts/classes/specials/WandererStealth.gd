extends ClassSpecial
# Passo Furtivo: i nemici non si allertano entro 5 tile (riduce
# detection_range_cap a 5).

const DETECT_CAP: int = 5


func get_detection_range_cap() -> int:
	return DETECT_CAP
