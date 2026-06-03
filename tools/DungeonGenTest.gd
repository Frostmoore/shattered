extends Node
# [dungeon-redesign] Harness headless di validazione + dettaglio dungeon.
# Gira come SCENA (non -s) → autoload caricati.
#   Godot --headless --path . res://tools/dungeon_gen_test.tscn

func _ready() -> void:
	for s: int in [12345, 7, 100, 2, 555]:
		_detail(s)
	_roundtrip_check(12345)
	_validate_batch(12345, 50)
	_template_check(999)
	_persistence_check()
	_vault_check()
	_metrics_report(20250602, 24)
	get_tree().quit()


## [F.3] Report metriche aggregate (min/avg/max) su N dungeon → individua floor
## degeneri/outlier (stanze, dead-end, branch, special, porte, E→X, E→Boss, nemici).
func _metrics_report(base: int, n: int) -> void:
	var acc: Dictionary = {}
	var floors_n: int = 0
	for k: int in range(n):
		var floors: Array = _gen(base + k * 149)
		for f: Variant in floors:
			floors_n += 1
			var data: MapData = (f as Dictionary)["data"] as MapData
			var m: Dictionary = DungeonValidator.metrics(data)
			var meta: Dictionary = data.metadata.get("dungeon_gen", {}) as Dictionary
			var deadends: int = 0
			var branches: int = 0
			var specials: int = 0
			for rm_v: Variant in (meta.get("rooms", []) as Array):
				var rm: Dictionary = rm_v as Dictionary
				var nb: int = (rm.get("neighbours", []) as Array).size()
				if nb <= 1:
					deadends += 1
				elif nb >= 3:
					branches += 1
				match str(rm.get("role", "")):
					"treasure", "guard", "shrine", "secret", "vault":
						specials += 1
			var doors: int = 0
			for e: Dictionary in data.entity_defs:
				var ek: String = str(e.get("kind", ""))
				if ek == "door" or ek == "secret_door":
					doors += 1
			_acc(acc, "rooms", int(m["rooms"]))
			_acc(acc, "walkable", int(m["walkable"]))
			_acc(acc, "E->X_len", int(m["entrance_exit_path"]))
			_acc(acc, "deadends", deadends)
			_acc(acc, "branches", branches)
			_acc(acc, "specials", specials)
			_acc(acc, "doors", doors)
			_acc(acc, "enemies", int(m["enemies"]))
	print("=== METRICHE (%d floor) — min / avg / max ===" % floors_n)
	for key: Variant in acc:
		var a: Array = acc[key]
		print("  %-10s: %4d / %6.1f / %4d" % [str(key), a[0], float(a[1]) / maxf(1.0, float(a[3])), a[2]])


func _acc(acc: Dictionary, key: String, val: int) -> void:
	if val < 0:
		return
	if not acc.has(key):
		acc[key] = [val, 0, val, 0]   # min, sum, max, count
	var a: Array = acc[key]
	a[0] = mini(a[0], val)
	a[1] += val
	a[2] = maxi(a[2], val)
	a[3] += 1


