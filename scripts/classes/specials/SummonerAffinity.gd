extends ClassSpecial
# Affinità Elementale: gli alleati evocati infliggono +30% danno.
# Implementato come bump dell'atk_mult di tutti gli alleati (non permanent)
# al cambio mappa / combat start.

const BUFF: float = 1.30


func on_combat_start() -> void:
	_apply_buff()


func on_floor_changed() -> void:
	_apply_buff()


func _apply_buff() -> void:
	var am: Node = _runtime.get_node_or_null("/root/AllyManager") if _runtime else null
	if not am:
		return
	for a: Variant in am.call("get_allies"):
		if not is_instance_valid(a):
			continue
		if bool((a as Node).get("permanent")):
			continue   # solo evocati, non il pet del ranger
		# Idempotente: scriviamo direttamente atk_mult dal baseline.
		var base: float = float((a as Node).get("atk_mult"))
		if base < BUFF:
			(a as Node).set("atk_mult", base * BUFF)
