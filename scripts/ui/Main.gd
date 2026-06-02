extends Node

@onready var map_container: Node                   = $MapContainer
@onready var _hud_v2: HUDV2                        = $HUDV2
@onready var inventory_panel: InventoryPanel       = $InventoryPanel
@onready var game_over: GameOver                   = $GameOver
@onready var main_menu: MainMenu                   = $MainMenu
@onready var pause_menu: PauseMenu                 = $PauseMenu
@onready var options_menu: OptionsMenu             = $OptionsMenu
@onready var quest_journal: QuestJournal           = $QuestJournal
@onready var new_game_panel: NewGamePanel          = $NewGamePanel
@onready var world_select_screen: WorldSelectScreen = $WorldSelectScreen

var _game_started: bool = false
var _options_from_main_menu: bool = false

var _class_picker:    Node = null
var _respec_screen:   Node = null
# [M4.5+] Nuovo wizard full §14 piano. Aperto al posto del vecchio
# _respec_screen quando viene usata la Licenza di Ripristino.
var _respec_wizard:   Node = null
var _faction_screen:  Node = null
# [redesign-v2 Fase 4] _quick_food_menu rimosso (needs system eliminato)
# [redesign-v2 Fase 8] Fast travel UI (overworld v2)
var _fast_travel_menu: CanvasLayer = null
var _pending_world: String = ""
var _pending_char: String  = ""
var _pending_pd: bool      = false
# [M4.2] Quando true, la prossima class_confirmed è un'evoluzione forzata,
# non un new game. Vedi _on_evolution_required + _on_class_confirmed.
var _pending_evolution: bool = false
# [M10] Quando true, la prossima class_confirmed è l'ascensione T6 (Divinità):
# concede subito tutti i 10 unlock (endgame, niente più level-up).
var _pending_ascension: bool = false



func _ready() -> void:
	WorldManager.init(map_container)
	_hud_v2.visible = false
	_setup_class_picker()
	_setup_respec_screen()
	_setup_faction_screen()
	# [redesign-v2 Fase 4] _setup_quick_food_menu + _connect_needs_signals rimossi
	_setup_targeting_overlay()
	_setup_enemy_tooltip()
	_setup_ability_screen()
	_connect_menus()
	main_menu.show_menu()
	_setup_debug_screen()


func _setup_respec_screen() -> void:
	# [M4.5+] Legacy: lo `_respec_screen` resta per debug/back-compat.
	_respec_screen = load("res://scripts/ui/ClassRespecScreen.gd").new()
	add_child(_respec_screen)
	_respec_screen.class_confirmed.connect(_on_respec_confirmed)

	# [M4.5+] Nuovo wizard full §14: apertura via Licenza di Ripristino
	# dall'inventario. Costo + reset + ri-grant gestiti internamente.
	_respec_wizard = load("res://scripts/ui/RespecWizardScreen.gd").new()
	add_child(_respec_wizard)
	EventBus.respec_screen_requested.connect(_on_respec_screen_requested)


func _on_respec_screen_requested() -> void:
	# [M4.5+] Apre il wizard nuovo (consumo Licenza + oro avviene su commit).
	if _respec_wizard:
		_respec_wizard.call("open")


func _on_respec_confirmed(class_id: String) -> void:
	# [M4.5+] Legacy path (dal vecchio _respec_screen, oggi non più usato
	# nel flow standard ma raggiungibile dal DebugScreen). Bypassa il
	# costo Licenza per consentire test rapidi di cambio classe.
	var svc: Node = get_node_or_null("/root/ClassRespecService")
	if svc:
		svc.call("respec", class_id)


func _setup_faction_screen() -> void:
	_faction_screen = load("res://scripts/ui/FactionScreen.gd").new()
	add_child(_faction_screen)
	pause_menu.faction_screen_requested.connect(_open_faction_screen)


func _open_faction_screen() -> void:
	pause_menu.hide_panel()
	_faction_screen.open()


# [redesign-v2 Fase 4] _setup_quick_food_menu, _connect_needs_signals e tutti
# gli handler needs/disease/meal_hint/player_collapsed rimossi.


# [redesign-v2 Fase 8] Fast Travel Menu (apertura su tasto T sull'overworld)
func _open_fast_travel_menu() -> void:
	if _fast_travel_menu == null or not is_instance_valid(_fast_travel_menu):
		var script: GDScript = load("res://scripts/ui/FastTravelMenu.gd") as GDScript
		_fast_travel_menu = script.new()
		_fast_travel_menu.name = "FastTravelMenu"
		add_child(_fast_travel_menu)
	_fast_travel_menu.call("open")


