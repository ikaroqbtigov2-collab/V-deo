# Combate aéreo: estudo e plano (28/12/2026)

Só plano: **nada disto está no jogo**. Números são propostas, sem simulação ainda. Problemas lidos no código, nunca vistos em jogo por mim.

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
### Etapa 1: consertos e câmera
- Soco acompanha o alvo no caminho; o corpo vira e inclina para ele (até 50°).
- Até 14 studs: como hoje. De 14 a 34: vira **investida**, um pouco mais lenta e visível, recarga 1,5 s; se for desviada, .5 s aberto.
- Giro lateral **corta** a perseguição por .35 s; invulnerável de .14 para .2 s.
- **Travar alvo:** câmera mantém os dois na tela, suave; lados = girar em volta dele. PC: botão do meio do mouse; controle: apertar o analógico direito; celular: tocar no inimigo (sem botão novo). Passar o olhar para o lado troca. Solta a mais de 160 studs ou 1,5 s atrás de parede. Desliga nos Ajustes.

### Etapa 2: combo que continua
- **Direção no 4º soco:** pular = para cima, C = para baixo, nada = para a frente. No celular usa o ângulo da câmera.
- **Perseguir:** Esquiva até .5 s depois do 4º soco voa atrás da vítima (150 studs/s) e abre outro combo com 60% do dano. Uma vez por sequência.
- **Recompor:** quem foi arremessado aperta Esquiva no rodopio e para no ar, .2 s protegido, recarga 4 s. Cedo demais: quem esperou pune.
- Teto: combo de variante 43 hoje; com perseguição 69 (11% da vida de um herói de 640).

### Etapa 3: derrubar quem voa
- **Equilíbrio** (100, só de quem voa): soco 8, 4º soco 20, golpe forte 30, raio 12 por segundo; volta 20/s após 2 s sem apanhar.
- Zerou: **queda** de 1,6 s, abre buraco onde cai, depois 10 s sem cair de novo. Um combo tira 44: sozinho é raro, dois ou três juntos conseguem (meta do jogo).
- Mostrador fino e discreto junto dos colchetes do alvo, sem neon. Marreta, buzina e agarrões continuam como estão.

### Etapa 4: acabamento
- **Choque:** duas investidas de frente se anulam e jogam os dois para trás.
- Seta na beira da tela para ataque vindo de fora da visão.
- Pausa curta no 4º soco, vento e poeira com as texturas nossas (sem anéis), sons da biblioteca.
- Bots: perseguem, recompõem, evitam ficar cercados quando o equilíbrio está baixo.

## Como fazer
- Poses novas (investida, perseguir, recompor, queda, choque) **primeiro em HTML**, com o modelo do jogo. Consertos sem visual novo podem ir direto.
- Aproveitar: `LegRules` (perseguir), `FlightController.override/face/knock`, `KnockUntil`, `setFlying`, `Passives`. Novo: `AirRules` (puro, com testes) e `LockController`.
- O servidor confere distância, tempo e recarga de perseguir, recompor e queda.
- Simular o equilíbrio 1x1, 1x2 e 1x3 antes de fechar os números.
- Riscos: câmera enjoar (suavizar, poder desligar), celular com atraso (tolerância do servidor), Mascarado forte demais fugindo (olhar primeiro o alcance de perseguir).
