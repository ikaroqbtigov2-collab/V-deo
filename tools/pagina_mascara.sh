#!/bin/bash
# Gathers the files of the page "Máscara do Mascarado" (docs/animacoes/mascara.html) in one folder, ready to open or publish.
# Usage: bash tools/pagina_mascara.sh <folder>
set -e
R=$(cd "$(dirname "$0")/.." && pwd); O=$1; mkdir -p "$O/elenco"
cd "$R/docs/animacoes"; cp mascara.html "$O/index.html"
cp mascara.js mascara_cena.js mascara_jogo.js mascara_jogo.bin capa.js clips.js engine.js colorado.js briga_clips.js briga_base.json loco.json elenco.js pagina.css three.module.min.js "$O/"
cp elenco/Mascarado.glb "$O/elenco/"
