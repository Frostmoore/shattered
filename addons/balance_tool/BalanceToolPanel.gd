@tool
extends Control
# [balance] Pannello del Balance Tool (Progetto → Strumenti → Balance Tool…).
#
# In EDITOR gli autoload di gioco NON sono caricati → i test girano come PROCESSO
# FIGLIO headless (lo stesso eseguibile Godot) su un thread; il pannello mostra
# stato/tempo, l'output della run e il riepilogo parsato dai CSV di
# tools/balance_report/. Le run sono le STESSE degli harness da terminale
# (combat_matrix_test.tscn / balance_test.tscn) → risultati identici e riproducibili.

const _REPORT_DIR_RES: String = "res://tools/balance_report"

var _mode: OptionButton
var _class_filter: LineEdit
var _run_btn: Button
var _status: Label
var _bar: ProgressBar
var _summary: RichTextLabel
var _log: RichTextLabel

var _thread: Thread = null
var _running: bool = false
var _t0: int = 0
var _result: Dictionary = {}   # riempito dal thread, consumato in _process


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var title := Label.new()
	title.text = "Balance Tool — suite di test (combattimenti reali, headless)"
	title.add_theme_font_size_override("font_size", 16)
	root.add_child(title)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	root.add_child(controls)

	_mode = OptionButton.new()
	_mode.add_item("Combat Matrix — quick (1 rep, livello centrale)", 0)
	_mode.add_item("Combat Matrix — completa (3 rep, 3 livelli/tier)", 1)
	_mode.add_item("TTK Sweep — T1+T3 (nemici/abilità vs bande)", 2)
	_mode.custom_minimum_size.x = 340
	controls.add_child(_mode)

	_class_filter = LineEdit.new()
	_class_filter.placeholder_text = "filtro classe (vuoto = tutte, es. mago)"
	_class_filter.custom_minimum_size.x = 240
	controls.add_child(_class_filter)

	_run_btn = Button.new()
	_run_btn.text = "▶  Esegui"
	_run_btn.pressed.connect(_on_run_pressed)
	controls.add_child(_run_btn)

	_status = Label.new()
	_status.text = "pronto"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(_status)

	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 6
	_bar.value = 0
	root.add_child(_bar)

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(split)

	_summary = RichTextLabel.new()
	_summary.bbcode_enabled = true
	_summary.selection_enabled = true
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary.custom_minimum_size.x = 520
	_summary.text = "Scegli un test ed esegui.\n\nLa run usa il progetto headless (autoload reali):\nla prima partenza impiega qualche secondo per caricare i registri."
	split.add_child(_summary)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = false
	_log.selection_enabled = true
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(_log)


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


func _process(_delta: float) -> void:
	if _running:
		_bar.value = fmod(_bar.value + 1.5, 100.0)
		_status.text = "in esecuzione… %.0f s" % (float(Time.get_ticks_msec() - _t0) / 1000.0)
	if not _result.is_empty():
		var r: Dictionary = _result
		_result = {}
		_on_run_done(r)


func _on_run_pressed() -> void:
	if _running:
		return
	var args: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://")]
	match _mode.get_selected_id():
		0:
			args.append_array(["res://tools/combat_matrix_test.tscn", "--", "--quick"])
		1:
			args.append("res://tools/combat_matrix_test.tscn")
			args.append("--")
		2:
			args.append("res://tools/balance_test.tscn")
	var cf: String = _class_filter.text.strip_edges()
	if cf != "" and _mode.get_selected_id() != 2:
		if not args.has("--"):
			args.append("--")
		args.append("--class=" + cf)

	_running = true
	_run_btn.disabled = true
	_t0 = Time.get_ticks_msec()
	_log.text = "$ godot " + " ".join(args) + "\n\n"
	_summary.text = "[i]in esecuzione…[/i]"
	var mode_id: int = _mode.get_selected_id()
	_thread = Thread.new()
	_thread.start(func() -> void:
		var output: Array = []
		var code: int = OS.execute(OS.get_executable_path(), args, output, true)
		_result = {"code": code, "output": output, "mode": mode_id})


func _on_run_done(r: Dictionary) -> void:
	_running = false
	_run_btn.disabled = false
	_bar.value = 100
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	var secs: float = float(Time.get_ticks_msec() - _t0) / 1000.0
	_status.text = "finito in %.0f s (exit %d)" % [secs, int(r["code"])]

	var raw: String = ""
	for chunk: Variant in (r["output"] as Array):
		raw += str(chunk)
	_log.text += raw

	match int(r["mode"]):
		0, 1:
			_render_matrix_summary()
		2:
			_render_sweep_summary(raw)