func _setup_targeting_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name  = "TargetingLayer"
	layer.layer = 95
	add_child(layer)
	var overlay: Node = load("res://scripts/ui/TargetingOverlay.gd").new()
	overlay.name = "TargetingOverlay"
	layer.add_child(overlay)
	var runtime: Node = get_node_or_null("/root/ClassRuntime")
	if runtime:
		runtime.call("register_targeting_overlay", overlay)


func _setup_ability_screen() -> void:
	# [M10] Pannello progressione abilità/classe (tasto K). Si auto-registra
	# a EventBus.toggle_ability_screen.
	var screen: Node = load("res://scripts/ui/AbilitySkillScreen.gd").new()
	screen.name = "AbilitySkillScreen"
	add_child(screen)


func _setup_enemy_tooltip() -> void:
	var layer := CanvasLayer.new()
	layer.name  = "EnemyTooltipLayer"
	layer.layer = 90
	add_child(layer)
	var tooltip: Node = load("res://scripts/ui/EnemyTooltip.gd").new()
	tooltip.name = "EnemyTooltip"
	layer.add_child(tooltip)
	var targeting_overlay: Node = get_node_or_null("TargetingLayer/TargetingOverlay")
	if targeting_overlay:
		tooltip.set("_targeting_overlay", targeting_overlay)


func _setup_class_picker() -> void:
	_class_picker = load("res://scripts/ui/ClassPickerPanel.gd").new()
	add_child(_class_picker)
	_class_picker.class_confirmed.connect(_on_class_confirmed)
	_class_picker.cancelled.connect(_on_class_picker_cancelled)
	# [M4.2] Evoluzione forzata a char_lv 11/21/31/41/51.
	EventBus.evolution_required.connect(_on_evolution_required)
	# [M10] Ascensione T6 opzionale a char_lv 60.
	EventBus.ascension_available.connect(_on_ascension_available)


func _connect_menus() -> void:
	main_menu.new_game_requested.connect(_show_new_game_panel)
	main_menu.load_requested.connect(_show_world_select)
	main_menu.options_requested.connect(_show_options_from_main)
	pause_menu.resume_requested.connect(_resume_game)
	pause_menu.inventory_requested.connect(_show_inventory_from_pause)
	pause_menu.status_requested.connect(_show_status_from_pause)
	pause_menu.quest_journal_requested.connect(_open_quest_journal)
	pause_menu.options_requested.connect(_show_options_from_pause)
	pause_menu.main_menu_requested.connect(_go_to_main_menu)
	options_menu.back_requested.connect(_hide_options)
	game_over.restart_requested.connect(_on_restart)
	game_over.main_menu_requested.connect(_go_to_main_menu)
	_hud_v2.use_item_requested.connect(_show_inventory_from_combat)
	_hud_v2.open_menu_requested.connect(_open_pause_from_bar)
	new_game_panel.class_selection_requested.connect(_on_class_selection_requested)
	EventBus.player_died.connect(_on_player_died)
	new_game_panel.cancelled.connect(_show_main_menu_from_panel)
	world_select_screen.load_requested.connect(_load_game)
	world_select_screen.cancelled.connect(_show_main_menu_from_panel)


func _unhandled_input(event: InputEvent) -> void:
	if not _game_started:
		return
	if event.is_action_pressed("open_menu"):
		if options_menu.visible or pause_menu.visible:
			return
		get_viewport().set_input_as_handled()
		pause_menu.open_pause()
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.keycode == KEY_J and ke.is_pressed() and not ke.is_echo():
			if quest_journal.visible:
				quest_journal.close()
			else:
				_open_quest_journal()
			get_viewport().set_input_as_handled()
		# [redesign-v2 Fase 4] Hotkey F (QuickFoodMenu) rimosso
		# [redesign-v2 Fase 8] Hotkey T → Fast Travel Menu (solo overworld)
		if ke.keycode == KEY_T and ke.is_pressed() and not ke.is_echo():
			if GameState.current_map_id == "overworld":
				if _fast_travel_menu and _fast_travel_menu.visible:
					_fast_travel_menu.call("close")
				else:
					_open_fast_travel_menu()
				get_viewport().set_input_as_handled()
		if ke.keycode == KEY_G and ke.is_pressed() and not ke.is_echo():
			if _faction_screen and _faction_screen.visible:
				_faction_screen.close()
			else:
				_open_faction_screen()
			get_viewport().set_input_as_handled()
		# Faction world actions — F5/F6/F7 (also triggerable via NPC dialogue)
		if ke.is_pressed() and not ke.is_echo():
			var fas: Node = get_node_or_null("/root/FactionActionsService")
			if fas != null:
				match ke.keycode:
					KEY_F5:
						fas.call("try_deposit_map")
						get_viewport().set_input_as_handled()
					KEY_F6:
						fas.call("try_build_post_station")
						get_viewport().set_input_as_handled()
					KEY_F7:
						fas.call("try_open_ambulatorio")
						get_viewport().set_input_as_handled()