## [E.4] Genera un dungeon a 3 floor con un VAULT forzato (floor 3) e chiave (floor 1);
## verifica: stanza vault (foglia=off-path), porta LOCKED, chiave su un floor precedente,
## e floor del vault valido (la voragine/door non spezza la connettività).
func _vault_check() -> void:
	var pl: int = 10   # livello alto → dungeon più grandi → foglie disponibili per il vault
	var fc: int = 3
	# Prova più seed: prendi il primo in cui il vault (floor 3) viene effettivamente piazzato.
	for s: int in range(14):
		var seed_v: int = 1000 + s * 7
		var meta_rng := RandomNumberGenerator.new()
		meta_rng.seed = seed_v ^ 0x9E3779B9
		var eb: Dictionary = GameBalance.roll_enemy_balance(meta_rng, pl)
		var danger: int = int(eb.get("danger_rating", 1))
		var total: int = GameBalance.total_pressure_budget(danger, fc)
		var boss_res: int = roundi(float(total) * GameBalance.BOSS_RESERVE_RATIO)
		var elite_res: int = roundi(float(total) * GameBalance.ELITE_RESERVE_RATIO)
		eb["floor_budgets"] = GameBalance.floor_pressure_budgets(total - boss_res - elite_res, fc, "flat", meta_rng)
		eb["total_pressure_budget"] = total
		eb["boss_pressure_reserved"] = boss_res
		eb["elite_pressure_reserved"] = elite_res
		eb["theme"] = "ruin"
		eb["enemy_family_bias"] = DungeonTheme.family_bias("ruin")
		eb["vault_floor"] = 3
		eb["vault_key_floor"] = 1
		eb["vault_key_id"] = "chiave_vault"
		var frng := RandomNumberGenerator.new()
		var floors: Array = []
		for i: int in range(fc):
			frng.seed = seed_v + i * GameBalance.FLOOR_SEED_STRIDE
			floors.append(FloorGenerator.generate(frng, i + 1, fc, pl, eb))

		var d3: MapData = (floors[2] as Dictionary)["data"] as MapData
		var has_vault: bool = false
		var vault_leaf: bool = false
		for rm_v: Variant in ((d3.metadata.get("dungeon_gen", {}) as Dictionary).get("rooms", []) as Array):
			var rm: Dictionary = rm_v as Dictionary
			if str(rm.get("role", "")) == "vault":
				has_vault = true
				vault_leaf = (rm.get("neighbours", []) as Array).size() == 1
		if not has_vault:
			continue   # questo seed non aveva foglie su f3 → prova il prossimo
		var locked_door: bool = false
		for e: Dictionary in d3.entity_defs:
			if str(e.get("kind", "")) == "door" and bool((e.get("params", {}) as Dictionary).get("locked", false)):
				locked_door = true
		var d1: MapData = (floors[0] as Dictionary)["data"] as MapData
		var has_key: bool = false
		for e: Dictionary in d1.entity_defs:
			if str(e.get("kind", "")) == "vault_key":
				has_key = true
		var issues3: Array = DungeonValidator.validate(d3)
		var ok: bool = has_vault and locked_door and has_key and vault_leaf and issues3.is_empty()
		print("=== E.4 VAULT (seed %d): vault_room=%s leaf(off-path)=%s locked_door=%s key_on_f1=%s f3_valid=%s → %s ===" % [
			seed_v, has_vault, vault_leaf, locked_door, has_key, issues3.is_empty(), ("PASS" if ok else "FAIL")])
		return
	print("=== E.4 VAULT: nessun vault piazzabile in 14 seed (floor senza foglie?) → CHECK ===")


## [E.1] Test fondante della persistenza: marca stati per-uid (destroyed/opened/
## discovered/unlocked) → serializza → JSON (path reale del save) → deserializza →
## verifica che TUTTO sia preservato.
func _persistence_check() -> void:
	var st := LocationState.new()
	st.location_id = "test_floor"
	st.dead_entity_uids = ["barrel_f1_3", "chest_f1_1"]          # destroyed/looted
	st.open_entity_uids = ["door_f1_0", "vaultdoor_f1_4"]        # opened/unlocked door
	st.entity_states = {
		"secret_f1_5": {"discovered": true},
		"altar_f1_2":  {"read": true},
	}
	var json_str: String = JSON.stringify(st.serialize())
	var parsed: Variant = JSON.parse_string(json_str)
	var st2: LocationState = LocationState.deserialize(parsed as Dictionary)
	# `==` confronta i Dictionary per CONTENUTO (order-independent: JSON non preserva
	# l'ordine delle chiavi); gli Array per elementi in ordine (preservato).
	var ok: bool = (
		st2.dead_entity_uids == st.dead_entity_uids
		and st2.open_entity_uids == st.open_entity_uids
		and st2.entity_states == st.entity_states
	)
	print("=== E.1 PERSISTENCE round-trip (LocationState via JSON): %s ===" % ("PASS" if ok else "FAIL"))
	if not ok:
		print("  dead=", st2.dead_entity_uids, " open=", st2.open_entity_uids, " states=", st2.entity_states)


