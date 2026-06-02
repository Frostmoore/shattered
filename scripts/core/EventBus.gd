extends Node

signal player_moved(new_position: Vector2i)
signal map_changed(map_id: String)
signal combat_started()
signal combat_ended()
signal combat_log(text: String)
signal player_turn_started()
signal dialogue_started(dialogue_id: String)
signal dialogue_ended(dialogue_id: String)
signal quest_started(quest_id: String)
signal quest_ready(quest_id: String)
signal quest_completed(quest_id: String)
signal inventory_changed()
signal equipment_changed()
signal quick_slots_changed()
signal xp_gained(amount: int)
signal player_leveled_up(new_level: int)
signal player_died()
signal player_stats_changed()
signal world_flag_changed(flag_name: String, value: bool)
signal enemy_died(enemy: Node)
signal turn_started(actor: Variant)
signal turn_ended(actor: Variant)
signal settings_changed()
signal notification_shown(n: Notification)
signal toggle_status_screen()
signal toggle_ability_screen()   # [M10] pannello progressione abilità/classe (tasto K)
signal damage_dealt(amount: int, source: String)
signal damage_taken(amount: int)
signal chest_opened()
signal save_point_used()
signal game_completed(class_id: String)
signal milestone_updated(key: String, value: int)
signal class_unlocked(class_id: String, unlock_name: String)

# [M1b] Sistema abilità
signal player_class_changed(class_id: String)
signal ability_unlocked(ability_id: String, owner_class: String, class_level: int)
signal ability_replaced(old_id: String, new_id: String)  # base → upgrade
signal buff_unlocked(buff_id: String, owner_class: String, class_level: int)
signal class_level_changed(new_class_level: int)
# [M4.2] Evoluzione forzata: emesso ai char_lv 11/21/31/41/51 quando la
# classe corrente ha evoluzioni disponibili. Main.gd apre il picker.
signal evolution_required(from_class: String, new_char_level: int)
# [M10] Ascensione T6 opzionale: emesso a char_lv 60 (cap) se la classe T5
# corrente può ascendere a Divinità. Main apre un picker cancellabile.
signal ascension_available(from_class: String)

# [M1c] Loadout
signal loadout_changed(slot_kind: String, slot_index: int)  # slot_kind in {"normal","ultimate","item_healing","item_offensive"}; slot_index -1 per non-array
signal loadout_blocked_in_combat()

# [M3b] Transform
signal form_applied(form_id: String)
signal form_removed(form_id: String)

signal respec_screen_requested
signal loot_screen_open(drops: Array, source_label: String)
signal loot_screen_closed(remaining: Array)
signal faction_rep_changed(faction_id: String, old_val: int, new_val: int)
signal faction_state_changed(faction_id: String, old_state: String, new_state: String)
signal faction_supporter_gained(faction_id: String)
signal faction_supporter_lost(faction_id: String)
signal faction_joined(faction_id: String)
signal faction_left(faction_id: String)
signal faction_world_action_completed(action: String, details: Dictionary)
signal tax_collected(faction_id: String, amount: int)
signal tax_warning(faction_id: String)
signal tax_expelled(faction_id: String)
signal toggle_faction_screen()

# [redesign-v2 Fase 14] Quest board
signal quest_board_refreshed()
signal quest_progress_updated(quest_id: String)

# Crime system (Fase 12)
signal crime_committed(city_id: String)
signal player_arrested(city_id: String, fine_amount: int)
signal crime_cleared(city_id: String)

# Time system
signal time_advanced(minutes: int)
signal day_changed(day_count: int)
signal day_slot_changed(slot: String)
signal world_ticked(ticks: int, tick_size: int)

# [redesign-v2 Fase 4] Needs System signals rimossi (sistema bisogni eliminato)

# Overworld
signal weather_changed(new_weather: int)                       # 0=Sereno, 1=Pioggia, 2=Tempesta, 3=Neve
signal season_changed(new_season: int)                         # 0–3 (Primavera/Estate/Autunno/Inverno)
signal ecoregion_changed(from_eco: String, to_eco: String)     # quando il player passa tra ecoregioni
signal signoria_changed(from_id: String, to_id: String)        # attraversamento confine signoria
signal location_revealed(location_id: String)                  # ProximityRevealSystem
# [redesign-v2 Fase 4] Rimossi: chunk_loaded/unloaded, mount_*, gabella_paid, carovana_event