func _show_new_game_panel() -> void:
	main_menu.hide_menu()
	new_game_panel.open()


func _show_world_select() -> void:
	main_menu.hide_menu()
	world_select_screen.open()


func _show_main_menu_from_panel() -> void:
	main_menu.show_menu()


func _on_class_selection_requested(world_name: String, char_name: String, permadeath: bool) -> void:
	# [M4.2+] Piano v5: nuova partita parte SEMPRE come contadino (T0). La
	# scelta della classe avviene alle soglie di evoluzione (char_lv
	# 11/21/31/41/51) tramite `evolution_required`. Il class picker
	# rimane registrato e accessibile solo per quel flow.
	_pending_world = world_name
	_pending_char  = char_name
	_pending_pd    = permadeath
	_start_new_game(world_name, char_name, permadeath, "contadino")


func _on_class_confirmed(class_id: String) -> void:
	# [M10] Branch ascensione T6: concede subito TUTTI i 10 unlock (endgame,
	# niente più level-up oltre il cap).
	if _pending_ascension:
		_pending_ascension = false
		GameState.class_level = 10
		EventBus.class_level_changed.emit(10)
		GameState.apply_class(class_id)   # → grant_unlocks_up_to(class, 10)
		EventBus.notification_shown.emit(
			Notification.warning("Ascensione: sei diventato %s!" %
				ClassRegistry.get_display_name(class_id)))
		return
	# [M4.2] Branch evoluzione vs new game.
	if _pending_evolution:
		_pending_evolution = false
		# Applica la classe (set_active_class, recompute, emit
		# player_class_changed → AbilityUnlockService grant_unlocks_up_to).
		# Il class_level si resetta a 1 (nuovo tier).
		GameState.class_level = 1
		EventBus.class_level_changed.emit(1)
		GameState.apply_class(class_id)
		EventBus.notification_shown.emit(
			Notification.warning("Evoluzione: ora sei %s" %
				ClassRegistry.get_display_name(class_id)))
		return
	_start_new_game(_pending_world, _pending_char, _pending_pd, class_id)


func _on_class_picker_cancelled() -> void:
	# [M10] Ascensione/evoluzione annullata in-game: chiudi e basta (non
	# riaprire il pannello di nuova partita).
	if _pending_ascension or _pending_evolution:
		_pending_ascension = false
		_pending_evolution = false
		return
	new_game_panel.open()


# [M4.2] Riceve evolution_required da AbilityUnlockService. Apre il
# picker filtrato per le evoluzioni della classe corrente, in modalità
# bloccante (l'utente DEVE scegliere).
func _on_evolution_required(from_class: String, _new_char_level: int) -> void:
	_pending_evolution = true
	_class_picker.open_for_evolution(from_class)


# [M10] Ascensione T6 opzionale a char_lv 60: picker cancellabile con la
# sola Divinità. Se confermata, _on_class_confirmed concede tutto.
func _on_ascension_available(from_class: String) -> void:
	_pending_ascension = true
	_class_picker.open_for_evolution(from_class, true)


