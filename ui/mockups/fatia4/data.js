// What the game's own data files say today (HeroData, VariantData, EconomyConfig). Players and skins are samples.
const WHO = {
  Flare:  { name:'Fulgor', team:'h', life:640, line:'Plana com o laser e dirige', moves:[['Q','Rajada Ocular','Tiros curtos de laser pelos olhos.'],['E','Raio Contínuo','Segura para manter o raio. Os olhos esquentam.'],['R','Propulsão','Mira no chão e plana com o laser.'],['G','Olhar Solar','Três segundos de um raio que atravessa tudo.']] },
  Magnet: { name:'Ímã', team:'h', life:700, line:'Voa em cima de carro', moves:[['Q','Arremesso de Carro','Puxa um carro da rua e arremessa.'],['E','Esfera de Sucata','Junta metal em uma bola e solta.'],['R','Montaria de Aço','Voa em cima de um carro.'],['G','Queda dos Prédios','Arranca prédios do chão e derruba no alvo.']] },
  Tyrant: { name:'Calvo', team:'v', life:1000, line:'Equilibrado', moves:[['Q','Investida voadora','Avança voando e derruba quem estiver na frente.'],['E','Agarrar e arremessar','Puxa alguém e joga longe.'],['R','Palma sônica','Empurra todo mundo em volta.'],['G','Queda Meteoro','Cai do alto e abre o que estiver embaixo.']] },
  Butcher:{ name:'Prisioneiro', team:'v', life:1150, line:'Lento e pesado', moves:[['Q','Soco carregado','Um soco que atravessa parede.'],['E','Arremessar carro','Joga o carro mais perto.'],['R','Pisão','Treme o chão em volta.'],['G','Prédio Abaixo','Derruba o prédio da frente.']] },
  Comet:  { name:'Mascarado', team:'v', life:800, line:'Muito rápido', moves:[['Q','Rasante','Passa voando baixo e acerta no caminho.'],['E','Golpes em sequência','Vários socos seguidos.'],['R','Giro no ar','Gira e afasta quem está perto.'],['G','Barreira do Som','Atravessa a rua e quebra o que tocar.']] },
  Ember:  { name:'Invasor', team:'v', life:900, line:'Área', moves:[['Q','Raio dos olhos','Um raio reto que fura parede.'],['E','Explosão curta','Estoura tudo que está perto.'],['R','Rastro quente','O chão por onde passa queima.'],['G','Sol Caído','Uma bola de fogo cai no alvo.']] },
};
const SKINS = [
  { id:'s1', of:'Flare', price:600, rare:'Comum' }, { id:'s2', of:'Flare', price:1500, rare:'Rara' }, { id:'s3', of:'Magnet', price:600, rare:'Comum' },
  { id:'s4', of:'Magnet', price:4000, rare:'Lendária' }, { id:'s5', of:'Tyrant', price:1500, rare:'Rara' }, { id:'s6', of:'Butcher', price:600, rare:'Comum' },
  { id:'s7', of:'Comet', price:4000, rare:'Lendária' }, { id:'s8', of:'Ember', price:1500, rare:'Rara' },
].map((s, i) => ({ ...s, name:'Exemplo ' + (i + 1) }));
const NOTES = {
  entrada:'Filmado na sua cidade, com os seus personagens, no modo edição. Todo mundo vê a mesma cena no começo da partida e pode pular.',
  sorteio:'Só quem virou variante vê. A fita freia sozinha e para no personagem sorteado, sem dar tranco.',
  fim:'Doze segundos, com o time que ganhou no fundo. Os nomes e os números são de exemplo.',
  loja:'Vire o personagem arrastando e aproxime com a roda ou dois dedos. As oito skins são de exemplo: as de verdade esperam os seus rigs.',
  dicas:'Aparecem uma vez só, na primeira partida. Cada uma some quando a pessoa faz o que ela pede.',
};
