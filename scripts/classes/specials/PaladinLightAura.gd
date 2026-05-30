extends ClassSpecial
# Aura di Luce: +30% danno vs faction "non_morti"/"demoni".
# (Il +50% effetto su oggetti sacri verrà gestito quando il sistema oggetti
# distinguerà gli item sacri — TODO per fase items_v2.)

const HOLY_DMG_BONUS: float = 1.30
const UNHOLY_FACTIONS := ["non_morti", "demoni"]


func on_before_player_attack(ctx) -> void:
	var defender: Node = ctx.get("defender") as Node
	if not is_instance_valid(defender):
		return
	var fid: String = str(defender.get("faction_id"))
	if fid in UNHOLY_FACTIONS:
		ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * HOLY_DMG_BONUS)
