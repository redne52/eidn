#!/usr/bin/env bash
# rules.json'u tek kaynaktan (game/src/data/rules.json) Godot'ya ve Godot parite fikstürünü JS'ten üretir.
set -e; cd "$(dirname "$0")/../.."
cp game/src/data/rules.json godot/data/rules.json
node godot/tools/gen_fixture.mjs > godot/tests/fixture_stats.json
echo "rules.json ve fikstür eşitlendi."
