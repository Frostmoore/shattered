extends Node

# context keys used by get_price_multiplier:
#   base_faction    : String  — primary faction of the NPC vendor
#   transaction_type: String  — "buy" | "sell"
#   item_id         : String  — (optional) item being traded
#   location_id     : String  — (optional) current map id

# ── Tax configuration ─────────────────────────────────────────────────────────

# [redesign-v2 Fase 5] Roster ridotto: 2 joinable attive (camere, maghi).
# Cacciatori_rogna, compagnia_ponti, corrieri_sigillo, congregazione_officine,
# tavola_senza_nome archiviate. Cartografi archiviati (deposit tax rimosso).
const PERIODIC_TAX: Dictionary = {
	"corporazione_camere":    25,
	"corporazione_maghi":     20,   # placeholder, da bilanciare quando magic system esiste
}

const TAX_DEBT_LATE:            int = 1   # first missed payment → warning
const TAX_DEBT_EXPEL_THRESHOLD: int = 2   # second missed payment → expulsion


# ── Price multiplier ──────────────────────────────────────────────────────────

func get_price_multiplier(context: Dictionary) -> float:
	var base_faction: String = str(context.get("base_faction", ""))
	var transaction:  String = str(context.get("transaction_type", "buy"))
	if base_faction == "":
		return 1.0

	var mult: float = 1.0

	# [redesign-v2 Fase 5] Sconto officine (congregazione_officine/sorelle_sale)
	# rimosso — fazioni archiviate. Sconto magic items (corporazione_maghi) → TBD.

	# Rep-state adjustments
	var state: String = FactionReputation.get_state_id(base_faction)
	match state:
		"trusted":     mult *= 0.90
		"allied":      mult *= 0.95
		"hostile":     mult *= 1.15
		"enemy_sworn": mult *= 1.25

	# Recognition sign bonus: member wearing sign → -5% on buys
	if transaction == "buy" and FactionMembership.is_member(base_faction):
		if FactionMembership.wears_recognition_sign(base_faction):
			mult *= 0.95

	return mult


# ── Periodic taxes (called on save point) ────────────────────────────────────

func on_rest() -> void:
	var joined: Array = GameState.character_faction_membership.keys().duplicate()
	var total_paid: int = 0

	for fid_var: Variant in joined:
		var fid: String = str(fid_var)
		if not FactionMembership.is_member(fid):
			continue
		var amount: int = _get_periodic_tax(fid)
		if amount <= 0:
			continue
		if int(GameState.player_stats.get("gold", 0)) >= amount:
			GameState.modify_gold(-amount)
			_reset_debt(fid)
			EventBus.tax_collected.emit(fid, amount)
			total_paid += amount
		else:
			_add_debt(fid)

	if total_paid > 0:
		EventBus.notification_shown.emit(Notification.faction_action(
			LocaleManager.t_or("NOTIF_TAX_PAID_TOTAL",
				"Tasse di gilda: -{amount} monete.", {"amount": str(total_paid)})))


func _get_periodic_tax(faction_id: String) -> int:
	if not PERIODIC_TAX.has(faction_id):
		return 0
	# [redesign-v2 Fase 5] compagnia_ponti check rimosso (fazione archiviata)
	return int(PERIODIC_TAX[faction_id])


# [redesign-v2 Fase 5] collect_deposit_tax rimossa (collegio_cartografi archiviato).
# La funzione era chiamata da FactionActionsService.try_deposit_map(); andrà
# anche quella revisionata se vogliamo eliminare il deposito mappe (oppure
# usata senza tax dato che cartografi non esistono più).


# ── Tax debt management ───────────────────────────────────────────────────────

func _add_debt(faction_id: String) -> void:
	var entry: Variant = GameState.character_faction_membership.get(faction_id, null)
	if not entry is Dictionary:
		return
	var debt: int = int((entry as Dictionary).get("tax_debt", 0)) + 1
	(entry as Dictionary)["tax_debt"] = debt

	var fname: String = FactionDisplay.get_display_name(faction_id)
	if debt >= TAX_DEBT_EXPEL_THRESHOLD:
		EventBus.notification_shown.emit(Notification.warning(
			LocaleManager.t_or("NOTIF_TAX_EXPELLED",
				"{faction}: espulso per mancato pagamento delle tasse.", {"faction": fname})))
		EventBus.tax_expelled.emit(faction_id)
		FactionMembership.leave_faction(faction_id)
	else:
		EventBus.notification_shown.emit(Notification.warning(
			LocaleManager.t_or("NOTIF_TAX_WARNING",
				"{faction}: tassa non pagata! Oro insufficiente — espulsione al prossimo ritardo.", {"faction": fname})))
		EventBus.tax_warning.emit(faction_id)


func _reset_debt(faction_id: String) -> void:
	var entry: Variant = GameState.character_faction_membership.get(faction_id, null)
	if entry is Dictionary:
		(entry as Dictionary)["tax_debt"] = 0


func has_tax_restrictions(faction_id: String) -> bool:
	var entry: Variant = GameState.character_faction_membership.get(faction_id, null)
	if not entry is Dictionary:
		return false
	return int((entry as Dictionary).get("tax_debt", 0)) >= TAX_DEBT_LATE


# ── Legacy stubs (still exposed for external callers) ────────────────────────

func calculate_tax_due(faction_id: String) -> int:
	return _get_periodic_tax(faction_id)


func process_tax_payment(faction_id: String) -> void:
	var amount: int = _get_periodic_tax(faction_id)
	if amount > 0:
		_add_debt(faction_id)
