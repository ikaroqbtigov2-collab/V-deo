# Heroes Unbound: tudo sobre o jogo

**O nome é "Heroes Unbound"** (29/12). O antigo era "Heróis vs Variantes": sobrou só nas cópias velhas, nas páginas antigas e no nome interno do save (`HvV_Profiles_v1`; trocar esse apaga o progresso de quem já jogou, fica para o lançamento).
No jogo o nome aparece no painel do lobby (`Lobby.Board`); as placas dos veículos grandes e do contêiner usam HUB.

Memória do projeto, para consultar em vez de reler a conversa. Estado de **29/12/2026**.
Conferido no código e no lugar aberto no Rustudio.

**Como usar:** ache a seção no índice (ou `grep -n "palavra" docs/JOGO.md`) e leia só ela.
**Quem manda:** o código vence este documento; este documento vence `DEV_NOTES`, que é um diário e tem trechos antigos
(8 heróis, 14 skins à venda, sorteio só com número par). Mudou algo no jogo? Atualize a seção aqui no mesmo commit.
Itens marcados com ⚠ são lacunas ou armadilhas.

## Índice

1. O jogo em um minuto
2. Regras do dono (valem sempre)
3. Gostos e correções do dono
4. Estado: pronto, não testado, falta
5. Partida
6. Heróis
7. Variantes
8. Combate
9. Voo e movimento
10. Pegar, arremessar e dirigir carros
11. Cidade
12. Destruição, fogo e desabamento
13. Trânsito, pedestres, resgate, notícias
14. Luz e gráficos
15. Lobby e trem
16. Interface e textos
17. Loja, inventário, skins, dinheiro
18. Perfil salvo e ajustes
19. Animação R6
20. Efeitos visuais
21. Menu de teste e bots
22. Controles
23. Arquitetura: pastas, serviços, controladores
24. Comunicação: remotes e atributos
25. Segurança
26. Testes
27. Como trabalhar no Rustudio
28. Manias e limites do Rustudio
29. Receitas: "quero mudar X, onde mexo?"
30. Bugs já resolvidos (não repetir)
31. Histórico
32. Arquivos salvos e páginas

---

## 1. O jogo em um minuto

Jogo de Roblox feito no **Rustudio** (alternativa ao Studio, rodando no celular do dono). Partidas de até 10 pessoas:
**variantes** (vilões que voam e destroem a cidade) contra **heróis** (que tentam eliminá-las). Luta no estilo JJS
(Jujutsu Shenanigans), corpo **R6**, cidade grande que quebra de verdade, tom **sério**. O lobby é uma estação de
trem fora do mapa; o trem busca os jogadores e a câmera entra nele para a partida começar.

O pedido original tem 4 fatias (slices): base, cidade, luta, acabamento. As três primeiras foram feitas e refeitas a
pedido; a **fatia 4 foi adiada pelo dono**.

---

## 2. Regras do dono (valem sempre)

1. **NUNCA usar o Play.** Trava o Rustudio dele. Vence qualquer skill ou hábito. Proibido: ferramenta `play`,
   `ui_action` com test/play/run, `run_luau` com target server/client, `send_input`, `rustudio --play-only`.
2. Nunca dizer que algo "foi testado em jogo": dizer **"conferido no modo edição"** e pôr na lista de teste manual.
3. **Não publicar, não fazer upload, não gastar Robux** sem ele pedir.
4. **`save_place` antes de cada lote grande.** No máximo umas 400 peças por `run_luau`.
5. Sem Free Models com script. **Não inventar IDs de asset** (caminhos `rbxasset://` do motor podem).
6. Personagens originais; os corpos são rigs que ele mesmo põe no Workspace.
7. **O servidor decide tudo**; todo remote é validado e tem limite de frequência.
8. `--!strict`; sem `wait`, `spawn`, `delay`, `LoadLibrary`, `TouchTap`, `PathfindingService` (`task.*` pode). Limpar
   conexões. Configuração em módulos de dados.
9. Falar com ele em **português do Brasil, frases curtas**. Código em inglês. Texto do jogador em português.
10. **Nunca usar texturas de material do Roblox** (Brick, Concrete, Glass...): só Plastic e SmoothPlastic. Neon só para luz e
    efeito.
11. Não criar PR sem ele pedir. Commits só locais, no branch `claude/lucid-turing-8ez3i3` (o push dá 403).
12. Nick, e-mail e dados dele não vão para serviço externo. O token do MCP nunca é mostrado.

**Formato de relatório das entregas:** 1 Feito (≤ 8 linhas), 2 Conferido no modo edição, 3 Não verificado, 4 Teste manual
(≤ 8 passos com resultado esperado), 5 Pendências, 6 Arquivo salvo.

---

## 3. Gostos e correções do dono

O que ele já reclamou. Conferir antes de entregar qualquer coisa parecida.

| Tema | O que ele quer |
|---|---|
| Tom | Jogo **sério e bonito**. Nada "brainrot", pastel, infantil, "super dopaminado" |
| "Slop" | Odeia cara de IA: clichê, CAPS, "URGENTE!", caixa preta com dourado, frase de pôster, texto genérico |
| Materiais | Odeia os do Roblox. Textura lisa usada do jeito certo |
| Detalhe | "BEM detalhado", voxel com muitos blocos pequenos (trem, carro) |
| Fluxo | Coisa visual nova: **primeiro em HTML**, ele vê, depois vai para o jogo (trem, UI, animações, carro) |
| Lobby | Fora do mapa. Lá o jogador é **ele mesmo** (avatar), sem voar e sem golpes |
| Câmera do trem | **Só entra e escurece.** Sem imitar alguém andando |
| Loja | O **personagem 3D de verdade**, não "uma foto estática" (pedido mais novo): inteiro, em pé no lugar, respirando, vira com o dedo. Não gira sozinho; nome, descrição, botão de detalhes e de skins. **É uma janela** (loja, inventário, ajustes), com o saguão em volta: ele não quer tela inteira, nem no celular deitado |
| Skins | São **rigs diferentes**, não trocas de cor. **Sem aba de skins:** um botão "Skins" entre os golpes e o equipar/comprar mostra só as daquele personagem. Todos têm a "Yourself" (o avatar do jogador), um pouco cara |
| Variantes | Não se compram (vêm no sorteio); as skins delas sim |
| Luta | Fluida, "pique JJS": vítima presa na frente nos socos; no céu é arremessada e continua voando |
| Voo | Corpo curva para onde voa; de lado e para trás, levita em pé |
| Correr | Para frente corre, para os outros lados anda |
| Animação | **Suave, nunca elástica.** Em R6 o braço lê como antebraço e a perna como canela |
| Golpes em R6 | Achou "tão estranhas" as primeiras do Unbreakable, do Web-Man e do Sinister, e a primeira refação "dura, não parece algo bem feito": tudo se mexia junto, o golpe saía em 4 quadros, a pose **congelava 11** e os dois pés deslizavam. O que vale agora: o golpe é mais rápido **no** alvo e passa por ele, nada fica parado depois, o fim de um golpe já é a preparação do próximo, o peito puxa e o braço vem atrás, pés plantados que giram ou dão um passo. Limites medidos em combos de R6 bem avaliados: peito até ~20° por quadro (60 fps), membro até ~26°. **Olhar o movimento quadro a quadro e pelos números, nunca só poses soltas**. Depois achou "suaves demais": o movimento sem tranco, sozinho, fica sem peso. Falta de peso se cura com **contraste de tempo** (carga segurada, golpe em 3 quadros, trava curta no alvo), não com pose nova nem com pose congelada |
| Miles (skin) | Animado a 12 quadros, com truques de desenho 2D como no vídeo que ele mandou. Quando os membros sumiam **sempre**, achou estranho ("faz que o membro apareça junto do smear"); depois pediu: **no soco o braço some e vira o borrão**, às vezes o membro **se multiplica** na passagem de uma pose para outra. Na corrida o membro fica, com o borrão atrás |
| Prédios | Quebram **exatamente onde** encostou; mais rápido, buraco maior; fogo e desabamento; **sem lag** |
| Carro | **Sensação boa de pilotar** (prioridade). Detalhado de perto, com ajuste nas configurações. Raspar não pode arremessar |
| VFX e código | "Preze qualidade" nos dois |
| Partículas | Pode usar partícula, mas **nunca com as texturas do Roblox** ("são meio ruins"): só as nossas (`AssetIds.Particles`, desenhos em `art/fx`) |
| Anéis | **Nunca anel, aro ou disco neon em efeito**: "é muito slop". Impacto é poeira, clarão, faísca e cacos foscos |
| Cores do modelo | A roupa inteira no mesmo tom: reclamou do braço com vermelho diferente da cabeça. **Manter a roupa que ele fez** e ajustar a outra parte (o capuz) |
| Quem dirige | **Todos.** Antes era só quem não erguia carro; depois pediu que quem ergue também dirija |
| Botões do carro (celular) | Longe do direcional, longe dos ataques e **fora de onde o polegar arrasta a câmera** (metade direita da tela). Só na beira de cima |
| Times | Variante é forte: com 3 pessoas, 1 variante contra 2. 1 contra 4 não dá |
| Entrada das variantes | Como a página dupla de quadrinhos que ele mandou: muitas voando em formação para a câmera, uma enorme embaixo à esquerda com a mão estendida, rasgos verde-amarelos no céu, drones. **Ao vivo no motor, nunca vídeo**. Na partida, **só as variantes de quem está no time**, uma vez cada; a multidão repetida é só do menu de teste |
| Capas | Gostou da primeira versão, mas pediu para tirar a "cara de IA": sem letra cromada com degradê, contraluz azul e laranja em todo mundo, clarão com raios, faísca espalhada igual confete, fumaça ou chama repetida, cubo genérico, pose espelhada. No lugar: título que faz parte do cenário, um sol só, peças reais do jogo, cada um na sua pose |
| Fotos | Ao trocar os heróis, disse que não precisava "printar" eles |

---

## 4. Estado

**Pronto (conferido no modo edição):** partida completa, lobby com trem, HUD de PC e celular, loja e inventário, ajustes, luta,
voo, 5 heróis, 5 variantes, cidade, trânsito, pedestres, destruição com fogo e desabamento, notícias, minimapa, dirigir, emotes (aba na loja, roleta, 3 danças),
menu de teste com bots, aberto a todos no beta, e as cinco telas da fatia 4 (entrada das variantes, sorteio com figuras, fim de partida com destaques, loja, dicas), animação de roubar o carro, dirigir van, caminhão e ônibus, skin Yourself, van, caminhão e ônibus (com passageiros) e peças da rua detalhadas, skin de ADM Mystic Bê nos 8 personagens, time neutro e câmera Guerra bot no menu de teste.

**Luta no chão e no céu** (28/12, seções 7 e 8): combo próprio de cada variante, habilidades que mudam com o pé no chão, combo do ar com três finais, perseguir, recompor, troca de golpes, aparar e salto de briga. Tudo no jogo, conferido no modo edição; **falta ele jogar**.

**Unbreakable** (28/12, seção 6): herói novo, o único que voa sozinho. No jogo, conferido no modo edição; **falta ele jogar**.

**Web-Man** (29/12, seção 6): quinto herói, balança em teias e luta pendurado nas variantes. No jogo, conferido no modo edição. Ele já jogou uma vez e pediu a curva na queda e os riscos pontudos (feitos; falta ele ver). Desde 30/12 escala paredes (falta ele ver).

- **Máscara de pano do Mascarado** (28/12): **no jogo**, conferida no modo edição; falta ele ver em jogo. É o modelo exato que ele escolheu (acessório "Shiesty Mark Variant", de Skat3rWolfLight; **ele disse ter a permissão do criador**), só com os triângulos cortados e 45 ossos: malha `80382683161847` (enviada com o sim dele), textura original `75314902422443`. `Shared/Combat/MaskSim` = a rede de 9 × 7 pontos (vento, rosto, peito, mãos; nunca cobre os olhos); `MaskController` = liga aos ossos no cliente, depois das poses e cenas. Etiqueta `ClothMask`. Segue o ajuste "Capas" (em Simples fica parada) e "Gráficos" (1, 2 ou 5 máscaras; 45, 80 ou 130 studs). Na loja fica parada.

**Gente da rua com vida própria e curvas do trânsito** (29/12, seção 13): no jogo, conferido no modo edição; **falta ele jogar**. Heróis continuam sem ferir pedestres; sem sangue. Ele planeja uma mecânica com os feridos.

**Nunca visto por mim em jogo:** tudo que depende de Play (sensação, rede, física real, celular). O que se sabe do jogo rodando
vem dos relatos do dono. **Ainda sem retorno dele:** carro raspando sem arremessar (`a8477c7`), detalhe dos carros
e cabeça redonda (`bff35b6`), partidas com número ímpar (`dd342e8`), emotes e roleta, funções novas do menu de teste, todos dirigindo, botões do carro no celular, personagens 3D da loja,
van, caminhão e ônibus com passageiros, peças da rua detalhadas, sair do carro sem cair, carona fácil, cidade viva (motoristas, carros vazios, derrubar pedestres), pedestres novos e iguais para todos, civil do telhado que pode ser morto, dirigir e roubar van, caminhão e ônibus, entrada só com as variantes dos jogadores,
bots que voam, caçam e derrubam prédios, sons, golpes das variantes que quebram prédios, ajuste Gráficos, as cinco telas novas,
time neutro, câmera Guerra bot, os 16 golpes novos das variantes e as passivas, El Colorado inteiro (sensação da corrida do combo, arremesso, salto e desvio novos, buzina com vários jogadores, marcador no celular),
roubo animado, janelas, avatar como skin (o avatar só carrega no jogo rodando).

**Falta (fatia 4, só quando ele pedir):**
- Outras skins além da Yourself, da Charlie, da Pim, da Miles, da Prison Bean Hair e do Mystic Bê: precisam de rigs dele.
- **Carona no voo** (herói que voa leva um que não voa): no jogo (seção 10), conferida só no modo edição; falta ele testar em partida.
- **Música dos emotes:** BirdBrain usa "RetroSaken - Birdbrain Emote" (`rbxassetid://107937163498313`), pública e gratuita na Creator Store (Clippsly); achada pelo nome, nunca ouvida por mim: ele precisa dizer se é a certa e se casa com os passos. A do Konton Boogie não existe na biblioteca (procurado em 24/12 por nome, autor e em japonês): o corte está em `audio/emote_konton.mp3` (25,3 s, emenda sozinha) e só entra se ele enviar ou autorizar o envio, sabendo que é música de terceiros e pode ser recusada. **Ele autorizou**, mas falta o caminho: o Rustudio não lê o mp3 no celular (permissão do Android), o caminho das malhas (`CreateAssetAsync`) é para malha e imagem (não tentei com áudio) e a chave de API salva é recusada ("Invalid API Key"). Se ele enviar pelo site, basta o ID; depois é pôr em `AssetIds.Sounds.EmoteKonton`. O corte do BirdBrain do vídeo dele é `audio/emote_danca.mp3` (com ele, `soundSeconds` = 29.6). Sem ID a dança fica muda e a loja não diz "com música".
- **Gráficos avançados** (seção 14): no jogo, conferido no modo edição; falta ele ver em jogo, no celular principalmente.
- **Sinister, 5ª variante** (30/12): **no jogo**, com sorteio, loja, menu de teste e bots (seção 7). A capa tem física desde 30/12 (seção 7, "Capa do Sinister").
- **Animações refeitas** (30/12): os clipes do Unbreakable, do Web-Man e do Sinister foram refeitos do zero e **estão no jogo** (seção 19). A página "Animações refeitas" (seção 32) mostra os mesmos.
- **Capa ao vento** (Ímã e Charlie; o Sinister tem a dele, seção 7): **no jogo**, conferida no modo edição; falta ele ver em jogo. É só código, separada das animações (pedido dele). Manto e capa são **uma malha nossa** com 25 ossos (`tools/cape_mesh.py` a desenha; `106523696361710`, enviada com o sim dele; a primeira forma, `97468734771341`, saiu de uso), no lugar do acessório da loja `87869721048068`, que é de outro criador e não dobra. `Shared/Combat/CapeSim` = a rede de 7 × 5 pontos (vento, corpo, chão, não estica, contas puras); `CapeController` = liga a rede aos ossos no cliente, depois das poses e das cenas; nada vai pela rede. Longe da câmera ou acima do limite de Gráficos (2, 4 ou 8 capas) ela fica pendurada. Na loja também fica parada. A forma é a **segunda** (28/12: "Deixe o modelo mais parecido"): refeita do zero com a cara do manto antigo (gola em pé com corte, peitoral liso com painéis, dobras largas e panos em V); peitoral rígido, só a capa tem ossos. Comparação em `docs/capa_comparacao.png`. A malha antiga não foi reenviada com ossos porque é de outro criador.
- Robux: estrutura pronta e **desligada** (`Config/RobuxConfig`, `RobuxService`), IDs vazios. Sem caixa aleatória paga.
- Fechar o menu de teste e zerar os perfis do beta (seção 21).

**⚠ Lacunas:**
- **Sons escolhidos pelo nome oficial e pela duração; eu nunca os ouvi** (no modo edição não toca). Ele precisa ouvir no menu de teste, parte "Som", e dizer quais trocar.
- "Sensibilidade do mouse" só age se o motor aceitar `UserGameSettings.MouseSensitivity`.
- `AdminRules.UserIds` está vazio: com o menu fechado, o acesso depende do nick. Se um dos dois ADMs trocar de nick, perde o acesso.
- O repositório não chega ao GitHub. Se o contêiner sumir, sobra o que está no arquivo do lugar (seção 32).
- 4 variantes na reserva esperam rig (seção 7), e 3 movesets do dono estão livres (`docs/MOVESETS_VARIANTES.md`).

---

## 5. Partida

Fases (`MatchService`, números em `Config/MatchConfig`):

| Fase | Duração | O que acontece |
|---|---|---|
| Intermission / "Intervalo" | 30 s com servidor cheio; senão até **60 s** | espera gente. Reconfere a cada 5 s |
| Draft / "Sorteio" | **16 s** | sorteia times e variantes, tela do sorteio (só quem virou variante), pódios, trem, teletransporte |
| Match / "Partida" | **600 s** + 8,2 s | entrada das variantes em trégua, depois luta |
| Result / "Resultado" | 12 s | vencedores, destaques, créditos linha a linha, depois limpeza geral |

**Entrada das variantes** (`Lobby/VariantEntrance`, `EntranceController`): começa 1,6 s depois do teletransporte e dura 5,6 s. O servidor manda quem são (`MatchEvent "Entrance"`) e segura a **trégua** até `MatchState.TruceUntil`: ninguém bate nem apanha. Cada cliente monta os rigs e posa quadro a quadro; é função do tempo, então todos veem o mesmo. Quem chega mais de 2,4 s atrasado vai direto para o jogo. "Pular" só vale para quem apertou. O sinal de "Partida", o som e as dicas esperam o fim da trégua. A cidade embaixo da cena é pedida ao streaming já no sorteio. Partida do menu de teste não tem entrada. **Na partida aparecem só as variantes dos jogadores do time**, uma vez cada (`run` sem multidão; com 5 variantes e 4 tipos, um tipo se repete, porque são dois jogadores). A multidão atrás (`crowded`) só existe em `preview`, do menu de teste.

**Times** (`MatchRules.teamSizes`): mínimo 2 pessoas, máximo 10. Todos jogam; no ímpar, **a pessoa a mais é herói**.

| Jogadores | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|
| Variantes | 1 | 1 | 2 | 2 | 3 | 3 | 4 | 4 | 5 |
| Heróis | 1 | 2 | 2 | 3 | 3 | 4 | 4 | 5 | 5 |

- Quem foi variante na última tem peso 0,35 no sorteio (`RepeatVariantWeight`).
- A variante é sorteada sem repetir no time; só repete quando há mais variantes que tipos (5 contra 4 tipos).
- Só participa quem já carregou o perfil.

**Vidas:** herói 3 vidas, volta em 15 s no ponto mais longe das variantes. Variante tem uma só. Eliminado volta ao lobby em 3 s
e assiste aos vivos do time (`SpectateController`, Q/E ou botões). Sair conta como eliminado.

**Fim:** todas as variantes fora → heróis vencem na hora. Heróis sem vidas **ou** tempo esgotado com variante viva →
variantes vencem.

**Crédito:** último a bater em 10 s leva a eliminação; os outros da janela levam assistência.

**O que cada um ganhou:** `EconomyService.note` anota por participante e `breakdown` devolve as linhas; `MatchRules.endRewards` diz se é só participar ou também vencer. O `Result` leva linhas, eliminações, salvamentos, prédios e quebras de cada um. "Voltar ao lobby" (`Match "Lobby"`) leva a pessoa antes dos outros.

**Limpeza** (evento de fase "Cleanup"): cidade restaurada, trânsito, resgates, luz de dia, efeitos, bots, atributos, todos no lobby.

Spawns: `Workspace.MatchSpawns`, 8 por time, em esquinas. Quem cai abaixo de Y −40 volta para a rua mais próxima.

---

## 6. Heróis

5 heróis, todos **grátis**. Só o Unbreakable voa sozinho (`flies`). Dados em `Config/HeroData`; números em `Combat/AbilityKit`. Padrão: Flare.
Corpos em `ReplicatedStorage.HeroRigs` (⚠ **só no arquivo do lugar**, não no repositório).

### Fulgor (`Flare`): 640 de vida, dirige carros (`car = "drive"`)
Rig original do dono: "oho laser elu delu". Laser pelos olhos. Código: `Abilities/LaserKit`, `HeatRules`.

| Tecla | Golpe | Como funciona | Números |
|---|---|---|---|
| Q | Rajada Ocular | 6 tiros seguindo a mira | 5,5 cada, alcance 190, vel. 300, recarga 3 s, calor .16 |
| E (segurar) | Raio Contínuo | raio que desacelera e, após 1 s, arremessa; corta prédio | 3,6 a cada .1 s, alcance 180, até 5 s, recarga 3 s, calor .27/s |
| R | Propulsão | toque = salto; segurar = **planar** até 5 s | explosão 9 (raio 9), sobe a ~30 studs, 40 studs/s de lado, recarga 3 s, calor .22/s |
| G (especial) | Olhar Solar | raio enorme que atravessa tudo, sem esquentar | 8 a cada .1 s, 3,2 s, alcance 260, largura 5 |