func _start_new_game(world_name: String, char_name: String,
		permadeath_enabled: bool = false, class_id: String = "contadino") -> void:
	get_tree().paused = false
	WorldManager.discard_current_map()
	var start_minutes: int = 480
	if WorldSaveManager.has_world(world_name):
		var world_max: int = WorldSaveManager.get_world_max_minutes(world_name)
		start_minutes = (int(world_max / 1440.0) + 1) * 1440 + 480
		_reset_game_state(world_name, char_name, permadeath_enabled, class_id, start_minutes)
		WorldSaveManager.load_world(world_name)
		LocationRegistry.clear_states()
		if not WorldData.is_initialized:
			await WorldSaveManager.generate_new_world(world_name)
	else:
		_reset_game_state(world_name, char_name, permadeath_enabled, class_id)
		await WorldSaveManager.generate_new_world(world_name)
	# [redesign-v2 Fase 9 hotfix4] Spawn iniziale nella stub della cattedra
	# (insediamento di partenza). Quando il player esce torna sull'overworld
	# al tile della cattedra. Fallback: prima city. Fallback finale: overworld (5, 5).
	var spawn: Dictionary = _resolve_initial_spawn()
	_launch_game(str(spawn["map_id"]), spawn["pos"] as Vector2i)


func _load_game(world_name: String, char_name: String) -> void:
	get_tree().paused = false
	WorldManager.discard_current_map()
	SaveManager.load_game(world_name, char_name)
	_launch_game(GameState.current_map_id, GameState.player_position)


func _launch_game(map_id: String, pos: Vector2i) -> void:
	_hud_v2.visible = true
	_game_started = true
	WorldManager.change_map(map_id, pos)


func _resume_game() -> void:
	pause_menu.close_pause()


func _show_inventory_from_pause() -> void:
	pause_menu.close_pause()
	inventory_panel.open()


func _show_status_from_pause() -> void:
	pause_menu.close_pause()
	EventBus.toggle_status_screen.emit()


func _show_inventory_from_combat() -> void:
	var runtime: Node = get_node_or_null("/root/ClassRuntime")
	if runtime and not runtime.can_use_item_in_combat():
		EventBus.notification_shown.emit(
			Notification.warning(LocaleManager.t("UI_WARN_CANT_USE_ITEMS")))
		return
	inventory_panel.open()


func _show_options_from_main() -> void:
	_options_from_main_menu = true
	main_menu.hide_menu()
	options_menu.show_options()


func _show_options_from_pause() -> void:
	_options_from_main_menu = false
	pause_menu.hide_panel()
	options_menu.show_options()


func _hide_options() -> void:
	options_menu.visible = false
	if _options_from_main_menu:
		main_menu.show_menu()
	else:
		pause_menu.visible = true


func _go_to_main_menu() -> void:
	_game_started = false
	get_tree().paused = false
	pause_menu.visible = false
	quest_journal.visible = false
	if _faction_screen:
		_faction_screen.visible = false
	game_over.hide_panel()
	_hud_v2.visible = false
	main_menu.show_menu()


func _open_quest_journal() -> void:
	quest_journal.open()


func _open_pause_from_bar() -> void:
	if not _game_started:
		return
	if options_menu.visible or pause_menu.visible:
		return
	pause_menu.open_pause()


func _on_player_died() -> void:
	if GameState.permadeath and GameState.world_name != "" and GameState.character_name != "":
		SaveManager.delete_character_save(GameState.world_name, GameState.character_name)


func _setup_debug_screen() -> void:
	if not OS.is_debug_build():
		return
	add_child(load("res://scripts/debug/DebugScreen.gd").new())


func _on_restart() -> void:
	var world_name: String    = GameState.world_name
	var char_name: String     = GameState.character_name
	var was_permadeath: bool  = GameState.permadeath
	if world_name == "" or char_name == "":
		game_over.hide_panel()
		get_tree().paused = false
		_go_to_main_menu()
		return
	WorldManager.discard_current_map()
	_reset_game_state(world_name, char_name, was_permadeath)
	await WorldSaveManager.generate_new_world(world_name)
	get_tree().paused = false
	game_over.hide_panel()
	# [redesign-v2 Fase 9 hotfix4] Spawn nella stub della cattedra anche dopo restart
	var spawn: Dictionary = _resolve_initial_spawn()
	_launch_game(str(spawn["map_id"]), spawn["pos"] as Vector2i)


