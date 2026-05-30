extends ClassSpecial
# Tolleranza Alchemica: tutti i consumabili usati restituiscono +20% effetto.
# Il moltiplicatore viene letto da Inventory.use_item tramite
# ClassRuntime.get_consumable_effect_mult().

const MULT: float = 1.20


func get_consumable_effect_mult() -> float:
	return MULT