- **Calor dos olhos:** começa a esfriar .7 s após o uso, .17/s. Em 100% **superaquece**: 7 s sem laser, os 3,2 primeiros cego. Aviso em 70%.
- O raio apontado para o chão também faz planar, mais baixo (18 studs).
- "Olhar Solar" foi ideia minha: a referência do dono tinha 3 poderes.

### Ímã (`Magnet`): 700 de vida, magnetismo
Rig original: "magnet". Código: `Abilities/MagnetKit`. Sem carro por perto (65 studs), usa sucata.

| Tecla | Golpe | Como funciona | Números |
|---|---|---|---|
| Q (segurar) | Arremesso de Carro | puxa o carro mais perto e lança na mira | vel. 175; sucata 4 × 8; recarga 4 s |
| E (segurar) | Esfera de Sucata | bola de carros e sucata que cresce | 26 a 48, raio 3,5 a 7,5, estouro +11, recarga 10 s |
| R | Montaria de Aço | voa em cima de um carro **sem limite de tempo** (pega carro a até 90 studs) | V dá carona (seção 10); R de novo arremessa o carro; pulo duplo desce; recarga 12 s |
| G (especial) | Queda dos Prédios | arranca até 2 prédios e derruba no lugar marcado | 70 por prédio, raio 30, alcance 190, impacto em 2,7 s |

### El Colorado (`Colorado`): 660 de vida, suporte e controle, dirige carros (`car = "drive"`)
Rig do dono (`HeroRigs.Colorado`, estava no workspace). A camisa e a calça são as dele; o capuz usa uma textura nossa (`art/fx/hood.png`, feita por `tools/hood_texture.py` a partir da malha) no mesmo vermelho e com as dobras da camisa, barra e costura. O que a camisa deixa aberto (ponta dos braços) é cor de pele. `builders/colorado.luau` refaz. Ficha escrita por ele: cômico, corajoso, atrapalhado. Não é o que mais bate: abre espaço para o time.
Código: `Abilities/ColoradoKit`, contas em `Combat/FreezeRules` e `Combat/ColoradoRules`, clientes `ColoradoController` e `TraceController`.

| Tecla | Golpe | Como funciona | Números |
|---|---|---|---|
| Q | Chipote Chillón | três usos, o servidor escolhe (`ColoradoRules.hammer`). **Perto:** marretada de duas mãos, empurra; quem voa a menos de 14 studs do chão cai, mais alto só perde altura. **Longe, na mira:** joga a marreta; quem voa cai; ela volta sozinha e ele fica com as mãos livres. **Em quem a buzina dele prendeu:** salta até a vítima, no ar também | 22, alcance 8,5, contato em .5 s; arremesso 14, de 15 a 50 studs, cerca de 1 s sem ela; salto até 36 studs, .7 s; recarga 6 s |
| E | Buzina Paralisadora | aperta 3 vezes; a onda prende **uma** variante, no chão ou no ar. Prendeu: a marreta recarrega na hora e as mãos ficam livres; cada acerto **dele** nela tira 1 s da buzina, até 4 s | alcance 36, 3,2 s presa, recarga 24 s (10 se errar), parede protege |
| R | Anteninhas de Vinil | para 1 s, escuta e aponta; o time vê uma variante na tela e no minimapa. Por 5 s ele **desvia sozinho do próximo golpe** | lugar com erro de até 18 studs, 8 s, recarga 18 s; quem bateu a até 14 studs fica aberto 0,9 s |
| G (especial) | Combo Surpresa | pose, corrida até o alvo (também no ar), 5 golpes e um final que joga longe e derruba | 8 cada, final 34, alcance 48; **apanhou antes do fim, para** e volta 40% da carga |

- **Paralisia:** presa, a variante não anda, voa, bate, usa golpe nem cura, e nada a empurra. Todo dano (de qualquer jogador, carro ou prédio) é **guardado** com o valor original, um registro por golpe, e sai de uma vez no fim. Quem mais bateu é o último a contar, então leva a eliminação. Depois ela fica **9 s imune** a outra buzina. Se a partida acaba ou ela sai, os golpes somem.
- **Pendurado** (atributo `Clinging`): vítima presa no ar, ele fica agarrado nela até a buzina soltar e bate com `colorado_pendurado1..4`; depois cai de pé (`colorado_pouso`). Apanhou, solta.
- **Desvio** (atributo `DodgeUntil`, `c.evade`): vale uma vez. Não gasta com feixe contínuo, com a defesa levantada nem atordoado; agarrão pega do mesmo jeito.
- **Marreta voando:** o servidor calcula o voo (`stepThrown`), o cliente desenha (`HammerAim`, `HammerThrow`, `HammerBack`). A marreta sai da mão pela pose, sem esperar a internet; a pose do Q também é adivinhada pelo cliente com a mesma regra do servidor.
- **Equilíbrio** (simulação fora do jogo, com chance de acerto suposta): de 3/0/17/7% para 37/14/72/57% de vitória sozinho contra Calvo, Prisioneiro, Mascarado e Invasor. Se ficar fácil contra o Mascarado, baixar primeiro o dano do arremesso (`throwDamage`).
- Atributos `FrozenAt`, `FrozenUntil`, `FrozenHits`, `FrozenBy`. Na tela: o ar para em volta da vítima, com névoa e cacos parados no ar, um a mais por golpe (até 24), que tremem mais perto do fim; no fim, até 8 impactos rápidos e um grande.
- Na corrida do combo o servidor manda (`Rush`) e o cliente dono leva o próprio corpo; o servidor confere a distância em cada golpe.
- A marreta é montada com peças, nas proporções do `marreta_jogo.obj` dele; a malha original **não** foi enviada ao Roblox. A cabeça nunca entra no chão (`ColoradoVfx.overFloor`).
- ⚠ Nome, golpes e o "CH" vêm do Chapolin Colorado: risco de direito autoral se publicar assim.

### Unbreakable (`Unbreakable`): 760 de vida, voa, ergue e dirige carros
Rig do dono (`HeroRigs.Unbreakable`, estava no workspace). Ficha dele: lutador que persegue e esmaga, quase sem ataque de longe. Regra dele: **luta tanto no ar quanto no chão**, como todos que voam; cada golpe tem uma forma para cada lugar.
Código: `Abilities/UnbreakableKit` (usa as ferramentas do `VariantKit`), contas em `Combat/UnbreakableRules`.

| Tecla | Golpe | No chão | No ar | Números |
|---|---|---|---|---|
| Q | Quebra-órbita | gancho que joga para cima; a rua cede e quem está colado sente | gira o corpo e soca para longe | 21 / 22, recarga 7 s; errou: .75 s aberto |
| E | Perseguição implacável | desliza pela rua até o ombro | voa até bater com o corpo | 17; de novo a tecla, mais 10 (uma vez); alcance 46 / 75; recarga 9 s (7 se errar) |
| R | Devolução expressa | agarra, arrasta 33 studs, joga para cima com um soco | agarra, faz uma curva de 150 graus e joga na rua | 25, até +40% pela velocidade de chegada; recarga 12 s (8) |
| G (especial) | Não vou parar! | ombro, dois socos, agarra e gira, para cima, desce em cima | dois socos, pelas costas, sobe com o alvo, gira e joga, mergulha | 9 por golpe, final 36, raio 14; sem alvo volta 40% |

- **Desvio:** a Perseguição vira no máximo 200 graus por segundo e **não vira mais no último .13 s**: esquiva para o lado escapa. Quem erra segue reto e freia.
- **Devolução:** os .23 s de braços abertos são frágeis (qualquer golpe corta); bloquear não adianta.
- **Passiva Sangue quente** (`Passives` "momentum", `Passives.MOMENTUM`): barra Impulso (atributo `Momentum`, na linha do calor dos olhos no HUD). +12,5% por acerto; apanhar não enche; errar Q, E ou R tira 35%; 3,5 s sem acertar esfria 18% por segundo. Cheia, o próximo golpe forte vence o bloqueio, joga 20% mais longe e empurra quem está perto. **Nunca dá dano a mais nem protege.**
- **Combo do chão:** por cima, gancho, ombro e soco voando, 7 / 7 / 7 / 12, final longe. No ar, o combo de todos.
- Animações: 29 clipes em `Combat/UnbreakableClips`, **gerado** por `node tools/unbreakable_clips.mjs` de `docs/animacoes/unbreakable_clips.js`. O mesmo comando leva os caminhos de quem é segurado (`GrabPaths`: scrape, yank, spin, spin_down, clinch, hurl, collar) para a página.
- **Parado, guarda e M1 dele** (29/12, no jogo; conferidos no modo edição): `docs/animacoes/unbreakable_m1.js`: `unb_parado` (9 s: troca a perna de apoio, estala o pescoço, punho na palma), `unb_guarda` (campo `guard` de `Poses.STYLE`; quem não tem usa a `guarda` de todos), `unb_soco1`, `unb_gancho`, `unb_ombro`, `unb_voador`. Contato em 8/8/8/14; o quadro 19 de cada golpe é a carga do próximo. `passo.js` calcula braço e perna a partir de onde o punho e a sola ficam. Os antigos estão em `unbreakable_antes.js` (só na página). O combo do ar continua o de todos.
- **Equilíbrio** (simulação, 10 lutas cada): sozinho perde quase sempre (Calvo, Mascarado e Invasor ganham 85 a 100%, sobrando metade da vida; Prisioneiro cerca de 35 a 65%, metade das lutas sem fim em 150 s). Com o Fulgor, a variante ganha 0 a 5%; com outro herói, 8 a 45%; em trio, 0%.
- "Perseguição Viltrumita" virou "Perseguição implacável" (nome de outra obra). ⚠ O rig (cabelo e máscara do Invincible) e o jeito lembram Invincible: risco de direito autoral se publicar assim.

---

### Web-Man (`WebMan`): 680 de vida, balança em teias (`webs = true`), dirige carros
**No jogo** (29/12; "coloca todas essas suas atualizações no jogo"). Pedido com ficha dele e o rig do workspace (o molde agora é `HeroRigs.WebMan`, montado por `builders/webman.luau`). Lutador, acrobata e perseguidor: combos, ar, esquiva e teia. Três sistemas separados que se misturam: **luta** (forte mesmo sem teia), **movimento** (balanço) e **ligação com o inimigo** (pendurar na variante). Regras dele: física de pêndulo de verdade, "não automática"; soltar conserva a velocidade; o inimigo preso continua voando e atacando e pode arrebentar a linha; nada de segurar para sempre; sem invulnerabilidade.
Não usar "Homem-Aranha" nem "Spider" no texto do jogo. É visivelmente parecido com o herói famoso: risco avisado.
- **Código:** `Combat/WebRules` (contas puras: balanço, linha na variante, chute; números em `WEB`, `TIE`, `HANG`, `KICK`), `WebController` (o próprio corpo balança no cliente dele, a cada passo), `Abilities/WebLine` (servidor: confere cada teia, a linha na variante, golpes nas costas, chute, contra-ataque), `Abilities/WebManKit` (Q, E, R, G), `Vfx/WebVfx` (fios foscos, respingo, enrolar, aviso; nunca anel), `BrawlData.Ground.WebMan` e `AirWeb` (socos).

| Tecla | Golpe | No chão | No ar | Números |
|---|---|---|---|---|
| Q | Dança aracnídea | passo para o lado, dois socos, rasteira, joelhada | avança, bate por baixo, chuta para longe | 24 / 29, recarga 7 s (5 se errar) |
| E | Chicote de teia | duas teias puxam o alvo: joelhada, volta no fio, chute | o mesmo, joga mais longe | 20 / 23, alcance 38 / 46, recarga 10 s; alvo pesado demais: quem vai é ele |
| R | Emboscada aracnídea | teia por perto, passa por cima, bate pelas costas | igual, mais rápida | 22, recarga 11 s; sem lugar para prender, vai no salto |
| G (especial) | Teia sem fim! | 6 teias, golpes por todos os lados, alvo amarrado, soco que afunda a rua | igual | 73 / 76; sem alvo volta 40% |

- **Balanço** (só no ar): segurar Espaço prende a teia na parede, soltar conserva a velocidade; F recolhe, C alonga. Sem parede no alcance (135) não há teia. A volta baixa fica a 8 studs da rua. Um golpe Q, E, R ou G solta a linha. **Caindo sem teia ele faz curva** para onde o direcional (ou a câmera, andando para a frente) aponta, em qualquer velocidade, sem perder o embalo (`WEB.turn` 2,9 rad/s; `WebRules.bend`), inclinando o corpo para dentro; puxar para trás freia (`WEB.brake`).
- **Escalar parede** (30/12; "não faz como uma skill mais como uma habilidade": sem tecla própria, sem recarga, sem botão). `Combat/WallRules` (contas puras, números em `WALL`), `WebController` (`stick`, `climbWall`, `offWall`), servidor em `WebLine` (`Stick`/`Unstick`, atributo `Wall`).
  - **Gruda** no ar (pulo, queda ou balanço) empurrando o direcional contra uma parede a até 3,3 studs; quem vem no balanço sobe no embalo. Andando na calçada contra a parede não gruda, para não atrapalhar a briga. Poste, árvore, carro e muro baixo não servem.
  - **Direcional anda na parede** a 21 studs/s, cabeça para onde vai (desce de cabeça para baixo); "frente" é subir, com a câmera de qualquer lado. Parado, fica agarrado olhando por cima do ombro. Vira quina para fora e para dentro, cruza vãos da fachada, passa friso, contorna marquise num salto e na beirada sobe em pé no telhado; embaixo, desce em pé.
  - **Espaço** salta para fora (36) e para cima (40); **C** ou Ctrl solta. Soco com inimigo na mira = chute voador. Apanhar, usar golpe ou a parede quebrar derruba ele. Bots não escalam.
  - Clipes `web_escala` (o quadro vem da distância andada), `web_parede`, `web_beirada`. Peito a 1,55 da parede (`gap`): mudar um exige mudar o outro.
  - Conferido com raios nos prédios de verdade: 108 escaladas sorteadas na rua, 108 no telhado, nenhuma queda. Primeira versão falhava em quina com deriva pequena, vão entre peças e beirada.
- **Linha na variante:** mirar nela e apertar Espaço prende; soltar a tecla **não** solta. Dura 6,5 s sem força, menos se ela puxa ou bate; F recolhe até as costas (4,2 s lá). Nas costas: 5 golpes (5/5/7/8/12) e pula fora; Espaço solta. Ela continua voando e atacando. Espera 1,6 s para prender de novo.
- **Chute voador:** soco durante o balanço, com inimigo à frente a até 75: 13, até +7 pela velocidade; espera 3,2 s.
- **Soco segurado** (.3 s, no chão, parado de pé): quebra a guarda (`break`, 13).
- **Passiva Sentido aracnídeo** (`Passives.SENSE`; refeita em 29/12 porque "o sentido tá meio inútil"). Três partes:
  1. **Aviso:** riscos na cabeça (zigue-zague de **cantos retos**, redesenhado a 13 quadros por segundo e parado entre um desenho e outro, `WebVfx.SENSE_FPS`; ele pediu "curvas mais pontudas" e "travadinho como se fosse animado com baixos fps"). Aparecem até .75 s **antes** de alguém chegar correndo ou voando a mais de 45, ou de algo arremessado passar perto; e no começo de golpe ou combo contra ele.
  2. **Reflexo:** a cada 10 s o primeiro golpe direto erra **sozinho**, mesmo no meio de um combo: solta dele, dá um passo de 10 studs para o lado, .4 s sem apanhar. Não vale contra área, especial (G), agarrão já feito e golpe que vence bloqueio; nem durante golpe próprio, bloqueio ou caído. Barra "Reflexo" / "Reflexo pronto" na linha do calor (atributo `SenseAt`).
  3. **Esquiva na hora certa** (até .45 s antes do golpe): escapa, corre 25% mais por 2,5 s e tira 4 s da espera do reflexo; volta a valer em 2,4 s.
  Depois do reflexo ou da esquiva, por 1,3 s, o próximo soco puxa quem atacou (`AnswerUntil`): 14 de dano na esquiva, 9 no reflexo.
  ⚠ Por que era inútil: o aviso saía junto com o soco, que acerta em .13 s; ninguém reage nisso.
- **Celular:** com ele no balanço, os botões viram Recolher, Alongar e Soltar (na parede: Saltar e Soltar) (`TouchController.setWebMode`). HUD: linha "Linha" ou "Agarrado nele" mostra quanto falta (`WebLeft`).
- **Bots** usam os quatro golpes, o chute, a esquiva e o contra-ataque, mas **não balançam** de prédio em prédio.
- **Equilíbrio** (simulação, 32 lutas; rua vazia, sem balanço; bot com reação de .2 s, como gente): sozinho, a variante ganha: Mascarado e Invasor cerca de 79 e 60%, Calvo 48%, **Prisioneiro 23%** (metade sem fim: é lento para pegar ele). A luta dura uns 115 s (eram 85). Em dupla, 0 a 5% (Mascarado contra ele e Unbreakable, 30%). `Sense.reflex=12` no `duels.py` testa outro número da passiva. Se ele ficar forte demais, mexer primeiro no reflexo.
- **Rosto:** o dono achou que o rosto "ainda está meio destacado da cabeça": a arte foi pintada na malha da cabeça, em volta toda (`tools/web_head_texture.py`, `art/fx/web_head.png`).
- **Camisa sem a marca da loja:** o criador da shirt (id 1814630885) deixou tirar a marca da face de baixo do torso para usar no jogo (`tools/web_shirt.py`, `art/fx/web_shirt.png`, 585 x 559, feita da cópia de 292 px que a engine entrega; com o arquivo do criador sai mais nítida).
- **Três envios** com o ok dele (conta dele): camisa `108564384272997`, imagem da cabeça `131498006963351`, malha da cabeça `111614813145298`. ⚠ Em um **grupo**, dar permissão de uso ou reenviar.
- **Clipes:** 60 em `Combat/WebManClips`, **gerado** por `node tools/webman_clips.mjs` de `docs/animacoes/webman_clips.js`.
- **Página** (`docs/animacoes/webman.html`): 15 cenas (`webman.js`), 60 clipes (`webman_clips.js`), teia desenhada (`teia_desenho.js`: fios foscos, enrolar o corpo, aviso do sentido, sem anel) e o botão **Balançar**, que abre o modo jogável (`teia_jogo.js`, cidade sem fim em `teia_cidade.js`).
- **Revisão da postura** (29/12: "as pernas ... meio quebradas", "parece que ele luta torto"). Três causas: o peito inclinava para onde o tronco girava (de costas parecia caindo de lado), a coxa saía pelas costas nas poses baixas, e o parado era de quatro. Agora o parado é **em pé** (peso de uma perna para a outra, olha a rua, testa o lançador) e todo clipe passa por `prumo.js` no fim de `webman_clips.js`: traz o tronco para cima dos pés, prende a perna no quadril, deixa a sola na rua e a cabeça olhando para o mesmo lado. Chutes giratórios são endireitados só em parte. `node tools/pose_check.mjs webman_clips.js` mede cada quadro (coxa fora do peito, perna solta, corpo torto, pés cruzados, bota na rua): 38 de 60 fora da régua antes, 12 depois, quase todos chutes giratórios e golpes no ar. Os clipes do jogo saem **depois** do prumo.
- **Golpes:** M1 no chão jab, cruzado, giro e mortal (contato 8/8/8/14); pesado que quebra guarda; Q Dança aracnídea; E Chicote de teia; R Emboscada aracnídea; G Teia sem fim!; cada um com forma de chão e de ar. Passiva: Sentido aracnídeo (aviso, desvio na hora certa e contra-ataque).
- **Teia da página** (`teia.js`; os números de `WebRules.WEB`; a curva na queda e os riscos pontudos só existem no jogo): gravidade 118, alcance 135, intervalo de 0,16 s entre teias, a linha na variante dura 6,5 s sem força (arrebenta em uns 4,5 s com ela puxando), nas costas dela 4,2 s, recolher 44 studs/s, alongar 40. `node tools/teia_check.mjs` confere período, energia, soltar, 20 balanços de 20 s (média 84 studs/s, até 186), paredes e a variante.
- **Controles da página:** WASD, mouse, Espaço (pular; no ar, segurar a teia), F recolhe, C alonga, clique bate. Celular: direcional, Teia (arrastar gira a câmera), Bater, Recolher e Alongar.

## 7. Variantes

5 variantes, todas voam. Dados em `Config/VariantData`; corpos em `ReplicatedStorage.VariantRigs` (⚠ só no arquivo do lugar).
**Dano real = número da tabela × 1,3** (`Power.Variant`). O id é antigo; o nome segue o rig novo.

| Id | Nome no jogo | Vida | Estilo | Rig original |
|---|---|---|---|---|
| Tyrant | Calvo | 1000 | Equilibrado | Bald |
| Butcher | Prisioneiro | 1450 | Lento e pesado | prisoner |
| Comet | Mascarado | 800 | Muito rápido | Long mask |
| Ember | Invasor | 900 | Controle | flaxan |
| Sinister | Sinister | 1120 | Executor | Sinister |

**Golpes** (rework de 25/12: 5 dos 8 movesets do dono, texto inteiro em `docs/MOVESETS_VARIANTES.md`; 5, 6 e 8 estão livres).
Números em `Combat/AbilityKit` (`BASE` e `OVERRIDES`), regras em `Services/Abilities/VariantKit` (as do Sinister em `SinisterKit`). G pago com a carga cheia; os que buscam um alvo devolvem 40% se não acharem ninguém.

