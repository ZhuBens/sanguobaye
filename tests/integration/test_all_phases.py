#!/usr/bin/env python3
"""Comprehensive verification of P1-P9 modules and datasets in SanGuoBaYe/."""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def check_files():
    required_scripts = [
        # P1
        "scripts/core/GameManager.gd", "scripts/core/SceneManager.gd", "scripts/core/EventBus.gd",
        "scripts/core/TimeManager.gd", "scripts/core/SaveManager.gd", "scripts/core/ResourceManager.gd",
        "scripts/core/SettingsManager.gd", "scripts/core/InputManager.gd",
        # P2
        "scripts/battle/IsoMapSystem.gd", "scripts/battle/UnitBase.gd", "scripts/battle/UnitData.gd",
        "scripts/battle/UnitManager.gd", "scripts/battle/UnitSelection.gd",
        "scripts/battle/UnitMovement.gd", "scripts/battle/UnitAnimation.gd",
        # P3
        "scripts/generals/General.gd", "scripts/generals/GeneralManager.gd",
        "scripts/generals/SkillManager.gd", "scripts/generals/EquipmentManager.gd",
        "scripts/world/UnitTypeSystem.gd", "scripts/world/FactionManager.gd",
        # P4
        "scripts/battle/BattleManager.gd", "scripts/battle/MovementSystem.gd",
        "scripts/battle/PathfindingSystem.gd", "scripts/battle/CombatSystem.gd",
        "scripts/battle/DamageSystem.gd", "scripts/battle/FormationSystem.gd",
        "scripts/battle/BattleAI.gd", "scripts/battle/BattleResultManager.gd",
        # P5
        "scripts/world/CityManager.gd", "scripts/economy/BuildingSystem.gd",
        "scripts/economy/InteriorSystem.gd",
        # P6
        "scripts/world/WorldManager.gd", "scripts/world/ArmyManager.gd",
        "scripts/world/StrategicMarchSystem.gd",
        # P7
        "scripts/ai/FactionAI.gd", "scripts/diplomacy/DiplomacySystem.gd",
        "scripts/quests/HistoricalEventSystem.gd",
        # P8
        "scripts/quests/QuestSystem.gd", "scripts/quests/TutorialGuideSystem.gd",
        # P9
        "scripts/ui/UITheme.gd", "scripts/audio/AudioManager.gd", "assets/ASSETS_LICENSE.md",
    ]
    for rel in required_scripts:
        assert (ROOT / rel).is_file(), f"Missing file: {rel}"
    print(f"[PASS] Verified all {len(required_scripts)} P1-P9 module & license files exist")


def check_datasets():
    factions = json.loads((ROOT / "data/factions/factions.json").read_text(encoding="utf-8"))
    units = json.loads((ROOT / "data/units/unit_types.json").read_text(encoding="utf-8"))
    armies = json.loads((ROOT / "data/units/armies.json").read_text(encoding="utf-8"))
    buildings = json.loads((ROOT / "data/cities/buildings.json").read_text(encoding="utf-8"))
    events = json.loads((ROOT / "data/events/historical_events.json").read_text(encoding="utf-8"))
    generals = json.loads((ROOT / "data/generals/generals.json").read_text(encoding="utf-8"))

    assert len(factions) >= 3 and len({f["id"] for f in factions}) == len(factions)
    assert len(units) >= 6 and len({u["id"] for u in units}) == len(units)
    assert len(armies) >= 3 and len({a["id"] for a in armies}) == len(armies)
    assert len(buildings) >= 8 and len({b["id"] for b in buildings}) == len(buildings)
    assert len(events) >= 2 and len({e["id"] for e in events}) == len(events)
    p1_gens = generals["period_1"]["generals"]
    assert len(p1_gens) >= 30 and len({g["id"] for g in p1_gens}) == len(p1_gens)
    print(f"[PASS] Datasets unique-ID & count check: {len(p1_gens)} generals, {len(units)} unit types, {len(factions)} factions, {len(armies)} armies, {len(buildings)} buildings")


def main():
    check_files()
    check_datasets()
    print("ALL P1-P9 VERIFICATION CHECKS PASSED.")


if __name__ == "__main__":
    main()
