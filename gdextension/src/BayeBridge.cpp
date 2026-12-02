#include "BayeBridge.h"
#include "baye_battle.h"
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

void BayeBridge::on_c_event(void *userdata, const char *tag, uint32_t arg0, uint32_t arg1) {
    auto *self = static_cast<BayeBridge *>(userdata);
    if (self) {
        self->emit_signal("game_event", String::utf8(tag), (int64_t)arg0, (int64_t)arg1);
    }
}

BayeBridge::BayeBridge() {
    handle = baye_api_create(20050516u);
    if (handle) {
        baye_api_set_event_cb(handle, &BayeBridge::on_c_event, this);
    }
}

BayeBridge::~BayeBridge() {
    if (handle) {
        baye_api_destroy(handle);
        handle = nullptr;
    }
}

void BayeBridge::_bind_methods() {
    ClassDB::bind_method(D_METHOD("load_period", "dat_path", "period", "player_king"), &BayeBridge::load_period);
    ClassDB::bind_method(D_METHOD("load_period_bytes", "data", "period", "player_king"), &BayeBridge::load_period_bytes);
    ClassDB::bind_method(D_METHOD("end_turn"), &BayeBridge::end_turn);
    ClassDB::bind_method(D_METHOD("get_year"), &BayeBridge::get_year);
    ClassDB::bind_method(D_METHOD("get_month"), &BayeBridge::get_month);
    ClassDB::bind_method(D_METHOD("get_period"), &BayeBridge::get_period);
    ClassDB::bind_method(D_METHOD("get_player_king"), &BayeBridge::get_player_king);

    ClassDB::bind_method(D_METHOD("get_city_count"), &BayeBridge::get_city_count);
    ClassDB::bind_method(D_METHOD("get_city_info", "city_id"), &BayeBridge::get_city_info);
    ClassDB::bind_method(D_METHOD("get_city_neighbors", "city_id"), &BayeBridge::get_city_neighbors);
    ClassDB::bind_method(D_METHOD("get_city_commanders", "city_id"), &BayeBridge::get_city_commanders);
    ClassDB::bind_method(D_METHOD("get_person_info", "person_id"), &BayeBridge::get_person_info);
    ClassDB::bind_method(D_METHOD("get_troop_profile", "arms_type"), &BayeBridge::get_troop_profile);
    ClassDB::bind_method(D_METHOD("get_story_info"), &BayeBridge::get_story_info);

    ClassDB::bind_method(D_METHOD("exec_order", "kind", "city_id", "actor_id", "param"), &BayeBridge::exec_order);

    ClassDB::bind_method(D_METHOD("start_battle", "atk_city", "def_city", "lead_actor_id"), &BayeBridge::start_battle);
    ClassDB::bind_method(D_METHOD("start_battle_roster", "source", "target", "actors"), &BayeBridge::start_battle_roster);
    ClassDB::bind_method(D_METHOD("get_sortie_status", "actor_id"), &BayeBridge::get_sortie_status, DEFVAL(-1));
    ClassDB::bind_method(D_METHOD("get_red_hare_route", "source", "target", "actor_id"), &BayeBridge::get_red_hare_route);
    ClassDB::bind_method(D_METHOD("get_weapons"), &BayeBridge::get_weapons);
    ClassDB::bind_method(D_METHOD("get_red_hare"), &BayeBridge::get_red_hare);
    ClassDB::bind_method(D_METHOD("plan_invasion"), &BayeBridge::plan_invasion);
    ClassDB::bind_method(D_METHOD("invasion_ready", "source", "target", "owner"), &BayeBridge::invasion_ready);
    ClassDB::bind_method(D_METHOD("start_defense", "source", "target", "owner", "defenders"), &BayeBridge::start_defense);
    ClassDB::bind_method(D_METHOD("buy_horses", "city", "count"), &BayeBridge::buy_horses);
    ClassDB::bind_method(D_METHOD("get_horse_price"), &BayeBridge::get_horse_price);
    ClassDB::bind_method(D_METHOD("muster_squad", "city", "actor", "type", "strength"), &BayeBridge::muster_squad);
    ClassDB::bind_method(D_METHOD("march_squad", "source", "target", "actor"), &BayeBridge::march_squad);
    ClassDB::bind_method(D_METHOD("get_route", "source", "target", "actor"), &BayeBridge::get_route);
    ClassDB::bind_method(D_METHOD("prepare_route", "source", "target"), &BayeBridge::prepare_route);
    ClassDB::bind_method(D_METHOD("get_travel_orders"), &BayeBridge::get_travel_orders);
    ClassDB::bind_method(D_METHOD("can_train_naval", "city"), &BayeBridge::can_train_naval);
    ClassDB::bind_method(D_METHOD("get_battle_info"), &BayeBridge::get_battle_info);
    ClassDB::bind_method(D_METHOD("get_battle_unit", "index"), &BayeBridge::get_battle_unit);
    ClassDB::bind_method(D_METHOD("get_battle_tile", "x", "y"), &BayeBridge::get_battle_tile);
    ClassDB::bind_method(D_METHOD("battle_move", "index", "x", "y"), &BayeBridge::battle_move);
    ClassDB::bind_method(D_METHOD("battle_path", "index", "x", "y"), &BayeBridge::battle_path);
    ClassDB::bind_method(D_METHOD("battle_can_target", "index", "target", "fire"), &BayeBridge::battle_can_target);
    ClassDB::bind_method(D_METHOD("battle_can_target_skill", "index", "target", "skill"), &BayeBridge::battle_can_target_skill);
    ClassDB::bind_method(D_METHOD("battle_defender_step"), &BayeBridge::battle_defender_step);
    ClassDB::bind_method(D_METHOD("battle_attack", "atk_idx", "def_idx"), &BayeBridge::battle_attack);
    ClassDB::bind_method(D_METHOD("battle_cast_skill", "caster_idx", "target_idx", "skill"), &BayeBridge::battle_cast_skill);
    ClassDB::bind_method(D_METHOD("battle_end_bout"), &BayeBridge::battle_end_bout);
    ClassDB::bind_method(D_METHOD("battle_retreat"), &BayeBridge::battle_retreat);

    ClassDB::bind_method(D_METHOD("transfer_supplies", "source", "target", "cargo", "amount"), &BayeBridge::transfer_supplies);
    ClassDB::bind_method(D_METHOD("get_supply_destinations", "source"), &BayeBridge::get_supply_destinations);
    ClassDB::bind_method(D_METHOD("get_battle_gate"), &BayeBridge::get_battle_gate);
    ClassDB::bind_method(D_METHOD("battle_can_hit_gate", "unit"), &BayeBridge::battle_can_hit_gate);
    ClassDB::bind_method(D_METHOD("battle_hit_gate", "unit"), &BayeBridge::battle_hit_gate);
    ClassDB::bind_method(D_METHOD("battle_supply", "actor"), &BayeBridge::battle_supply);
    ClassDB::bind_method(D_METHOD("save_campaign", "path"), &BayeBridge::save_campaign);
    ClassDB::bind_method(D_METHOD("load_campaign", "path"), &BayeBridge::load_campaign);
    ClassDB::bind_method(D_METHOD("save_game", "path"), &BayeBridge::save_game);
    ClassDB::bind_method(D_METHOD("load_game", "path"), &BayeBridge::load_game);

    ADD_SIGNAL(MethodInfo("game_event",
        PropertyInfo(Variant::STRING, "tag"),
        PropertyInfo(Variant::INT, "arg0"),
        PropertyInfo(Variant::INT, "arg1")));
}

