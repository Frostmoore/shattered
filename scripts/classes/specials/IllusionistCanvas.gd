extends ClassSpecial
# Tela d'Illusione: 20% chance che un attacco ricevuto colpisca un sosia.

const PROC_CHANCE: float = 0.20


func on_before_player_damaged(ctx) -> void:
	if randf() >= PROC_CHANCE:
		return
	ctx.set("cancelled", true)
	_combat_log("Tela d'Illusione: il colpo trapassa il sosia!")