## [D.4] Genera un dungeon da TEMPLATE handcrafted attraverso l'INTERA pipeline
## (Build template → Paint → Content → Enemy → Door → Props → Theme) e lo valida.
func _template_check(seed_v: int) -> void:
	var pl: int = int(GameState.level)
	var meta_rng := RandomNumberGenerator.new()
	meta_rng.seed = seed_v ^ 0x9E3779B9
	var eb: Dictionary = GameBalance.roll_enemy_balance(meta_rng, pl)
	var danger: int = int(eb.get("danger_rating", 1))
	var total: int = GameBalance.total_pressure_budget(danger, 1)
	var boss_res: int = roundi(float(total) * GameBalance.BOSS_RESERVE_RATIO)
	var elite_res: int = roundi(float(total) * GameBalance.ELITE_RESERVE_RATIO)
	eb["floor_budgets"] = GameBalance.floor_pressure_budgets(total - boss_res - elite_res, 1, "flat", meta_rng)
	eb["total_pressure_budget"] = total
	eb["boss_pressure_reserved"] = boss_res
	eb["elite_pressure_reserved"] = elite_res
	eb["theme"] = "crypt"
	eb["enemy_family_bias"] = DungeonTheme.family_bias("crypt")
	eb["template"] = "example_crossroads"
	var frng := RandomNumberGenerator.new()
	frng.seed = seed_v
	var res: Dictionary = FloorGenerator.generate(frng, 1, 1, pl, eb)
	var data: MapData = res["data"] as MapData
	var meta: Dictionary = data.metadata.get("dungeon_gen", {}) as Dictionary
	var props: int = 0
	var chests: int = 0
	for e: Dictionary in data.entity_defs:
		match str(e.get("kind", "")):
			"chest": chests += 1
			"altar", "inscription", "tomb": props += 1
	var issues: Array = DungeonValidator.validate(data)
	print("=== TEMPLATE 'example_crossroads': builder=%s %dx%d rooms=%d chests=%d props=%d issues=%s ===" % [
		str(meta.get("builder", "?")), data.width, data.height,
		(meta.get("rooms", []) as Array).size(), chests, props, str(issues)])


## Verifica che tile_layers/walls/entità sopravvivano a serialize→from_dict (RLE).
func _roundtrip_check(seed_v: int) -> void:
	var floors: Array = _gen(seed_v)
	var d: MapData = (floors[0] as Dictionary)["data"] as MapData
	var d2: MapData = MapData.from_dict(d.serialize())
	var ok: bool = d2.tile_layers.size() == d.tile_layers.size()
	for li: int in range(d.tile_layers.size()):
		if not ok:
			break
		ok = d2.tile_layers[li] == d.tile_layers[li]
	ok = ok and d2.walls.size() == d.walls.size() and d2.entity_defs.size() == d.entity_defs.size()
	print("=== ROUNDTRIP tile_layers/walls/entità: %s ===" % ("PASS" if ok else "FAIL"))


func _detail(seed_v: int) -> void:
	var floors: Array = _gen(seed_v)
	print("--- DETTAGLIO seed %d (%d piani) ---" % [seed_v, floors.size()])
	for fi: int in range(floors.size()):
		var data: MapData = (floors[fi] as Dictionary)["data"] as MapData
		var meta: Dictionary = data.metadata.get("dungeon_gen", {}) as Dictionary
		var rooms_meta: Array = meta.get("rooms", []) as Array
		var conns: Array = meta.get("connections", []) as Array
		var treasure: int = 0
		var guard: int = 0
		var shrine: int = 0
		var secret: int = 0
		for rm_v: Variant in rooms_meta:
			match str((rm_v as Dictionary).get("role", "")):
				"treasure": treasure += 1
				"guard": guard += 1
				"shrine": shrine += 1
				"secret": secret += 1
		var doors: int = 0
		var chests: int = 0
		var enemies: int = 0
		var props: int = 0
		var brk: int = 0
		var sdoor: int = 0
		var torches: int = 0
		for e: Dictionary in data.entity_defs:
			match str(e.get("kind", "")):
				"door": doors += 1
				"chest": chests += 1
				"enemy": enemies += 1
				"altar", "inscription", "tomb": props += 1
				"barrel", "crate": brk += 1
				"secret_door": sdoor += 1
				"torch", "light_source": torches += 1
		var water: int = 0
		var vine: int = 0
		var debris: int = 0
		if data.tile_layers.size() >= 2:
			for b: int in data.tile_layers[1]:
				match (b >> 4):
					0: pass
					13: water += 1
					10: vine += 1
					_: debris += 1
		var chasm: int = 0
		if data.tile_layers.size() >= 1:
			for b: int in data.tile_layers[0]:
				if (b >> 4) == 7:
					chasm += 1
		# n. blob (componenti connesse) acqua/vegetazione → verifica "organicità":
		# poche componenti grandi = blob organici; tante minuscole = rumore sparso.
		var water_blobs: int = _blob_count(data, 1, 13)
		var vine_blobs: int = _blob_count(data, 1, 10)
		var iwall: int = _interior_wall_estimate(data)
		print("  f%d: builder=%s theme=%s feel=%s %dx%d rooms=%d edges=%d loop=%s treasure=%d guard=%d shrine=%d secret=%d doors=%d chests=%d props=%d brk=%d sdoor=%d torch=%d enemies=%d water=%d(%db) vine=%d(%db) debris=%d chasm=%d iwall~%d" % [
			fi + 1, str(meta.get("builder", "?")), str(meta.get("theme", "?")), str(meta.get("feeling", "?")), data.width, data.height,
			rooms_meta.size(), conns.size(), ("YES" if conns.size() >= rooms_meta.size() else "no"),
			treasure, guard, shrine, secret, doors, chests, props, brk, sdoor, torches, enemies, water, water_blobs, vine, vine_blobs, debris, chasm, iwall])