bool BayeBridge::load_period(const String &dat_path, int period, int player_king) {
    return baye_api_load_period(handle, dat_path.utf8().get_data(), (uint8_t)period, (uint16_t)player_king);
}

bool BayeBridge::load_period_bytes(const PackedByteArray &data, int period, int player_king) {
    return baye_api_load_period_bytes(handle, data.ptr(), (size_t)data.size(), (uint8_t)period, (uint16_t)player_king);
}

void BayeBridge::end_turn() { baye_api_end_turn(handle); }
int BayeBridge::get_year() const { return baye_api_get_year(handle); }
int BayeBridge::get_month() const { return baye_api_get_month(handle); }
int BayeBridge::get_period() const { return baye_api_get_period(handle); }
int BayeBridge::get_player_king() const { return baye_api_get_player_king(handle); }
int BayeBridge::get_city_count() const { return baye_api_get_city_count(handle); }

Dictionary BayeBridge::get_city_info(int city_id) const {
    Dictionary d;
    BayeCityView c;
    if (!baye_api_get_city(handle, (uint8_t)city_id, &c)) return d;
    d["name"] = String::utf8(c.name);
    d["state"] = c.state;
    d["belong"] = c.belong;
    d["satrap_id"] = (int)c.satrap_id - 1;
    d["farming"] = c.farming;
    d["farming_limit"] = c.farming_limit;
    d["commerce"] = c.commerce;
    d["commerce_limit"] = c.commerce_limit;
    d["people_devotion"] = c.people_devotion;
    d["avoid_calamity"] = c.avoid_calamity;
    d["base_tax"] = c.base_tax;
    d["tax"] = c.tax;
    d["base_harvest"] = c.base_harvest;
    d["forecast_harvest"] = c.forecast_harvest;
    d["money"] = c.money;
    d["food"] = c.food;
    d["mothball_arms"] = c.mothball_arms;
    d["horses"] = c.horses;
    d["grid_pos"] = Vector2i(c.grid_x, c.grid_y);
    return d;
}

