#!/usr/bin/env bash
# Godot testlerini çalıştırır + Godot'nun yazdığı kaydı Three.js sürümünde açar.
set -e; cd "$(dirname "$0")/.."
godot --headless --import >/dev/null 2>&1 || true
out=$(timeout 900 godot --headless -s res://tests/run_tests.gd 2>&1 | grep -v "leaked\|still in use\|at: cleanup\|at: clear\|^Godot Engine")
echo "$out" | grep -v '^SAVE_OUT='
echo "$out" | grep -q " 0 başarısız" || { echo "Godot testleri BAŞARISIZ"; exit 1; }
echo "$out" | grep -q "SCRIPT ERROR" && { echo "Godot betik hatası:"; echo "$out" | grep -A2 "SCRIPT ERROR" | head -20; exit 1; }
node tools/check_save.mjs "$(echo "$out" | sed -n 's/^SAVE_OUT=//p')"
