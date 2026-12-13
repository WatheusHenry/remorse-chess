# Remorse Chess (protótipo 2D pixel art, Godot 4.8)

![Tela de início do Remorse](docs/screenshot.png)

<p>
  <img src="docs/mapa.png" alt="Mapa da campanha" width="49%">
  <img src="docs/batalha.png" alt="Batalha com peças culpadas" width="49%">
</p>

Xadrez completo (roque, en passant, promoção com escolha, xeque, mate, afogamento) + mecânica de culpa.

## Como abrir
1. Godot 4.8 ou mais novo → **Importar** → selecione o `project.godot` desta pasta.
2. **F5** para jogar (dois jogadores no mesmo PC).

## História
Aurélio, rei de Alvor, nunca tinha perdido uma batalha, e de tanto vencer ficou surdo, egoísta e soberbo. Na Batalha do Vau ele sacrificou um punhado de peões como isca; um deles sobreviveu e voltou como **Ermo, o Peão Bruxo**, que o amaldiçoou: todo soldado de Alvor que derruba um inimigo passa a carregar a culpa, e só o rei não sente nada. Enfraquecido, Alvor foi devastado por **Morvan, o Rei de Cinza**. Aurélio foge com o que sobrou para enfrentá-lo e quebrar a maldição, mas no caminho vai ter que encarar o que fez.

- **Prólogo ilustrado** (7 cenas) opcional. Depois de iniciar a campanha, acesse **Campanha → Prólogo** no menu.
- **Diálogos:** o Abade avisa da chegada dos inimigos acima do tabuleiro. Ermo e Aurélio falam sobre a primeira culpa e a primeira baixa, citando os nomes dos soldados. Quando as duas acontecem juntas, há uma única conversa. Também há falas no encontro com o General e na derrota.
- **Epílogo do Ato I** ao vencer o General: a revelação das Terras de Cinza e quem voltou com o rei.
- A história principal fica em `scripts/lore.gd`, os encontros em `scripts/roadside.gd` e a carta em `scripts/memory_book.gd`. As cenas são desenhadas em `scripts/story.gd` e a caixa de fala em `scripts/dialogue.gd`.

