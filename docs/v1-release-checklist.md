# V1 Release Checklist

Static-only work cannot check these boxes. Mark an item only after the matching
Godot run, headless probe, LAN soak, or manual smoke step has actually been
executed on the target build.

## Manual Smoke

- [ ] Start game from main menu
- [ ] Select friendly unit, enemy unit, friendly building, enemy building
- [ ] Build farm, mine, barracks, archery, stable
- [ ] Train all regular unit types and hero
- [ ] Use both hero powers
- [ ] Set rally point
- [ ] Win by destroying enemy Keep
- [ ] Lose when own Keep dies
- [ ] Restart match
- [ ] Pause/resume
- [ ] Run all headless probes

## Required Runtime Gates

- [ ] Godot check-only exits without script errors
- [ ] Main menu boot smoke exits without script errors
- [ ] Game boot smoke exits without script errors
- [ ] Real LAN soak completes without desync or resume failure
- [ ] AI-vs-AI balance soak completes with field win-share inside documented bounds

## Static Gates

- [ ] No stale rendered faction names from the pre-rename era
- [ ] Stitch mirror docs match the root docs they mirror
- [ ] Stitch visual-reference code dirs carry local screen.png mirrors
- [ ] Map JSON and preview/global asset paths resolve
- [ ] Faction, map, visual, audio, and save/load probes are up to date

## Headless Probe Set

Run these only when runtime execution is approved:

```sh
.bin/godot --headless --check-only --path . --quit
.bin/godot --headless --path . --script res://scripts/tests/ai_difficulty_wiring_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/ai_personality_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/ai_vs_ai_balance_coverage_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/ai_vs_ai_balance_soak_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/audio_director_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/building_visual_model_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/hud_panels_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/codex_banners_tabs_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/command_bus_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/core_roster_mechanics_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/dardanor_doc_mechanics_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/desync_recovery_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/eight_factions_data_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/enemy_selection_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/explicit_harvesting_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/faction_asset_catalog_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/faction_balance_matrix_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/faction_catalog_integrity_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/faction_hooks_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/faction_lore_catalog_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/faction_power_track_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/faction_tech_effect_keys_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/faction_tech_upgrades_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/faction_visual_profile_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/fixed_step_simulation_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/hero_balance_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/hero_edge_cases_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/hero_power_runtime_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/hero_respawn_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/houndar_pair_train_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/hud_clean_style_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/hud_design_chrome_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/hud_event_feedback_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/hud_idle_stability_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/hud_memory_churn_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/hud_modularity_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/lan_deterministic_soak_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/lan_disconnect_pause_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/lan_rejoin_resync_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/lan_soak_coverage_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/late_hero_unlocks_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/lobby_discovery_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/lockstep_command_bus_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/main_menu_design_chrome_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/main_menu_routes_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/map_catalog_asset_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/map_editor_design_chrome_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/map_editor_discard_modal_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/map_editor_prop_palette_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/map_objective_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/map_session_world_builder_faction_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/match_save_load_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/match_stats_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/move_auto_engage_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/navigation_agent_tuning_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/multiplayer_ready_desync_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/multiplayer_session_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/non_core_hero_power_runtime_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/pale_charger_pass_through_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/pirust_turret_deploy_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/push_alert_cap_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/review_findings_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/selection_contract_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/settings_menu_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/signature_units_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/squad_entity_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/skirmish_map_preview_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/skirmish_setup_preset_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/stitch_reference_asset_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/ulpian_castle_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/unit_death_edge_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/unit_selection_details_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/unit_visual_model_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/visual_feedback_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/v1_release_docs_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/v1_scope_guard_probe.gd
.bin/godot --headless --path . --scene res://scenes/tests/verdant_tree_regrowth_probe.tscn
.bin/godot --headless --path . --script res://scripts/tests/war_room_design_chrome_probe.gd
.bin/godot --headless --path . --script res://scripts/tests/war_room_turn_probe.gd
.bin/godot --headless --path . --scene res://scenes/game.tscn --quit-after 1200
.bin/godot --headless --path . --scene res://scenes/main_menu.tscn --quit-after 60
```
