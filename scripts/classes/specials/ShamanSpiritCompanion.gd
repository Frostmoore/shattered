extends ClassSpecial
# Compagno Spirituale: +10% chance di schivare + range visione +1.
# La schivata è implementata come on_before_player_damaged check; il range
# di visione richiede integrazione FOW (TODO).

const DODGE_CHANCE: float = 0.10


func on_before_player_damaged(ctx) -> void:
	if randf() < DODGE_CHANCE:
		ctx.set("cancelled", true)
		_combat_log("Compagno Spirituale: attacco evitato!")