| Id | Q | E | R | G |
|---|---|---|---|---|
| Tyrant | **Combo brutal** (7 s): 4 socos de 4 + chute 9, arremesso 88; erra 2 socos = para | **Contra-ataque** (12 s; 9 se ninguém bateu): guarda 1,4 s, só golpe corpo a corpo; resposta 20 | **Rompe-céus** (13 s): agarra a 28, lança (6) e bate no ar (15), joga para baixo | **Supremacia**: 5 golpes no chão, 4 no ar (5,5 cada), cai com o herói: 24, raio 15 |
| Butcher | **Soco demolidor** (7 s): prepara .62 s, 25, raio 10, fura parede | **Arremesso de destroços** (9 s): pedaço do chão ou da parede, 21 + pedaços menores, explode raio 9 | **Queda meteórica** (14 s): sobe 58, cai na mira, 23, raio 16, sombra avisa | **Cidade em ruínas**: 4 golpes no chão, raio 17/21/26/34, dano 9/10/11/26; prédio por perto cai |
| Comet | **Rasante** (7 s): mergulho até 70, 14, raio 12 | **Zigue-zague** (8 s): 3 avanços de 34, 7,5 cada, cada um para a mira | **Agarrão aéreo** (13 s): carrega 1,6 s voando para onde olha, arremessa 16; R de novo solta antes | **Caçada aérea**: 5 passadas de 7,5 e 27 contra o prédio mais perto |
| Ember | **Finta** (7 s): vai de frente, desvia e bate por trás (18), bloqueio não ajuda | **Impacto sísmico** (10 s): 16, raio 16, derruba 1,5 s, pega até 10 de altura | **Interceptação** (12 s): até 125 em quem voa (26 em quem está no chão), 22, joga no chão | **Domínio aéreo**: vai de herói em herói (9 cada) e no fim 22 em todos |
| Sinister | **Investida brutal** (9 s): reta de até 80 que não faz curva, agarra pelo rosto (6) e arrasta: 16 na parede ou 12 arremessado | **Quebra-defesa** (8 s): 4, 7 e 12; o 2º vence bloqueio, o último joga longe | **Caçada** (13 s): marca até 150 por 7 s, corre 30% mais e vê a presa através das paredes; de novo, a menos de 50: salto de 8 + 13 | **Execução**: ergue pela garganta (8), sobe 56, joga na rua (20) e cai com os dois pés (26), raio 14 |

**Com o pé no chão** (sem voar e a menos de 4 studs do chão) a mesma tecla muda; a Interceptação continua a do céu se houver alguém no ar na mira. Números em `AbilityKit`, subtabela `street` de cada tipo; `AbilityKit.grounded(spec)` junta as duas; `VariantKit.form` escolhe na hora do golpe:

| Golpe do céu | No chão vira | O que faz |
|---|---|---|
| Rompe-céus | **Cravada** | corre até 28 studs, ergue por cima da cabeça e crava na rua: 21, vence bloqueio |
| Queda meteórica | **Carga** | corre com o herói no ombro até 30 studs: 8, e 15 na parede ou 9 no aberto |
| Rasante | **Rasteira** | desliza por baixo de soco e bloqueio, 14, derruba |
| Interceptação | **Captura** | agarra o braço a 24 studs, até no meio do soco (a menos de 15): 22 |
| Agarrão aéreo | carrega **correndo** | 74 de velocidade e sobe parede (58) com ele |
| Caçada, Domínio | rente ao chão | os mesmos golpes, sem decolar |

- **Combo próprio no chão** (`Combat/BrawlData`, clipes em `Combat/BrawlClips`, **gerado** por `node tools/briga_clips.mjs` de `docs/animacoes`): Calvo boxe e chute que joga longe; Prisioneiro lento e pesado, o último enterra; Mascarado quatro chutes rápidos, o último derruba; Invasor cotovelo, joelho e palmas que empurram. **Mesmo dano por segundo para todos** (teste no AirSpec).
- **Agarrões** (`Services/Abilities/Grab`, atributo `Grabbed`): bloqueio não segura; não pega quem está invulnerável, dirigindo ou já preso. Soltar, morrer ou sair da partida desfaz a solda.
- **Todo golpe tem uma espera no fim** (`outro`): é a hora de responder. Errar um agarrão recarrega mais rápido (`missCooldown`).
- **Passivas** (`Combat/Passives`), uma por variante, texto na loja: Adrenalina (Calvo: +4% por acerto, até 28%, some em 4 s sem acertar), Força devastadora (Prisioneiro: quebra 40% mais, buraco 20% maior),
  Instinto predatório (Mascarado: 25% de corrida e 15% de voo por 3 s depois de acertar), Leitura de combate (Invasor: depois de 4 golpes seguidos do mesmo herói em 5 s, sofre 30% menos dele),
  Sem misericórdia (Sinister: 25% mais dano em quem tem menos de 35% da vida).
- **Movimento:** o servidor manda uma "perna" (`Combat/LegRules`: alvo ou ponto, velocidade, tempo) e o cliente do jogador move o próprio corpo por ela; o servidor confere a distância e decide o acerto. Bots usam a mesma conta.

**Sinister** (moveset 1 do dono; 30/12):
- Cada golpe tem forma de chão e de céu, como todos que voam. Combo próprio: garganta, canela, cotovelo e cravada (`BrawlData`). Clipes em `Combat/SinisterClips` (gerado), caminhos de quem é agarrado em `GrabPaths`.
- `PreyController`: só quem marcou vê o contorno da presa e o tempo; quem foi marcado recebe "Você está sendo caçado". Se a presa foge até o fim, a espera é menor.
- **Bots:** marcada a presa e a menos de 46, o salto vem antes de qualquer outro golpe (`BotBrain.cast`); antes ele marcava 6 vezes por luta e quase nunca saltava.
- **Equilíbrio** (simulação, 14 a 16 lutas, ±12 pontos): sozinho ganha de Flare 92%, Magnet e Colorado 100%, Unbreakable 85%, Web-Man 32%; em dupla 0 a 21%; em trio 0%. Para chegar nisso: vida 1000 → 1120, agarrão mais largo (6,8), errar custa .1 s menos, a corrida da Execução dura .95 s. Contra o Web-Man era cerca de 10%. Se ficar forte demais, baixar primeiro a vida.
- **Capa do Sinister:** é a malha original do rig (ele tem a autorização do dono do modelo), só com mais cortes nos mesmos planos para poder dobrar. `tools/sinister_cape.py` → `models/sinister_cape.bin` (7.686 triângulos) e `Combat/SinisterNet`; `builders/sinister_cape.luau` monta a peça `Mantle` com ossos, tag `Cape` e atributo `Net = "SinisterNet"`. Parada é igual à dura; correndo, voando e batendo, esvoaça sem rasgar nem entrar no corpo. **No jogo** (30/12, "coloca a física na capa do sinister"): malha `73853362703374`, enviada uma vez para a conta dele, figura original `133931743944542`. A capa dura ficou guardada em `ServerStorage.OwnerRigs["Sinister cape (hard)"]`. Falta ele ver em jogo.

**Reserva** (`Config/VariantReserve`, sem rig, fora do sorteio e da loja): Eclipse, Warden (Carcereiro), Howl (Uivo), Mirror (Reflexo).
Os golpes delas já têm números no `AbilityKit`.

---

## 8. Combate

Tudo em `Combat/CombatConfig` (números), `CombatRules` (regras puras, usadas dos dois lados) e `CombatService` (servidor decide).
O cliente prevê e mostra na hora; o servidor confirma.

**Soco (M1):** 4 golpes, .32 s entre eles, dano 7/7/7/12. Pausa acima de .9 s recomeça. Depois do 4º, espera .85 s. Alcance 5,2 (servidor
tolera +9 por atraso).
- Golpes 1 a 3 **prendem a vítima** a 3,4 studs na frente; no ar ela fica suspensa.
- 4º golpe de herói: no chão arremessa (62); segurando pulo = gancho para cima (64); num pulo = joga para baixo (82). O das variantes no chão: seção 7.

**No ar** (regras em `Combat/AirRules`, servidor em `Services/Abilities/AirBrawl`, números de cada soco em `BrawlData.Air`):
- O soco **segue o alvo** enquanto ele anda (`FlightController.follow`), um combo só para todos (ombro, joelho, chute) e cada soco leva os dois um pouco adiante. El Colorado tem a versão desajeitada (`AirClumsy`). Sem poeira de chão lá em cima.
- **Três finais:** Espaço = para cima (92), C = para baixo (98, abre a rua se cair em até 1,3 s, dano extra), nada = para a frente (96). Celular e controle: para onde a câmera olha.
- **Perseguir:** esquiva até .5 s depois do final; vai atrás e dá mais um golpe de 60%, uma vez só. Depois do final para baixo, segurar o soco **desce junto**.
- **Recompor:** quem foi arremessado aperta esquiva (de .2 a 1,15 s) e para no ar; recarga 4 s.
- **Troca de golpes:** os dois socam de frente ao mesmo tempo (.2 s): 1,6 s apertando soco, quem aperta mais (até 12) ganha 12 de dano; empate separa os dois. Espera 12 s.
- **Aparar:** bloqueio levantado até .2 s antes do soco: passa por baixo e sai atrás, espera 6 s. Vale também no chão. Giro para o lado corta o soco que persegue.
- **Salto de briga:** quem não voa, no chão, olhando para alguém no ar a até 45 studs, pula e vai até ele; fica no ar enquanto acerta. Espera 6 s.

**Bloqueio:** −80% de dano pela frente, anda a 45%. Guarda de 5 pontos (soco gasta 1, habilidade 2), recupera 1,5/s após 2 s. Quebrou = 1,6 s atordoado.
**Esquiva:** velocidade 72, .22 s, invulnerável .14 s, recarga 1,8 s. No ar para frente vira **Impulso**; para os lados, giro.
**Especial (G):** a carga enche com 380 de dano causado (ou 900 recebido).
**Mira no ar:** o soco persegue o inimigo à frente em até 34 studs; colchetes na tela mostram o alvo (`AimMarker`).
**Corpo arremessado** rápido (> 30) quebra parede e leva 8 de dano extra, uma vez.
**Aliado** não leva dano. **Habilidades longas** são "canais": uma por vez; atordoar, morrer ou acabar a partida fecha.
**Vida média:** variante deve ganhar de um herói sozinho e perder para dois ou três juntos (meta do pedido original).

Tipos de habilidade: `dash`, `area`, `projectile`, `pull`, `shield`, `status`, `bolts`, `beam`, `thrust`, `metalThrow`, `metalBall`, `metalRide`, `skyfall`, `hammer`, `horn`, `antennae`, `surprise`; das variantes: `flurry`, `riposte`, `skybreak`, `supremacy`, `wreck`, `debris`, `meteorfall`, `ruin`, `swoop`, `zigzag`, `snatch`, `hunt`, `feint`, `quake`, `intercept`, `dominion`.
Canal com `fragile = true` (Combo Surpresa) fecha com qualquer golpe levado, motivo `"hurt"`.
O especial multiplica a base (dano 2,2, raio 1,6, alcance 1,4, empurrão 1,3, duração 1,5, atordoar 1,3), **mas um número próprio em `OVERRIDES`
substitui o resultado inteiro**, sem multiplicar.

**Bonecos de treino** no lobby: 1000 de vida, voltam em 3 s, são arremessados e voltam ao lugar. Só levam soco (lobby não tem habilidade).

---

## 9. Voo e movimento

**Andar:** herói 16, variante 15, pulo 50. Empurrando para onde a câmera olha, **corre** a 1,75×. De lado e para trás, anda (`MovementController`).
**Shift lock:** tecla Shift ou botão com o ícone do próprio motor. Substitui o do Roblox.

**Voo** (`FlightController`): dois toques em pular ligam e desligam. Só na partida e só para quem tem `CanFly` (hoje, as variantes). No lobby aparece
"Só dá para voar durante a partida".
- Cruzeiro 52, sobe até 96 após 3 s em linha reta. Arrancada +54. Mergulho +40, subida −14.
- **Impulso:** pico 220 por .35 s, recarga 2,2 s; sopro de ar para trás, linhas de velocidade, câmera abre.
- Para frente o corpo **deita na direção do voo** (até 80° para cima ou baixo) e inclina nas curvas; de lado e para trás **levita em pé** (30).
- Acima de 40 de velocidade atravessa e quebra parede. Servidor interrompe voo acima de 280 por muito tempo.
- Golpe não encerra o voo. Pousa devagar perto do chão.
- Em cima de van ou ônibus o voo guarda mais altura (`RideClear`), para as rodas não entrarem no chão.

---

## 10. Pegar, arremessar e dirigir carros

**T** entra e sai do carro (todo mundo). **V** ergue e arremessa (quem tem força); para quem só dirige (`car = "drive"`), V também entra e sai.

### Erguer (padrão: Ímã e variantes)
A até 16 studs, ergue sobre a cabeça (some a colisão). V de novo ou soco arremessa a 150. Dano 26, empurrão 95, fere e quebra parede por 3 s.
Levar golpe forte (> 40) derruba o carro. Só na partida.

### Dirigir (todos)
Quem voa precisa pousar antes. Com um carro nas mãos não entra em outro.
Carros, táxis, **vans, caminhões e ônibus**. No carro vale até 15 studs em volta; nos grandes, a mesma conta parte da porta da frente. Números em `Config/DriveConfig`; contas puras em `City/DriveRules`. Os itens abaixo são do carro; o que muda nos grandes está em "Veículos grandes".
- Máxima **78**, ré 24, calçada e grama 70%. Para comparar: correr a pé 28, trânsito 46.
- Freio de mão derrapa. Curva fechada devagar, aberta rápido. Carroceria inclina sem mola.
- **Roubar ou achar vazio:** todo carro e táxi do trânsito tem motorista; os do meio-fio estão vazios. O mesmo botão (T) entra nos dois e muda de texto
  ("Roubar o carro" / "Entrar no carro"; no PC a tecla aparece a menos de 9 studs). **Roubo** (`DrivePose.steal/pulled/doorSteal`): pela porta do motorista o ladrão abre,
  puxa o motorista, solta, senta e fecha (2,1 s; o carro responde em 1,62 s, `Enter.stealControl`); o motorista sai tropeçando e corre para a calçada (seção 13). Do lado direito o ladrão
  entra por ali e empurra o motorista pela outra porta. Atributos: `DriveSteal` no personagem, `DoorOut = "steal"` no carro.
- Entrar em carro vazio: .62 s até responder. Sair: T, após .9 s. Um motorista, sem passageiro.
  - **Devagar** (menos de 12 studs/s): abre a porta, põe o pé fora, levanta e fecha (1,25 s). Com .62 s já está de pé e pode andar (a porta
    fecha sozinha). **Andando:** abre e salta pela porta, cai agachado; ele e o carro guardam 70% da velocidade (`DriveConfig.Leave`).
  - Porta tapada: sai pela outra. As duas tapadas: atrás ou em cima, sem animação. R do Fulgor, carro destruído ou tomado: pelo teto, como antes.
  - A raiz vai logo para o lado do carro e só o corpo na tela percorre o caminho, preso ao carro de verdade (`RigAnimator`, `DrivePose.exit/leap`).
    Enquanto isso o jogador não anda, pula nem golpeia (atributo `GettingOut` no Player); a câmera desliza do carro para ele em .55 s.
  - ⚠ Para a física o corpo na tela é de verdade: sólido e pesado dentro do carro por .6 s, ele era cuspido e tombava como num nocaute. Por isso
    `DriveController` (`leaving`) segura a raiz em pé, deixa o corpo sem colisão e sem peso e desliga os estados de tombar até ele estar fora.
- **Fulgor: Q atira ao volante; R ejeta** para cima (`AbilityKit.atWheel`). Os golpes dos outros não funcionam no carro e os botões somem. E, G, soco, bloqueio e esquiva ficam desligados.
- Atropelar: `(vel − 25) × .6`, no máximo 34, a cada 1,2 s por inimigo. Pedestre foge; só variante atropela (seção 13).
- **Lataria 320:** absorve 70% do dano no motorista; fumaça em 35%; em zero explode, joga para fora com 40 de dano e 4 s sem entrar em outro.
  **Batida própria nunca baixa a lataria de 25%**: só inimigo destrói.
- Parede: precisa de 70 de velocidade (força = metade); fica 66% da velocidade.
- Quem ergue carros e aperta V perto de um inimigo dirigindo **toma o carro** e joga o motorista para fora.

**Como funciona por dentro:**
- A casca invisível (Chassis, Cabin, 4 Wheel) é soldada (`DriveWeld`) ao `HumanoidRootPart` do motorista; o cliente dele simula. `DriveController` define
  posição e velocidade a cada quadro (4 raios medem o chão).
- ⚠ **Dirigindo, carro e motorista não têm colisão física.** Antes, o empurrão do motor num raspão parecia movimento impossível e o servidor
  arremessava o motorista. Agora 4 varreduras em caixa (`Blockcast`) deslizam o carro na superfície; quina do para-choque desvia de lado. **Não religar a colisão.**
- O servidor confere a 10 Hz com uma "franquia" de distância (2,5 s guardados). Passou, devolve o carro (`CarBack`); só na 5ª vez seguida tira o motorista.
- Sai do carro quando: T, R, vida zero, lataria zero por inimigo, carro tomado, fim da partida, 5 devoluções seguidas, queda abaixo de Y −30.
- **Diagnóstico:** se alguém for arremessado, o servidor escreve `[DriveService] ... out of the car: <motivo>` no Output. Pedir um print.
- ⚠ O nome `SeatWeld` é do motor e some no pulo: por isso a solda se chama `DriveWeld`.

**Veículos grandes** (`DriveConfig.Kinds`; `DriveConfig.of(tipo)` junta com os números do carro; poses em `DrivePose.of(tipo)`):

| | Carro | Van | Caminhão | Ônibus |
|---|---|---|---|---|
| Máxima / ré | 78 / 24 | 68 / 20 | 58 / 16 | 54 / 14 |
| Lataria | 320 | 430 | 640 | 780 |
| Dano máximo ao atropelar | 34 | 40 | 48 | 48 |
| Peso na batida entre veículos | 1 | 1,7 | 3,2 | 4 |
| Entrar / sair / roubar | 1,1 / 1,25 / 2,1 s | 1,4 / 1,5 / 2,6 s | 1,8 / 1,95 / 2,95 s | 1,75 / 2 / 2,95 s |

- Aceleram menos, viram mais aberto, inclinam mais e a câmera fica mais longe. O mais pesado empurra mais e perde menos (`DriveRules.meet`).
- O **ônibus só tem a porta da frente, do lado direito**: entra, rouba e sai por ali. Van e caminhão usam as duas portas, como o carro; o roubo é pela esquerda.
- Parado ao lado, mas longe da porta: aviso "Vá até a porta da frente para entrar". Os botões dizem o nome do veículo (`DriveConfig.say`).
- Todo veículo em rota tem motorista, que sai quando ele é tomado (`TrafficRules.driven`); os passageiros do ônibus ficam. Só carros ficam vazios no meio-fio.
- Golpe em qualquer parte de um grande dirigido vale no motorista (`CombatService`, `distanceTo`).
- Atributo `CarKind` no personagem: o tipo que dirige ou de onde acabou de sair.
- No cliente o desenho é do `HeavyController`; onde cada peça fica (portas, volante, rodas) é `City/HeavyVisual`, o mesmo da janela do menu de teste. O dirigido é sempre o modelo detalhado.

### Carona no voo (Ímã leva quem não voa)
Números em `Config/LiftConfig`, regras puras em `Combat/LiftRules`, servidor em `LiftService`, cliente em `LiftController`.
- **Oferecer:** Ímã na Montaria, em **carro ou táxi** (sucata, van e ônibus não; a Montaria prefere carro e táxi), com um aliado a até 140 studs: V. A mão
  **fica estendida** até alguém pegar ou ele recolher (V). O aliado recebe um aviso.
- **Aceitar:** T a até **42 studs**, com o carro de 6 abaixo a 45 acima dele e sem parede no meio. Do chão ele é puxado para o alto.
- **Pedir:** T perto de um Ímã voando (até 160) sem mão estendida. O pedido vale 12 s: V do Ímã pega quem pediu, e com a mão já estendida basta chegar perto, sem apertar de novo.
- O aliado corre até o lado do carro (.14 a .85 s), é puxado (1,25 s) e fica atrás do Ímã com a mão nas costas dele. O carro espera parado enquanto isso.
- **Tempo:** sem limite, com ou sem carona.
- **Passageiro:** Q e E funcionam (`AbilityKit.onLift`), R do Fulgor salta para cima (58). Soco, bloqueio, esquiva, G, shift lock e emote não.
- **Soltar:** T ou pular (passageiro) ou V (piloto): aceno, passo até a beira e salto para fora (.5 s). Na hora, sem salto: golpe com empurrão > 40 no passageiro,
  piloto atordoado, sem carro, morto, ou R arremessando o carro (o passageiro sai antes).
- Um por vez. Variantes não dão nem pegam. Esquiva de lado do Ímã com alguém desliza sem girar.
- **Por dentro:** a raiz do passageiro é soldada (`LiftWeld`) à do piloto, sem peso e sem colisão, e o aparelho do piloto move os dois. Solda perdida é refeita.
  As duas poses são calculadas no espaço da raiz do **piloto** (`LiftPose` + `LiftFrames`, de `tools/lift_pose_export.js`, que lê a animação da página),
  então a mão e o teto coincidem mesmo com atraso de rede. O corpo inclina com a aceleração real, sem voltar para o outro lado (nada elástico).
- **Testar sozinho** (menu de teste, bots em "Parado"): de Ímã com um bot Fulgor aliado, ele aceita a mão; de Fulgor ao lado de um bot Ímã aliado, ele monta, oferece e dá uma volta.

**Visual do carro** (`CarModel`, gerado do HTML; `CarVisual`; `CarController`): 4 níveis.

| Nível | Blocos | Quando |
|---|---|---|
| far | 14 | longe |
| mid | ~60 | até 170 studs |
| near | ~310 | perto; interior simples (painel, bancos), para se ver o motorista |
| detail | ~670 | perto no "Máximo", e sempre em carro dirigido ou erguido |

---

## 11. Cidade

