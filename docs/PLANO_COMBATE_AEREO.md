# Luta no céu e no chão: estudo e plano (28/12/2026)

**Já está no jogo** (28/12, "Coloca tudo no jogo"): o que vale hoje está em `JOGO.md`, seções 7 e 8. Este arquivo guarda o estudo. Ficou de fora, só se ele pedir: câmera que trava no alvo, barra de equilíbrio e seta de quem está fora da tela.

## Quem luta no ar hoje
Só as variantes voam, e elas são do mesmo time. A luta no ar é: variante contra herói pulando, Ímã em cima do carro (e carona), Fulgor planando a ~30 studs, El Colorado saltando na vítima da buzina. O plano tem que servir a quem voa **e** a quem está embaixo.

## Problemas achados
1. **A luta zera a cada 4 socos.** O 4º soco no ar joga a 96 studs/s; quando a vítima volta a agir (.9 s) está a ~38 studs, e o soco busca até 34 (`AirAssist.range`). Quem bateu fica livre em .85 s: os dois recomeçam juntos.
2. **O soco mira no lugar, não na pessoa.** A investida (`doM1`) vai reto para onde o alvo estava. Alvo parado: certeira. Alvo cruzando a 96 studs/s, a partir de 20 studs: chega a ~24 dele, fora dos 14,2 que o servidor aceita.
3. **Investida de graça:** sem custo nem espera, a cada soco, até 34 studs.
4. **A câmera não acompanha o alvo.** No celular o polegar gira a câmera ou bate.
5. **O corpo olha para a câmera, não para o alvo.** Ao chegar, `override` zera e `orient` usa `flatLook`; e nunca inclina para cima ou para baixo no soco.
6. **Pouca defesa.** Giro lateral: .14 s invulnerável, recarga 1,8 s. Impulso não protege. Depois do 4º soco não há nada para apertar.
7. **A altura não custa nada.** Não há teto; um herói de curta distância não alcança, e quase nada derruba quem voa (só alguns golpes).
8. **Fim de combo sempre igual:** voando, o 4º soco só joga na linha do soco; não dá para escolher.

## O que os bons fazem (só resumos de busca; as páginas não abriram pela rede daqui)
- **Seguir a vítima arremessada** (Dragon Ball: Sparking! Zero), com recuperação para quem apanha.
- **Quem apanha continua jogando** (Invincible VS: "active participant, even when you're getting hit"); a saída custa recurso.
- **Defesa de graça vira ciclo sem fim** (queixa de jogadores sobre o Super Counter de Sparking! Zero).
- **Perseguição tem alcance, e o passo lateral corta** (Gundam Versus). Gastar demais no ar deixa vulnerável no pouso.
- **Bloquear o voo na luta fica chato** (Anthem). Por isso: nada de combustível nem de proibir voar.
- **Trava boa troca de alvo fácil** e mostra os dois na tela.

## Plano
**Correção dele (28/12): "Eu tô falando de lutar no ar".** O centro é a troca de golpes lá em cima, não câmera nem derrubar quem voa. A primeira versão do plano errou nisso.

Mais três coisas do código: os socos no ar são **as mesmas animações do chão** (`Poses.m1`: soco1, soco2, soco3, chute); quem apanha no ar usa a mesma reação do chão; e golpe forte solta **poeira de chão no meio do céu** (`CombatVfx.ground` no "Hit").

### No chão: quem voa também briga com os pés no chão
**Pedido dele (28/12):** a maioria dos golpes das variantes é para o céu, e a maioria dos heróis é terrestre. Hoje as quatro usam os mesmos socos do chão, e 7 das 16 habilidades são centradas no céu. Fazer **antes** das etapas do ar: é o que mais aparece na partida.

**Combo próprio de cada uma**, no lugar dos socos iguais, com o mesmo dano por segundo de hoje:

| Variante | Jeito | Dano | Ritmo | Final |
| --- | --- | --- | --- | --- |
| Calvo | boxe | 7/7/7/12 | .32 s | chute que joga longe |
| Prisioneiro | lento e pesado | 8/8/9/14 | ~.45 s | dois punhos, enterra o herói ali mesmo |
| Mascarado | chutes rápidos | 6/6/6/12 | ~.27 s | calcanhar de cima para baixo |
| Invasor | cotovelo, joelho, palmas | 7/7/7/12 | .32 s | empurra o herói para trás, de pé |

