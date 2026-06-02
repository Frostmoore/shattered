extends RefCounted

# [M3c/M10] Custom hook di esempio — "Raccolta d'Anime" (negromante).
# Dimostra il path `handler.custom_hook` del PassiveEventBus per logica NON
# esprimibile coi soli effect data-driven: qui il recupero MP scala con i PV
# MASSIMI della VITTIMA (il FormulaEvaluator espone solo le stat del caster,
# non quelle del nemico ucciso), quindi serve codice.
#
# ctx (payload dell'evento on_kill): { "killer": "player", "victim": <Node> }

func execute(ctx: Dictionary) -> void:
	var victim: Variant = ctx.get("victim", null)
	if not (victim is Node) or not is_instance_valid(victim):
		return
	var gs: Node = Engine.get_main_loop().root.get_node_or_null("GameState")
	if gs == null:
		return
	var stats: Dictionary = gs.get("player_stats")
	if not stats is Dictionary:
		return
	# +1 MP ogni 5 PV massimi della vittima (min 1).
	var victim_max_hp: int = int((victim as Node).get("max_hp"))
	var gain: int = maxi(1, int(victim_max_hp / 5))
	var max_mp: int = int(stats.get("max_mp", 0))
	stats["mp"] = mini(int(stats.get("mp", 0)) + gain, max_mp)
	EventBus.player_stats_changed.emit()
	EventBus.combat_log.emit("Raccolta d'Anime: +%d MP." % gain)
