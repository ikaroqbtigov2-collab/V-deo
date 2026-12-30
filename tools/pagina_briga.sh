#!/bin/bash
# Gathers the files of the page "Luta no chão e no céu" (docs/animacoes/briga.html) in one folder, ready to open or publish.
# Usage: bash tools/pagina_briga.sh <folder> [unbreakable|webman]     (the second word: that hero's page instead)
set -e
R=$(cd "$(dirname "$0")/.." && pwd); O=$1; mkdir -p "$O/elenco" "$O/fx"
cd "$R/docs/animacoes"; cp "${2:-briga}.html" "$O/index.html"
cp briga.js briga_cena.js briga_clips.js briga_base.json colorado.js colorado_props.js elenco.js rua.js pagina.css three.module.min.js "$O/"
if [ "$2" = webman ]; then cp webman.js webman_clips.js webman_m1.js golpe.js fluxo.js prumo.js passo.js teia.js teia_desenho.js teia_cidade.js teia_jogo.js "$O/"; CAST="Web_Man Prisioneiro Mascarado Invasor"
elif [ "$2" ]; then cp $2.js $2_clips.js $2_m1.js $2_antes.js $2_paths.js passo.js golpe.js fluxo.js "$O/"; CAST="Unbreakable Prisioneiro Mascarado Invasor"; else CAST="Calvo Prisioneiro Mascarado Invasor Fulgor El_Colorado Ima"; fi
for n in $CAST; do cp "elenco/$n.glb" "$O/elenco/"; done
cp fx/smoke.png fx/star.png fx/glow.png "$O/fx/"