## Telas e controles
- **Campanha (roguelike, etapa 1):** atravesse o mapa do *Ato I - A Fronteira* até o chefe (General Cinzento).
  - Você começa com o rei Aurélio, o bispo **Abade**, Cavalo, Torre e 3 peões, cada soldado com nome (passe o mouse para ver).
  - **Morte permanente:** quem é capturado sai da campanha. **A culpa continua** de uma batalha para a outra; peão promovido continua promovido.
  - **Mapa da campanha:** suba pelas 9 etapas até o chefe usando a roda do mouse, arrastando ou com ↑/↓. Para voltar à sua posição, clique na seta no centro da borda inferior do mapa ou pressione **Home**. A lateral mostra a próxima etapa, a força do exército, as vitórias, os caídos e os culpados.
  - **Escolha da rota:** as trilhas douradas levam aos destinos disponíveis. Passe o mouse sobre um destino para ver os caminhos em creme e uma dica de uma linha. Nos destinos disponíveis, ela compara a tropa com a sua ou indica a ação da parada. O selo redondo indica a quantidade de inimigos com o rei. O número na placa é a força sem o rei, para comparar com a sua.
  - **Primeira campanha**. Você começa direto no tabuleiro, com a formação padrão e um inimigo sorteado na dificuldade fácil. A primeira vitória abre o mapa com ouro e três caminhos. Há uma batalha comum como alternativa a cada elite ou parada. A cada uma ou duas lutas obrigatórias surge uma oportunidade de apoio. Mercado e taverna alternam a ordem, e a última capela pode ser alcançada de qualquer rota.
  - **Trilhas**. Os destinos ficam em alturas e distâncias diferentes a cada campanha. As trilhas douradas mostram aonde você pode ir agora. Ao abrir um save antigo, os pontos mudam de lugar, mas os encontros, as ligações e o progresso são preservados.
  - **Poder de Aurélio**. Na estreia, clique em **Escolher poder** ao lado do tabuleiro. Nas próximas campanhas, escolha entre três poderes sorteados antes da batalha. No seu turno, use o botão à esquerda e clique em um alvo dourado. Esc cancela a seleção. Cada poder pode ser usado uma vez por batalha e não gasta um lance.
    - **Perdão real** absolve uma peça. **Convocação** traz um peão temporário para uma casa livre nas duas primeiras fileiras. **Decreto real** protege uma peça da culpa até seu próximo turno.
    - **Sacrifício** envia um soldado ao cemitério e absolve até três aliados, começando pelos mais fortes. **Última ordem** desfaz seu lance e a resposta adversária, enquanto a batalha ainda estiver em andamento.
  - **Campanha → Memórias**. Ao terminar uma campanha, você recebe um Fragmento de Memória mais um por vitória anterior ao chefe. Vencer o General acrescenta cinco. Retiradas, empates e campanhas abandonadas não pagam fragmentos. O saldo e as compras ficam em `user://memories.cfg`, separados do save da campanha.
    - Desbloqueie Sacrifício (3), Última ordem (6), o Pacto de sangue (4) ou a Legião (5). A Legião troca a torre inicial por cinco peões e mantém a força do exército. Os desbloqueios de campanha valem a partir da próxima aventura.
    - A Carta de Alvor (2) traz uma lembrança e libera o encontro com a mensageira. Jade (3) permite alternar a cor das peças do seu exército entre jade e marfim.
  - Batalhas: escaramuças e tropas de elite (no mapa aparecem as peças inimigas que você vai enfrentar, com o total de peças; a elite leva um estandarte vermelho) e o chefe (fortaleza no topo, com nome e poder ao lado). Batalha vencida fica com as peças inimigas tombadas no chão.
  - Ao escolher uma batalha no mapa, confira na formação o tipo da tropa, como ela luta, a força dos dois exércitos e as possíveis recompensas.
    *Patrulha* (peões e um cavalo), *Cavalaria* (cavalos), *Clérigos* (bispos, que absolvem os culpados deles), *Muralha* (torres atrás de peões, a partir da 3ª camada), *Vanguarda* (mista, a partir da 4ª) e, nas elites, a *Guarda Cinzenta* (peças pesadas; a partir da 6ª camada sempre com dama).
    A força (material, sem o rei) segue uma tabela por camada, `Run.BUDGET` = 5, 6, 8, 9, 11, 12, 14, 15, 17, e a elite ganha +5; o chefe tem 31. Sempre vêm 2 peões e a peça da tropa, o resto é sorteado do jeito dela (no máximo uma dama e 8 peões). Vence quem der xeque-mate **ou** deixar o inimigo só com o rei (debandada).
  - **O chefe sorteia um poder** a cada campanha. Ele aparece ao lado da fortaleza e é anunciado no começo da luta.
    *Sem Remorso* (as peças dele nunca ficam culpadas), *Peso na Consciência* (suas 3 peças mais fortes começam culpadas),
    *Terror* (quando ele captura, suas peças vizinhas ficam culpadas), *Reforços* (um peão novo a cada 5 lances dele) e
    *Excomunhão* (seus bispos não absolvem). Poderes ficam em `Run.BOSS_POWERS`; as regras em `remorse_game.gd` (`guilt_immune`, `terror`, `no_absolve`).
  - **Formação:** use o botão abaixo do exército ou a tecla **F** para reorganizar as duas primeiras fileiras sem escolher uma batalha. Arraste ou clique na peça e depois no destino. Cada alteração é salva na hora. **Desfazer** reverte a última edição da sessão, **Padrão** restaura a formação automática e **Concluir** volta ao mapa. Também dá para ajustar as peças ao escolher uma batalha, antes de clicar em **Lutar!**.
  - Cada vitória comum rende **4 a 6 de ouro** e tem **50%** de chance de oferecer um recruta, inclusive na primeira batalha. Contra elites, são **8 a 10 de ouro** e **75%** de chance. Se houver vaga, você pode aceitar gratuitamente a única peça sorteada ou seguir sem ela. Recarregar a campanha mantém o resultado do sorteio. A oferta de relíquias das elites independe do recrutamento.
  - Na primeira batalha, **bater em retirada** volta ao menu. **Continuar** reinicia o confronto com os sobreviventes. Em caso de empate, também dá para tentar de novo imediatamente. Nas batalhas seguintes, a retirada volta ao mapa sem recompensa, e quem caiu não volta. Retirada ou empate **não abrem caminho**: você fica onde estava e o inimigo continua barrando a passagem (anel vermelho no mapa) até ser vencido.
  - **Paradas no caminho**. Cada lugar tem sua própria moldura em pixel art. No mercado e na taverna, o saldo de ouro aparece no cabeçalho e os preços ficam junto às opções.
    - **Capela:** reza e absolve todo o exército. Sempre há uma na última camada antes do chefe.
    - **Mercado:** 3 peças à venda (peão 3, cavalo 6, bispo 7, torre 9, dama 15 de ouro) e **indulgência** (3 de ouro: absolve a peça culpada mais forte).
    - **Cemitério:** traz de volta 1 peça caída, mas ela volta **culpada**.
    - **Taverna:** 2 candidatos; leve um de graça (chega bêbado, ou seja, culpado) ou pague um café (2 de ouro) para ele chegar sóbrio.
  - **Rotas especiais**. Cada mapa novo sorteia três paradas diferentes entre as sete abaixo, além de uma arena. A escolha de uma parada especial fica salva e só pode ser feita uma vez.
    - **Ferreiro** dá têmpera a um soldado por 4 de ouro. A primeira captura dele em cada batalha não gera culpa.
    - **Acampamento** permite absolver o exército, treinar a peça mais forte sem têmpera ou explorar para ganhar 3 de ouro.
    - **Oráculo** reserva uma relíquia extra para a próxima vitória.
    - **Casa de apostas** permite arriscar 2, 5 ou 10 de ouro em cara ou coroa, com chances iguais.
    - **Altar profano** troca um soldado por uma relíquia. O rei e o último soldado não podem ser oferecidos.
    - **Biblioteca** permite substituir o poder real por outro disponível.
    - **Encontro** traz uma aldeia, um peregrino ou a mensageira, com escolhas que afetam a tropa.
    - **Arena** é uma batalha opcional com 7 pontos extras de orçamento inimigo. A vitória rende 12 a 14 de ouro e uma oferta de relíquias, sem recruta.
  - **Relíquias** dão bônus permanentes. No topo do mapa, passe o mouse sobre um ícone para ver o nome e clique para consultar o efeito. Vencer uma elite permite escolher uma entre duas relíquias. O mercado às vezes vende uma por 8 de ouro.
    - **Rosário:** a primeira peça sua capturada em cada batalha sobrevive.
    - **Água Benta:** no começo de cada batalha, sua peça culpada mais forte é absolvida.
    - **Moeda da Sorte:** +2 de ouro por vitória.
    - **Estandarte:** um peão mercenário extra em cada batalha.
    - **Mortalha:** quem volta do cemitério volta sem culpa.
    - **Ferradura:** seus cavalos nunca ficam culpados.
    - **Livro dos Mortos** paga 2 de ouro por soldado perdido na vitória.
    - **Sino da Redenção** absolve todo o exército na primeira absolvição da batalha, inclusive por Perdão real ou Água Benta.
    - **Bandeira dos Humildes** protege os peões da culpa enquanto houver pelo menos quatro no tabuleiro.
    - **Última Esperança** absolve os sobreviventes uma vez quando restam até dois soldados.
    - **Pacto de sangue** libera duas relíquias. A **Coroa de Sangue** permite uma captura com uma peça culpada por batalha e paga 1 de ouro na vitória se usada. O **Contrato Sombrio** faz um aliado começar com culpa e dobra o ouro da vitória, incluindo a Moeda da Sorte. Os bônus do Livro e da Coroa são somados depois.
  - A campanha é salva automaticamente em `user://run.save`. Uma derrota por xeque-mate ou debandada encerra a campanha e remove esse save. A tela final mostra a etapa, as vitórias, os sobreviventes e os caídos. Após 15 segundos, o jogo volta ao menu principal. Para voltar antes, clique em **Voltar ao menu** ou pressione Enter, Espaço ou Esc.
  - Código: `scripts/run.gd` (estado, mapa, exércitos, formação, save), `scripts/run_map.gd` (tela do mapa e da formação), `scripts/stop_panel.gd` (molduras das paradas), modo campanha em `scripts/game.gd`.
