#!/bin/bash
# Gathers the files of the page "El Colorado: três golpes" (docs/animacoes/colorado.html) in one folder, ready to open or publish.
# Usage: bash tools/pagina_colorado.sh <folder>
set -e
R=$(cd "$(dirname "$0")/.." && pwd); O=$1; mkdir -p "$O/elenco" "$O/fx"
cd "$R/docs/animacoes"; cp colorado.html "$O/index.html"
cp colorado.js colorado_props.js colorado_cena.js rua.js colorado_clips.json elenco.js pagina.css three.module.min.js "$O/"
cp elenco/El_Colorado.glb elenco/Calvo.glb "$O/elenco/"; cp fx/smoke.png fx/star.png fx/glow.png "$O/fx/"
