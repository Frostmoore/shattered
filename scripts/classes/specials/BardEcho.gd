extends ClassSpecial
# Eco della Musica: i buff applicati al player durano +2 turni.
# Si aggancia a StatusEffectManager via ClassRuntime.on_status_apply.

const EXTRA_TURNS: int = 2

# Categorie di effetti considerati "buff" (chi paga lo sconto durata).
const BUFF_DATA_KEYS := ["atk_mult", "def_mult", "dex_mult", "regen", "shield"]


func on_status_apply(effect: Dictionary) -> void:
	if effect.is_empty():
		return
	var data: Variant = effect.get("data", {})
	if not data is Dictionary:
		return
	var d: Dictionary = data as Dictionary
	# Solo buff (atk_mult > 1, regen, shield, ecc.).
	var is_buff: bool = false
	if d.has("atk_mult") and float(d["atk_mult"]) > 1.0:
		is_buff = true
	elif d.has("def_mult") and float(d["def_mult"]) > 1.0:
		is_buff = true
	elif d.has("dex_mult") and float(d["dex_mult"]) > 1.0:
		is_buff = true
	elif d.has("regen") or d.has("shield"):
		is_buff = true
	if not is_buff:
		return
	var cur_dur: int = int(effect.get("duration_turns", 0))
	if cur_dur <= 0:
		return
	effect["duration_turns"] = cur_dur + EXTRA_TURNS
	_combat_log("Eco della Musica: %s prolungato di %dt." % [
		str(effect.get("id", "?")), EXTRA_TURNS])
