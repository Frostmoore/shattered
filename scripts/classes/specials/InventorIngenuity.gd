extends ClassSpecial
# Ingegno: apre porte e identifica gratis. Le hook esterne (porte/identify)
# leggono GameState.has_class_perk("inventor_ingenuity") — stub per ora.
# Versione 17d: applichiamo solo "identifica gratis al pickup" sui scroll non
# identificati ogni turno (auto-identify low-tier).

const AUTO_IDENT_PER_FLOOR: int = 1

var _used_this_floor: int = 0


func on_floor_changed() -> void:
	_used_this_floor = 0
	_auto_identify_one()


func _auto_identify_one() -> void:
	if _used_this_floor >= AUTO_IDENT_PER_FLOOR:
		return
	for i: int in GameState.inventory.size():
		var entry: Dictionary = GameState.inventory[i]
		if not entry.has("instance_id"):
			continue
		if bool(entry.get("identified", false)):
			continue
		GameState.inventory[i] = ItemGenerator.identify(entry, GameState.level)
		EventBus.inventory_changed.emit()
		_used_this_floor += 1
		_notify("Ingegno: oggetto identificato gratis.")
		return
