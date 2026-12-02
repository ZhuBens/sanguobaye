extends Node

signal c_event_received(tag: String, arg0: int, arg1: int)
signal city_selected(city_id: int)
signal story_updated(story: Dictionary)
signal battle_started(atk_city: int, def_city: int)
signal battle_finished(result: int)

signal supplies_arrived(source: int, target: int)
signal counterattack_withdrawn(city_id: int)