`Workspace.City`. Regras em `City/CityLayout`; construção (só modo edição) em `ServerStorage/DevTools/CityBuilder` + `CityKit`.
- **11 × 11 quadras de 250 studs** (rua 28, calçada 6, lote 210). Cerca de 2780 studs, mar a leste. Rua no topo Y .4, calçada Y 1.
- +X é leste, +Z é sul. Quadra (0,0) é a prefeitura.
- Só blocos, sem malha nem textura. Paleta sóbria. Relevo com SurfaceType: liso em parede, Inlet em moldura, Universal em base, Studs em piso, telhado e gramado.
- **Prédios ocos:** laje por andar, pilares, painéis e vidros. Dá para atravessar quebrando os dois lados.
- **Limite: 45,2 mil peças** fora do trem (hoje 45.075). Era 35 mil; ele aprovou subir para trocar as peças da rua. ⚠ **Está quase no teto: tire antes de pôr.** Trem tem limite próprio de 3 mil.

| Região (id) | Quadras | Marco |
|---|---|---|
| Praça da Prefeitura (Praca) | 1 | Prefeitura com colunata |
| Centro | 11 | Torres gêmeas com passarela |
| Zona Comercial (Comercial) | 17 | Galeria Central |
| Avenida dos Hotéis (Hoteis) | 11 | Grande Hotel |
| Hospital | 4 | Hospital com heliponto |
| Escola | 4 | Escola com quadra |
| Parque do Lago (Parque) | 8 | Lago com coreto |
| Bairro Residencial (Casas) | 33 | Prédios de tijolo |
| Zona Industrial (Industrial) | 17 | Fábrica com chaminés |
| Porto | 14 | Guindastes do cais |
| Cemitério (Cemiterio) | 1 | Capela |

Refazer do zero, uma chamada por `run_luau`: `buildGround`, `buildStreets`, `buildIntersectionsRow(-6..5)`, `buildBlock(i,j)` de cada quadra, `buildStreetWear("NS"/"EW")`, `buildMatchSpawns`.
Tags: Breakable, StreetProp, WindowGlass, NightLight, TrafficLight, RescueSpot, HeroOnlyPrompt, Civilian, CargoBox (contêiner).

### Peças da rua detalhadas
Poste, semáforo, ponto de ônibus, banca, banco, lixeira, hidrante, placa, árvore e contêiner. Modelos aprovados em HTML (`ui/mockups/props/`), em dois níveis: **detalhado** (46 a 307 blocos) e **leve** (4 a 38, feito à mão em `longe.js`).
- **O modelo leve É a peça do mapa** (aparece no editor e de longe): colide, quebra e tem a luz. `CityKit.skin` troca a peça simples por ele e guarda tipo, lugar, tamanho, cor e nome em atributos `Prop*`. Só o que começa abaixo de 5 studs é sólido. O contêiner continua um bloco só no mapa.
- **De perto, cada cliente cobre com o detalhado** (`StreetPropController`) e deixa a do mapa invisível só para si. Quebrou no servidor, o detalhado some junto. Distância e quantidade em `Config/StreetConfig`: Alto 80 studs e 16; Médio 60 e 8; automático cansado 34 e 3; Baixo nenhuma.
- Nomes que outros sistemas procuram: `Head` (lâmpada do poste, com `NightLight` e `Wire`), `ns.red`/`ew.green`... (lâmpadas do semáforo, `TrafficController`).
- ⚠ Ele já reclamou que "o mapa não mudou nada" quando a novidade só aparecia no cliente, de perto. **O que é do mapa tem de aparecer no editor.**
- `City/PropRules` lê os atributos (ou a peça simples, antes da troca) (tipo, lugar, frente, tamanho, cor, nome da rua). `City/BlockVisual` monta, pinta e acende os blocos. Contêineres têm a tag `CargoBox`.
- Semáforo acende a cor certa dos dois lados e o sinal de pedestre; poste, ponto e banca acendem à noite.
- Mudar um modelo: editar `ui/mockups/props/*.js`, `node tools/props_export.js`, que escreve `City/PropModel` e `City/HeavyModel`. ⚠ Filtrar o modelo de perto por tamanho de bloco abre buracos: use `longe.js`.
- ⚠ O lugar usa streaming: um bloco da peça simples pode chegar depois dos outros (o controlador confere de novo).

---

## 12. Destruição, fogo e desabamento

`DestructionService` (servidor), `City/Carve` (contas), números em `CityConfig.Destruction` e `Building`. Visual: `DebrisController`, `BuildingFxController`.
- **Tudo quebra** onde foi atingido (vidro, painel, parede, laje, coluna, telhado, móvel), menos chão, rua, carros e pessoas. O buraco segue o caminho do corpo; mais rápido, maior.
- Força mínima: vidro 10, objeto de rua 15, parede e painel 35. Força ≥ 30 também empurra carros do trânsito.
- Cada prédio é medido por andar de 12 studs: abaixo de **78%** de pé = crítico (fumaça, 70% de chance de fogo); abaixo de **58%** o andar cede e **tudo acima desaba**, deixando tocos e 16 blocos de entulho.
- **Fogo:** 50 s, come um pedaço a cada 2,5 s, no máximo 3 prédios ao mesmo tempo; pode derrubar o prédio.
- Prédio que cai causa 120 nos inimigos de quem derrubou (vale também para um bot; créditos, só para jogador).
- **Contra lag:** 3 ms de cortes por quadro (o resto entra na fila), 90 peças removidas por quadro, mensagens a cada .1 s, 2600 pedaços soltos no máximo, destroços só no cliente (120 PC, 50 celular).
- O estrago fica até o fim da partida e volta sozinho.
- **Golpes das variantes** quebram pela força `destroy` do `AbilityKit` (35 a 65; `breakRadius` separa o raio que quebra do que fere), 40% mais com o Prisioneiro. `topple = 55` na Cidade em ruínas chama `DestructionService.demolish` no prédio mais perto.
- API: `impact(pos, raio, força, quem)`, `sweep(de, até, raio, força, quem)`, `pickBuildings`, `uproot`, `heap`, `resetAll`.

---

## 13. Trânsito, pedestres, resgate, notícias

**Trânsito:** 12 rotas fechadas com 50 veículos: 24 carros, 7 táxis, 5 vans, 8 caminhões, 6 ônibus (`mix` de cada rota em `CityLayout.Routes`). A posição vem do relógio do servidor (`TrafficRules`), então não gasta rede. O cliente só desenha a até 700 studs.
Semáforo de 28 s: norte-sul verde 0 a 12, leste-oeste 14 a 26. Ao ser pego ou batido, o servidor troca por um carro físico (`take`), no máximo 12, por 25 s; quem está em uso não é reciclado.

**Curva** (29/12): a rota é uma linha com cantos redondos (raio 10 à direita, 21 à esquerda). `PACE` diz quanto cada tipo acelera, freia e a que velocidade faz curva; ônibus e caminhão abrem antes de virar à direita (`SWING`). `TrafficRules.place` põe os dois eixos na faixa;
`TrafficRules.pace` dá velocidade e freio, e o `TrafficController` usa isso para virar as rodas, inclinar a carroceria, baixar a frente e acender o freio. ⚠ Duas rotas na mesma faixa param no mesmo sinal, uma dentro da outra: por isso Commerce, WestSide e EastCross mudaram; ao mexer numa rota, rodar o `CitySpec`.

**Van, caminhão e ônibus:** o servidor só tem o casco invisível (`VehicleKit`); `HeavyController` desenha, leve de longe e detalhado de perto (van 596, caminhão 704, ônibus 884 blocos), com rodas que giram e viram, faróis, luz de freio e luz de dentro à noite.
O detalhado segue os ajustes de carro (`carDetail`, `carDistance` × 1,35); no máximo 3 vans, 2 caminhões e 2 ônibus detalhados de uma vez (1 de cada no celular). Podem ser erguidos, jogados, **dirigidos e roubados** (seção 10).

**Pontos de ônibus:** 11, em `TrafficRules.busStops`: abertos para a rua, na calçada do lado em que o ônibus passa. Quatro ficam onde uma rota termina a volta: ali o ônibus espera encostado. Nos outros ele passa sem parar. O construtor usa a mesma lista, e os pedestres desviam por trás (`PedRules`).

**Passageiros do ônibus** (`City/Riders`, puro): número **sorteado de 0 a 22 a cada volta** da rota (19 sentados, 3 em pé quando lota), igual para todos os jogadores sem gastar rede. Trocam no fim da volta, com o ônibus parado. Uns olham a janela, outros o celular. Van, caminhão e ônibus têm motorista.
Se alguém dirige, ergue ou joga o ônibus, os passageiros continuam dentro; o motorista sai. Só aparecem no modelo detalhado.

**Carros vazios:** 560 parados no meio-fio (`TrafficRules.parked`), sempre os mesmos em toda máquina, só nas faixas que nenhuma rota usa, longe das esquinas. Não são peças do mapa: o
cliente desenha os que estão a até 320 studs (200 no celular), um pouco por quadro. Pegar, erguer, bater e dirigir funcionam igual aos do trânsito.

**Motoristas:** desenhados pelo cliente nos carros próximos (níveis near e detail), com as mãos no volante. São os mesmos para o mesmo carro. Quando o servidor tira o carro do
trânsito (roubo, erguer, batida, explosão), o carro leva `DriverAt` e `TakenAt`, e o `PedestrianService` faz a mesma pessoa descer, reclamar e correr até a calçada; variante pode matá-la.

**Pedestres:** 28 por quarteirão, **os mesmos na tela de todos**. Dez pessoas (`PedModel`, da página `pedestre.js`) em quatro conjuntos de cores.
- **Onde estão** (`PedRules`, puro): cada um tem uma volta própria, com paradas (celular, vitrine, olhar, conversar), duplas de amigos e travessia só no vermelho dos carros, nunca na faixa onde carros entram virando; a posição sai do relógio do servidor, sem rede, como no trânsito.
- **Cabeça própria** (`Rules/PedMind`, puro; servidor): só quem percebe perigo ou está ferido tem um plano (no máximo 130 na cidade, uma ideia a cada 0,5 s). `trait`: coragem, bondade, se filma, passo e reflexo, sempre os mesmos para a mesma pessoa.
  Medo a menos de 74 studs de uma variante ou de um barulho de luta: susto, corrida, esconderijo (`City/PedPaths`: carro parado, banca, ponto, árvore, lixeira, banco, esquina). Se a variante anda, rodeia o esconderijo agachado. Depois de 4 a 13 s de calma espia, olha e volta. Os corajosos olham ou filmam de longe (58 a 125).
- **Ossos:** vida 80 a 125. Soco vale ~42, golpe em área 74, carro arremessado 100 (`harm` em `PedHits`, ±25%). Quem sobrevive cai com ossos quebrados (`PedRules.BONES`: LeftArm 1, RightArm 2, LeftLeg 4, RightLeg 8, Ribs 16, Head 32).
  Cabeça: desmaia mais tempo. Perna: manca ou se arrasta até a parede e fica sentada. Braço ou costela: levanta e segue com o osso quebrado. Alguém bondoso a até 55 studs vem, ajoelha e liga. O ferido que ninguém vê some depois de 150 s. Queda de mais de 12 studs mata.
  A queda desvia de banco, banca, carro, parede e de outro ferido (`PedestrianService.landing`).
- **Para a mecânica futura do dono:** `PedestrianService.hurt()` (lista `{id, pos, bones, health, walks, since}`), `injury(id)`, `onHurt(fn)`, `heal(id)` (levanta curado). Nada no jogo usa ainda.
- **Rede:** só vai o plano de quem mudou, em `buffer` (`PedRules.pack`), pelo `PedEvent`; cada máquina desenha igual. Quem entra no meio recebe tudo de uma vez. Partida nova = rua inteira.
- **Desenho** (`PedestrianController`): os 90 mais próximos no PC e 36 no celular (o celular vê menos gente, nunca gente diferente). De perto (48 studs), até 14 (5 no celular) com 60 a 75 peças; os outros com 13 a 18.
  Os distantes, parados ou fora da vista se mexem em menos quadros.
- **Movimento** (`PedKit`): andar, correr, parado, celular e queda da página; o pé que apoia não escorrega. Troca de movimento em 0,24 s.
- **Variantes podem matá-los; heróis nunca.** `PedHits` transforma os efeitos de golpe (CombatFx) em áreas: soco, golpe em área, investida, puxão, tiro
  onde chega, carro arremessado; voar baixo a mais de 55 ou atropelar a mais de 18 também. Quem morre cai e some em ~3 s; depois de 45 s, sem jogador a 110 studs, outra pessoa toma o lugar. Sem sangue e sem créditos.

**Resgate:** civil preso num telhado a cada 45 a 75 s, no máximo 2, some em 60 s. Herói segura o botão 1 s a até 10 studs: **+10 créditos**.
Ele fica em cima da laje, acenando com os dois braços. **Variante pode matá-lo** (mesmos golpes dos pedestres): é atirado, cai até a rua se passar da borda, o botão some e ninguém ganha nada.

**Notícias** (`NewsService`): avisos curtos com a **região**, nunca o ponto exato, no mínimo 12 s entre eles. Tipos: Destruction, Collapse, Fire, Fight, Danger, Reveal, Rescue. Faixa para heróis e espectadores, **não para variantes**. Variante parada 45 s tem a região revelada. Ex.: "Centro: variante destruindo um prédio."
**Minimapa** com as 11 regiões, amplia ao toque, região em alerta pisca 20 s.

---

## 14. Luz e gráficos

`LightingService` sorteia por partida: Dia 45%, fim de tarde 30%, noite 25% (`CityConfig.Lighting.Presets` tem cada valor). Estilo Soft, névoa ao longe, saturação levemente baixa, Bloom fraco.
À noite, 36% das janelas e os postes acendem (`NightController`). ⚠ Neon satura: manter cores de janela acinzentadas.
`buildStreetWear`: marcas de pneu, remendos e bueiros no asfalto.
**Ajuste Gráficos** (`Util/Quality`, `QualityController`): Leve desliga sombras, raios de sol e Bloom e corta partículas, destroços e pedestres; Bonito deixa tudo; Automático começa em Médio no celular e cai para Leve depois de 12 s abaixo de 26 quadros por segundo.

**Configurações gráficas avançadas** (botão creme no topo de Ajustes; pedido dele). A tela escurece e um boneco de testes de herói sobe num elevador; cinco placas num poste mexem no perfil, e ele reage a cada uma e a cada toque (cabeça, tronco, braços, pernas, costas, toques demais); arrastar o gira. É a única tela cheia de ajustes: as outras são janelas.

| Placa (chave) | Valores | O que muda no jogo |
|---|---|---|
| Capas (`capeQuality`) | Simple, Normal, Detailed | Simples: capa parada, como a antiga. Detalhada: dobras finas (só código, mesma malha) e mais capas balançando de uma vez |
| Distância do detalhe (`carDistance`) | 20 a 160, padrão 60 | até onde carros e peças da rua usam o modelo completo |
| Distância de desenho (`drawDistance`) | 100 a 700, padrão 700 (igual a antes) | **só carros e pessoas**, nunca o mapa: `TrafficController` (trânsito até 700, estacionados até 320, 200 no celular) e `PedestrianController` (até 250) param antes se o valor for menor. No menu, uma placa sobre a avenida marca onde eles acabam |
| Sombras (`shadows`) | ligadas, desligadas | sombras do sol; em Gráficos Leve ficam desligadas de qualquer jeito, e a tela avisa |
| Partículas (`particles`) | Low, Medium, High | parte da poeira, faíscas e destroços: 35%, 60%, 100% (`Quality.dust`) |

Peças: `Config/GraphicsConfig` (placas, textos, peso), `Lobby/GraphicsShow` (palco e o que ele faz), `Lobby/DummyBody` (corpo, rosto, capa), `Lobby/DummyPlayer` + `Lobby/DummyClips` (gestos), `Lobby/GraphicsRoad` (avenida com os modelos de verdade, montada aos poucos), `Ui/GraphicsPost` (placas), `GraphicsController` (tela, luz, câmera, dedos, saída). `DummyClips` é **gerado**: `docs/animacoes/graficos_boneco.js` → `node tools/export_dummy.mjs`. O palco fica 1400 studs acima da cidade e some ao sair; o corpo do jogador fica onde estava, sem andar. Outra cena que tome a tela (trem, sorteio, resultado) fecha esta.

---

## 15. Lobby e trem

**`Workspace.Lobby`, "Estação Central"**, em (0, 60, 2000), fora do mapa. Feito por `builders/lobby.luau`. Salão de trem fechado: painel de partidas (telão), pódios, relógio, placar, plataforma com túneis, café, entrada da loja (enfeite: a loja abre pelo botão), sala de treino com bonecos.
Lá o jogador usa o próprio avatar em corpo R6, sem voo, sem habilidade, sem pegar carro.

**Trem:** 2 vagões voxel, ~2.800 peças. Modelo no HTML → `tools/train_export.js` → `builders/train/train.json` → `tools/train_build.py`. O servidor nunca o move; cada cliente o anima por `Lobby/TrainTimeline`:

| Segundo | Evento |
|---|---|
| 1 a 8 | chega freando |
| 8,3 a 9,1 | abre as portas |
| 9 a 12 | câmera entra em linha reta na porta do jogador; escurece a partir de 11,2 |
| 12,6 a 15,4 | cartão "Partida" sobre o preto |
| 16 | teletransporte |
| 16 a 24 | fecha e vai embora |

Portas A1 a A3 para heróis, B1 a B3 para variantes (`TrainDoor`). O trem **não fica parado na estação** no resto do tempo.

---

## 16. Interface e textos

Estilo **"placas de estação esmaltadas"** (`Ui/Theme`; mudar lá e refazer os builders muda tudo): esmalte `#232d2a`, creme `#e6e0d2`, latão `#ceaa60` só para números vivos e a ação principal, azul de herói (52,104,170), vermelho de variante (172,44,48). Fonte Roboto Condensed, cantos de 2 px, borda inferior escura de 3 px.
Nada de vidro translúcido, contorno fino ou rótulo em maiúsculas. Frases normais, curtas, sem gritar.
Animações em `Ui/Motion` (respeita redução de movimento). O único brilho em laço é o do especial pronto.

| Tela | Feita por | Controlada por |
|---|---|---|
| HUD, Transition, TouchControls, ShiftLock, AimMarker | `builders/hud.luau` | HudController, CityHudController, TouchController, TrainController |
| EmoteWheel e o botão dela (`ShiftLock.Holder.EmoteToggle`) | `builders/hud.luau` | EmoteController |
| Settings | `builders/menus.luau` | SettingsController |
| Shop, Draw, Entrance, Result, Tips, Graphics | montadas na hora com `Ui/Kit` | ShopController, DrawController, EntranceController, ResultController, TipsController, GraphicsController |
| AdminMenu (ReplicatedStorage) | `builders/adminmenu.luau` | DebugController |

HUD do lobby: estado da partida, créditos, botões Loja / Inventário / Ajustes, última partida. HUD da partida: times e tempo, minimapa, vida, vidas, carga, 4 golpes, calor (Fulgor), velocidade e lataria (dirigindo), respawn, avisos.
No celular o HUD se rearruma (`TOUCH_LAYOUT`) e aparecem direcional e botões; os botões do carro ficam na beira de cima, ao lado do placar: "Entrar no carro" / "Sair do carro" no mesmo lugar e "Pegar carro" / "Arremessar" ao lado (`TouchController.carSpots`). Eles só valem com um toque de verdade: dedo que arrasta mais de 14 px ou demora mais de 0,7 s não aperta (`bindTap`). Notícia e shift lock ficam abaixo dessa fileira.
**Janelas:** loja, inventário e ajustes deixam o jogo à vista em volta e começam abaixo dos botões do Roblox (52 px ou mais): `ShopController.window`, `SettingsController.layout`. Ajustes tem duas colunas, ou uma na tela estreita, e rola se faltar altura; no topo, o botão das configurações gráficas avançadas (seção 14). O menu de teste encolhe no celular em pé.
**Telas que se constroem sozinhas** (`Ui/Kit`): três palcos, PC 1280×720, celular deitado 844×390 e em pé 390×844; `Kit.view` escolhe e escala sem esticar, e tudo fica fora do recorte da câmera do celular. `Ui/Cover.set(motivo, ligado)` esconde HUD, toque, shift lock e menu de teste (atributo `Covered`); some só quando nenhum motivo sobra. Vigiadas por `ScreenSpec` em 6 tamanhos.
**Sorteio:** a fita com as 5 variantes freia sozinha em 3,4 s e para na sorteada; depois nome, vida e golpes. Acaba em 8 s, antes da câmera do trem (9 s).
**Fim de partida:** vencedores ao vivo na avenida (`Lobby/ResultSet`), três destaques (só do que alguém fez), "Você ganhou" linha a linha, tabela com a própria linha em creme. Só para quem jogou; o trânsito some perto da cena (atributo `ResultScene` do Workspace, só no cliente).
**Dicas:** 4 (3 para quem não dirige), uma por vez, com anel no botão de verdade, na primeira partida depois da entrada. Guardadas em `tutorialDone`. "Rever" em Ajustes.
**Roleta de emotes:** relógio de estação: mostrador redondo no meio, ponteiro de latão, 8 placas em volta (raio 176). Abre por cima do jogo, no lobby e na partida; solta o mouse mesmo com shift lock (`MovementController.freeMouse`).
Layout de projeto 1280×720; escala `Fit` no HUD e `TouchFit` no toque.

**Som** (`Config/SoundData`, `Audio/SoundRules`, `Audio/SoundKit`, `SoundController`): áudios públicos das bibliotecas oficiais do Roblox (ProSoundEffects e APM), tocados só no cliente. Música do saguão, da luta e do último minuto; cidade de dia e de noite; socos, golpes, vidro, desabamento, fogo, motor, trem, interface. Passos e pulos: `RbxCharacterSounds.client`. Cada som tem distância, limite de vozes e tom sorteado.

---

## 17. Loja, inventário, skins, dinheiro

