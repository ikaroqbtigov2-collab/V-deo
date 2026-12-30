#!/bin/bash
# Gathers the files of the page "Animações refeitas" (docs/animacoes/reanimacao.html) in one folder, ready to open or publish.
# Usage: bash tools/pagina_reanimacao.sh <folder>
set -e
R=$(cd "$(dirname "$0")/.." && pwd); O=$1; mkdir -p "$O/elenco" "$O/antes"
cd "$R/docs/animacoes"; cp reanimacao.html "$O/index.html"
cp reanimacao.js reanimacao_lista.js briga.js briga_clips.js briga_base.json colorado.js elenco.js rua.js pagina.css three.module.min.js passo.js golpe.js fluxo.js prumo.js unbreakable_clips.js unbreakable_m1.js unbreakable_paths.js webman_clips.js webman_m1.js sinister_clips.js sinister_m1.js sinister_paths.js sinister_net.js sinister_capa.bin capa_jogo.js "$O/"
cp antes/*.js "$O/antes/"
for n in Unbreakable Web_Man Sinister Invasor Fulgor; do cp "elenco/$n.glb" "$O/elenco/"; done
