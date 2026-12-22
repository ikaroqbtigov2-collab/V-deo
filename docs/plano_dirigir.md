# Plano: entrar no carro e dirigir

Estado: as quatro etapas estão no jogo, conferidas no modo edição. Falta o teste jogando (a sensação de pilotar, a rede e o celular).

## Quem faz o quê

Um campo novo em `HeroData` / `VariantData` decide o que a tecla V faz: `car = "drive"` ou `"lift"`.

| Personagem | V |
|---|---|
| Fulgor (laser) | entra e dirige. Deixa de erguer carro |
| Ímã | continua como hoje (o metal obedece a ele) |
| Variantes | continuam erguendo e arremessando |

Herói novo sem voo e sem força: basta pôr `car = "drive"`. O servidor confere o campo; o cliente só muda o botão.

## O que o código de hoje obriga a resolver

1. **V vale para todos.** `CombatService.grabCar` só olha o time. Passa a olhar o campo `car`.
2. **O trânsito é só imagem.** Cada cliente desenha os 44 veículos, ancorados e sem colisão. O carro dirigido
   atravessaria todos. O servidor já sabe onde eles estão (`TrafficRules.vehicleAt`): quando um encostar no carro
   dirigido, vira carro físico (`TrafficService.take`) e leva a batida. Isso vale também para o carro parado na pista.
3. **O carro atual não tem interior** (15 blocos maciços). Dirigir depende do carro novo do HTML.
4. **O Fulgor não cabe no carro novo.** Sentado ele tem 3,24 studs; o banco está a 1,8 e o teto por dentro a 4,86.
   Passa 0,2 do teto. O teto sobe 0,4. Os braços também furariam a porta: o banco vai 0,3 para o meio e a pose
   leva as mãos ao volante.
5. **Limite de 8 carros físicos.** Ao passar do limite, o mais velho some, e hoje isso não olha se alguém está
   usando. Carro dirigido ou carregado nunca pode ser reciclado.
6. **Tranco de golpe.** `CombatService.hit` empurra o corpo da vítima. Com o herói preso ao carro, arrancaria o carro
   junto. Dentro do carro o golpe vai para a lataria.

## Entrar e sair

- Perto de um carro ou táxi (até 10 studs), aparece "Entrar no carro" (V, botão do carro no celular, D-pad para cima).
  Há 32 deles no trânsito. Van e ônibus ficam de fora.
- Se o carro estiver andando, ele freia. Porta abre, 0,6 s, porta fecha, câmera vai para trás do carro.
- V sai pela porta do motorista; se ela estiver bloqueada, pela outra; se as duas estiverem, por cima.
- Sai à força: carro destruído, carro virado por 2 s, variante pega o carro, herói cai, fim da partida.
- Um motorista por carro. Sem passageiro nesta versão.

## Dirigir

**Pedido do usuário (prioridade desta parte): o carro precisa ter uma sensação boa de pilotar.** A etapa 2 só fecha quando ele dirigir e aprovar.

Ideias para chegar lá (sugestões, ainda não aprovadas):
- Resposta na hora ao apertar o controle, com peso ao ganhar velocidade, frear e virar.
- Curva fechada devagar e mais aberta rápido, sem capotar à toa.
- Derrapagem no freio de mão fácil de segurar e de sair.
- Carroceria inclina na curva, abaixa a frente ao frear e balança ao parar, sem parecer mola.
- Câmera suave, que abre com a velocidade e não treme.
- Todos os números num módulo de dados, para ajustar rápido depois de cada teste dele.

| Número | Valor |
|---|---|
| Velocidade máxima | 78 (correr = 28, trânsito = 46, voo = 52 a 96) |
| Ré | 24 |
| 0 à máxima | cerca de 3 s |
| Em calçada e grama | 70% da máxima |

- W/S acelera e freia/ré, A/D vira, Espaço é o freio de mão (derrapa).
- Celular: o direcional acelera e vira; aparecem só Freio de mão, Rajada e Sair.
- Controle: gatilhos aceleram e freiam, analógico vira.
- Câmera de perseguição que abre com a velocidade. Shift lock desliga enquanto dirige.
- Física: quatro raios (um por roda) seguram o carro no chão e sobem o meio-fio; a velocidade é calculada em um
  módulo puro. É o jeito do voo atual, sem depender de `VehicleSeat` e molas do motor.

## Luta