**Créditos** (`EconomyConfig`; só `EconomyService` mexe): participar 50, vencer 150, eliminar 60, assistência 30, salvar civil 10, destruição como variante até 120 por partida. Começa com 0.
**Loja** (só no lobby), uma janela com o saguão atrás: à esquerda o personagem 3D na sala do alfaiate (`Lobby/ShopSet`), respirando; vira com o dedo ou o mouse e aproxima com dois dedos, roda ou + e − (até 2,1×). Vida, 4 golpes (toque explica; no celular, botão "Golpes" abre a lista, que rola) e, nas variantes, a passiva e um botão de ação. Abas Heróis, Variantes (sem comprar) e Emotes. **Botão "Skins"** entre "Golpes" e equipar/comprar (no PC, embaixo dos golpes e à esquerda do equipar): a direita passa a mostrar as skins daquele personagem (Padrão, Yourself, outras que houver), com "Voltar". **Inventário:** a mesma janela só com o que a pessoa tem; abre também na partida. Fecha sozinha quando sai o sorteio, no trem e quando a partida começa.
Servidor (`ShopService.check`): recusa sem saldo, item já comprado, skin sem o herói, compra durante a partida. Confirmação com preço e saldo final.
**Emotes** (`Config/EmoteData`): aba na loja e no inventário. Boneco parado na pose da dança; só dança ao tocar em "Ver a dança". "Pôr na roleta" usa o primeiro dos 8 lugares vazios, "Tirar da roleta" solta. Hoje há 3. Dois com nomes dados por ele: "BirdBrain" (id `HandOnChin`, não mudar: está salvo nos perfis; dança de @tigerterritory) e "Konton Boogie" (`KontonBoogie`; @hiroskar64 e @marilumique). O terceiro é "Edit" (`Edit`; edição de @world__103), nome escolhido por mim: trocar em `name`, nunca no id. `show = "edit"` liga a câmera e os cenários; `soundSpeed` é a velocidade da música. Grátis (preço 0 = de todo mundo e já vem na roleta; quem já jogava recebe o novo no primeiro lugar vazio, uma vez só). As danças têm autor (crédito na tela): não vender.
Loja de graça e "Pegar tudo" são do menu de teste (seção 21).
**Robux** (desligado): `RobuxConfig.Enabled = false`, 3 pacotes de créditos com ID 0. `RobuxService.apply` não entrega a mesma compra duas vezes (`purchaseIds` no perfil) e só confirma depois de salvar.
Os 5 heróis são grátis; à venda, as 10 skins Yourself, a **Miles** do Web-Man (rig dele, em `HeroRigs.WebManMiles`, feito por `builders/miles.luau`; Lendária, 4000; animada a 12 quadros com borrões, seção 19; o original dele está guardado em `ServerStorage.OwnerRigs`), a **Charlie** do Ímã (rig dele "Magnet charlie", em `HeroRigs.MagnetCharlie`; Rara, 1500) e a **Pim** do Fulgor (rig dele "Pim Flare", em `HeroRigs.PimFlare`; Rara, 1500; ele pediu baixinha e cabeçuda: corpo 60%, cabeça 130%; os lasers saem dos olhos do Pim; corpos próprios ficam na tabela `RIGS` de `SkinData`) e a **Prison Bean Hair** do Prisioneiro (`ButcherPrisonBean`, Rara, 1500; rig `VariantRigs.PrisonBean`: o corpo do Prisioneiro com a cabeça que ele modelou, careca com um fio de cabelo, como item `PrisonBeanHair` preso no lugar da antiga; de 185 mil para 17 mil triângulos, 1 malha e 1 textura enviadas em 24/12 com o sim dele; arquivo em `models/prison_bean_hair.glb`; o risco no teto da van é a antena dela, não o cabelo). Nome de skin comprido no celular em pé esconde a etiqueta "Skin de".
**Mystic Bê** (skin só dos ADMs, em todos os personagens (9): `MysticBe_<Id>`, tabela `ADMIN` de `SkinData`, `admin = true`, preço 0). Personagem criado por ele: um **rato com cabeça humana**, baixinho, **sem rabo** (ele corrigiu; não chamar de outra coisa). Quem está em `AdminRules.isAdmin` já tem, sem comprar: o dono e `hcccfbiifb` (`AdminRules.Names`). **Toda skin nova com `admin = true` já é dos dois**, sem mexer em mais nada; ninguém compra, a loja grátis e o "Pegar tudo" não dão, os outros nem veem na loja, e quem deixa de ser ADM para de vestir (`ProfileService.wearable`). No menu de teste, só os ADMs põem a skin em bots. Os outros jogadores veem o ADM com ela normalmente.
Corpo: `HeroRigs.MysticBe`, 6 malhas (`BeeHead`, `BeeTorso`...) presas aos membros como `Costume`, com os blocos do R6 invisíveis (`CharacterBuilder.wear` copia a transparência do molde). Cortado do .glb dele por membro, de ~290 mil para 22 mil triângulos, cores em 2 texturas; arquivo pronto em `models/mystic_be.glb`. Malhas e texturas são assets da conta dele (enviados em 24/12 por `AssetService:CreateAssetAsync` no Rustudio, que funciona sem chave de API): ⚠ se o jogo for publicado em um **grupo**, dar permissão de uso ou reenviar (vale também para a Prison Bean Hair).
**Skins:** preços Comum 600, Rara 1500, Especial 2500, Lendária 4000. Não mudam força. Cada skin nova precisa ser um rig inteiro.
**Yourself** (`avatar = true`, Especial, 2500, uma por personagem): quando o avatar carrega no corpo do saguão, o servidor guarda uma cópia sem scripts em `ReplicatedStorage.Avatars` (`CharacterBuilder.keepAvatar`, nome `Avatar_<id>`; some quando a pessoa sai). `CharacterBuilder.rigOf(dados, skin, id do jogador)` escolhe o rig em todo lugar: partida, loja, sorteio, entrada, fim de partida, menu de teste (boneco "você"). Golpes, vida e cor dos efeitos continuam do personagem. Se o Roblox não entregar o avatar, fica o corpo simples do saguão.

---

## 18. Perfil salvo e ajustes

`ProfileService` + `Rules/ProfileSchema` (versão 1) + `Rules/ProfileStore`. DataStore `HvV_Profiles_v1`, trava de sessão de 300 s, salvamento a cada 60 s e ao fechar.
O nome fica em `ProfileService`; trocar para `_v2` no lançamento faz todos começarem do zero.
Se o DataStore falhar: perfil temporário, aviso na tela, **nada é gravado**.
Guarda: créditos, heróis e skins comprados, equipados, emotes (`ownedEmotes`, `emoteWheel` com 8 lugares), estatísticas (partidas, vitórias, eliminações, assistências, vezes variante, última foi variante, créditos ganhos), ajustes, tutorial.

| Ajuste (chave) | Opções | Funciona? |
|---|---|---|
| Música (musicVolume) | 0 a 100% | sim (e a do emote, quando ela tiver ID) |
| Efeitos sonoros (sfxVolume) | 0 a 100% | sim |
| Tremor da câmera (cameraShake) | 0 a 100% | sim |
| Sensibilidade do mouse (sensitivity) | 0,2 a 3 | ⚠ depende do motor |
| Controles de toque (touchControls) | Automático, Ligados, Desligados | sim |
| Gráficos (quality) | Automático, Leve, Bonito | sim (seção 14) |
| Detalhe dos carros (carDetail) | Automático (celular Médio, PC Máximo), Leve, Médio, Máximo | sim |
| capeQuality, carDistance, drawDistance, shadows, particles | na tela de gráficos avançados (seção 14) | sim |
| Menos clarões na tela (reduceFlashes) | liga/desliga | sim |

---

## 19. Animação R6

**Corpo de outro tamanho:** o rig já fica encolhido em `HeroRigs`, com atributos `BodyScale` (corpo), `CarryDrop` (quanto mais baixo ergue um carro), `Stature` (altura visível, para a câmera da loja) e `Eyes` na cabeça (olho direito). `CharacterBuilder.proportion` acerta membros e juntas; `ClipPlayer.fit` encolhe a pose em direção ao chão, ou ao banco/teto quando a pose é feita em volta de um carro, e deixa os braços alcançarem a maçaneta e o volante. A raiz (área de acerto) não muda: skin não dá vantagem. `HipHeight` compensa as pernas curtas e `keepLevel` (CharacterService) corrige uma vez se a engine contar diferente.

Tudo por código, sem ID de animação: `RigAnimator` escreve o **C0** dos Motor6D a partir de poses.
- `Combat/Clips` é **gerado**: editar `docs/animacoes/clips.js` (página aprovada) → `node tools/export_clips.mjs` → enviar. Não editar à mão.
- `ClipPlayer` interpola com cúbica monótona (contínua, nunca passa da pose: por isso não fica elástico). `Poses` diz qual clipe cada golpe usa.
- Camadas: base (parado, andar, correr, pulo, queda, levitar, voar) < estado (canal, erguer carro, bloqueio, golpeado, arremessado) < ação (socos, esquiva, golpes). Troca sempre por transição.
- As pernas continuam andando sob os socos; clipes em `Poses.FULL_BODY` tomam as pernas.
- Clipes: parado, andar, correr, pulo, queda, levitar, voar, voo_lado, impulso, soco1 a 3, chute, gancho, martelo, bloquear, guarda, guarda_quebrada, golpeado, golpe_forte, nocaute, dash_frente/tras/esq/dir, investida, deslizar, pancada_chao, apontar, puxar, poder, carregar, entrada (queda das variantes, tempo fixo), laser_rajada/raio/propulsao/cego, ima_segurar/lancar/bola/arremesso/surf/predios.
- **Jeito próprio** (`Poses.STYLE`, pelo atributo `CharacterId`): parado, andar, correr, golpeado, arremessado, vitória e derrota só daquele personagem. Hoje o El Colorado inteiro e o Unbreakable (parado e vitória); vale também para a loja e o fim de partida. `clumsy` = o peito atrasa e os braços abrem ao virar de repente (`lurched`).
- `Combat/ColoradoClips`: 20 clipes escritos à mão no formato de `Clips` (**não** é gerado; pode editar). `RigAnimator.doing(corpo)` diz o clipe e o quadro: é assim que a marreta e a buzina entram e saem das mãos. Os 12 clipes do buff ficam em `Combat/ColoradoMoveClips`, esse sim **gerado** de `docs/animacoes/colorado.js` por `node tools/colorado_clips.mjs`.
- `Combat/VariantClips`: os clipes dos golpes novos das variantes (`calvo_*`, `prisioneiro_*`, `mascarado_*`, `invasor_*`, `variante_*` comuns e `agarrado`, de quem está preso), também à mão. `VariantController` põe o bloco de rua nas mãos do Prisioneiro, move o corpo e mostra a sombra da queda.
- **Como os golpes refeitos são escritos** (30/12): as poses-chave em `docs/animacoes/golpe.js` (peito `trunk`, olhar, punhos e cotovelos **no espaço do corpo**, solas na rua; `air`/`under` no ar, `other` espelha) e o movimento em `docs/animacoes/fluxo.js`: braços andam como pontos vistos do peito (arco), toda curva é alisada duas vezes (sem canto na velocidade), partes com atraso, pé que muda de lugar é levantado, e `calm` espalha qualquer giro acima de 26° por quadro. `chain(CLIPS, chaves, golpes)` escreve **um combo inteiro como um movimento só** e corta em clipes (o corte cai 11 quadros depois do impacto, onde o jogo começa o próximo; quem para ali volta para a guarda de onde está): usado nos três combos do chão, no combo aéreo do Web-Man e no Quebra-defesa. `move` faz qualquer outro clipe e passa sozinho do alvo. Os impactos ficam exatos. Arquivos: `unbreakable_m1.js`, `unbreakable_clips.js`, `webman_m1.js`, `webman_clips.js`, `sinister_m1.js`, `sinister_clips.js`; os antigos em `docs/animacoes/antes/`.
  Cuidados: sola perto demais do quadril num passo agachado faz a perna virar de lado num quadro; antebraço que aponta para a frente numa pose e para trás na outra dá meia-volta. Foto não mostra: medir o salto de cada membro entre quadros (até ~2 studs por quadro² é ritmo de golpe).
  **Estalo** (30/12, "acho que as animações estão suaves demais"): `snap` em `fluxo.js` muda só **quando** ele passa por cada ponto, não por onde: segura a carga até 3 quadros antes, dispara, passa do alvo 1,5 quadro depois, anda devagar até ~5 quadros depois (nunca parado) e corre para emendar no próximo. No golpe o limite sobe de 26° para 40° por quadro (`STRIKE`). Golpe solto: `move` escolhe sozinho a maior força (1 a 0) que não passa de 44° nem de 1 stud de perna por quadro; `sharp` num clipe põe um teto menor. Ponta do punho no impacto: de ~0,9 para 1,4 a 1,9 stud por quadro. Mais ou menos impacto em tudo: os números de `snap`.
  No `RigAnimator`, golpe que emenda em golpe continua a velocidade que o corpo tinha (`past`); antes repetia um quadro parado a cada emenda.
  **Da página para o jogo:** `node tools/{unbreakable,webman,sinister}_clips.mjs` escreve os `*Clips.luau`. `tools/clip_pack.mjs` tira as chaves que a curva do jogo já faz sozinha (tolerância .8° e .012 stud), grava na forma curta que `Combat/ClipRows` lê, e divide em dois módulos quando passa de 185 mil letras (limite de um script: 200 mil). Hoje: Unbreakable 134 mil, Sinister 143 mil, Web-Man 184 + 95 mil (`WebManClips2`, lido pelo primeiro). Diferença entre página e jogo: até 1,5° e .013 stud em 123 clipes.
  No jogo, em combo, giro máximo de um membro por quadro antes → agora: Unbreakable 45° → 27°, Web-Man 66° → 40° (a cabeça, 47°; no ar 46° → 32°), Sinister 152° → 41°. O `VariantSpec` guarda isso (8 a 42°).
- **Emotes:** `docs/animacoes/danca.js` e `konton.js` (páginas `danca.html`, `konton.html`; lista `DANCES` do exportador) → `node tools/export_dance.mjs` → `Combat/EmoteFrames` (gerado) → `EmotePose.at(clipe, segundos)`. Corpo inteiro, repetem sem tranco.
  BirdBrain: 31,5 s, 160 batidas por minuto, blocado a olho dos 356 desenhos do vídeo (12 por segundo). É a camada mais fraca do `RigAnimator`: só no chão e quase parado; o tempo vem de `EmoteAt`, então todos veem o mesmo passo.
  `EmoteService` começa (dono, livre, no chão, devagar) e encerra (andou 2 studs, apanhou, lutou, voou, pulou). `EmoteSound` toca a música no corpo, no tempo da dança; recomeça junto com ela.
  As contas de pose são de `docs/animacoes/emote.js` (as duas danças usam); a página é `pagina.js` + `pagina.css`; cada dança é só a tabela de poses (`danca.js`, `konton.js`).
- **Konton Boogie** (`konton.js`), no jogo: 25,3 s em laço, 13 partes, 94,9 batidas por minuto, contada em oitavos de batida (320 por volta).
- **Emote da edit** (`edit.js` + `edit_cena.js` + `elenco.js`), no jogo desde 26/12: 12,8 s em laço (28 batidas de 0,4577 s), 31 tomadas. `SHOTS`/`placeAt` = câmera de quem dança (volta, altura, distância, ponto, inclinação, como entra: empurrão, chicote, janela, sobe, fecha dos lados); `pictureAt` = desfoque e a tomada seguinte; `castAt`/`ROLES` = o elenco em volta (grupo, banda, fila); `SETS` = 13 cenários com luz própria; `propsAt` = baixo, microfone, morango, estrela; `clothAt` = pano; `fxAt` = corações e brilhos. Tudo é conta só do tempo, para passar ao Luau igual. Os corpos são os rigs do jogo (`docs/animacoes/elenco/*.glb`, feitos por `tools/shrink_rigs.py`). Dança em laço usa `loop: true` no `makeDance` (sem isso o braço dá um quarto de volta na emenda). Quem está perto vê dança, objetos e corações, sem câmera, elenco nem cenário.
  Música: `rbxassetid://81771642499583` ("Anwave_724", pública e grátis), tocada a 1,08×; pela conta começa em 0:00, falta ele ouvir. Quem dança ouve em 2D; os outros, vinda do corpo.
  No jogo (tudo no cliente, `Shared/Lobby`): `EditShots` (gerado pelo exportador: tomadas, elenco, objetos) → `EditScript` (as contas da página, sem instâncias) → `EditSets` (13 cenários de peças simples, sem textura) + `EditParts` (coração, estrela, degradê) + `EditKit` (objetos nas mãos, corações, pano) + `EditLight` (sol, sombra e cor de cada cenário; devolve com `City/CityLook`, que também serve ao `LightingService`) → `EditStage` (monta tudo a 1000 studs de altura, sobre o centro). O cenário fica parado e quem gira é o boneco.
  `EditController`: `Cover "edit"`, câmera, desfoque, cantos escuros, portas, botão Parar. O próximo quadro (janela e subida) é um ViewportFrame com um segundo palco pequeno; no gráfico Baixo não há, a cena só corta. Com "reduzir flashes" ligado ou tremor em 0, a câmera fica calma. Larga a tela se outra cena (trem, sorteio, resultado) começar. O corpo de verdade fica no lugar dele, e os outros veem dança, objetos, corações e pano (até 130 studs).
  Diferenças da página: o desfoque é igual na tela toda (na página corre para o lado ou para fora), e o pano é de triângulos. Custo no modo edição: ~2 ms por quadro, 6 ms no pano, picos de 13 a 27 ms em alguns cortes (telefone: não medido).
  Blocada a olho dos três vídeos dele (a volta 2 do vídeo de dia manda).
- Dirigir: `DrivePose` + `DriveFrames` (gerado por `tools/drive_pose_export.js` a partir de `ui/mockups/carro/entrar.js`, `sair.js` e `roubar.js`; precisa do three.js em `.cjs`).
  A saída vem de `ui/mockups/carro/sair.js` (mesmo cálculo de pose da entrada) pelo mesmo exportador; o salto usa os clipes da carona.
- **Corpo:** `CharacterBuilder` monta o R6; `wear()` copia um rig do dono para ele; `finishHead` deixa a cabeça redonda. `CharacterService` força R6 (StarterCharacter com `StarterVersion` 4) e veste a cada spawn.

**Van, caminhão e ônibus** (página `ui/mockups/veiculos/`, poses em `poses.js`, o mesmo cálculo de `carro/entrar.js`; **no jogo**, em `DriveFramesVan/Truck/Bus`, gerados pelo mesmo `tools/drive_pose_export.js`). Tempos da página:
- **Van** (entrar 5,2 s, sair 4,6 s): abre a porta, apoia a mão no banco, sobe de um impulso só e puxa a porta. Sai empurrando o banco, desce e fecha pela beira.
- **Caminhão** (6,2 s / 5,9 s): segura a alça e a porta, sobe os dois degraus e gira para o banco. Desce de costas, de frente para a cabine, e recua trazendo a porta.
- **Ônibus** (6,4 s / 5,9 s): botão ao lado da porta, as folhas dobram para dentro, sobe o degrau pelo corrimão, atravessa até o posto e fecha pelo botão do painel. Entra pelo lado direito (calçada).
- **Roubar** (`veiculos/roubar.js`, ladrão e motorista na mesma linha do tempo; a chegada e o banco são os da entrada):
  - Van (7,2 s): do chão, agarra a jaqueta com as duas mãos e puxa; o motorista cai com as mãos no asfalto, levanta e corre.
  - Caminhão (7,9 s): sobe os degraus, segura a cabine com uma mão e arranca o motorista com a outra, encostado na porta aberta para ele passar.
  - Ônibus (8,5 s): entra pela porta, tira o motorista do banco e o empurra para fora; ele corre pela rua, junto ao meio-fio.
- No jogo tocam cerca de 3 vezes mais rápido (tempos na seção 10).
- Para isso `props/veiculos.js` ganhou porta com forro (`door`), folhas (`leafA0/A1/B0/B1`), degrau e botões do ônibus, degraus maiores no caminhão e volantes redondos. Van e caminhão têm também a porta direita (`doorR`), e o volante é um grupo à parte (`steer`). Mudou o modelo: `tools/props_export.js`; mudou a animação: `tools/drive_pose_export.js`.
- `node tools/anim_check.mjs` mede deslizamento dos membros, giro por quadro e o que atravessa o veículo.

---

**Skin desenhada a 12 quadros** (`FilmFrames`, campo `film` da skin em `SkinData`; hoje só a Miles). A pose muda 12 vezes por segundo e o corpo anda liso; só a aparência, nenhuma regra lê isso.
- Golpe: preparação → borrão (1/18 s antes do contato; era 1/24, ele achou "meio fraco" no jogo e pediu "uma intensificadinha leve": também mais largo, mais comprido e com contorno mais grosso) → pose do acerto **no instante exato do contato**.
- `streak`: golpe reto (soco, chute de frente). O membro que bate (o que termina mais à frente) some por um desenho e vira tiras rasgadas esticadas.
- `multiples`: giro dentro de um golpe. Uma ou duas cópias do membro de verdade, com roupa, no caminho; só o membro que mais se move, senão embola.
- `sweep`: corrida. O membro fica na tela e deixa pinceladas no arco (de trás, tiras: `ghost`). `fringe`: dentes curtos no desenho seguinte.
- Tiras são `Beam` lisos nas cores da roupa, sem imagem; no máximo 250. Vermelho sozinho parecia sangue: o tênis mistura branco e preto (`trim`). Dentro do carro, no colo, preso ou congelado não borra.
- Na loja ele respira nos mesmos 12 quadros (atributo `Frames` do rig, `RigPreview`). Teste: `FilmSpec`.

## 20. Efeitos visuais

