#!/usr/bin/env bash
# Dışa aktarılan paketi (Edin.exe) üç bölgede ve Yedi Kat inişinde açar. Pakete girmeyen dosyaları yakalar: testler proje klasöründen okuduğu için göremez.
# Kullanım: tools/paket_dene.sh build/windows/Edin.exe
set -e; pak=$(realpath "$1"); cd "$(dirname "$0")/.."; tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT; bad=0
for z in kiyi bozkir derin kat; do
  d="$tmp/$z/godot/app_userdata/Edin"; mkdir -p "$d"
  node -e 'const s=JSON.parse(require("fs").readFileSync("data/new_game.json")).ejder_ates; s.unlockedZones=["kiyi","bozkir","derin"]; s.location={zoneId:process.argv[1],x:40,z:74}; if(process.argv[1]==="kat"){s.location="gate"; s.inis={rekor:0,giris:1,basamak:[1],run:{kat:1,hal:"kat",tohum:7,oz:0,kat_oz:0,can:50,kut:{},bedel:{},uyku:{guc:[],levha:[]},secim:[],kalan:0,bedelsiz:false,bolge:"kiyi"}}} s.flags={...s.flags,firstFightDone:true}; console.log(JSON.stringify(s))' "$z" > "$d/edin_save.json"
  (cd "$tmp" && XDG_DATA_HOME="$tmp/$z" timeout 120 godot --headless --main-pack "$pak" --quit-after 90 -- bolge-yaz > "$tmp/$z.log" 2>&1) || true
  if grep -q "SCRIPT ERROR\|Cannot open file\|Failed loading" "$tmp/$z.log" || ! grep -q "BOLGE=$z" "$tmp/$z.log"; then echo "Paket BOZUK ($z)"; grep -A2 "ERROR" "$tmp/$z.log" | head -12; bad=1; else echo "✓ paket $z bölgesinde hatasız açılıyor"; fi
done
exit $bad