Array BayeBridge::get_city_neighbors(int city_id) const {
    Array arr;
    uint8_t nbs[8];
    uint8_t cnt = baye_api_get_city_neighbors(handle, (uint8_t)city_id, nbs, 8);
    for (uint8_t i = 0; i < cnt; i++) {
        arr.append((int)nbs[i]);
    }
    return arr;
}

Dictionary BayeBridge::get_person_info(int person_id) const {
    Dictionary d;
    BayePersonView p;
    if (!baye_api_get_person(handle, (uint16_t)person_id, &p)) return d;
    d["name"] = String::utf8(p.name);
    d["belong"] = p.belong;
    d["level"] = p.level;
    d["force"] = p.force;
    d["iq"] = p.iq;
    d["thew"] = p.thew;
    d["arms"] = p.arms;
    d["arms_type"] = p.arms_type;
    d["station"] = p.station == UINT16_MAX ? -1 : p.station;
    d["max_arms"] = p.max_arms;
    d["has_red_hare"] = p.has_red_hare;
    d["strategic_hops"] = p.strategic_hops;
    d["command"] = p.command;
    d["strategy"] = p.strategy;
    d["governance"] = p.governance;
    d["inspect_bonus"] = p.inspect_bonus;
    return d;
}

Dictionary BayeBridge::get_troop_profile(int arms_type) const {
    Dictionary d;
    BayeTroopView profile;
    if (arms_type < 0 || arms_type > UINT8_MAX || !baye_api_get_troop_profile((uint8_t)arms_type, &profile)) return d;
    d["attack_index"] = profile.attack_index;
    d["defense_index"] = profile.defense_index;
    d["move"] = profile.move;
    d["attack_range"] = profile.attack_range;
    return d;
}

Array BayeBridge::get_city_commanders(int city_id) const {
    Array actors;
    BayeCityView city;
    if (city_id < 0 || city_id > UINT8_MAX || !baye_api_get_city(handle, city_id, &city)) return actors;
    for (uint16_t id = 0; id < baye_api_get_person_count(handle); ++id) {
        BayePersonView p;
        if (baye_api_get_person(handle, id, &p) && p.station == city_id && p.belong == city.belong) actors.append((int)id);
    }
    return actors;
}

Dictionary BayeBridge::get_story_info() const {
    Dictionary d;
    BayeStoryView s;
    baye_api_get_story(handle, &s);
    d["chapter"] = s.chapter;
    d["expansion_goal"] = s.expansion_goal;
    d["victory_goal"] = s.victory_goal;
    d["battles_won"] = s.battles_won;
    d["title"] = String::utf8(s.title);
    d["narrative"] = String::utf8(s.narrative);
    d["objective"] = String::utf8(s.objective);
    return d;
}

int BayeBridge::exec_order(int kind, int city_id, int actor_id, int param) {
    return baye_api_exec_order(handle, (uint8_t)kind, (uint8_t)city_id, (uint16_t)actor_id, (uint16_t)param);
}

bool BayeBridge::start_battle(int atk_city, int def_city, int lead_actor_id) {
    return baye_api_start_battle(handle, (uint8_t)atk_city, (uint8_t)def_city, (uint16_t)lead_actor_id);
}

Dictionary BayeBridge::get_sortie_status(int actor_id) const {
    BayeSortieView status;
    uint16_t actor = actor_id >= 0 && actor_id < baye_api_get_person_count(handle)
        ? static_cast<uint16_t>(actor_id) : UINT16_MAX;
    baye_api_get_sortie_status(handle, actor, &status);
    Dictionary result;
    result["remaining"] = status.remaining;
    result["limit"] = status.limit;
    result["deployed"] = status.deployed;
    return result;
}