func _validate_batch(base: int, n: int) -> void:
	var total_floors: int = 0
	var total_issues: int = 0
	var examples: Array = []
	var theme_stats: Dictionary = {}   # theme → [floors, water_floors, chasm_floors, iwall_floors]
	var builder_counts: Dictionary = {}   # builder → n floor (verifica varietà topologica)
	var t0: int = Time.get_ticks_msec()
	for k: int in range(n):
		var seed_v: int = base + k * 101
		var floors: Array = _gen(seed_v)
		var floor_datas: Array = []
		for f: Variant in floors:
			total_floors += 1
			var data: MapData = (f as Dictionary)["data"] as MapData
			floor_datas.append(data)
			var issues: Array = DungeonValidator.validate(data)
			if not issues.is_empty():
				total_issues += issues.size()
				if examples.size() < 10:
					examples.append("seed %d: %s" % [seed_v, str(issues)])
			# tabella per-tema: presenza di acqua / chasm / muri interni per floor.
			var bld: String = str((data.metadata.get("dungeon_gen", {}) as Dictionary).get("builder", "?"))
			builder_counts[bld] = int(builder_counts.get(bld, 0)) + 1
			var th: String = str((data.metadata.get("dungeon_gen", {}) as Dictionary).get("theme", "?"))
			var has_water: bool = false
			var has_chasm: bool = false
			if data.tile_layers.size() >= 2:
				for b: int in data.tile_layers[1]:
					if (b >> 4) == 13:
						has_water = true
						break
			if data.tile_layers.size() >= 1:
				for b: int in data.tile_layers[0]:
					if (b >> 4) == 7:
						has_chasm = true
						break
			if not theme_stats.has(th):
				theme_stats[th] = [0, 0, 0, 0]
			var st: Array = theme_stats[th]
			st[0] += 1
			if has_water:
				st[1] += 1
			if has_chasm:
				st[2] += 1
			if _interior_wall_estimate(data) > 0:
				st[3] += 1
		# [F.1] validazione CROSS-FLOOR del dungeon (chiave vault su un floor precedente).
		var dissues: Array = DungeonValidator.validate_dungeon(floor_datas)
		if not dissues.is_empty():
			total_issues += dissues.size()
			if examples.size() < 10:
				examples.append("seed %d (cross-floor): %s" % [seed_v, str(dissues)])
	var dt: int = Time.get_ticks_msec() - t0
	print("=== DUNGEON VALIDATION: %d piani, %d violazioni (%d ms) ===" % [total_floors, total_issues, dt])
	for e: Variant in examples:
		print("  ", e)
	for th_v: Variant in theme_stats:
		var s: Array = theme_stats[th_v]
		print("  tema %-6s: %3d floor — water %d, chasm %d, iwall %d" % [str(th_v), s[0], s[1], s[2], s[3]])
	var bld_line: String = ""
	for b_v: Variant in builder_counts:
		bld_line += "%s=%d  " % [str(b_v), int(builder_counts[b_v])]
	print("  builder: ", bld_line)
	print("=== RESULT: %s ===" % ("PASS" if total_issues == 0 else "FAIL"))