- **Q (Rajada Ocular) funciona ao volante**, com o mesmo aquecimento.
- **R (Propulsão) ejeta** o Fulgor para cima do carro em movimento.
- E, G, soco, bloqueio e esquiva ficam desligados dentro do carro.
- Atropelar inimigo no chão: dano `(velocidade - 25) x 0,6`, no máximo 34, uma vez a cada 1,2 s por alvo.
- Lataria com 320 de vida: segura 70% do dano, 30% passa para o herói. Em 35% solta fumaça. Em zero, ele é jogado
  para fora com 40 de dano e espera 4 s para entrar em outro.
- Variante que apertar V num carro com motorista joga o motorista para fora e fica com o carro.
- Bater em construção usa a destruição que já existe, com força = metade da velocidade: 30 quebra poste e banco,
  70 abre buraco na parede. Cada batida gasta lataria e velocidade.
- Pedestre pula para o lado e foge. Ninguém é atropelado.

## Peso

- Trânsito: modelo leve (72 blocos). Perto da câmera e parado na mão de alguém: detalhado reduzido, meta de 600 blocos.
- Por baixo, motor e porta-malas só aparecem com o carro erguido ou destruído.
- Qualidade baixa e celular: detalhado só no carro que você dirige.

## Arquivos

| Arquivo | O que |
|---|---|
| `Shared/City/DriveRules.luau` (novo) | contas puras: aceleração, curva, dano da batida, saída |
| `Shared/Config/DriveConfig.luau` (novo) | todos os números acima |
| `Services/DriveService.luau` (novo) | entrar, sair, dono da física, lataria, conferência |
| `Controllers/DriveController.luau` (novo) | controles, câmera, rodas, velocímetro |
| `ServerStorage/Tests/DriveSpec.luau` (novo) | testes |
| `VehicleKit`, `TrafficService`, `TrafficController` | carro novo, contato com o trânsito, reserva |
| `CombatService`, `CombatController`, `TouchController` | V por personagem, golpe na lataria, botões |
| `RigAnimator` / `Clips` | pose ao volante |

## Segurança

O cliente pede `Enter`, `Exit` e `Horn`, com limite de pedidos. O servidor confere personagem, partida, distância,
carro livre e se está atordoado. O motorista cuida da física do próprio carro; o servidor confere velocidade (até 35%
acima da máxima) e saltos de posição. Quem passar disso perde o carro. Dano, lataria e destruição são só do servidor.

## Etapas (cópia do lugar antes de cada uma)

1. **Carro novo no jogo**: leve no trânsito, detalhado de perto, teto e banco ajustados, táxi. Erguer e a Montaria do Ímã
   refeitos para as medidas novas (17 de comprimento, 5,7 de altura).
2. **Entrar, dirigir e sair**: física, câmera, pose, PC, celular e controle.
3. **Batida e luta**: trânsito, construção, atropelar, lataria, Q e R.
4. **Acabamento**: velocímetro e lataria na tela, faróis à noite, fumaça, marca de pneu, "trazer um carro" no menu de teste.

## O que dá para conferir sem o Play

Contas em `DriveSpec` (acelerar, virar a esquina de 28 studs, frear), entrar/sair/tomar o carro no servidor, golpe na
lataria, reciclagem, e fotos do Fulgor sentado e das portas. A sensação de dirigir, a câmera, o atraso com dois
jogadores e o toque no celular vão para a lista de teste manual.

Conferido no modo edição, só leitura: o Rustudio tem `AssemblyAngularVelocity`, `ApplyAngularImpulse`, `RootPriority` e raio
no asfalto (altura 0,4). Falta provar no jogo a troca de dono da física para o motorista.

## Animação de entrar (feita em HTML)

`ui/mockups/carro/entrar.html` (poses em `entrar.js`, carro em `carro.js`, boneco em `boneco.js`). 312 quadros a 60 por segundo, 5,2 s; em "Ritmo de partida" (1,7x) leva 3,1 s.

- Marcas: porta abre 47 a 106, senta 134 a 150, porta fecha 188 a 216, mãos no volante 236, partida 262.
- No carro: teto 0,4 mais alto, bancos 0,2 para o meio, volante em (1,66; 3,24; -1,25) com raio 0,52.
- No jogo: o código leva o personagem pelo caminho `BODY`; as seis juntas são gravadas a partir de `ENTRAR.solve` e `ENTRAR.root`. A entrada em 0,6 s do plano precisa de uma versão curta (da mão na maçaneta até sentar) ou de deixar o jogador pular a cena.
