#!/bin/bash
# The page "Gente da rua": records the game's own street code in the offline simulator and gathers the files.
#   OUT=<folder> PY=<python with numpy> bash tools/gente/pagina.sh   -> $OUT/pub
# head.luau: the street (props of the place, ground, buildings). *.body: the scenes. pack.py, cena.py: the page's data.
set -e
cd "$(dirname "$0")/../.."; export OUT=${OUT:-/tmp/gente}; mkdir -p "$OUT/pub/elenco"
rec() { { echo "local T0,SECS=$2,$3"; cat tools/gente/head.luau "tools/gente/$1.body"; } > "$OUT/$1.luau"; python3 tools/sim/run.py "$OUT/$1.luau" "$OUT/$1.json" --world; }
rec calmo 50100 30 & rec medo 50100 50 & rec ossos 50300 58 & rec curvas 50034 54 & wait
python3 tools/gente/pack.py; "${PY:-python3}" tools/gente/cena.py "$OUT/pub"
cp docs/animacoes/{gente.js,pagina.css,elenco.js,three.module.min.js} "$OUT/pub/"; cp docs/animacoes/gente.html "$OUT/pub/index.html"; cp docs/animacoes/elenco/Calvo.glb "$OUT/pub/elenco/"