func _gen(dungeon_seed: int) -> Array:
	var pl: int = int(GameState.level)
	var meta_rng := RandomNumberGenerator.new()
	meta_rng.seed = dungeon_seed ^ 0x9E3779B9
	var floor_count: int = GameBalance.roll_floor_count(meta_rng, pl)
	var eb: Dictionary = GameBalance.roll_enemy_balance(meta_rng, pl)
	var danger: int = int(eb.get("danger_rating", 1))
	var curve: String = str(eb.get("budget_curve", "rising"))
	var total: int = GameBalance.total_pressure_budget(danger, floor_count)
	var boss_res: int = roundi(float(total) * GameBalance.BOSS_RESERVE_RATIO)
	var elite_res: int = roundi(float(total) * GameBalance.ELITE_RESERVE_RATIO)
	var avail: int = total - boss_res - elite_res
	eb["floor_budgets"] = GameBalance.floor_pressure_budgets(avail, floor_count, curve, meta_rng)
	eb["total_pressure_budget"] = total
	eb["boss_pressure_reserved"] = boss_res
	eb["elite_pressure_reserved"] = elite_res
	var theme: String = DungeonTheme.resolve(meta_rng, "", danger)
	eb["theme"] = theme
	eb["enemy_family_bias"] = DungeonTheme.family_bias(theme)
	# [E.4] vault + chiave cross-floor (come LocationRegistry) → il batch valida anche i vault.
	if floor_count >= 2 and meta_rng.randf() < 0.6:
		var vf: int = meta_rng.randi_range(2, floor_count)
		eb["vault_floor"] = vf
		eb["vault_key_floor"] = meta_rng.randi_range(1, vf - 1)
		eb["vault_key_id"] = "chiave_vault"
	var floors: Array = []
	var frng := RandomNumberGenerator.new()
	for i: int in floor_count:
		frng.seed = dungeon_seed + i * GameBalance.FLOOR_SEED_STRIDE
		floors.append(FloorGenerator.generate(frng, i + 1, floor_count, pl, eb))
	return floors


## Conta le componenti connesse (4-dir) di categoria `cat` nel layer `layer_idx`.
func _blob_count(data: MapData, layer_idx: int, cat: int) -> int:
	if data.tile_layers.size() <= layer_idx:
		return 0
	var w: int = data.width
	var h: int = data.height
	var layer: PackedByteArray = data.tile_layers[layer_idx]
	var seen: Dictionary = {}
	var blobs: int = 0
	for idx: int in range(layer.size()):
		if (layer[idx] >> 4) != cat or seen.has(idx):
			continue
		blobs += 1
		var stack: Array[int] = [idx]
		seen[idx] = true
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			var cx: int = cur % w
			var cy: int = cur / w
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = cx + d.x
				var ny: int = cy + d.y
				if nx < 0 or nx >= w or ny < 0 or ny >= h:
					continue
				var nidx: int = ny * w + nx
				if seen.has(nidx) or (layer[nidx] >> 4) != cat:
					continue
				seen[nidx] = true
				stack.append(nidx)
	return blobs


## Stima (euristica) delle celle di MURO INTERNO (divisori non portanti): celle
## bloccanti di categoria muro (1/2) nel base layer con PAVIMENTO (cat 0) su due
## lati opposti (sopra+sotto o sx+dx) → tipico di un divisore che taglia una stanza.
func _interior_wall_estimate(data: MapData) -> int:
	if data.tile_layers.is_empty():
		return 0
	var w: int = data.width
	var h: int = data.height
	var base: PackedByteArray = data.tile_layers[0]
	var cnt: int = 0
	for y: int in range(1, h - 1):
		for x: int in range(1, w - 1):
			var cat: int = base[y * w + x] >> 4
			if cat != 1 and cat != 2:
				continue
			var up: int = base[(y - 1) * w + x] >> 4
			var down: int = base[(y + 1) * w + x] >> 4
			var left: int = base[y * w + x - 1] >> 4
			var right: int = base[y * w + x + 1] >> 4
			if (up == 0 and down == 0) or (left == 0 and right == 0):
				cnt += 1
	return cnt
