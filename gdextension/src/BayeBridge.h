#ifndef BAYE_BRIDGE_H
#define BAYE_BRIDGE_H

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include "baye_api.h"

namespace godot {

class BayeBridge : public Node {
    GDCLASS(BayeBridge, Node)

private:
    BayeHandle *handle = nullptr;
    static void on_c_event(void *userdata, const char *tag, uint32_t arg0, uint32_t arg1);

protected:
    static void _bind_methods();

public:
    BayeBridge();
    ~BayeBridge() override;

    bool load_period(const String &dat_path, int period, int player_king);
    bool load_period_bytes(const PackedByteArray &data, int period, int player_king);
    void end_turn();
    int get_year() const;
    int get_month() const;
    int get_period() const;
    int get_player_king() const;

    int get_city_count() const;
    Dictionary get_city_info(int city_id) const;
    Array get_city_neighbors(int city_id) const;
    Array get_city_commanders(int city_id) const;
    Dictionary get_person_info(int person_id) const;
    Dictionary get_troop_profile(int arms_type) const;
    Dictionary get_story_info() const;

    int exec_order(int kind, int city_id, int actor_id, int param);

    bool start_battle(int atk_city, int def_city, int lead_actor_id);
    bool start_battle_roster(int source, int target, const Array &actors);
    Dictionary get_sortie_status(int actor_id) const;
    Array get_weapons() const;
    Dictionary get_red_hare() const;
    Dictionary get_red_hare_route(int source, int target, int actor_id) const;
    Dictionary plan_invasion() const;
    bool invasion_ready(int source, int target, int owner) const;
    bool start_defense(int source, int target, int owner, const Array &defenders);
    int buy_horses(int city, int count);
    int get_horse_price() const;
    int muster_squad(int city, int actor, int type, int strength);
    int march_squad(int source, int target, int actor);
    Dictionary get_route(int source, int target, int actor) const;
    int prepare_route(int source, int target);
    Array get_travel_orders() const;
    bool can_train_naval(int city) const;
    Dictionary get_battle_info() const;
    Dictionary get_battle_unit(int index) const;
    int get_battle_tile(int x, int y) const;
    bool battle_move(int index, int x, int y);
    Array battle_path(int index, int x, int y) const;
    bool battle_can_target(int index, int target, bool fire) const;
    bool battle_can_target_skill(int index, int target, int skill) const;
    int battle_defender_step();
    int battle_attack(int atk_idx, int def_idx);
    bool battle_cast_skill(int caster_idx, int target_idx, int skill);
    int battle_end_bout();
    bool battle_retreat();

    int transfer_supplies(int source, int target, int cargo, int amount);
    Array get_supply_destinations(int source) const;
    Dictionary get_battle_gate() const;
    bool battle_can_hit_gate(int unit) const;
    int battle_hit_gate(int unit);
    int battle_supply(int actor) const;
    bool save_campaign(const String &path) const;
    bool load_campaign(const String &path);
    bool save_game(const String &path) const;
    bool load_game(const String &path);
};

} // namespace godot

#endif // BAYE_BRIDGE_H
