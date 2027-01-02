#!/usr/bin/env bash
# Godot testlerini çalıştırır (kural, sahne, bolge, inis ve cag bölümleri aynı anda) + Godot'nun yazdığı kayıtları Three.js sürümünde açar.
set -e; cd "$(dirname "$0")/.."
godot --headless --import >/dev/null 2>&1 || true
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
for p in kural sahne bolge inis cag; do timeout 900 godot --headless -s res://tests/run_tests.gd -- $p > "$tmp/$p" 2>&1 & done
wait || true
bad=0
for p in kural sahne bolge inis cag; do
  out=$(grep -v "leaked\|still in use\|at: cleanup\|at: clear\|^Godot Engine\|PagedAllocator\|^$" "$tmp/$p" || true)
  echo "── $p"; echo "$out" | grep -v '^SAVE_OUT=' || true
  echo "$out" | grep -q " 0 başarısız" || { echo "Godot testleri BAŞARISIZ ($p)"; bad=1; }
  if echo "$out" | grep -q "SCRIPT ERROR"; then echo "Godot betik hatası ($p):"; echo "$out" | grep -A2 "SCRIPT ERROR" | head -20; bad=1; fi
done
[ $bad = 0 ] || exit 1
cat "$tmp/sahne" "$tmp/bolge" "$tmp/inis" "$tmp/cag" | sed -n 's/^SAVE_OUT=//p' | while read -r f; do node tools/check_save.mjs "$f"; done
tools/birlik.sh   # Kan Kardeşi: iki oyun süreci gerçek bağlantıyla birlikte iner
