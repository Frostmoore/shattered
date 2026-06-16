extends Node

# Ordine: before-hook → effetti stato attaccante → calcolo → pre-apply → applica → after-hook → on_kill


func execute(ctx: Object) -> void:
	# [redesign-v2 Fase 4] NeedsManager rimosso
	var runtime: Node = get_node_or_null("/root/ClassRuntime")
	var sem: Node     = get_node_or_null("/root/StatusEffectManager")

	var player_attacks: bool = (ctx.attacker != null and ctx.attacker.faction == "player")
	var player_defends: bool = (ctx.defender != null and ctx.defender.faction == "player")

	# ── Step 1: hook pre-azione ───────────────────────────────────────────────
	if player_attacks and runtime:
		runtime.on_before_player_attack(ctx)
	elif player_defends and runtime:
		runtime.on_before_player_damaged(ctx)

	if bool(ctx.get("cancelled")):
		return

	# ── Step 2: calcolo danno ─────────────────────────────────────────────────
	# Applica debuff ATK dell'attaccante (es. barbarian_warcry su nemico)
	if not player_attacks and sem:
		for effect: Variant in sem.call("get_effects", ctx.attacker):
			if effect is Dictionary:
				var edata: Dictionary = (effect as Dictionary).get("data", {})
				if edata.has("atk_mult"):
					ctx.set("attack_multiplier",
						float(ctx.get("attack_multiplier")) * float(edata["atk_mult"]))

	# [M5b] Buff ATK temporanei del player attaccante (buff_self "atk",
	# warcry, ecc.). Simmetrico al ramo nemico sopra: legge atk_mult dagli
	# status del player quando è lui ad attaccare.
	if player_attacks and sem:
		for effect: Variant in sem.call("get_effects", ctx.attacker):
			if effect is Dictionary:
				var edata: Dictionary = (effect as Dictionary).get("data", {})
				if edata.has("atk_mult"):
					ctx.set("attack_multiplier",
						float(ctx.get("attack_multiplier")) * float(edata["atk_mult"]))

	# Applica moltiplicatori danno ricevuto sul difensore (es. bounty_hunter_mark)
	if sem:
		for effect: Variant in sem.call("get_effects", ctx.defender):
			if effect is Dictionary:
				var edata: Dictionary = (effect as Dictionary).get("data", {})
				if edata.has("dmg_taken_mult"):
					ctx.set("target_multiplier",
						float(ctx.get("target_multiplier")) * float(edata["dmg_taken_mult"]))

	# [redesign-v2 Fase 5] cacciatori_rogna archiviato → get_attack_mult ritorna
	# sempre 1.0. Hook lasciato per futura passive corporazione_maghi vs creature
	# magiche/non_morti.
	if player_attacks and ctx.defender != null:
		var faction_mult: float = FactionEffects.get_attack_mult(ctx.defender)
		if faction_mult != 1.0:
			ctx.set("attack_multiplier",
				float(ctx.get("attack_multiplier")) * faction_mult)

	# [M2] Buff permanenti v5: applica attack_multiplier aggregato.
	if player_attacks:
		var br: Node = get_node_or_null("/root/BuffRuntime")
		if br != null:
			var buff_mult: float = float(br.call("get_multiplier", "attack_multiplier"))
			if buff_mult != 1.0:
				ctx.set("attack_multiplier",
					float(ctx.get("attack_multiplier")) * buff_mult)

	# [redesign-v2 Fase 4] needs_modifiers atk_mult/dmg_taken_mult rimossi

	# [balance B3] Danni ELEMENTALI dagli item equipaggiati (fire/ice/lightning/
	# poison_damage): v1 = rider flat sommato al danno (stesso trattamento di
	# attack_bonus). v2 futura: resistenze nemiche per famiglia.
	if player_attacks:
		var eq: Node = get_node_or_null("/root/Equipment")
		if eq != null:
			var elem: int = int(eq.call("get_stat_total", "fire_damage")) \
					+ int(eq.call("get_stat_total", "ice_damage")) \
					+ int(eq.call("get_stat_total", "lightning_damage")) \
					+ int(eq.call("get_stat_total", "poison_damage"))
			if elem != 0:
				ctx.set("flat_bonus", int(ctx.get("flat_bonus")) + elem)

	if bool(ctx.get("instant_kill")):
		ctx.set("final_damage", ctx.defender.max_hp)
	else:
		var atk_level: int  = maxi(1, int(ctx.attacker.get("level"))) if ctx.attacker != null else 1
		var lf: float       = BalanceCombat.level_factor(atk_level)
		var out_mult: float = BalanceCombat.output_multiplier(atk_level)
		var base: float = float(int(ctx.get("base_damage")) + int(ctx.get("flat_bonus"))) \
				* float(ctx.get("attack_multiplier")) * float(ctx.get("target_multiplier"))
		var raw: float
		if bool(ctx.get("ignore_defense")):
			raw = lf * base / GameBalance.DAMAGE_K
		else:
			# [balance B1] mitigazione saturante (era `/max(1,def)`: iperbolico/degenere).
			var eff_def: float = float(ctx.defender.defense + int(ctx.get("defense_bonus")))
			raw = lf * base * BalanceCombat.mitigation(eff_def) / GameBalance.DAMAGE_K
		raw *= out_mult
		ctx.set("final_damage", maxi(GameBalance.DAMAGE_MIN, floori(raw)))

	# [balance B3] COLPO CRITICO dal crit_bonus degli item: crit% = somma
	# crit_bonus equip; sul proc danno ×1.5 (prima era una stat placebo).
	if player_attacks and not bool(ctx.get("instant_kill")):
		var eq_c: Node = get_node_or_null("/root/Equipment")
		if eq_c != null:
			var crit_pct: int = int(eq_c.call("get_stat_total", "crit_bonus"))
			if crit_pct > 0 and randf() * 100.0 < float(crit_pct):
				ctx.set("final_damage", roundi(float(int(ctx.get("final_damage"))) * 1.5))
				EventBus.combat_log.emit("Colpo critico!")

	# Divinità: override a 1 DOPO tutti i moltiplicatori, solo quando attacca
	if player_attacks and GameState.current_class == "divinita":
		ctx.set("final_damage", 1)

	# ── Step 2.5: hook post-calcolo, pre-applicazione (es. scudo) ────────────
	if player_defends and runtime:
		runtime.on_before_damage_apply(ctx)
	if bool(ctx.get("cancelled")):
		return

	# [M9+] Immunità v5: lo status "immune" sul difensore azzera il danno
	# (plot armor dell'Eletto). Bypassa DAMAGE_MIN.
	if sem:
		for effect: Variant in sem.call("get_effects", ctx.defender):
			if effect is Dictionary and str((effect as Dictionary).get("id", "")) == "immune":
				ctx.set("final_damage", 0)
				return

	# ── Step 2.75: guardia — il colpo finale non può uccidere il player ──────
	if ctx.attacker != null and ctx.attacker.get("is_guard") == true \
			and ctx.defender.faction == "player":
		var cur_hp: int = int(GameState.player_stats.get("hp", 1))
		ctx.set("final_damage",
			min(int(ctx.get("final_damage")), max(0, cur_hp - CrimeSystem.CRIME_GUARD_MIN_HP)))

	# ── Step 3: applica danno ─────────────────────────────────────────────────
	ctx.defender.take_damage(int(ctx.get("final_damage")))
	# [redesign-v2 Fase 4] Fatica da colpo pesante (exhaustion) rimossa

	# ── Step 4: hook post-azione ──────────────────────────────────────────────
	if player_attacks:
		if runtime:
			runtime.on_after_player_attack(ctx)
		if ctx.defender.is_dead and runtime:
			runtime.on_enemy_killed(ctx)
	elif player_defends and runtime:
		runtime.on_after_player_damaged(ctx)
