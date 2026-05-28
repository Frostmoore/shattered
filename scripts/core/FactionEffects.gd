extends Node

# [redesign-v2 Fase 5] Roster joinable ridotto a 2:
# - corporazione_camere (Camere di Condotta — adventurer's guild)
# - corporazione_maghi (NUOVA, ex Guidalotti — accademia magica)
# Le altre fazioni del roster originale sono archiviate (vedi data/factions/_archived/).


func apply_join_passive(faction_id: String) -> void:
	var rank: int = FactionMembership.get_rank(faction_id)
	match faction_id:
		"corporazione_camere":   _apply_patente_di_condotta(rank)
		"corporazione_maghi":    _apply_lente_d_inchiostro(rank)


func remove_join_passive(faction_id: String) -> void:
	match faction_id:
		"corporazione_camere":   _remove_patente_di_condotta()
		"corporazione_maghi":    _remove_lente_d_inchiostro()


func has_active_passive(faction_id: String) -> bool:
	match faction_id:
		"corporazione_camere":   return bool(GameState.faction_passive_flags.get("contract_access", false))
		"corporazione_maghi":    return bool(GameState.faction_passive_flags.get("maghi_arcane_id", false))
	return false


# XP multiplier for quest rewards — corporazione_camere Rank 2+.
# Rank 2→+10%, Rank 3→+15%, Rank 4→+20%, Rank 5→+25%
func get_xp_multiplier(context: String = "") -> float:
	if context != "quest":
		return 1.0
	var rank: int = FactionMembership.get_rank("corporazione_camere")
	if rank < 2:
		return 1.0
	return 1.0 + float(rank - 1) * 0.05


# [redesign-v2 Fase 5] get_gold_multiplier (corrieri_sigillo) rimosso — fazione archiviata
func get_gold_multiplier(_context: String = "") -> float:
	return 1.0


# [redesign-v2 Fase 5] get_attack_mult (cacciatori_rogna) rimosso — fazione archiviata
func get_attack_mult(_defender: Object) -> float:
	return 1.0


func apply_faction_quirk_hooks(_faction_id: String) -> void:
	pass


# ── corporazione_camere ───────────────────────────────────────────────────────

func _apply_patente_di_condotta(rank: int) -> void:
	GameState.faction_passive_flags["contract_access"]        = true
	GameState.faction_passive_flags["dungeon_archive_access"] = true
	if rank >= 2:
		GameState.faction_passive_flags["camere_xp_bonus_pct"] = (rank - 1) * 5
	else:
		GameState.faction_passive_flags.erase("camere_xp_bonus_pct")
	if rank >= 5:
		GameState.faction_passive_flags["elite_contract_access"] = true
	else:
		GameState.faction_passive_flags.erase("elite_contract_access")


func _remove_patente_di_condotta() -> void:
	GameState.faction_passive_flags.erase("contract_access")
	GameState.faction_passive_flags.erase("dungeon_archive_access")
	GameState.faction_passive_flags.erase("camere_xp_bonus_pct")
	GameState.faction_passive_flags.erase("elite_contract_access")


# ── corporazione_maghi (NUOVA, ex Guidalotti) ────────────────────────────────
# Passive placeholder (sarà ridefinita quando si costruirà il magic system).
# Rank 0: identifica item magici visivamente (Lente d'Inchiostro)
# Rank 2: accesso al bazar arcano (prezzi su scrolls/items magici)
# Rank 4: scoperta automatica affissi nascosti
# Rank 5: accesso ai tomi più rari del Collegio

func _apply_lente_d_inchiostro(rank: int) -> void:
	GameState.faction_passive_flags["maghi_arcane_id"] = true
	if rank >= 2:
		GameState.faction_passive_flags["maghi_arcane_bazaar"] = true
	else:
		GameState.faction_passive_flags.erase("maghi_arcane_bazaar")
	if rank >= 4:
		GameState.faction_passive_flags["maghi_affix_reveal"] = true
	else:
		GameState.faction_passive_flags.erase("maghi_affix_reveal")
	if rank >= 5:
		GameState.faction_passive_flags["maghi_rare_tomes"] = true
	else:
		GameState.faction_passive_flags.erase("maghi_rare_tomes")


func _remove_lente_d_inchiostro() -> void:
	GameState.faction_passive_flags.erase("maghi_arcane_id")
	GameState.faction_passive_flags.erase("maghi_arcane_bazaar")
	GameState.faction_passive_flags.erase("maghi_affix_reveal")
	GameState.faction_passive_flags.erase("maghi_rare_tomes")
