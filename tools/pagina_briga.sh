#!/bin/bash
# Gathers the files of the page "Luta no chão e no céu" (docs/animacoes/briga.html) in one folder, ready to open or publish.
# Usage: bash tools/pagina_briga.sh <folder>
set -e
R=$(cd "$(dirname "$0")/.." && pwd); O=$1; mkdir -p "$O/elenco" "$O/fx"
cd "$R/docs/animacoes"; cp briga.html "$O/index.html"
cp briga.js briga_cena.js briga_clips.js briga_base.json colorado.js colorado_props.js elenco.js rua.js pagina.css three.module.min.js "$O/"
for n in Calvo Prisioneiro Mascarado Invasor Fulgor El_Colorado Ima; do cp "elenco/$n.glb" "$O/elenco/"; done
cp fx/smoke.png fx/star.png fx/glow.png "$O/fx/"