# [redesign-v2 Fase 9 hotfix4] Risolve dove far spawnare il player a inizio
# partita. Idealmente nella stub della cattedra (insediamento di partenza).
# Fallback su prima city. Fallback finale su overworld (5, 5) se WorldData non
# è inizializzato.
func _resolve_initial_spawn() -> Dictionary:
	if not WorldData.is_initialized:
		return {"map_id": "overworld", "pos": Vector2i(5, 5)}
	var cattedra: Site = null
	var first_city: Site = null
	for s_v in WorldData.sites:
		var s: Site = s_v as Site
		if s.site_type != Site.TYPE_CITY:
			continue
		if first_city == null:
			first_city = s
		if s.faction_id == "cattedra_canone":
			cattedra = s
			break
	var chosen: Site = cattedra if cattedra != null else first_city
	if chosen == null:
		return {"map_id": "overworld", "pos": Vector2i(5, 5)}
	# Aggiorna anche current_signoria_id + current_ecoregion per coerenza HUD
	# all'avvio (anche se siamo nella stub, conosciamo la signoria del sito).
	GameState.current_signoria_id = chosen.faction_id
	# Player position sull'overworld = posizione del sito (per quando uscirà dalla stub)
	GameState.player_position = chosen.position
	# Marca discovered: la cattedra/start site è scoperta subito
	chosen.discovered = true
	# [redesign-v2 Fase 10 hotfix] Sentinel (-1,-1) → WorldManager userà
	# MapData.player_start del template city (es. 25, 25 per 50×50).
	return {"map_id": chosen.get_local_map_id(), "pos": Vector2i(-1, -1)}


func _reset_game_state(world_name: String, char_name: String, permadeath: bool = false,
		class_id: String = "contadino", start_minutes: int = 480) -> void:
	GameState.world_name      = world_name
	GameState.character_name  = char_name
	GameState.permadeath      = permadeath
	GameState.level           = 1
	GameState.xp              = 0
	# [M1b] Reset sistema abilità per nuova partita.
	GameState.class_level        = 1
	GameState.unlocked_abilities = []
	GameState.unlocked_buffs     = []
	GameState.ability_cooldowns  = {}
	# [M1c] Reset loadout slot.
	GameState.equipped_normal           = ["", "", ""]
	GameState.equipped_ultimate         = ""
	GameState.equipped_item_healing     = ""
	GameState.equipped_item_offensive   = ""
	GameState.total_minutes   = start_minutes
	GameState.current_map_id  = "overworld"
	GameState.player_position = Vector2i(5, 5)
	GameState.run_milestones  = {}
	var _base_val: int = 10 if class_id == "eletto" else 5
	GameState.base_attributes = {"str": _base_val, "dex": _base_val, "int": _base_val, "vit": _base_val, "wil": _base_val}
	GameState.class_bonus     = {"str": 0, "dex": 0, "int": 0, "vit": 0, "wil": 0}
	GameState.player_stats    = {
		"hp": 25, "max_hp": 25, "mp": 20, "max_mp": 20,
		"stamina": 20, "max_stamina": 20, "attack": 4, "defense": 1, "gold": 0
	}
	GameState.apply_class(class_id)  # applica respec_bonus e ricalcola
	GameState.world_flags     = {
		"intro_completed": false,
		"dungeon_boss_defeated": false,
		"village_quest_completed": false
	}
	GameState.active_quests          = []
	GameState.ready_quests           = []
	GameState.completed_quests       = []
	GameState.board_quests           = []
	GameState.board_last_refresh_day = -1
	GameState.inventory              = []
	GameState.equipped         = {
		"head": "", "body": "", "left_hand": "", "right_hand": "",
		"ring_1": "", "ring_2": "", "neck": "", "feet": "",
		"cloak": "", "trinket": "", "hands": ""
	}
	GameState.quick_slots      = ["", "", "", "", ""]
	GameState.clear_fow()
	GameState.current_weather     = 0
	GameState.weather_day         = -1
	GameState.current_ecoregion   = ""
	GameState.current_signoria_id = ""
	# [redesign-v2 Fase 4] Rimossi init mount/food/water/exhaustion/temperature/diseases/needs_modifiers
	FactionReputation.initialize_for_new_game()
	FactionMembership.initialize_for_new_game()
	CrimeSystem.initialize_for_new_game()
	Inventory.add_item("rusty_sword",    1, false)
	Inventory.add_item("leather_armor",  1, false)
	Inventory.add_item("leather_helm",   1, false)
	Inventory.add_item("leather_boots",  1, false)
	Inventory.add_item("lucky_ring",     1, false)
	Inventory.add_item("pozione_piccola", 2, false)
	GameState.player_stats["gold"] = int(GameState.player_stats.get("gold", 0)) + 25