Dictionary BayeBridge::get_red_hare_route(int source, int target, int actor_id) const {
    BayeRedHareRouteView route;
    if (source < 0 || source > UINT8_MAX || target < 0 || target > UINT8_MAX ||
        actor_id < 0 || actor_id >= baye_api_get_person_count(handle) ||
        !baye_api_get_red_hare_route(handle, source, target, actor_id, &route)) return {};
    Array path;
    for (uint8_t i = 0; i < route.count; i++) path.append(route.path[i]);
    Dictionary result;
    result["path"] = path;
    result["extra_food"] = route.extra_food;
    result["used"] = route.used;
    return result;
}

Array BayeBridge::get_weapons() const {
    Array result;
    for (uint8_t id = 0; id < 64; id++) {
        const char *name;
        uint8_t bonus;
        uint16_t holder;
        bool equipped;
        if (!baye_api_get_weapon(handle, id, &name, &bonus, &holder, &equipped)) break;
        Dictionary item;
        item["id"] = id;
        item["name"] = String::utf8(name);
        item["bonus"] = bonus;
        item["holder"] = holder == UINT16_MAX ? -1 : holder;
        item["equipped"] = equipped;
        result.append(item);
    }
    return result;
}

Dictionary BayeBridge::get_red_hare() const {
    RedHareEvent events[4];
    uint16_t city, custodian;
    uint8_t count = baye_api_get_red_hare(handle, events, &city, &custodian);
    if (!count) return {};
    Dictionary result;
    Array history;
    for (uint8_t i = 0; i < count; i++) {
        const RedHareEvent &event = events[i];
        Dictionary entry;
        entry["year"] = event.year;
        entry["month"] = event.month;
        entry["stage"] = event.stage;
        entry["city"] = event.city == UINT16_MAX ? -1 : event.city;
        history.append(entry);
    }
    const RedHareEvent &current = events[count - 1];
    result["stage"] = current.stage;
    result["holder"] = current.holder == UINT16_MAX ? -1 : current.holder;
    result["city"] = city == UINT16_MAX ? -1 : city;
    result["custodian"] = custodian;
    result["history"] = history;
    return result;
}

bool BayeBridge::start_battle_roster(int source, int target, const Array &actors) {
    if (source < 0 || source > UINT8_MAX || target < 0 || target > UINT8_MAX ||
        actors.size() < 1 || actors.size() > 2) return false;
    uint16_t ids[2];
    for (int i = 0; i < actors.size(); ++i) {
        if (actors[i].get_type() != Variant::INT) return false;
        int64_t id = actors[i];
        if (id < 0 || id > UINT16_MAX) return false;
        ids[i] = (uint16_t)id;
    }
    return baye_api_start_battle_roster(handle, source, target, ids, actors.size());
}

Dictionary BayeBridge::plan_invasion() const {
    Dictionary plan;
    BayeInvasionView view;
    if (baye_api_plan_invasion(handle, &view)) {
        plan["source"] = view.source;
        plan["target"] = view.target;
        plan["owner"] = view.owner;
        plan["troops"] = view.troops;
    }
    return plan;
}

bool BayeBridge::invasion_ready(int source, int target, int owner) const {
    return source >= 0 && source <= UINT8_MAX && target >= 0 && target <= UINT8_MAX &&
        owner > 0 && owner <= UINT16_MAX && baye_api_invasion_ready(handle, source, target, owner);
}

bool BayeBridge::start_defense(int source, int target, int owner, const Array &defenders) {
    if (defenders.size() > 2 || !invasion_ready(source, target, owner)) return false;
    uint16_t ids[2];
    for (int i = 0; i < defenders.size(); ++i) {
        if (defenders[i].get_type() != Variant::INT) return false;
        int64_t id = defenders[i];
        if (id < 0 || id > UINT16_MAX) return false;
        ids[i] = (uint16_t)id;
    }
    return baye_api_start_defense(handle, source, target, owner, ids, defenders.size());
}

int BayeBridge::buy_horses(int city, int count) {
    if (city < 0 || city > UINT8_MAX || count <= 0 || count > UINT16_MAX) return 1;
    return baye_api_buy_horses(handle, city, count);
}

int BayeBridge::get_horse_price() const { return baye_api_horse_price(); }

