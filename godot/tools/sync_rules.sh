#!/usr/bin/env bash
# rules.json'u tek kaynaktan (game/src/data/rules.json) Godot'ya kopyalar ve JS referans fikstürlerini yeniden üretir.
set -e; cd "$(dirname "$0")/../.."
cp game/src/data/rules.json godot/data/rules.json
node godot/tools/gen_fixture.mjs > godot/tests/fixture_stats.json
node godot/tools/gen_battles.mjs 400 > godot/tests/fixture_battles.json
node godot/tools/gen_results.mjs > godot/tests/fixture_results.json
node godot/tools/gen_new_game.mjs > godot/data/new_game.json
echo "rules.json, fikstürler ve yeni oyun şablonu eşitlendi."
