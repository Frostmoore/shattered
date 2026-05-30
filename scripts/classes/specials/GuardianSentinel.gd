extends ClassSpecial
# Sentinella: chi attacca il player ha -10% precisione (10% chance di miss).

const MISS_CHANCE: float = 0.10


func on_before_player_damaged(ctx) -> void:
	if randf() < MISS_CHANCE:
		ctx.set("cancelled", true)
		_combat_log("Sentinella: attacco mancato!")