- **Partida livre:** a partida normal de antes.
- **Tela de início:** o título REMORSE (logo em pixel art, `tools/gen_logo.py` → `assets/sprites/logo.png`) com uma nuvem de culpa chovendo no "O"; menu com ícones (Campanha, Partida livre, Como jogar, Configurações, Sair), barra de seleção animada, descrição do item e navegação por mouse ou teclado (setas/W/S + Enter). Ao lado, a cena do jogo: o rei sem culpa no morro, ao luar, e o povo embaixo, cada um com a sua nuvem; ao fundo Alvor em ruínas e o Ermo olhando de longe.
- **Novo jogo:** contra o computador (Fácil, Médio ou Difícil; jogar de brancas, pretas ou sorteio) ou 2 jogadores no mesmo PC. A última escolha fica salva.
- **Na primeira partida**, seja na campanha ou na partida livre, um guia ao lado do tabuleiro sugere um lance e explica as regras conforme você joga. Você pode escolher qualquer lance legal e dispensar o guia em **Sem dicas**. Para rever as cinco lições animadas, abra **Como jogar** pelo menu ou pela pausa.
- **Jogo:** o tabuleiro fica sobre uma mesa. A peça grande de cada lado (embaixo à esquerda e em cima à direita) brilha e pula na vez dele, fica vermelha no xeque e mostra "..." quando a IA está pensando. Normalmente é o rei; na campanha, o inimigo só mostra o rei contra o chefe, e nas outras batalhas aparece um soldado qualquer da tropa dele. As peças capturadas ficam empilhadas no canto oposto. Os acontecimentos aparecem como textos flutuantes sobre as peças ("CULPA!", "ABSOLVIDO!", "XEQUE!").
- Clique na peça e depois no destino. Pontos = lances; cantos = capturas; **X vermelho** = captura bloqueada pela culpa.
- **Esc** (ou o botão II) pausa: continuar, reiniciar, como jogar, configurações, menu. Não dá para desfazer lances.
- **Segure R** para reiniciar. Na partida livre, recomeça a partida. Na campanha, na batalha ou no mapa, volta ao menu já na escolha de nova campanha: escolha a guarda e um dos três poderes sorteados e a run recomeça na primeira batalha. Abandonar não conta como derrota (não dá fragmentos de memória), e a run antiga só é apagada quando o novo poder é escolhido; **Voltar** a mantém salva. Uma placa no centro da tela enche enquanto a tecla está apertada; soltar antes cancela.
- **Configurações** (no menu ou na pausa, salvas em `user://settings.cfg`): efeitos (volume), música (volume), tela cheia, efeito VHS (liga/desliga e intensidade de 25% a 200%; começa em 50%), tremor de tela e **Impact Frames** (ligados por padrão).
- Atalhos: **M** som · **F11** tela cheia.

