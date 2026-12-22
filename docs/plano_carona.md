# Plano: carona no voo

Estado: **no jogo** (22/12/2026), conferido só no modo edição. O que vale hoje está em `docs/JOGO.md`, seção 10.
Página: `ui/mockups/carro/carona.html` (a animação está em `carona.js`, sem cena nem tela).

Pedido dele: "O player que voa como herói pode oferecer ajuda a um que não voa, assim o que não voa pode segurar nele
e voar junto com ele."

## Quem

- **Pilota:** herói que está voando. Hoje só o **Ímã**, durante a Montaria de Aço (R): nenhum herói tem voo próprio
  (`flies = false` nos dois). Herói novo que voe sem carro precisa de uma segunda pose (o passageiro nas costas).
- **Passageiro:** outro herói, no chão, livre (sem carro, sem atordoamento, sem canal aberto). Um por vez.
- Variantes ficam de fora: o pedido fala em herói.

## Como funciona

| Passo | Pilota | Passageiro |
|---|---|---|
| Oferecer | V / D-pad cima / botão "Oferecer carona" (só aparece com aliado a até 16 studs e o carro baixo) | vê "Aceitar carona" |
| Aceitar | espera até 6 s, segue podendo voar (sair de perto cancela) | T / D-pad direita / botão "Aceitar carona" |
| Subir | carro parado por cerca de 1,2 s | mão, puxão, teto |
| Voar | voa normal | segura; mira e atira com Q e E; não anda, não soca |
| Soltar | V | T ou pular |

- Botões do celular na fileira de cima, com toque parado (`bindTap`), como os do carro: longe do direcional, dos golpes
  e de onde o polegar vira a câmera.
- **Tempo:** a Montaria dura 14 s. Com passageiro, sugestão de 22 s. O tempo não recomeça a cada carona.
- **Cai na hora:** pilota morre, perde o carro ou é arremessado; passageiro atordoado por golpe forte. Golpe leve não derruba.
- **R do Ímã (arremessar o carro):** o passageiro salta antes, para o lado.
- **Propulsão (R) do Fulgor:** salta do carro para cima, como já faz ao volante.
- Quem salta não é arremessado nem leva dano pela queda.

## Animação

- Etapas: oferece, aceita, firma a mão, puxa, se ajeita, voa, solta. Lado esquerdo = o mesmo espelhado.
- Mãos e pés são contatos: enquanto seguram, não escorregam. O passageiro responde às curvas e à arrancada um pouco
  depois do pilota, sem voltar (nada elástico). No Impulso ele segura com as duas mãos.
- Na partida, subir cai de 1,8 s para cerca de 1,2 s (a página mostra no tempo cheio).
- O Ímã com passageiro fica menos de lado (30 graus; sozinho são 52), para os braços não se cruzarem.

## No código

| Arquivo | O que |
|---|---|
| `Config/CarryConfig` (novo) | distâncias, tempos |
| `Services/CarryService` (novo) | oferta, aceite, solda dos dois corpos, soltar. O servidor confere time, distância, estado e frequência |
| `Combat/CarryPose` + `CarryFrames` (novos) | poses geradas de `carona.js`, como `DrivePose` |
| `RigAnimator`, `CombatController`, `TouchController`, `HudController` | poses, teclas, botões, dicas |
| `MagnetKit` | tempo maior com passageiro, saltar antes do arremesso |
| `ServerStorage/Tests/CarrySpec` (novo) | testes |

Cuidados já conhecidos: a solda não pode se chamar `SeatWeld` (o motor apaga); o corpo do passageiro fica sem colisão e sem
massa, para não puxar o voo; a física é do cliente do pilota.