# ── riepilogo Combat Matrix (parsato dal CSV) ────────────────────────────────

func _render_matrix_summary() -> void:
	var rows: Array = _read_csv("combat_matrix.csv")
	if rows.is_empty():
		_summary.text = "[color=tomato]Nessun combat_matrix.csv prodotto — vedi il log a destra.[/color]"
		return
	# aggregati
	var by_tier: Dictionary = {}
	var by_ct: Dictionary = {}
	var impossible: Array[String] = []
	var too_easy: Array[String] = []
	for row: Dictionary in rows:
		var reps: int = int(row["reps"])
		var wins: int = int(row["wins"])
		var k1: String = "T%s · %s" % [str(row["tier"]), str(row["gear"])]
		var k2: String = "%s · %s" % [str(row["combat_type"]), str(row["gear"])]
		for k: String in [k1]:
			if not by_tier.has(k): by_tier[k] = [0, 0]
			by_tier[k][0] += wins; by_tier[k][1] += reps
		if not by_ct.has(k2): by_ct[k2] = [0, 0]
		by_ct[k2][0] += wins; by_ct[k2][1] += reps
		if str(row["gear"]) == "full" and wins == 0 and int(row["draws"]) == 0:
			impossible.append("%s lv%s vs %s (lv%s)" % [row["class"], row["level"], row["enemy"], row["enemy_level"]])
		elif str(row["gear"]) == "none" and wins == reps and float(row["avg_hp_left_pct"]) > 97.0:
			too_easy.append("%s lv%s vs %s" % [row["class"], row["level"], row["enemy"]])

	var bb: String = "[b]COMBAT MATRIX[/b] — %d celle\n\n[b]Win-rate per tier × equip[/b]\n[code]" % rows.size()
	var keys: Array = by_tier.keys(); keys.sort()
	for k: String in keys:
		bb += "%-14s %6.1f%%  (%d fight)\n" % [k, 100.0 * by_tier[k][0] / maxf(1.0, float(by_tier[k][1])), by_tier[k][1]]
	bb += "[/code]\n[b]Win-rate per combat_type × equip[/b]  [i](magic basso = ATTESO: il tool v1 non casta abilità)[/i]\n[code]"
	keys = by_ct.keys(); keys.sort()
	for k: String in keys:
		bb += "%-16s %6.1f%%  (%d fight)\n" % [k, 100.0 * by_ct[k][0] / maxf(1.0, float(by_ct[k][1])), by_ct[k][1]]
	bb += "[/code]\n[b]Matchup IMPOSSIBILI (full gear, 0 vittorie)[/b]: %d\n[code]" % impossible.size()
	for s: String in impossible.slice(0, 20):
		bb += s + "\n"
	if impossible.size() > 20:
		bb += "… e altri %d\n" % (impossible.size() - 20)
	bb += "[/code]\n[b]TROPPO FACILI (nudo, mai toccato)[/b]: %d\n[code]" % too_easy.size()
	for s: String in too_easy.slice(0, 10):
		bb += s + "\n"
	bb += "[/code]\nCSV completo: tools/balance_report/combat_matrix.csv"
	_summary.text = bb


# ── riepilogo TTK Sweep (dallo stdout della run) ─────────────────────────────

func _render_sweep_summary(raw: String) -> void:
	var bb: String = "[b]TTK SWEEP (T1) + BUDGET ABILITÀ (T3)[/b]\n[code]"
	for line: String in raw.split("\n"):
		if line.contains("in-banda") or line.contains("lv ") or line.contains("GATE") \
				or line.contains("oltre budget") or line.contains("T1:") or line.contains("T3:"):
			bb += line.strip_edges() + "\n"
	bb += "[/code]\nCSV: tools/balance_report/ttk_sweep.csv · abilities_budget.csv\nBande target: scripts/core/game_balance/BalanceTargets.gd"
	_summary.text = bb


func _read_csv(fname: String) -> Array:
	var fa: FileAccess = FileAccess.open(_REPORT_DIR_RES + "/" + fname, FileAccess.READ)
	if fa == null:
		return []
	var header: PackedStringArray = fa.get_line().split(",")
	var out: Array = []
	while not fa.eof_reached():
		var line: String = fa.get_line()
		if line.strip_edges() == "":
			continue
		var cells: PackedStringArray = line.split(",")
		var row: Dictionary = {}
		for i: int in mini(header.size(), cells.size()):
			row[header[i]] = cells[i]
		out.append(row)
	fa.close()
	return out
