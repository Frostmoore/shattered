class_name Site
extends Resource

# [redesign-v2 Fase 6] Sito sull'overworld 300×300 (city / settlement /
# dungeon_entrance / wild_site). Vedi plan_overworld_system.md.

# Tipi di sito riconosciuti.
const TYPE_CITY:             String = "city"
const TYPE_SETTLEMENT:       String = "settlement"
const TYPE_DUNGEON_ENTRANCE: String = "dungeon_entrance"
const TYPE_WILD:             String = "wild"

@export var id: String = ""
@export var position: Vector2i = Vector2i.ZERO
@export var site_type: String = TYPE_SETTLEMENT
@export var local_map_template: String = ""   # ID del template di local map da caricare
@export var faction_id: String = ""            # signoria o cattedra_canone
@export var display_name: String = ""          # nome procedurale dal pool lore
@export var discovered: bool = false           # rivelato dal FOV del player
@export var local_map_state: Dictionary = {}   # state persistente dopo l'ingresso


# [redesign-v2 Fase 9] Helper: id mappa locale registrata in LocationRegistry.
# Prefisso "loc_" per riconoscimento facile + collisioni evitate con altri map_id.
func get_local_map_id() -> String:
	return "loc_" + id


# Serializzazione binaria-friendly: Vector2i → [x, y] Array per JSON.
func to_dict() -> Dictionary:
	return {
		"id":                 id,
		"position":           [position.x, position.y],
		"site_type":          site_type,
		"local_map_template": local_map_template,
		"faction_id":         faction_id,
		"display_name":       display_name,
		"discovered":         discovered,
		"local_map_state":    local_map_state.duplicate(true),
	}


static func from_dict(data: Dictionary) -> Site:
	var s := Site.new()
	s.id                 = str(data.get("id", ""))
	var pos_v: Variant   = data.get("position", [0, 0])
	if pos_v is Array and (pos_v as Array).size() >= 2:
		s.position = Vector2i(int((pos_v as Array)[0]), int((pos_v as Array)[1]))
	s.site_type          = str(data.get("site_type", Site.TYPE_SETTLEMENT))
	s.local_map_template = str(data.get("local_map_template", ""))
	s.faction_id         = str(data.get("faction_id", ""))
	s.display_name       = str(data.get("display_name", ""))
	s.discovered         = bool(data.get("discovered", false))
	var lms_v: Variant   = data.get("local_map_state", {})
	if lms_v is Dictionary:
		s.local_map_state = (lms_v as Dictionary).duplicate(true)
	return s