`Vfx/VariantVfx` (golpes das variantes: poeira, cacos, risco de vento, bloco arrancado; sem anéis) e `Vfx/VfxLayers` (camadas comuns: poeira, faísca, clarão, ar), `Combat/CombatVfx` (golpes comuns: cubos, `ground` = poeira pelo chão, `impulse` = sopro do voo, clarão, tremor), `Vfx/VfxKit` (base com reaproveitamento), `Vfx/ShapeFx` (só cacos foscos com peso; até 220, com reserva), `Vfx/ColoradoVfx` (formas mais poeira e clarão em partícula; creme, dourado e laranja; marreta, buzina, ondas, paralisia), `Vfx/LaserVfx` (vermelho com núcleo branco e borda preta), `Vfx/MagnetVfx` (violeta e branco sobre preto, sempre com metal de verdade), `HeroFxController` (decide quando).
Regras: umas 5 cores por efeito, camada escura sob a clara, branco só em núcleo fino, clarão < .1 s, celular emite metade. **Sem anéis:** saíram todos em 25/12 (El Colorado, laser, Ímã, golpes comuns, impulso). O alvo dos prédios do Ímã é uma sombra do raio exato que escurece, com pedrinhas subindo na borda. Teste fixo no ColoradoSpec.
**Texturas: só as nossas**, enviadas à conta do dono com o ok dele em 25/12: `AssetIds.Particles` (Smoke, Blast, Fire, Glow, Star, Glass; `art/fx/ring.png` foi enviada, mas não se usa mais), usadas por `VfxKit.TEX`. São brancas, a cor vem do efeito. Smoke, Blast e Fire são folhas de 4 × 4 quadros. Emissor novo: `VfxKit.emitter`, ou `VfxKit.dress(emissor, VfxKit.TEX.smoke)`, que liga os quadros. Nunca `rbxasset://textures/particles` (teste fixo no ColoradoSpec). Desenhos em `art/fx`, feitos por `tools/fx_textures.py` (volume de ruído com luz por cima). Trocar uma: gerar, pedir o ok para enviar, mudar o id e rodar `builders/fx_textures.luau`.
⚠ **Gravadas no lugar também:** `ReplicatedStorage.FxTextures` (um emissor e um Decal por imagem). Com o id só no código, as partículas sumiram no jogo publicado, e o capuz, que está no rig, apareceu. `VfxKit` clona esses emissores e carrega tudo na entrada (`VfxKit.preload`); se uma falhar, o F9 mostra "[Efeitos] a textura ... não carregou". Causa provável (permissão da imagem não dada ao publicar pelo Rustudio), **ainda não confirmada no jogo publicado**.

---

## 21. Menu de teste e bots

**Beta: todo mundo que entra tem o menu** (`Rules/AdminRules.OpenToAll = true`, conferido no servidor). Botão "Teste" (some ao volante) ou **F2**.
Para fechar: `OpenToAll = false`; aí só os ADMs (`igzfzlhdushccifxu` e `hcccfbiifb`) recebem resposta.
- **Seu personagem:** escolher e trocar ao vivo. Botão grande: "Entrar sozinho na partida" (sem trem nem espera), "Entrar na partida" (a que já está rolando, ou voltar depois de eliminado) ou "Sair da partida" (só ele; ela segue). Renascer. Ir até alguém (um por vez, na ordem). Chamar o trem agora (partida normal sem a espera, mínimo 2). Encerrar para todos (toque duplo; avisa quem foi).
- **Time neutro** (só existe aqui, nunca em partida normal): os bots ignoram quem está nele e os golpes deles não o machucam. O neutro bate em todos (herói, variante, bot, outro neutro) e ajuda todos (escudo, carona); outras pessoas podem bater nele e ajudá-lo. Vale com qualquer herói ou variante, trocando ao vivo. Não conta nos placares, não perde vida e volta em 3 s. Pode ligar antes de entrar: fica guardado até sair do jogo.
  - Regras em `Combat/Teams` (`rivals`, `friends`); `Team = "Neutral"` e o papel (herói ou variante) em `Kind`. **Código novo que pergunta "é herói?" usa `Teams.of` ou `Kind`, não `Team`.**
- **Guerra bot** ("Assistir às brigas"): começa ou entra numa partida de teste como neutro, completa 3 bots por lado se faltar, põe todos em "Lutando" e a câmera passa a filmar as brigas ao vivo, sem nada gravado.
  - Servidor (`WarCamService`, contas em `Rules/WarRules`): escolhe a briga (fica 7 s no mínimo, cansa em 24 s), publica `War` e pede a cidade daquele lugar ao streaming. O corpo de quem assiste fica parado e volta solto ao sair.
  - Cliente (`WarCamController`, takes em `Combat/WarShots`): 11 tipos de take (volta lenta, rente ao chão, por cima do ombro, lente longa, do alto, perto do rosto depois de um golpe forte, atrás de quem voa, passagem, de frente, prédio caindo, por cima). Nunca repete o mesmo em seguida, fica sempre do mesmo lado da briga, corta se uma parede entra na frente e entra no prédio que cai a menos de 260 studs. O tremor respeita os ajustes.
  - Botões "Outro ângulo", "Outra briga" e "Sair" somem depois de 3,5 s e voltam com um toque ou o mouse. Teclas: Espaço, E, X; F2 também sai. Controle: A, R1, B. Ao sair, a pessoa continua neutra.
- **Créditos e loja:** +1.000, +5.000, +20.000 (`EconomyConfig.TestGifts`, saldo até 1.000.000, não conta como ganho); Loja de graça (atributo `ShopFree`, vale até sair do jogo); Pegar tudo da loja; Zerar créditos e compras (toque duplo; ajustes e estatísticas ficam). **Isso grava no perfil de verdade.**
- **Bots:** colocar qualquer personagem, até 5 por time; ao lado de cada nome, a skin do próximo que for colocado (não precisa ter comprado; a de ADM, só os ADMs; "Yourself" usa o avatar de quem pediu, atributo `AvatarOf` no bot); "Outro bot" e "Trocar a skin" mudam a de quem já está na partida, no mesmo lugar e com a mesma vida (`MatchService.setBotSkin`); Parados, Andando, Lutando; Trazer aqui; Tirar um; Tirar todos; Bots não morrem.
- **Ajudas:** vida infinita; um golpe derruba; sem recarga com especial cheio; partida sem fim (volta em 3 s); curar.
- **Animações, só para você**, sem precisar de partida:
  - *Cenas em tela cheia:* Entrada das variantes (com a multidão; na partida só as dos jogadores), Roleta do sorteio, Trem chegando, Embarque, Trem saindo, Fim de partida, Roleta de emotes, Dicas do começo. Se o lugar está longe, um preto "Carregando a cena" pede essa parte do mapa antes (`there`). O trem usa a linha do tempo de verdade (`TrainController.preview`: troca `TrainArriveAt` só neste cliente, então som e lâmpadas acompanham) e não roda se o trem da partida está passando.
  - *Janela 3D* (`AnimationController`, `Lobby/AnimationStage`, lista em `Config/AnimationData`): 93 movimentos em Movimento, Luta, Golpes, Carro, Van, Caminhão, Ônibus, Carona e Emotes. Anterior, Repetir, Próxima; velocidade Normal, Metade, Um quarto; trocar o boneco; arrastar para virar. Só roda com o menu aberto e a janela à vista. Mostra o corpo no tempo em que foi animado, sem os efeitos; na luta o jogo ajusta o tempo de cada golpe.
- **Som:** ouvir cada som do jogo, um por um.
- **Cidade:** hora do dia, trazer carro, van, caminhão ou ônibus vazio com a porta na sua frente, chamar um civil, incendiar ou derrubar o prédio mais perto, consertar.
- Partida mexida pelo menu vira teste para todos: **sem créditos nem estatísticas**. Acaba quando o último sai. Com o menu aberto a todos, qualquer um pode fazer isso com uma partida normal.
- ⚠ **Antes de lançar:** `OpenToAll = false` e trocar o nome do DataStore (seção 18), senão os créditos do beta continuam valendo.

**Como o bot em "Lutando" pensa** (contas em `Rules/BotRules`, cérebro em `Services/Bots/BotBrain`, corpo em `BotService`):
- **Voa como jogador:** 52 a 96 studs/s em 3 s, Impulso (220, a cada 2,2 s), corpo deitado e inclinado nas curvas, sem teto de altura. Passa por cima dos prédios ou, com pressa, atravessa. Quem não voa anda pelas ruas.
- **Caça sem trapaça:** só sabe onde o inimigo está se o vê (340 studs, sem parede no meio) ou se está a 42. Fora disso procura em volta de um palpite que melhora a cada busca. Prefere o mais perto, o mais fraco e quem está batendo num aliado.
- **Reveza:** no máximo 2 em cima do mesmo alvo e um combo por vez; os outros cercam, arremessam carro ou vão quebrar prédio. Quem ataca há 12 a 18 s dá a vez.
- **Ataca** mergulhando com o Impulso, faz combo, golpes, às vezes sobe e mergulha de novo. **Defende** com tempo de reação: bloqueia ou esquiva. **Recua** com pouca vida, mas não foge para sempre.
- **Derruba prédios:** só variantes, até 2 bots por vez. Atravessa várias vezes o andar baixo mais fraco até cair (na simulação, 10 e 18 s) e desiste depois de 14 passadas.
- **Luta nova:** os bots usam o combo de cada um, escolhem o final, perseguem, recompõem, apertam na troca de golpes, aparam às vezes e, sem voar, usam o salto de briga (`BotRules.final`, `Temper.air`).
- **El Colorado bot:** prendeu com a buzina, salta e bate sem esperar a vez do golpe; joga a marreta de longe; usa as anteninhas a partir de 18 studs e responde depois do desvio.
- **Jeito de cada um** (`BotRules.Temper`): Prisioneiro destrói e joga carro mais, Mascarado quase só bate e foge, Calvo e Invasor no meio. Quando cada golpe das variantes vale a pena: `BotRules.Use` (o Contra-ataque só quando alguém está para bater, a Interceptação em quem voa). Heróis lutam de longe (Fulgor 46, Ímã 40 studs; El Colorado chega perto) e **não** quebram a cidade.
- Limites: não usam Propulsão, não dirigem. O Ímã monta no carro para chegar perto e depois o arremessa. "Andando" continua a pé; parados, dão e aceitam carona (seção 10).
- Custo medido no modo edição: 1 a 2,5 ms por quadro com 4 a 6 bots lutando (chegou a 4 com o aparelho carregado). Decidem 8 vezes por segundo.
- ⚠ Personagem novo: rodar `builders/adminmenu.luau` de novo para ganhar botão.

---

## 22. Controles

| Ação | PC | Controle | Celular |
|---|---|---|---|
| Soco | clique | R2 | Golpe |
| Final do combo no ar | segurar Espaço (cima) ou C (baixo) | para onde a câmera olha | para onde a câmera olha |
| Perseguir, recompor (no ar) | Ctrl | B | Esquivar |
| Salto de briga (quem não voa) | Espaço, olhando para quem voa | A | Pular |
| Bloquear (na hora certa: aparar) | F | L2 | Bloquear |
| Web-Man: teia (no ar, segurar); soltar da variante | Espaço | A | Pular / Soltar |
| Web-Man: recolher / alongar a linha | F / C (ou Ctrl) | L2 / B | Recolher / Alongar |
| Web-Man: escalar (no ar, contra a parede); saltar dela; soltar | direcional; Espaço; C (ou Ctrl) | direcional; A; B | direcional; Saltar; Soltar |
| Web-Man: quebrar a guarda (no chão) | segurar o clique | segurar R2 | segurar Golpe |
| Esquiva / Impulso no ar | Ctrl | B | Esquivar |
| Golpes Q E R, especial G | Q E R G | X Y R1 L1 | botões |
| Pular / voar (2 toques) | Espaço | A | Pular |
| Subir / descer voando | Espaço / C | A / — | segurar Pular / — |
| Shift lock | Shift | — | botão |
| Entrar e sair do carro | T | D-pad direita | botão que só aparece perto |
| Erguer e arremessar carro | V | D-pad cima | botão que só aparece perto |
| Carona: oferecer, recolher, soltar (Ímã voando) | V | D-pad cima | o mesmo botão, na beira de cima |
| Carona: pedir, aceitar, soltar | T (soltar: também Espaço) | D-pad direita (também A) | o mesmo botão de entrar no carro (também Soltar) |
| Dirigir | WASD ou setas, Espaço = freio de mão | R2/L2, analógico, A | direcional, Freio de mão |
| Assistir | Q / E | L1 / R1 | setas |
| Roleta de emotes | B (ou segurar B, apontar e soltar) | D-pad esquerda | botão ao lado do shift lock |
| Menu de teste | F2 | — | botão Teste |

No toque, encostar na tela **não** é soco; só o botão.

---

## 23. Arquitetura

Pasta `game/` espelha o lugar: `.server.luau` = Script, `.client.luau` = LocalScript, `.luau` = ModuleScript, pasta = Folder.

- **`ReplicatedStorage/Shared`**: `Config` (dados), `Combat`, `City`, `Character`, `Lobby`, `Ui`, `Vfx`, `Util` (Net, RateLimiter, Maid, Format, DataValidator), `Types`.
- **`ServerScriptService/Main`** inicia: Profile, Lobby, Shop, Dummy, Combat, Character, Lighting, Traffic, News, Destruction, Rescue, Pedestrian, Bot, Match, Drive, Lift, Emote, Robux, Debug. `CombatService` fala com os outros por *hooks* (evita `require` circular).
- **`ServerScriptService/Rules`** (puro, testável): MatchRules, TeamDraft, VariantPicker, ProfileSchema, ProfileStore, AdminRules, BotRules.
- **`ServerScriptService/Services`**, `Services/Abilities` (LaserKit, MagnetKit, Projectiles, ColoradoKit, VariantKit, UnbreakableKit, WebManKit, WebLine, AirBrawl) e `Services/Bots` (BotBrain).
- **`StarterPlayerScripts/ClientMain`** inicia: Hud, Shop, Settings, Quality, Entrance, Draw, Train, Result, Tips, Spectate, Touch, Movement, Graphics, Flight, HeroFx, Channel, Web, Car (que inicia Heavy), Drive, Lift, Combat, Cape, Emote, Edit, CityHud, Night, Traffic, StreetProp, Pedestrian, Debris, BuildingFx, Sound, Debug (usa AnimationController).
- **`ServerStorage`**: `Tests`, `DevTools` (construtores da cidade), `DEV_NOTES`, `GAME_DOC` (cópia deste arquivo), `Assets` (vazia).

Maiores arquivos: CombatService (~1700 linhas), DestructionService (~1100), BotBrain (~940), MatchService (~915), CombatController (~875), HudController (~830), DriveController (~730).

"Seat" no MatchService = participante: um Player ou a pasta de um bot.

Fora do jogo: `builders/` (lobby, HUD, menus, menu de teste, corpo inicial, roupa do El Colorado, capa), `tools/` (geradores e envio), `ui/mockups/` (HTML: UI, trem, carro), `docs/` (animações, plano de dirigir, crítica do "adolescente de 16 anos" com ideias de nomes, fotos).

---

## 24. Comunicação

**Remotes** (`Util/Net`):

| Nome | Direção | Conteúdo |
|---|---|---|
| Notify | S→C | tipo, texto (Warning, Elimination, Info) |
| MatchEvent | S→C | Phase, Draft, Roulette (id), Entrance (at, list), Result, Profile |
| Match | C→S | Lobby (sair do resultado antes dos outros) |
| CityEvent | S→C | Breaks, Fire, FireOut, Collapse, Uproot, Reset |
| PedEvent | S→C | All (quem chega ou partida nova), State (`buffer` com os planos de quem mudou: `PedRules.pack`), Extra (motorista expulso, civil do telhado) |
| Combat | C→S | M1, Block, Dash, Ability, Release, Aim, Fly, Grab, Drive, Web (Shoot ponto e mão, Tie corpo e mão, Off, Climb, Blow, Kick mira) |
| CombatFx | S→C | Swing, Hit, Ability, Dash, Impulse, Fly, Knock, Impact, Shot, ShotEnd, Blast, Overheat, Pose, Metal, Mount, CarThrow, Skyfall, SkyfallHit, CarBump, CarKick, CarExit, CarBack, CarBroken, LiftOffer, LiftAsk, LiftOn, LiftExit; variantes: Leg (movimento), Grabbed, VariantFx (Punch, Launch, Slam, Wreck, Burst, Dash, Catch, Parry, TakeOff, Mark, Rip); El Colorado: Hammer, Horn, Freeze, Thaw, Sense, SurpriseRun, HammerTap, HammerAim, HammerThrow, HammerBack, Slip, SurpriseFinal, SurpriseEnd; Web-Man: Web (linha presa), WebOff, WebFx (line, wrap, splat, sense); só para quem interessa: Rush, Trace (time dos heróis), Notice |
| Emote | C→S | Play (id), Stop |
| ShopAction / ShopState | C→S / S→C | Sync, Buy, Equip / estado da loja |
| SetSetting, ClientReady | C→S | ajuste, ou `tutorialDone`; pronto |
| Debug / DebugState | C→S / S→C | menu de teste, quem `AdminRules` deixa (beta: todos) |

**Atributos do Player:** Credits, EquippedHero, Skin_<id>, ProfileLoaded, ProfileTemporary, Team, InMatch, Alive, Eliminated, Lives, CharacterId, CharacterName, RespawnAt, TrainDoor, Charge, Cooldown_Q/E/R, TouchControls, AtWheel, Lifted, ShopFree, Kind (Hero ou Variant, também no time neutro), BotWar, War ("Bot 1|Bot 2"), EmoteWheel (ids separados por vírgula); Covered (posto pelo próprio cliente).
**Do personagem:** Wall (o lado de fora da parede que o Web-Man escala), Team, Kind, CharacterId, CanFly, Flying, WalkBase, Blocking, StunUntil, KnockUntil, ShieldUntil, BlindUntil, Fade, Grabbed, HasteUntil, Channel (também Riposte, Answer, Carry), AimDir, FrozenAt, FrozenUntil, FrozenHits, Heat, OverheatUntil, Carrying, Driving, DriveAt, DriveSide, DriveSteal, DriveCar, Emote, EmoteAt; carona: Lifted, LiftMode (offer, mate), LiftWith, LiftAt, LiftSide, LiftRun, LiftOff, LiftFrom, LiftEnd, RideCar, RideClear; Web-Man: Web ("wall", "tie", "back"), WebOn, WebLeft, AnswerUntil; SenseAt (quando o reflexo volta), WrapUntil (qualquer um amarrado).
**Do carro:** VehicleId, Kind, Paint, Carried, Driven, Life, Broken, DoorAt, DoorSide, DoorOut ("step", "leap" ou "steal"), TakenAt, DriverAt (havia motorista). **No personagem, ao sair:** ExitAt, ExitSide, ExitKind, ExitCar.
**`ReplicatedStorage.MatchState`:** Phase, PhaseEndsAt, StatusText, HeroesAlive/Total, VariantsAlive/Total, TrainArriveAt, EntranceAt, TruceUntil.
**`ReplicatedStorage.CityState`:** TimeOfDay, News*, AlertRegion, AlertUntil, Taken_<veículo>.
Horas em `Workspace:GetServerTimeNow()`.

---

## 25. Segurança

O cliente só pede. O servidor confere fase, time, distância, ângulo, recarga, atordoamento e tipo de cada argumento (inclusive NaN).
Limites (rajada, por segundo): combate 14/9, teia 12/8, voo 6/2, mira 24/22, loja 6/3, ajustes 10/5, pronto 2/.5, debug 12/5.
**Auditoria de 23/12** (só leitura do código): todos os remotes têm limite e conferem tipo; compra e gasto acontecem no mesmo passo, sem dar para comprar duas vezes; limitadores e corpos são soltos quando alguém sai; sem API antiga. Nenhum problema sério aberto. Risco aceito enquanto for beta: o menu de teste é de todos.
Exceção pensada: o motorista e quem voa simulam o próprio corpo; o servidor confere velocidade e distância.

---

## 26. Testes

`ServerStorage/Tests`, rodam no **modo edição**: 32 arquivos de teste; em 29/12, com o Web-Man, passaram todos menos um: `MaskSpec` "barata" deu 2,5 ms por máscara (limite 2) e o código dela não mudou desde que passou. Suspeita: o aparelho mais lento naquele dia; em 30/12 passou rodando sozinho, depois de falhar junto com outros. `DriveSpec` pode falhar em "no volante" quando roda junto com muitos outros: repetir sozinho. `GraphicsSpec` conta o que há no Workspace: rodar sem outro grupo ao mesmo tempo. ⚠ `DebugSpec` ao mesmo tempo que outro grupo fez o Rustudio parar de responder: rodar sozinho, e em 24/12 os 9 ligados às skins (Combat, Shop, Data, Profile, Debug, Match, Scene, Emote, Screen); os do time neutro e da Guerra bot (War, Debug, Combat, Match, Lift, Drive, Destruction, Street, Screen, Scene, Sound, Emote, Data, Wiring) rodaram de novo depois, e no fim os 22 arquivos passaram.
Air 18, Cape 10, City 27, CityWorld 11, Colorado 20, Combat 30, Data 4, Debug 32, Destruction 9, Draft 12, Drive 32, Edit 8, Emote 9, Graphics 12, HeroKit 12, Lift 20, Match 10, Profile 7, Scene 7, Screen 8, Shop 11, Sound 7, Street 6, Train 7, Unbreakable 14, Util 4, Variant 18, War 8, WebMan 26, Film 5, Wiring 7.
- `VariantSpec` monta um laboratório que move os corpos à mão (pernas e arremessos) e confere os 20 golpes acertando, errando e largando quem foi agarrado, as 5 passivas e o Contra-ataque. Rodar sozinho.
- `WiringSpec` pega nomes de interface trocados e API proibida. `CityWorldSpec` confere o limite de peças.
- ⚠ `CityWorldSpec` junto com outros testes ou com sobras de simulação dá "35018 peças": **rodar sozinho, com a cena limpa**.
- ⚠ Grupos de testes rodando ao mesmo tempo podem deixar `*_TestClone`, `HeroKitLab` e `CombatEffects` presos na cena; `Destroy` por Luau não os tira,
  só a ferramenta `delete_instances`. Rodar um grupo por vez e conferir a cena antes de salvar.
