class_name BalanceLoot

const _Math = preload("res://scripts/core/game_balance/BalanceMath.gd")

# ─── Chest count ──────────────────────────────────────────────────────────────
const CHEST_COUNT_WEIGHT_LEVELS: Array = [1, 4, 6, 9, 11, 14, 17, 19, 22, 24, 27, 30, 32, 35, 37, 40, 43, 45, 48, 50]

## One row per chest count (0–3); one column per level breakpoint.
## At low levels floors are mostly empty; at high levels more chests appear.
const CHEST_COUNT_WEIGHTS: Array = [
	#    1   4   6   9  11  14  17  19  22  24  27  30  32  35  37  40  43  45  48  50
	[  50, 47, 44, 41, 40, 36, 33, 31, 28, 26, 24, 22, 21, 19, 18, 16, 14, 13, 11, 10 ],  # 0 chests
	[  30, 31, 32, 33, 33, 33, 34, 34, 34, 34, 34, 33, 32, 31, 30, 29, 28, 27, 26, 25 ],  # 1 chest
	[  15, 16, 17, 18, 18, 20, 21, 22, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35 ],  # 2 chests
	[   5,  6,  7,  8,  9, 11, 12, 13, 14, 15, 16, 18, 19, 21, 22, 24, 26, 27, 29, 30 ],  # 3 chests
]

static func roll_chest_count(rng: RandomNumberGenerator, player_level: int) -> int:
	return _Math.weighted_roll(rng, player_level, CHEST_COUNT_WEIGHT_LEVELS, CHEST_COUNT_WEIGHTS)

# [balance B0] CHEST_LOOT_TABLE rimossa: tabella legacy mai consumata da nessun
# call-site (gli item_id non esistevano nemmeno in data/items). Il loot reale è
# data/loot/ + LootTableDB/LootResolver. Resta solo roll_chest_count (usato da
# ContentPlacer via GameBalance).