## Legenda visual
- **Nuvem escura com garoa** em cima da peça + **ficha cor de vinho** embaixo + peça acinzentada = peça culpada (não captura, mas dá xeque).
- **Moldura dourada pulsando** + brilhos = peça sendo absolvida.

## Regras implementadas
- Peça que captura recebe a **ficha de culpa** (disco vermelho embaixo dela). **Exceção: o rei nunca fica culpado**, não importa quantas peças capture.
- Peça culpada é **pacifista**: se move normalmente, mas não captura (nem en passant).
- **Absolvição**: peça culpada numa casa adjacente (8 vizinhas) a um bispo aliado começa a ser absolvida (moldura dourada), não importa quem andou: o bispo até ela, ela até o bispo, ou uma captura que termina ao lado dele. Ela conclui **no fim do próximo lance do mesmo jogador**, se ainda estiver ao lado de um bispo; se sair de perto, a absolvição é interrompida.
- **Bispo que captura** fica culpado e se **autoabsolve no fim do próximo lance** do dono. Se a batalha acabar antes disso, ele se absolve ao fim do seu primeiro lance na batalha seguinte, mesmo que você mova outra peça. A Excomunhão bloqueia essa absolvição.
- Sem bispos, ninguém é absolvido, até um peão promover a bispo.
- Vitória por xeque-mate.

## Inteligência artificial
`scripts/remorse_ai.gd`: negamax com poda alfa-beta, aprofundamento iterativo e quiescência (só capturas), rodando numa thread para o jogo não travar. Na versão para navegador não há threads: a IA pensa direto no quadro, depois do "...", com metade do tempo máximo.

| Nível | Profundidade | Quiescência | Ruído | Tempo máx. |
|---|---|---|---|---|
| Fácil | 1 lance | não | ±90 centipeões | 1,5 s |
| Médio | 2 lances | 2 | ±12 | 3 s |
| Difícil | 3 lances | 3 | nenhum | 6 s |