- ⚠ `DebugSpec` leva ~32 s (bots lutam em tempo real). Interrompido no meio, deixa `ServicesLab`, `Remotes`, `CityState`, `MatchBots` e corpos na cena: apagar antes de rodar de novo ou salvar.
- **Testes sem o Rustudio, em menos de 1 s:** `python3 tools/sim/run.py AirSpec,VariantSpec --world` (mundo de mentira em `tools/sim/world.luau`; os que precisam dos rigs ou de `Source` falham lá, só por isso). `FightLab` é o laboratório de luta que os testes dividem.
- **Teclas sem Play:** `tools/sim/run.py tools/sim/client.luau /dev/null --world` liga os controles de verdade num jogador falso e aperta soco, C, Ctrl, Espaço. `tools/sim/webman.luau` faz o mesmo com o Web-Man numa rua com paredes: balanço em cadeia, prender na variante, costas, chute, pousar.
- **Equilíbrio:** `python3 tools/sim/duels.py 16` põe os bots para lutar partidas inteiras (5 variantes contra 1, 2 e 3 heróis, ~8 min; uma só: `duels.py 14 Sinister`, 2 min). `Tyrant=930` testa outra vida, `with Magnet` só as lutas dele, `show` conta os golpes. `FlareBeam.damage=3` testa outro número de um golpe; `solo` e `duo` escolhem as lutas. Limites: rua vazia, sem carro nem gente de verdade. ±12 pontos com 16 lutas.
- **Sem o Rustudio:** `tools/sim/run.py` roda os módulos da cidade no `luau` de linha de comando com um motor de mentira (`shim.luau`); `scene.luau` monta a rua e `shot.js` a desenha. Serve para contas e para ver modelos; três testes de pedestres falham nele por limite dele. Ele também roda contas de um teste qualquer (o GraphicsSpec quase inteiro). A prova é sempre o Rustudio.
- ⚠ Física e `Humanoid.Died` não rodam no modo edição: sensação e rede ficam para o teste manual. Os testes de bots movem o corpo à mão.

---

## 27. Como trabalhar no Rustudio

1. A aba do Rustudio precisa ficar **aberta em primeiro plano** no celular dele. O endereço e o token do MCP vêm dele a cada conexão; o token fica só na pasta temporária da sessão.
2. Editar em `game/`, compilar com `luau-compile --null`, enviar com `tools/push.py` (precisa de `RS_CLIENT` apontando para um cliente MCP que **bloqueie o Play**).
3. **Depois de enviar, renovar o cache:** trocar cada ModuleScript sem filhos por um `:Clone()`. Senão os testes usam o código velho.
4. Testes: clonar `TestRunner`, `require`, `runAll()` ou `runSpec(spec)`. Dividir em 4 ou 5 grupos em paralelo (~1 min).
5. Interface mudou: rodar o builder (`hud`, `menus`, `adminmenu`, `lobby`) por `run_luau`.
6. Limpar o que criei para fotos e simulações. Cena limpa = Camera, Terrain, City, MatchSpawns, Lobby; câmera Custom.
7. `save_place` (só grava em `/sdcard/Download`), commit local, atualizar este arquivo e reenviar a cópia com `python3 tools/push_doc.py`.

Meus atalhos (`rs.py`, `pp.sh`, `t.sh`, simulador do carro) ficam na pasta temporária e **somem com o contêiner**; se faltarem, refazer pelos passos acima.

Se a janela recarregar, ela volta vazia: abrir o arquivo do lugar. Reenviar do repositório **não basta**, porque os rigs do dono e a cidade só existem nele (a cidade dá para reconstruir; os rigs não).

---

## 28. Manias e limites do Rustudio

- Peça tem no máximo 2048 studs por lado: maior que isso é cortada (foi a causa dos buracos nas ruas).
- `Model:PivotTo` gira pelo PrimaryPart e ignora WorldPivot: montar já na posição final.
- `Motor6D.Transform` não move peças; **C0** move.
- `require` no modo edição guarda o módulo por instância.
- StarterGui não aparece nas fotos; prever num painel temporário. ViewportFrame também não.
- `TextService:GetTextSize`, `TouchTap` e outras APIs podem ser "stub": devolvem vazio sem erro.
- O celular dele informa toque, sem teclado, tela 432×283, e toques também chegam como MouseButton1. Não há PlayerModule: o andar no toque é nosso.
- Builder Sans estraga "1/2"; Titillium Web e Sarpanch saem mal. Roboto Condensed é segura.
- Funcionam: Blockcast, Spherecast, GetPartBoundsInBox, Highlight, Trail, LinearVelocity, GetServerTimeNow, DataStore no modo edição.

---

## 29. Receitas: "quero mudar X, onde mexo?"

| Quero | Mexer em |
|---|---|
| Tempo, vidas, mínimo de jogadores | `Config/MatchConfig` |
| Divisão dos times | `Rules/MatchRules.teamSizes` |
| Vida, nome, descrição, preço | `Config/HeroData`, `VariantData` |
| Força, alcance, recarga de golpe | `Combat/AbilityKit` (`OVERRIDES`) |
| Soco, bloqueio, esquiva, voo, calor, erguer carro | `Combat/CombatConfig` |
| Dirigir, lataria, câmera de cada veículo | `Config/DriveConfig` (carro em cima; van, caminhão e ônibus em `Kinds`) |
| Entrar, sair, roubar | `ui/mockups/carro/` e `ui/mockups/veiculos/` → `tools/drive_pose_export.js` |
| Carona no voo (distâncias, tempos, saltos) | `Config/LiftConfig`; gestos: `ui/mockups/carro/carona.js` → `tools/lift_pose_export.js` |
| Destruição, fogo, trânsito, pedestres (quantos, falas), luz | `Config/CityConfig` |
| Onde ficam os carros vazios | `City/TrafficRules.parked` |
| O que derruba pedestre e com que força | `City/PedHits` (`harm`); a queda: `PedKit.hit` |
| Medo, coragem, vida e falas dos pedestres | `Config/CityConfig` (`Pedestrians.Mind`, `Hurt`, `Lines`); decisões: `Rules/PedMind` |
| Aparência dos pedestres | `ui/mockups/carro/pedestre.js` → `tools/ped_export.js` (cores extras no próprio exportador) |
| Por onde andam, paradas, fuga | `City/PedRules` |
| Prêmios, créditos do menu de teste | `Config/EconomyConfig` |
| Quem usa o menu de teste | `Rules/AdminRules` (`OpenToAll`) |
| Bots: jeito de cada um, visão, quantos atacam ou destroem juntos | `Rules/BotRules` (`Temper`, `SIGHT`, `ATTACKERS`, `WRECKERS`) |
| Bots: como voam, atacam, destroem | `Services/Bots/BotBrain` |
| Cores e fonte da interface | `Ui/Theme`, depois os builders |
| Animação | `docs/animacoes/clips.js` → `tools/export_clips.mjs` |
| Emotes (nome, preço, música) | `Config/EmoteData` |
| Modelo do carro | `ui/mockups/carro/carro.js` → `tools/car_export.js` |
| Modelo de van, caminhão, ônibus e peças da rua | `ui/mockups/props/` → `node tools/props_export.js` (seção 11) |
| Até onde a rua é detalhada, e quantos de uma vez | `Config/StreetConfig` |
| Passageiros do ônibus: lugares, poses, quantos | `City/Riders` |
| Que veículos andam em cada rota | `mix` em `City/CityLayout.Routes` |
| Trem | `ui/mockups/trem/index.html` → `train_export.js` → `train_build.py` |
| Sons (ID, volume, distância) | `Config/SoundData`; quando tocam: `Audio/SoundRules`, `SoundController` |
| Gráficos leves ou bonitos | `Util/Quality`, `QualityController` |
| Gráficos avançados: placas, textos, limites | `Config/GraphicsConfig` e `Rules/ProfileSchema`; gestos do boneco: `docs/animacoes/graficos_boneco.js` → `tools/export_dummy.mjs`; avenida: `Lobby/GraphicsRoad` |
| Entrada das variantes | `Lobby/VariantEntrance` (formação `slots`, rasgos `TEARS`, poses `POSES`); tempos no servidor: `MatchConfig.Entrance*` |
| Fim de partida, sorteio, dicas | `ResultController` e `Lobby/ResultSet`, `DrawController`, `TipsController` |
| Cenário da loja | `Lobby/ShopSet` |
| Pacotes de Robux | `Config/RobuxConfig` |
| Textos de notícia | `City/NewsRules` |

**Herói novo:** rig em `HeroRigs.<Id>` → entrada em `HeroData` (`rig`, `flies`, `car`, golpes, paleta) → números no `AbilityKit` → pose em `Poses` se preciso → `builders/adminmenu.luau` → DataSpec, CombatSpec, HeroKitSpec.
**Variante nova:** o mesmo com `VariantRigs` e `VariantData`; as 4 da reserva só precisam do rig e de mudar de arquivo.
**Skin nova:** rig inteiro em `HeroRigs` ou `VariantRigs` (ou malhas próprias, como o Mystic Bê, seção 17) → entrada em `RIGS` de `SkinData` (dono, nome, texto, raridade, `rig`; com `film` ela é desenhada a 12 quadros, seção 19). ⚠ Acessório sem solda (`AccessoryWeld`, da peça para a cabeça ou o tronco) fica de fora ao vestir: soldar onde o dono o deixou; o CombatSpec confere. Aparece sozinha no botão Skins do personagem.
**Mexer na máscara do Mascarado:** sensação em `MaskSim.FEEL` (manter igual a `docs/animacoes/mascara.js`); `builders/mask.luau` põe a peça no rig (pode rodar de novo). `tools/mask_mesh.py` gera a malha com ossos e o `MaskNet` juntos: mudar um pede **outro envio**, com o sim dele. A soma dos pesos de cada canto tem de dar exatamente 255, senão o pano estilhaça. Depois, MaskSpec.

**Mexer na capa:** sensação (peso, freio do ar, firmeza) em `CapeSim.FEEL`; vento da cidade em `CapeController` (`BREEZE`, `HIGH_WIND`); cor e lugar em `builders/cape.luau` (rodar de novo troca a peça nos dois rigs). A forma é `tools/cape_mesh.py`: mudar a forma pede **outro envio**, com o sim dele: sem opção o gerador só faz rascunho em `models/`; com `--game` troca também o `CapeNet`, e aí o ID novo vai no builder no mesmo passo (os ossos ficam onde o `CapeNet` diz). Capa em outro personagem: mesma peça e mesmas etiquetas (`Costume`, `Cape`) no rig. Depois, CapeSpec.
**Animação nova:** depois do clipe, pôr em `Config/AnimationData` (menu de teste; o ScreenSpec cobra) e refazer `builders/adminmenu.luau` se o grupo é novo.
**Emote novo:** dança em `docs/animacoes` → nome em `DANCES` de `tools/export_dance.mjs` e rodar → entrada em `EmoteData` (`clip`, `seconds`, `still` = pose do cartão) → som em `AssetIds.Sounds` → EmoteSpec. Com câmera e cenário próprios: `show` no `EmoteData` e um controlador como o `EditController`.
**Ajuste novo:** `ProfileSchema` (SETTINGS e padrão), `Types`, `SettingsController` (STEPS ou CYCLES), `builders/menus.luau`.

---

## 30. Bugs já resolvidos (não repetir)

| Relato | Causa | Correção |
|---|---|---|
| (achado no teste) van, caminhão e ônibus sem a cena do roubo | `TrafficRules.driven` só aceitava carro e táxi | todo veículo em rota tem motorista |
| Ruas com buraco para o vazio | peças acima de 2048 cortadas | `CityKit.part` divide; teste varre o mapa; queda volta à rua |
| Skin de herói no lobby após a partida | eliminado ainda tinha `InMatch` | corpo do lobby marcado `Team = "Lobby"` |
| Interface de celular não aparecia | detecção de toque | `TouchController` com ajuste Automático/Ligado |
| Destruição travava | trabalho demais por quadro | fila de 3 ms, índice espacial, destroços no cliente |
| Braços girando na troca de pose | mistura de poses ~180° opostas | transição guarda a diferença uma vez |
| Animação elástica | curvas passavam da pose | cúbica monótona e limite de velocidade |
| Caía do carro o tempo todo | servidor contava engasgo como trapaça | franquia de distância e devolução |
| **Arremessado do carro ao raspar** | muito provavelmente a física empurrava e o servidor expulsava (visto no código, não em jogo) | carro sem colisão ao dirigir, varredura em caixa |
| Cabeça quadrada no lobby | malha perdida ao vestir o avatar | `finishHead` depois do `ApplyDescription` |
| Alguém de fora com número ímpar | sorteio só com par | `teamSizes` |

- Os montadores de interface pararam porque uma faxina tirou `Theme.lipSequence`: quem usa `Ui/Theme` também são os `builders/`, procurar lá antes de apagar.
- Pedestre parava no meio da rua: as paradas da volta podiam cair na travessia. Agora nunca caem nela.
- **Simulador:** `tostring(Vector3)` não dava texto (corrigido em `tools/sim/shim.luau`); código que usa o vetor como chave parecia não achar nada.

---

## 31. Histórico

1. **21/12, fatia 1:** dados, perfil, partida, lobby, HUD, assistir.
2. **Fatia 2:** cidade colorida de studs → o dono achou "brainrot" → **remake sério**: prédios ocos, lobby fora do mapa, mínimo de 2.
3. Interface planejada em HTML (lobby, partida, loja, inventário). Skins passam a ser rigs.
4. Lobby refeito como estação. Trem em HTML e depois no jogo, com câmera que só entra e escurece.
5. **22/12:** interface de placas de estação, boneco inteiro e parado, crítica do "adolescente de 16 anos".
6. **Fatia 3:** R6 forçado, luta JJS, voo por toque duplo, celular; depois shift lock, corrida, Impulso, mira no ar, prender no soco.
7. Buracos na rua, pegar carros, atravessar prédios, avatar próprio no lobby.
8. Postura de voo e buracos de verdade. Animações R6 em HTML, suavizadas, e depois no jogo com melhora de luz.
9. Prédios que queimam e desabam, otimização, 4 variantes novas com rigs do dono.
10. 2 heróis novos (laser e magnetismo) no lugar dos 8 antigos (estão no git).
11. Fatia 4 explicada e adiada. Menu de teste com bots.
12. Carro voxel em HTML, plano de dirigir, animação de entrar, tudo no jogo.
13. Queda do carro, detalhe configurável, cabeça redonda; depois carro que desliza ao raspar; depois times com qualquer número.
14. Este documento. Emote de dança em HTML a partir de um vídeo dele.
15. Emotes no jogo: aba na loja, roleta e a dança "Mão no queixo", com a música cortada antes do final do TikTok (falta o ID do som).
16. Menu de teste aberto a todos (beta), com créditos, loja de graça, entrar e sair da partida dos outros e quebrar prédios.
17. Todos dirigem (T), botões do carro em lugares novos no celular, personagens da loja vivos em vez de foto.
18. Botões do carro na beira de cima do celular e só com toque parado, porque ele os apertava virando a câmera.
19. Carona no voo: plano e animação em HTML (Ímã puxa o Fulgor para o teto do carro).
20. Carona no jogo ("Coloca tudo no jogo"): Ímã oferece com V, o aliado aceita com T, com a animação da página dos dois lados do carro; bots servem para testar sozinho.
21. Reclamou que o personagem teleporta ao sair do carro: animação de sair na mesma página da de entrar (botão Entrar / Sair); depois do ok, no jogo, com salto quando o carro está andando.
22. Ao sair do carro caía no chão bugado: o corpo batia no próprio carro por dentro. Corrigido (seção de dirigir) e com teste fixo.
23. Montaria do Ímã sem limite de tempo; carona refeita para ser fácil (alcance 42, mão que fica estendida, pedir carona com T).
24. Cidade viva: 90 pedestres, motoristas nos carros, ~580 carros vazios no meio-fio, roubar com T, variantes derrubam pedestres. Modelo novo dos pedestres e animação de roubar em HTML.
25. "Arrume as pendências e coloque os pedestres": modelo da página no jogo, os mesmos pedestres para todos (servidor decide fuga e queda), civil do telhado pode ser morto. Civis ficavam afundados na laje: corrigido.
26. "Deixe os bots mais inteligentes": bots voam como jogador, caçam, revezam, desviam, arremessam carro e derrubam prédios. Antes tinham teto de 220 studs e travavam nas torres de até 369.

27. Fatia 4: ele preferiu áudios prontos a som sintetizado, então os sons são da biblioteca oficial do Roblox. Golpes das variantes passam a quebrar prédios, Gráficos funciona, Robux pronto e desligado, auditoria. As telas novas foram para uma página antes de entrar no jogo.
28. "Coloque tudo no jogo": as cinco telas entram no jogo. A entrada foi refeita ao vivo no motor, igual à página de quadrinhos que ele mandou.
29. "Uma parte no painel de debug pra tocar as animações": cenas em tela cheia (com o trem) e uma janela 3D com todos os movimentos.
30. Roubo do carro animado no jogo; loja, inventário e ajustes voltam a ser janelas; a aba de skins vira botão junto do boneco; skin Yourself para os seis personagens.
31. Segundo emote em HTML: Konton Boogie, de três vídeos dele. Entrou no jogo no item 42.
32. Peças da rua com modelo 3D de verdade (van, caminhão, ônibus, poste e mais nove), em HTML. Aprovadas.
33. Tudo isso no jogo: van, caminhão e ônibus novos no trânsito, passageiros em número aleatório, peças da rua detalhadas perto da câmera; curvas suaves e rotas que não se atravessam mais.
34. "O ponto de ônibus ficou do lado errado": estavam de costas para a rua, e 8 em calçadas onde o ônibus não passava. Virados, mudados de lugar, com teste.
35. "O mapa não mudou nada": os modelos novos só apareciam jogando, de perto. Trocadas as peças da rua no mapa inteiro, árvores inclusive (45 mil peças, aprovado). O Rustudio dele fechou uma vez nesse dia, sem perder nada: erro interno (`panic`: "min > max, min = 54.0, max = 52.0"), 15 s depois do meu último comando. O jogo não usa nenhum limite desses. ⚠ Depois de um crash, `read_output` traz o motivo na segunda linha.
36. Animações próprias de entrar e sair da van, do caminhão e do ônibus, em HTML. Aprovadas.
37. Roubo próprio para a van, o caminhão e o ônibus, na mesma página. Aprovado.
38. "Coloca tudo no jogo": van, caminhão e ônibus dirigidos e roubados, cada um com sua direção e suas animações. Na partida a entrada mostra só as variantes dos jogadores; a multidão ficou só no menu de teste.
39. Primeira skin com corpo próprio: Charlie, do Ímã, com o rig que ele montou no workspace.
40. Skin Pim, do Fulgor, baixinha e cabeçuda: o jogo passou a aceitar corpos de outro tamanho.
41. Menu de teste: escolher a skin de cada bot.
42. Segundo emote no jogo, Konton Boogie; o primeiro passou a se chamar BirdBrain (era "Mão no queixo").
43. Música pública do Roblox no BirdBrain; a do Konton Boogie espera a decisão dele.
44. Mystic Bê, personagem criado por ele, como skin só de ADM para os seis personagens: primeiro corpo do jogo feito de malhas próprias.
45. Time neutro (só do menu de teste) e Guerra bot, a câmera que filma ao vivo as brigas dos bots.
46. `hcccfbiifb` vira ADM junto com o dono: os dois têm sozinhos toda skin de ADM.
47. Skin Prison Bean Hair, do Prisioneiro, com a cabeça que ele modelou.
48. As 10 rigs (2 heróis, 4 variantes, Pim, Charlie, Prison Bean Hair, Mystic Bê) exportadas em `models/rigs/*.glb` para ele animar por fora: esqueleto R6 de 6 ossos nos pivôs do jogo, 1 unidade = 1 stud, roupas e acessórios juntos. Feitas por `tools/rig_dump.luau` (partes e juntas), `tools/rig_pull.py` (malhas e imagens) e `tools/rig_export.py` (monta o .glb); abertas, animadas e exportadas de volta no Blender 5.3. A animação que ele devolver em .glb vira clipe do jogo (o conversor ainda não existe). Depois entrou a 11ª, `El_Colorado.glb`.

49. **El Colorado**, terceiro herói, com rig, marreta e ficha dele: paralisia que guarda os golpes, marcador das anteninhas, combo que para se ele apanhar, 20 animações próprias. Rodaram em 25/12 os 17 testes ligados a ele (todos menos City, CityWorld, Destruction, Street e Train).

50. "Evite usar partículas do Roblox": primeiro entendido errado (efeitos só de formas e roupa refeita em peças). Ele explicou: o problema são as **texturas** do Roblox. Roupa original de volta, capuz com textura nova que combina com ela, e 7 texturas de partícula próprias em todos os efeitos (Fulgor, Ímã, El Colorado, fogo, fumaça, poeira, vidro, carro).
51. "Evite usar esses anéis neon pq é muito slop": todos os anéis fora; a paralisia virou poeira e cacos parados no ar.
52. As partículas sumiram ao publicar (o capuz não): imagens gravadas no lugar e carregadas na entrada.
53. Rework das 4 variantes com movesets dele: 16 golpes, 4 passivas, animações, efeitos e bots novos. "Combo Viltrumita" virou "Combo brutal" (nome de outra obra).
54. Página do emote da edit (vídeo de @world__103): dança, câmera própria, cenários e corações. Esperando ele ver antes de ir para o jogo.
55. Emote da edit refeito ("dá pra fazer melhor"): personagens do jogo no lugar do boneco, transições da edit, grupo, banda, fila, cenários 3D com luz e sombra.
56. Emote Edit no jogo ("Coloca no jogo"): câmera de quem dança, 13 cenários, elenco, corações, pano e música a 1,08×. `tools/push.py` passou a aceitar scripts grandes (acima de 100 mil letras vai por arquivo).
57. Página da capa ao vento, com o modelo do jogo: vento, andar, correr, curvas, voo, pulo e luta, tudo por código. Esperando ele ver antes de ir para o jogo.
58. Capa no jogo ("Pode enviar a malha e coloca a capa no jogo"): malha nossa com ossos, um envio, Ímã e Charlie, 9 testes.
59. Manto refeito, bem mais parecido com o antigo, com a capa separada do peitoral (segundo envio, com o sim dele).
60. "Configurações gráficas avançadas" (seção 14). Primeiro só a página HTML; ele: "Da pra fazer melhor kk mais tá legal DMS"; segunda versão com boca,
    ventilador, portas no chão, carro que troca de modelo na linha e "Peso estimado"; ele: "Pode colocar no jogo". Tudo feito no motor, sem envio nenhum:
    boneco de peças com o manto já enviado. "Distância do detalhe" saiu de Ajustes; Sombras, Partículas e Distância de desenho são novas. Na primeira versão a Distância de desenho escondia prédios; ele: "quero que a draw distance afete só as entidades como carros e pedestres e não o mapa". `DrawDistanceController` foi apagado. Não esconder o mapa de novo.