**Habilidade do céu muda quando a variante está com o pé no chão** (mesmo botão, recarga e dano; voando continua a de hoje):

| Botão | Voando | No chão |
| --- | --- | --- |
| Calvo R | Rompe-céus | **Cravada**: levanta e enterra, 21 |
| Prisioneiro R | Queda meteórica | **Carga**: leva no ombro até uma parede, 23; na rua aberta larga em 30 studs |
| Mascarado Q | Rasante | **Rasteira**: por baixo do soco e do bloqueio, derruba, 14 |
| Invasor R | Interceptação | **Captura**: pega o braço no meio do soco e joga por cima, 22 (alvo voando: a de hoje) |

Só em texto, ainda sem animação: Agarrão aéreo corre com o herói pelo chão e pela parede; Caçada aérea e Domínio aéreo correm de herói em herói.

### Etapa 1: os golpes no ar
- **Combo próprio do ar**, corpo inteiro, 4 golpes: soco entrando com o ombro, joelhada, chute girando, e o final. Mesmo dano (7/7/7/12) e ritmo (.32 s) de hoje.
- **A briga anda pelo céu:** cada golpe leva os dois uns 6 a 8 studs, em vez de parados no mesmo ponto.
- **Três finais:** de dois punhos para baixo, gancho para cima, chute de dois pés para a frente. Pular, C ou nada (celular: ângulo da câmera).
- **Quem apanha reage no ar:** dobra no joelhaço, gira no chute, corpo solto quando é arremessado.
- Junto: soco segue o alvo, corpo vira e inclina para ele, sem poeira de chão no céu.

### Etapa 2: a briga continua
- **Perseguir:** Esquiva até .5 s depois do final voa até a vítima e bate de novo (para baixo se ela subiu, contra prédio se foi para a frente). 60% do dano, uma vez por sequência.
- **Descer junto:** no final para baixo, segurar o soco desce agarrado com a vítima até o chão ou através do prédio. Cuidado para não repetir o Rompe-céus do Calvo.
- **Recompor:** quem foi arremessado aperta Esquiva e para no ar, pronto para responder. Recarga 4 s.

### Etapa 3: defesa e troca de golpes
- **Troca de golpes:** os dois socam de frente quase juntos (.2 s) e os punhos se chocam: 1,6 s trocando golpes rápidos, apertando no ritmo. Quem acerta mais vence e arremessa o outro. Empate joga os dois para trás. Um terceiro que bater encerra. Espera 12 s.
- **Aparar:** bloquear até .2 s antes do golpe: passa por baixo e sai nas costas. Errou, fica só no bloqueio normal. Espera 6 s.
- **Giro lateral** corta a perseguição do soco.

### Quem não voa também luta lá em cima
- **Salto de briga:** herói que pula mirando em quem voa a até 45 studs sobe até ele, e fica no ar enquanto o combo acerta. Errou ou acabou a sequência, cai.
- Fulgor e Ímã usam o mesmo combo quando estão no alto; El Colorado ganha a versão atrapalhada dele.

### Depois, se ele quiser
Câmera que trava no alvo (tocar no inimigo no celular), equilíbrio que derruba quem voa, seta de ataque vindo de fora da tela. Bots aprendem os golpes novos no fim de cada etapa.

## Como fazer
- Golpes, reações e troca de golpes **primeiro em HTML**, dois personagens do jogo brigando no céu. Consertos sem visual novo podem ir direto.
- Aproveitar: `LegRules` (perseguir), `FlightController.override/face/knock`, `KnockUntil`, `setFlying`, `Passives`. Novo: `AirRules` (puro, com testes).
- O servidor confere distância, tempo e recarga de tudo, e decide a troca de golpes pelos toques recebidos, com limite de frequência.
- Simular 1x1, 1x2 e 1x3 antes de fechar os números.
- Riscos: câmera enjoar (suavizar, poder desligar), celular com atraso (tolerância do servidor), Mascarado forte demais fugindo (olhar primeiro o alcance de perseguir).