int BayeBridge::muster_squad(int city, int actor, int type, int strength) {
    if (city < 0 || city > UINT8_MAX || actor < 0 || actor > UINT16_MAX ||
        type < 0 || type > UINT8_MAX || strength < 0 || strength > UINT16_MAX) return 1;
    return baye_api_muster(handle, city, actor, type, strength);
}

int BayeBridge::march_squad(int source, int target, int actor) {
    if (source < 0 || source > UINT8_MAX || target < 0 || target > UINT8_MAX ||
        actor < 0 || actor > UINT16_MAX) return 1;
    return baye_api_march_squad(handle, source, target, actor);
}

Dictionary BayeBridge::get_route(int source, int target, int actor) const {
    Dictionary route;
    BayeRouteView view;
    if (source >= 0 && source <= UINT8_MAX && target >= 0 && target <= UINT8_MAX &&
        actor >= -1 && actor <= UINT16_MAX &&
        baye_api_get_route(handle, source, target, static_cast<uint16_t>(actor), &view)) {
        route["terrain"] = view.terrain;
        route["months"] = view.months;
        route["prep_food"] = view.prep_food;
        route["preparing"] = view.preparing;
        route["ready"] = view.ready;
        route["already_marched"] = view.already_marched;
    }
    return route;
}

int BayeBridge::prepare_route(int source, int target) {
    if (source < 0 || source > UINT8_MAX || target < 0 || target > UINT8_MAX) return 1;
    return baye_api_prepare_route(handle, source, target);
}

Array BayeBridge::get_travel_orders() const {
    Array orders;
    BayeTravelView views[BAYE_MAX_ORDERS];
    uint16_t count = baye_api_travel_orders(handle, views, BAYE_MAX_ORDERS);
    for (uint16_t i = 0; i < count; ++i) {
        const BayeTravelView &view = views[i];
        Dictionary order;
        order["source"] = view.source;
        order["target"] = view.target;
        order["actor"] = view.actor;
        order["months"] = view.months;
        order["preparation"] = view.preparation;
        orders.append(order);
    }
    return orders;
}

bool BayeBridge::can_train_naval(int city) const {
    return city >= 0 && city <= UINT8_MAX && baye_api_can_train_naval(handle, city);
}

Dictionary BayeBridge::get_battle_info() const {
    Dictionary d;
    BayeBattleView b;
    baye_api_get_battle_info(handle, &b);
    d["active"] = b.active;
    d["bout_count"] = b.bout_count;
    d["bout_max"] = b.bout_max;
    d["attacker_count"] = b.attacker_count;
    d["attacker_city"] = b.attacker_city;
    d["defender_city"] = b.defender_city;
    d["unit_count"] = b.unit_count;
    d["result"] = b.result;
    d["player_defends"] = b.player_defends;
    return d;
}

Dictionary BayeBridge::get_battle_unit(int index) const {
    Dictionary d;
    BayeBattleUnitView unit;
    if (index < 0 || index > UINT8_MAX || !baye_api_get_battle_unit(handle, (uint8_t)index, &unit)) return d;
    d["name"] = String::utf8(unit.name);
    d["weapon_name"] = String::utf8(unit.weapon_name);
    d["base_force"] = unit.base_force;
    d["weapon_bonus"] = unit.weapon_bonus;
    d["arms_type"] = unit.arms_type;
    d["has_red_hare"] = unit.has_red_hare;
    d["silenced"] = unit.status == UNIT_STATE_SILENCE;
    d["held"] = unit.status == UNIT_STATE_HOLD;
    d["chaos"] = unit.status == UNIT_STATE_CHAOS;
    d["grid_pos"] = Vector2i(unit.x, unit.y);
    d["arms"] = unit.hp_arms;
    d["person_id"] = unit.person_id;
    d["opening_arms"] = unit.opening_arms;
    d["attack"] = unit.attack;
    d["defense"] = unit.defense;
    d["can_act"] = unit.active != 0;
    d["can_move"] = unit.can_move;
    d["move"] = unit.move;
    d["attack_range"] = unit.attack_range;
    return d;
}

int BayeBridge::get_battle_tile(int x, int y) const {
    return baye_api_get_battle_tile(handle, (uint8_t)x, (uint8_t)y);
}

bool BayeBridge::battle_move(int index, int x, int y) {
    if (index < 0 || index > UINT8_MAX || x < 0 || x > UINT8_MAX || y < 0 || y > UINT8_MAX) return false;
    return baye_api_battle_move(handle, (uint8_t)index, (uint8_t)x, (uint8_t)y);
}