61. Buff do El Colorado para o 1 contra 1 ("mesmo sendo um suporte ele consiga lutar bem num combate 1v1"), plano aceito, página HTML, e depois "Coloca no jogo" (28/12). Q 22 de dano, recarga 6 s; com o alvo entre 15 e 50 studs vira **arremesso da marreta** (14 de dano, derruba quem voa, cerca de 1 s sem ela).
    E: se prende, a marreta recarrega na hora e o Q vira **salto até a vítima** (no ar também); cada golpe dele nela tira 1 s da buzina, até 4 s. R: 1 s parado, recarga 18 s, e por 5 s ele **desvia sozinho do próximo golpe** (não de agarrão), quem bateu fica 0,9 s aberto. G, vida, socos: iguais. Sem passiva.
    Tudo está no jogo: 12 clipes, servidor, bots, textos da loja e 20 testes. Falta ele jogar e dizer se o Mascarado ficou fácil demais.
62. Plano do combate aéreo pedido por ele (`docs/PLANO_COMBATE_AEREO.md`): problemas achados no código e três etapas. Ele corrigiu: "Eu tô falando de lutar no ar", então o centro virou a troca de golpes no céu (combo próprio, perseguir, aparar). **Só plano**, esperando o sim para a página HTML.
63. Ele pediu bom combate **no chão** para quem voa ("maioria dos ataques estão focados em combate no céu mais maioria dos heróis são terrestres"). Página "Luta no chão e no céu" com 8 cenas: combo próprio
    de cada variante e a habilidade do céu que muda com o pé no chão (Cravada, Carga, Rasteira, Captura), mais os três finais do ar e a troca de golpes. Página aprovada.
64. "Coloca tudo no jogo" (28/12): a página inteira e o plano do céu foram para o jogo (seções 7 e 8). Bots, textos da loja e dica "Luta no ar" para quem voa. (As primeiras contas de equilíbrio deste dia valem nada: na simulação os projéteis atravessavam as pessoas. Ver 65.)
    O app caiu durante os testes e a versão 69 do lugar ficou com 102 sobras (corpos, `ServicesLab`, `Remotes`, `CityState`, `MatchBots`). Foram apagadas. **Depois de uma queda, conferir a cena e comparar os scripts antes de salvar.**
65. "Balanceia" (28/12). A simulação foi corrigida (projétil acerta gente, prédio para o especial do Ímã) e tudo foi medido de novo. **Só mudou a vida do Prisioneiro: 1150 → 1450** (perdia para o Fulgor: ganhava 35%). Mais dano ou menos recarga nele não ajudavam.
    Os bots do Ímã soltam o arremesso em .45 s (era 1,1) e a esfera em 1,2 s, também de perto. Resultado, em vitórias da variante: contra **um** herói, Calvo 92 a 100%, Mascarado 92 a 100%, Invasor 75 a 100%, Prisioneiro 63 a 95%; contra **dois**, de 0 a 32%; contra **três**, 0%.
    A proposta antiga (baixar Calvo, Mascarado e Invasor) foi descartada: vinha da simulação errada.
66. **Unbreakable**, quarto herói (28/12), com rig e ficha dele, e "vai lutar tanto aéreo quanto terrestre como todos os personagens que voam". Quatro golpes com forma de chão e de ar, passiva com barra, combo próprio, 28 animações, bots, testes e página HTML. Foi direto para o jogo, como os outros heróis de ficha, com a página ao lado.
    No caminho: a pose de uma pegada cobria a do trecho seguinte (arrastar, carregar). `RigAnimator` agora solta a pose quando o golpe muda de `Channel` no meio; vale também para o Mascarado. Os bots não gastam mais golpe de chão em quem está alto demais (`reachUp`).
67. **Máscara do Mascarado com física** (28/12: "extrai o modelo... usando exatamente aquele modelo... primeiro em html"). `tools/mask_model.py` tira o acessório "Shiesty Mark Variant" do rig para `models/mascara/` (glb, obj, textura; 384 cantos, 523 triângulos, sem redesenhar nada).
    `docs/animacoes/mascara.js` é só código, separado da animação, como a capa: rede de 9 x 7 pontos presa no nariz; faixa e olhos firmes. Bate no rosto (cilindro com queixo chanfrado), no peito e nas mãos; nunca cobre os olhos. Parada, é idêntica ao original.
    No jogo no mesmo dia ("pode enviar e coloca no jogo"). Antes do envio vi que o modelo é de outro criador e refiz uma parecida; ele perguntou "é o mesmo modelo?" e avisou que **tem permissão do criador**: a refeita foi descartada e entrou a original. Lição: quando ele pede "exatamente aquele modelo" e há dúvida de autoria, **perguntar antes** de refazer.
    ⚠ Aprendido: peito e braços têm de andar junto com a cabeça **dentro** de cada quadro (sem isso o pano treme correndo). A capa do Ímã tinha o mesmo defeito: arrumado em `CapeSim.step` (`cape.was`).
68. **Unbreakable: parado, guarda e M1 refeitos** (29/12), primeiro na página, depois no jogo ("coloca todas essas suas atualizações no jogo").
69. **Web-Man: página com 15 cenas, rosto pintado na cabeça e balanço de teia jogável** (29/12), esperando ele ver. Detalhes na seção 6.
70. **Web-Man: postura revisada** (29/12): parado em pé, pernas presas no quadril, tronco reto nos golpes; `prumo.js` e `tools/pose_check.mjs`. Detalhes na seção 6.
71. **Web-Man no jogo** (29/12): servidor, balanço, linha na variante, quatro golpes, passiva, bots, HUD, celular, sons, menu de teste, 18 testes e simulação das teclas. Três envios com o ok dele. O enrolar de teia foi refeito depois da foto: parecia ripa solta em volta do corpo, agora encosta nos braços.
72. **Web-Man: curva na queda e riscos do sentido** (29/12, depois de ele jogar): "não está conseguindo fazer curva no ar quando está caindo". Causa: acima de 62 studs/s o empurrão do direcional era zerado se ele apontasse um pouco para a frente. Agora a velocidade gira em vez de somar.
73. **Web-Man mais resistente e sentido útil** (29/12): "tá morrendo mto rápido em um 1v1 e o sentido tá meio inútil". Vida 640 → 680, reflexo automático, aviso antes do golpe, janela da esquiva .32 → .45 s. Os bots dele reagiam em .05 s e escondiam o problema na simulação.
74. **Duas capas do jogo em 3D** (29/12): "Cria umas 2 capas para o jogo em 3D faz bem bonito". Feitas no Blender, fora do Rustudio (`capas/`, seção 32).
75. **Capas, segunda versão** (29/12): "Deixa menos slop, não esta ruim, eu gostei de como está". Título com o nome do jogo. Primeiro ele escreveu "Heros Unbound" e depois corrigiu: **"Heroes Unbound"**. Mesma ideia, cenas refeitas (`capas/*_v2.py`, seção 32).
76. **Gente da rua com vida própria** (29/12): "quero que eles tenham uma ia própria", "se escondam quando estiver com medo", "sobreviver mas com alguns ossos quebrados", "quero que os carros façam as curvas". Página "Gente da rua" criada (seção 32); depois "Pode colocar no jogo": feito.

`git log` tem um commit por etapa.
77. **Roupa do Web-Man em alta resolução** (29/12): desenhei texturas novas, ele achou "meio paia" e mandou esquecer. Nada foi para o jogo; fica a roupa atual. Não oferecer de novo.
78. **Sinister, 5ª variante** (30/12): "Escolha uma daqueles templates de moveset... faça a nova variante Sinister". Código e números prontos no repositório; tirado do lugar porque ele ainda não quer no jogo. Depois: a capa dele com ossos, como a do Ímã (ele tem a autorização do dono do modelo); a física já aparece na página, falta o jogo.
79. **Animações refeitas** (30/12): "fazer um reanimate das animações do unbreakable do web-man e do sinister... tão estranhas então quero que vc capriche". 28 + 57 + 34 clipes refeitos e a página com adversário e antes/agora. Fora do jogo até ele pedir.
80. **Animações refeitas, 2ª vez** (30/12): "As animações ainda estão estranhas agora elas parecem duras não parece algo bem feito". Motor novo (`fluxo.js`) e combos encadeados. No combo do Unbreakable: peito de 46° para 17° por quadro, pico de aceleração das pontas de 1,61 para 0,44 (a referência da skill, nota 8 de 10, tem 17° e 0,67).
81. **Sinister e as animações refeitas no jogo** (30/12): "Coloca tudo isso no jogo o mark sinistro as animações etc". Compactador de clipes, dois testes novos, bot que completa a caçada e números dele acertados. A capa com ossos veio depois (item 85).
82. **Golpes com estalo** (30/12): "Eu só acho que as animações estão suaves demais". Mesmas poses, tempo com contraste (seção 19).
83. **Skin Miles do Web-Man** (30/12): 12 quadros por segundo e borrões como no vídeo dele. Três versões no mesmo dia: membro sempre escondido (estranho), sempre visível, e a final: some no soco, se multiplica no giro, fica na corrida.
84. **Web-Man escala paredes e borrão da Miles mais forte** (30/12): "coloque uma habilidade nova no web-man que é escalar parede não faz como uma skill mais como uma habilidade". Seções 6 e 19.
85. **Capa do Sinister com física** (30/12): "Coloca a física na capa do sinister". Um envio, troca da peça no molde, um teste novo. Seção 7.

---

## 32. Arquivos salvos e páginas

**Capas do jogo** (`capas/`): duas imagens 1920×1080, cada uma com e sem título. `capa1_choque` (de dia, Unbreakable contra Prisioneiro entre os prédios) e `capa2_por_do_sol` (os cinco heróis na cidade destruída, as quatro variantes no céu). Blender 5.2 pelo pip (`bpy`), Cycles, com a cidade de `trailer/data`, os rigs de `models/rigs` e os ângulos de pose dos clipes do jogo. `kit.py` = peças, personagens, efeitos; `capa1.py` e `capa2.py` = cenas (posição na tela, pose, luz); `titulo.py` = letras 3D; `grade.py` = névoa, brilho e cor; `fechar.py` = junta tudo. Refazer: `HDRI=capas/material python capas/capa1.py <pasta>/c1 1920 80`, `titulo.py <pasta>/t_stack.png 1100 48 capas/material/barlow.ttf stack` (na 2, `t_line.png 1700 ... line`) e `fechar.py <pasta> 1`. Prévia: largura 960, 14 amostras, meio minuto. Céus do Poly Haven (CC0), letra Barlow Condensed (OFL). Sem o Mystic Bê (é skin de ADM).

**Capas, segunda versão** (a que vale): `capa1_choque_v2` e `capa2_por_do_sol_v2`, com e sem título. Cenas em `capa1_v2.py` e `capa2_v2.py`, cor em `fechar_v2.py`. As letras são objetos da cena (letreiro num telhado; letras em pé na avenida), em Roboto Condensed como a interface, creme e vermelho de variante. Ônibus, van, banca, poste e hidrante vêm dos modelos do jogo: `node capas/rua_export.mjs` gera `capas/material/rua.json`. Poeira em volume (`kit.dust`). Refazer: `HDRI=capas/material python capas/capa1_v2.py <pasta>/n1 1920 56`, o mesmo com `<pasta>/k1 ... clean` para a parte sem título, e `fechar_v2.py <pasta> 1`. Prévia: 960 e 10 amostras, meio minuto.
Trocar só o título: `capa1_v2.py <pasta>/t1 1920 56 title` desenha a faixa de baixo e `fechar_v2.py` a põe sobre o `n1.exr` da mesma pasta (metade do tempo).

**Trailer de teste** (`trailer/`): vídeo feito fora do Rustudio, com a cidade (cópia em `trailer/data`) e os rigs exportados (`models/rigs`). `herois_vs_variantes_trailer.mp4`, 61 s, 1280×720, 24 quadros. Um corte só: rua, céu com as variantes, luta; depois a despedida do Charlie e do Mystic Bê e a cidade em chamas. `scene1.js` e `scene2.js` são as duas tomadas, `render.js` gera os quadros, `sound.py` o som, `CREDITOS.md` os autores dos sons (precisam ser citados se o vídeo for postado). Não muda nada no jogo.

No celular dele, em `/sdcard/Download/`:
- `HeroesUnbound.rbxl`: **versão atual**. Único lugar com os rigs dele.
- `HeroesUnbound_antes_capa_sinister.rbxl`: com a escalada, o Sinister ainda com a capa dura.
- `HeroesUnbound_antes_escalada.rbxl`: com a skin Miles, antes de escalar parede e do borrão mais forte.
- `HeroesUnbound_antes_miles.rbxl`: com os golpes com estalo, antes da skin Miles (o Miles original ainda no Workspace).
- `HeroesUnbound_antes_estalo.rbxl`: com o Sinister e as animações mais lisas, antes do estalo nos golpes.
- `HeroesUnbound_antes_animacoes.rbxl`: antes das animações refeitas e do Sinister no jogo.
- `HeroisVsVariantes.rbxl`: versão com o nome antigo (antes da troca de nome).
- `HeroisVsVariantes_antes_gente_viva.rbxl`: antes da gente da rua com vida própria e das curvas do trânsito.
- `HeroisVsVariantes_antes_webman2.rbxl`: com os golpes novos do Unbreakable, antes do Web-Man no jogo.
- `HeroisVsVariantes_antes_webman_jogo.rbxl`: antes dos golpes novos do Unbreakable e do Web-Man no jogo.
- `HeroisVsVariantes_antes_webman.rbxl`: com o rig do Web-Man no workspace, antes do herói.
- `HeroisVsVariantes_antes_limpeza.rbxl`: com a luta nova e 102 sobras de teste na cena.
- `HeroisVsVariantes_antes_unbreakable.rbxl`: com o rig do Unbreakable ainda no workspace, antes do herói.
- `HeroisVsVariantes_antes_briga.rbxl`: antes da luta no chão e no céu.
- `HeroisVsVariantes_antes_graficos.rbxl`: antes das configurações gráficas avançadas.
- `HeroisVsVariantes_antes_manto_novo.rbxl`: com a primeira forma da nossa capa.
- `HeroisVsVariantes_antes_capa.rbxl`: com o manto da loja, antes da capa que balança.
- `Herois_vs_Variantes_antes_movesets_variantes.rbxl`: com os golpes antigos das variantes.
- `Herois_vs_Variantes_antes_sem_aneis.rbxl`: com os anéis neon nos efeitos.
- `HeroisVsVariantes_antes_emote_edit.rbxl`: antes do emote Edit.
- `HeroisVsVariantes_antes_buff.rbxl`: antes dos golpes novos do El Colorado.
- `Herois_vs_Variantes_antes_texturas_proprias.rbxl`: com a roupa do El Colorado em peças e as texturas de partícula do Roblox.
- `Herois_vs_Variantes_antes_roupa_colorado.rbxl`: com a camisa e a calça originais do El Colorado e os efeitos de partícula.
- `Herois_vs_Variantes_antes_el_colorado.rbxl`: com o rig do El Colorado ainda no workspace, antes do herói.
- `Herois_vs_Variantes_antes_prison_bean.rbxl`: com os dois ADMs, antes da skin Prison Bean Hair.
- `Herois_vs_Variantes_antes_time_neutro.rbxl`: com o Mystic Bê, antes do time neutro e da Guerra bot.
- `Herois_vs_Variantes_antes_mystic_be.rbxl`: antes da skin de ADM.
- `Herois_vs_Variantes_antes_musica_emotes.rbxl`: antes da música do BirdBrain.
- `Herois_vs_Variantes_antes_konton_boogie.rbxl`: antes do segundo emote.
- `Herois_vs_Variantes_antes_skins_bots.rbxl`: com a skin Pim, antes de escolher a skin dos bots.
- `Herois_vs_Variantes_antes_skin_pim.rbxl`: com a skin Charlie, antes da Pim (guarda o "Pim Flare" no tamanho original).
- `Herois_vs_Variantes_antes_skin_charlie.rbxl`: com van, caminhão e ônibus dirigidos, antes da skin Charlie.
- `Herois_vs_Variantes_antes_dirigir_pesados.rbxl`: com o mapa novo, antes de dirigir van, caminhão e ônibus.
- `Herois_vs_Variantes_antes_mapa_novo.rbxl`: antes de trocar as peças da rua no mapa.
- `Herois_vs_Variantes_antes_pontos_de_onibus.rbxl`: com os ônibus e as peças da rua, antes de virar os pontos.
- `Herois_vs_Variantes_antes_pecas_da_rua.rbxl`: com as janelas e o Yourself, antes dos ônibus com passageiros e das peças da rua.
- `Herois_vs_Variantes_antes_janelas_e_yourself.rbxl`: com o menu de animações, antes das janelas, do botão Skins e do roubo animado.
- `Herois_vs_Variantes_antes_painel_animacoes.rbxl`: com as cinco telas, antes da parte de animações do menu.
- `Herois_vs_Variantes_antes_telas_novas.rbxl`: com os sons, antes das cinco telas.
- `Herois_vs_Variantes_antes_fatia4.rbxl`: com os bots espertos, antes dos sons e da fatia 4.
- `Herois_vs_Variantes_antes_bots_espertos.rbxl`: com os pedestres novos, antes dos bots que voam e caçam.
- `Herois_vs_Variantes_antes_pedestres_novos.rbxl`: cidade viva com os pedestres antigos.
- `Herois_vs_Variantes_antes_cidade_viva.rbxl`: antes do voo sem limite, da carona fácil e da cidade viva.
- `Herois_vs_Variantes_antes_queda_ao_sair.rbxl`: com a animação de sair, antes de corrigir a queda.
- `Herois_vs_Variantes_antes_sair_carro.rbxl`: com a carona, antes da animação de sair do carro.
- `Herois_vs_Variantes_antes_carona.rbxl`: antes da carona no voo.
- `Herois_vs_Variantes_antes_dirigir_todos.rbxl`: antes de todos dirigirem.
- `Herois_vs_Variantes_antes_menu_beta.rbxl`: antes do menu aberto a todos.
- `Herois_vs_Variantes_antes_emotes.rbxl`: antes dos emotes.
- `HvV_backup_27_antes_dos_ajustes_do_carro.rbxl`, `HvV_backup_26_antes_do_carro.rbxl`, e os backups anteriores.

Páginas (privadas dele): carro https://claude.ai/artifact/PW2DMFKj6PXuEk6QYvL8v4, entrar e sair do carro https://claude.ai/artifact/UjaV4vncZ1BLwEnBEJkFcy,
emote de dança https://claude.ai/artifact/M6GpLkDw9sLYNvYKtdGbby, loja de emotes e roleta https://claude.ai/artifact/PpEhQShURzW3w6tnNUS1sK (`docs/animacoes/emotes.html`),
Konton Boogie https://claude.ai/artifact/AbhSctemPNo9rrTg2kfAYs (`docs/animacoes/konton.html`),
Emote da edit https://claude.ai/artifact/E1jLwPZWYf12nMhQRSA9C3 (`docs/animacoes/edit.html`),
capa ao vento https://claude.ai/artifact/JUmuKceEDSa82Vn9HhF6oU (`docs/animacoes/capa.html`),
gráficos avançados https://claude.ai/artifact/BZJc6dHL6MEdZmWiU7mG7K (`docs/animacoes/graficos.html`; `tools/pagina_graficos.sh <pasta>` junta os arquivos),
El Colorado, três golpes https://claude.ai/artifact/UVpQaZEHQvy2o6F6Sg1mbs (`docs/animacoes/colorado.html`; `tools/pagina_colorado.sh <pasta>` junta os arquivos),
máscara do Mascarado https://claude.ai/artifact/5wedfUzU52gLbTUwFswHbG (`docs/animacoes/mascara.html`; `tools/pagina_mascara.sh <pasta>` junta os arquivos),
**Animações refeitas** https://claude.ai/artifact/ETUZaBczxMcqq3uBiXwMXt (`docs/animacoes/reanimacao.html`; lista das cenas em `reanimacao_lista.js`; `tools/pagina_reanimacao.sh <pasta>` junta os arquivos; mostra a capa do Sinister com física),
Web-Man, golpes e balanço https://claude.ai/artifact/LDWNXQn6T9vymriRZiDyT3 (`docs/animacoes/webman.html`; `tools/pagina_briga.sh <pasta> webman` junta os arquivos),
Gente da rua https://claude.ai/artifact/A3BkvqekhWUNLJzzYpUKgc (`docs/animacoes/gente.html`, `gente.js`; `tools/gente/pagina.sh` grava as cenas com o código do jogo no simulador e junta os arquivos),
Unbreakable, golpes no chão e no ar https://claude.ai/artifact/C11YqNrZ2f4dqobKHCPBkP (`docs/animacoes/unbreakable.html`; cenas em `unbreakable.js`; `tools/pagina_briga.sh <pasta> unbreakable` junta os arquivos),
luta no chão e no céu https://claude.ai/artifact/UY3T1ZYnStDr3xsJFDfLsr (`docs/animacoes/briga.html`; golpes em `briga_clips.js`, no formato de `Clips`; `tools/pagina_briga.sh <pasta>` junta os arquivos),
carona no voo https://claude.ai/artifact/Xt7sMbpknwu4WHSmeV3DSj (`ui/mockups/carro/carona.html`),
pedestres novos e roubar o carro https://claude.ai/artifact/ThvTAYPAbtp5NXFwfBuLRZ (`ui/mockups/carro/rua.html`),
entrada, sorteio, fim de partida, loja e dicas https://claude.ai/artifact/8UacF92oAc1v8JwX1wFrrT (`ui/mockups/fatia4/`),
peças da rua https://claude.ai/artifact/NPK7btic31WB5Phkim1E7D (`ui/mockups/props/`),
entrar, sair e roubar a van, o caminhão e o ônibus https://claude.ai/artifact/J8L6u2Kk2o6kxudv41fwyc (`ui/mockups/veiculos/`).
Pedido original completo: resumido nas seções 2 e 4; o texto inteiro só existe no arquivo que ele enviou.
