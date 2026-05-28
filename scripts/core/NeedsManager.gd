extends Node
# [redesign-v2 Fase 1] STUB no-op.
# Il sistema bisogni è stato eliminato dal redesign 2026-05-28.
# Tutte le API pubbliche restano per compatibilità con i call site esistenti,
# ma non fanno nulla. Verrà rimosso del tutto in Fase 4 (hard cleanup).
# Vedi .claude/redesign_system.md


# ── API pubblica (no-op) ─────────────────────────────────────────────────────

func tick(_minutes: int, _context: Dictionary = {}) -> void:
	pass


func consume(_changes: Dictionary) -> void:
	pass


func rest(_rest_type: String) -> void:
	pass


func add_disease(_disease_id: String) -> void:
	pass


func cure_disease(_disease_id: String) -> void:
	pass


func cure_all_diseases() -> void:
	pass


func cure_diseases_matching_item(_item_id: String) -> void:
	pass


func rebuild_modifiers() -> void:
	# needs_modifiers resta vuoto: tutti i .get(key, 0.0) → 0.0 = nessun modificatore
	GameState.needs_modifiers = {}
