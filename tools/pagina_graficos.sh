#!/bin/bash
# Gathers the files of the page "Gráficos avançados" (docs/animacoes/graficos.html) in one folder, ready to open or publish.
# Usage: bash tools/pagina_graficos.sh <folder>
set -e
R=$(cd "$(dirname "$0")/.." && pwd); O=$1; mkdir -p "$O/pecas"
cd "$R/docs/animacoes"; cp graficos.html "$O/index.html"
cp graficos.js graficos_rua.js graficos_boneco.js manto.js engine.js clips.js loco.json carro.json fumaca.png three.module.min.js "$O/"
cp "$R/models/cape.bin" "$O/manto.bin"; cp "$R/ui/mockups/bg_lobby.jpg" "$O/saguao.jpg"
cp "$R"/ui/mockups/props/{bloco,longe,rua,veiculos}.js "$O/pecas/"