Array BayeBridge::battle_path(int index, int x, int y) const {
    Array route;
    if (index < 0 || index > UINT8_MAX || x < 0 || x > UINT8_MAX || y < 0 || y > UINT8_MAX) return route;
    BayeBattleView battle;
    baye_api_get_battle_info(handle, &battle);
    uint16_t steps[UINT8_MAX];
    uint16_t count = baye_api_battle_path(handle, (uint8_t)index, (uint8_t)x, (uint8_t)y, steps, UINT8_MAX);
    for (uint16_t i = 0; i < count; i++) {
        route.append(Vector2i(steps[i] % battle.map_width, steps[i] / battle.map_width));
    }
    return route;
}

bool BayeBridge::battle_can_target(int index, int target, bool fire) const {
    return battle_can_target_skill(index, target, fire ? SKILL_FIRE : 0);
}

bool BayeBridge::battle_can_target_skill(int index, int target, int skill) const {
    if (index < 0 || index > UINT8_MAX || target < 0 || target > UINT8_MAX) return false;
    if (skill < 0 || skill > SKILL_HEAL) return false;
    return baye_api_battle_can_target(handle, (uint8_t)index, (uint8_t)target, (uint8_t)skill);
}

int BayeBridge::battle_defender_step() {
    return baye_api_battle_defender_step(handle);
}

int BayeBridge::battle_attack(int atk_idx, int def_idx) {
    return baye_api_battle_attack(handle, (uint8_t)atk_idx, (uint8_t)def_idx);
}

bool BayeBridge::battle_cast_skill(int caster_idx, int target_idx, int skill) {
    if (!battle_can_target_skill(caster_idx, target_idx, skill) || skill == 0) return false;
    uint16_t eff = 0;
    return baye_api_battle_cast_skill(handle, (uint8_t)caster_idx, (uint8_t)target_idx, (uint8_t)skill, &eff);
}

int BayeBridge::battle_end_bout() {
    return baye_api_battle_end_bout(handle);
}

bool BayeBridge::battle_retreat() {
    return baye_api_battle_retreat(handle);
}

Array BayeBridge::get_supply_destinations(int source) const {
    Array cities;
    if (source < 0 || source > UINT8_MAX) return cities;
    uint8_t destinations[UINT8_MAX];
    uint8_t count = baye_api_supply_destinations(handle, source, destinations, UINT8_MAX);
    for (uint16_t i = 0; i < count; i++) cities.append((int)destinations[i]);
    return cities;
}

int BayeBridge::transfer_supplies(int source, int target, int cargo, int amount) {
    if (source < 0 || source > UINT8_MAX || target < 0 || target > UINT8_MAX ||
        cargo < 0 || cargo > 3 || amount < 1 || amount > UINT16_MAX) return 1;
    return baye_api_transfer(handle, (uint8_t)source, (uint8_t)target, (uint8_t)cargo, (uint16_t)amount);
}

Dictionary BayeBridge::get_battle_gate() const {
    Dictionary result;
    BayeGateView gate;
    if (baye_api_get_battle_gate(handle, &gate)) {
        result["grid_pos"] = Vector2i(gate.x, gate.y);
        result["hp"] = gate.hp;
        result["max_hp"] = gate.max_hp;
    }
    return result;
}

bool BayeBridge::battle_can_hit_gate(int unit) const {
    return unit >= 0 && unit <= UINT8_MAX && baye_api_battle_can_hit_gate(handle, (uint8_t)unit);
}

int BayeBridge::battle_hit_gate(int unit) {
    if (unit < 0 || unit > UINT8_MAX) return 0;
    return baye_api_battle_hit_gate(handle, (uint8_t)unit);
}

int BayeBridge::battle_supply(int actor) const {
    if (actor < 0 || actor > UINT16_MAX) return 0;
    return baye_api_battle_supply(handle, (uint16_t)actor);
}

bool BayeBridge::save_campaign(const String &path) const {
    return baye_api_save_campaign(handle, path.utf8().get_data());
}

bool BayeBridge::load_campaign(const String &path) {
    return baye_api_load_campaign(handle, path.utf8().get_data());
}

bool BayeBridge::save_game(const String &path) const {
    return baye_api_save(handle, path.utf8().get_data());
}

bool BayeBridge::load_game(const String &path) {
    return baye_api_load(handle, path.utf8().get_data());
}