A avaliação entende as regras do Remorse: peça culpada vale 70% (90% se já está sendo absolvida), bispos valem mais quando há culpados para absolver, e ficar sem bispo com peças culpadas é penalizado. Contra a IA, **Desfazer** volta o seu lance e o dela.

## Decisões de interpretação (fáceis de mudar)
| Ponto ambíguo | Escolha atual | Onde mudar |
|---|---|---|
| Culpada dá xeque? | **Sim, sempre** (regra fixa). Culpada não captura peças, mas ameaça o rei: dá xeque e xeque-mate. | `_can_threaten` em `scripts/remorse_game.gd` |
| Quando a absolvição conclui | Fim do próximo lance do dono | `_resolve_pending()` |
| Peça culpada andando para o lado de um bispo parado | Absolve também: basta estar ao lado de um bispo no fim do lance do dono | `_start_absolutions()` |

Como culpadas dão xeque, a peça que captura (e fica culpada) ainda pode dar xeque e mate. Ex.: Dxf7 no mate do pastor é mate.

## Arte
- Resolução de desenho 640×360, escalada para preencher a janela (stretch `canvas_items`, janela padrão 1280×720), filtro *nearest*. O filtro CRT roda na resolução da janela.
- Peças 32×32 simples, com contorno grosso de 2px e sombreamento chapado em 3 tons (luz à esquerda, sombra à direita), em `assets/sprites/pieces.png` (linha 1 brancas, linha 2 pretas; ordem: peão, cavalo, bispo, torre, dama, rei).
- As peças, o tabuleiro e os ícones de partida vêm de `tools/gen_art.py`. As oito estruturas da campanha têm cores próprias e mantêm o contorno de 2 px e o sombreado em três tons das peças. Edite as silhuetas e as cores dos materiais em `tools/gen_map_art.py` e rode `python3 tools/gen_map_art.py` para gerar `assets/sprites/map.png` com as estruturas, a decoração, os ícones, as relíquias e o Ermo. Os scripts usam Pillow. Os recortes ficam em `scripts/map_art.gd`.
- Estilo: placas creme com contorno escuro grosso, cantos em degrau e sombra dura (`scripts/pixel_box.gd`, um `StyleBox` desenhado em código); botões são "teclas" que afundam ao clicar. Plaquinhas com texto usam `UI.draw_plaque`, que centraliza pela altura das maiúsculas da fonte para nada sair cortado.
- Tabuleiro como objeto físico: moldura com chanfro, rebites e face frontal (`tools/gen_art.py`).
- Filtro CRT (`shaders/crt.gdshader`): linhas de varredura, curvatura, aberração cromática e vinheta, desligável em Configurações. Transição entre telas em losangos (`shaders/wipe.gdshader`). Os dois ficam no autoload `scripts/fx.gd`.
- "Juice": a peça pula até a casa e amassa ao pousar; a capturada sai voando girando, com poeira, tremor de tela e uma micro pausa (hitstop); popups saltam com contorno; o fundo pulsa nas capturas. No menu, o logo cai no lugar e balança de leve, e os itens entram em cascata.
- **Impact Frames** (`scripts/impact_frames.gd`, `shaders/impact.gdshader`, `shaders/silhouette.gdshader`): no instante em que a peça que captura encosta na vítima (calculado pela distância entre as duas, `CONTACT_GAP` em `game.gd`), o jogo congela e mostra dois quadros de luta: um escuro, com a cena achatada em tinta, raios saindo do contato e as peças recortadas (atacante em creme, vítima em vermelho, empurrada para trás), e o negativo em creme. Depois volta com uma onda de choque de 2 px, aberração cromática perto do impacto e um clarão curto. Xeque e xeque-mate têm versões mais fortes (o mate ganha um terceiro quadro). Tudo dura de 0,25 s a 0,42 s, e o congelamento (hitstop) é só o dos quadros estilizados: com os Impact Frames ligados, ele acontece no contato e substitui o hitstop do pouso, que continua igual quando a opção está desligada. Fica no autoload `Fx` (`Fx.impact`, `Fx.hitstop`), por baixo do filtro CRT.
- Fundo: halftone animado em shader (`shaders/halftone.gdshader`); cores, tamanho da célula e velocidade são `uniform`s editáveis.
- Fonte: [Jersey 10](https://fonts.google.com/specimen/Jersey+10) (SIL Open Font License, ver `assets/fonts/OFL.txt`).

## Sons
- Efeitos chiptune sintetizados por `tools/gen_sfx.py` (numpy) em `assets/sfx/`: lance, captura, roque, culpa (duas notas tristes), início e fim da absolvição, absolvição interrompida, xeque, mate, empate, promoção, captura bloqueada, desfazer, seleção, cliques e hover de botão, pop de painel, pouso da peça e o "whoosh" das transições.
- `scripts/sfx.gd` toca os efeitos do lance em sequência (ex.: captura → culpa → xeque) a partir de `RemorseGame.effects`.

## Música
- Quatro faixas chiptune em loop compostas e sintetizadas por `tools/gen_music.py` (numpy + ffmpeg), sem samples externos (`python3 tools/gen_music.py map boss` gera só as faixas pedidas):
  - **Remorso** (menu e história): lá menor, 70 BPM, melancólica; na repetição entra uma segunda voz.
  - **Consciência** (partida): lá menor, 92 BPM, arpejos e bateria leve, discreta para não atrapalhar.
  - **A Estrada** (mapa da campanha): ré menor, 84 BPM, marcha lenta com caixa e rufos; na repetição entram bumbo e segunda voz.
  - **O General Cinzento** (batalha do chefe): mi menor, 136 BPM, baixo que não para, riff em semicolcheias e bateria pesada; primeiro a ameaça em notas longas, depois a melodia.
- A partitura está no script como listas `(nota, duração)`: dá pra mudar melodia, acordes e andamento e gerar de novo.
- `scripts/music.gd` (autoload) faz crossfade entre as faixas. Em Configurações: música liga/desliga e volume, separado dos efeitos.

## Publicar (itch.io)
- `export_presets.cfg` tem três versões: **Web** (sem threads, roda em qualquer navegador, sem precisar de SharedArrayBuffer), **Windows** e **Linux** (um arquivo só cada).
- **Automático:** a cada push no `main` que mexa no jogo, o GitHub Actions (`.github/workflows/itch.yml`) roda os testes, exporta e envia ao itch.io com o butler. Configuração (chave da API e nome do jogo) em `docs/itch/AUTOMACAO.md`. O mesmo build roda local com `python3 tools/fetch_godot.py` e `tools/ci.sh ~/.cache/remorse-godot/godot`.
- `tools/export.sh [godot]` gera tudo em `dist/` (ignorado pelo git) e já compacta: `remorse-web.zip`, `remorse-windows.zip`, `remorse-linux.zip`. Precisa dos export templates 4.8 (no editor: Editor → Manage Export Templates).
- `docs/itch/PAGINA.md`: passo a passo da página, com os textos em português e inglês, tags e configurações; capa em `docs/itch/capa.png`, banner e fundo da página em `docs/itch/banner.png` e `fundo.png` (gerados por `tools/gen_itch_art.tscn`), capturas em `docs/` e `docs/itch/`.
- `docs/itch/PERFIL.md`: o seu perfil de criador no itch (avatar, banner com o nome, fundo, cores e um texto de apresentação), com as imagens em `docs/itch/perfil/`. O nome sai de `tools/gen_logo.py "NOME|SOBRENOME" docs/itch/perfil/nome.png 3`, com o mesmo alfabeto do logo.
- Ícone do jogo: `tools/gen_icon.py` → `assets/sprites/icon.png`. Na versão web o botão "Sair" some (é só fechar a aba).

## Estrutura
- `scripts/remorse_game.gd` — regras (sem dependência de interface; dá pra reaproveitar na versão 3D).
- `scripts/menu.gd`, `scripts/game.gd` — telas de menu e de jogo.
- `scripts/panels.gd` — painéis de Configurações e Como jogar; `scripts/ui.gd` — tema e componentes pixel art.
- `scripts/settings.gd`, `scripts/sfx.gd`, `scripts/music.gd`, `scripts/fx.gd` — autoloads de configurações, efeitos, música e filtro/transições.
- `tests/test_rules.gd`, `tests/test_ai.gd`, `tests/test_tutorial.gd` (dicas da primeira partida), `tests/test_run.gd` (campanha, rotas, tropas, memórias, poderes e relíquias), `tests/test_impact.gd` (Impact Frames), `tests/test_hold_reset.gd` (segurar R para reiniciar) — testes: `godot --headless --path . -s tests/test_rules.gd`
