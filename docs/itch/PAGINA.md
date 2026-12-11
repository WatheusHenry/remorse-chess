# Publicar o Remorse no itch.io

Tudo pronto para colar: arquivos, imagens e textos. Siga na ordem.

## 1. Os arquivos

Depois da primeira vez, dá para deixar o envio automático: cada push no `main` testa, exporta e publica
sozinho (veja `AUTOMACAO.md`). Para enviar à mão:

Gere os zips com `tools/export.sh` (ou no editor: Project > Export > Export All, depois compacte cada pasta de `dist/`).
O script deixa em `dist/`:

| Arquivo | O que é | Como marcar no itch |
|---|---|---|
| `remorse-web.zip` | versão para jogar no navegador (`index.html` na raiz) | **This file will be played in the browser** |
| `remorse-windows.zip` | `Remorse.exe` (tudo num arquivo só) | plataforma **Windows** |
| `remorse-linux.zip` | `Remorse.x86_64` | plataforma **Linux** |

Imagens (nesta pasta e em `docs/`):
- Capa (Cover image, 630×500): `docs/itch/capa.png`
- Capturas (Screenshots), nesta ordem: `docs/screenshot.png`, `docs/itch/prologo.png`, `docs/mapa.png`,
  `docs/itch/tropa.png`, `docs/batalha.png`, `docs/itch/dialogo.png`
- Banner do topo da página (960×320): `docs/itch/banner.png`
- Fundo da página (1920×1080): `docs/itch/fundo.png`

Banner e fundo saem de `tools/gen_itch_art.tscn` (desenhados com as mesmas peças e o mapa do jogo):
`godot --path . res://tools/gen_itch_art.tscn` regera os dois e fecha sozinho.

## 2. Criar o projeto

itch.io > seu perfil > **Upload new project**. Campos:

- **Title:** `Remorse`
- **Project URL:** `remorse` (se já usou, `remorse-chess`)
- **Short description or tagline:**
  `Xadrez com culpa: quem captura carrega o peso. Uma campanha sobre um rei que nunca perdeu.`
- **Classification:** Games
- **Kind of project:** **HTML** (é o que coloca o jogo para rodar na própria página)
- **Release status:** In development
- **Pricing:** No payments (ou "Donate" / pague quanto quiser, se preferir)
- **Uploads:** envie os 3 zips e marque cada um como na tabela acima.

### Embed options (aparecem depois de enviar o zip da web)
- **Viewport dimensions:** `1280` × `720`
- **Fullscreen button:** marcado
- **Mobile friendly:** desmarcado (dá para tocar, mas foi feito para mouse)
- **Automatically start on page load:** desmarcado (o clique em "Run game" libera o som no navegador)
- **SharedArrayBuffer support:** **desmarcado** (não precisa: a versão web foi feita sem threads)
- **Enable scrollbars:** desmarcado

## 3. Detalhes da página

- **Description:** cole o texto da seção 5 (português e inglês).
- **Genre:** Strategy
- **Tags** (até 10): `chess`, `roguelike`, `roguelite`, `pixel-art`, `turn-based`, `strategy`, `singleplayer`,
  `local-multiplayer`, `godot`, `retro`
- **AI generation disclosure:** o itch pergunta se o projeto tem conteúdo gerado por IA. Arte, música, sons,
  textos e código foram feitos com ajuda de IA (Claude), então a resposta honesta é **Yes**, marcando os tipos
  que se aplicam (gráficos, som/música, texto, código).
- **Custom noun** (opcional): deixe em branco.
- **Languages:** Portuguese (o jogo está só em português por enquanto)
- **Inputs:** Mouse, Keyboard
- **Accessibility:** nada marcado
- **Community:** Comments (deixe ligado para receber opiniões)
- **Visibility & access:** comece em **Draft**, teste a página, depois **Restricted** (com senha, para amigos
  testarem) ou direto **Public**.

### Visual da página (Edit theme)
Na página do jogo, clique em **Edit theme** (barra no topo, depois de salvar o projeto):
- **Banner**: envie `docs/itch/banner.png` (960 px, a largura da coluna do itch). Ele já tem o logo, e
  com banner o itch deixa de mostrar o título em texto.
- **Background**: envie `docs/itch/fundo.png`, sem repetir e centralizado no topo
  (as bordas e o pé da imagem terminam em `#1a0d14`, a mesma cor do fundo, então não aparece emenda).
  Em telas de 1366 px aparecem os castelos, as luas e as peças das bordas; nas largas, o resto.

Cores que combinam com o jogo:
- Fundo: `#1a0d14` · Fundo do conteúdo: `#3a1a2a`
- Texto: `#f3e2c3` · Links: `#e0405a` · Botões: `#b45a6b`
- Fonte: uma "pixel" da lista (ex.: Pixelify Sans) ou a padrão

## 4. Depois de publicar

- Abra a página numa aba anônima e jogue um pouco: o som só começa depois do primeiro clique (regra dos
  navegadores).
- O progresso (campanha e configurações) fica salvo no navegador de cada jogador.
- Para atualizar: rode `tools/export.sh` de novo e substitua os zips na página (Edit game > Uploads).
  Ou use o `butler` (ferramenta do itch): `butler push dist/web usuario/remorse:web`.

## 5. Texto da página

### Português

**Remorse** é xadrez com culpa.

Toda peça que captura fica **culpada**: carrega uma nuvem de chuva em cima da cabeça e não consegue capturar de
novo até passar um lance inteiro ao lado de um bispo aliado, que a **absolve**. Só o rei nunca sente
culpa. Vencer custa caro, e cada sacrifício pesa.

**A campanha**
Aurélio, rei de Alvor, nunca tinha perdido uma batalha, e de tanto vencer ficou surdo, egoísta e soberbo. Na
Batalha do Vau ele usou um punhado de peões como isca. Um deles sobreviveu e voltou como **Ermo, o Peão Bruxo**,
e lançou a maldição: todo soldado de Alvor que derruba um inimigo passa a carregar a culpa, e só o rei não sente
nada. Enfraquecido, o reino foi devastado por **Morvan, o Rei de Cinza**. Agora é atravessar a Fronteira com o
que sobrou do exército e, no caminho, encarar o que ele fez.

- Mapa com caminhos que mudam a cada campanha: escaramuças, tropas de elite, capelas, mercados, cemitérios e
  tavernas.
- Exército com nomes e morte permanente: quem cai não volta (a não ser pelo cemitério).
- A culpa continua entre uma batalha e outra.
- Monte a sua formação **antes** de ver o inimigo.
- Tropas inimigas com jeitos diferentes de lutar, relíquias e um chefe com poder próprio.

**Partida livre**
Xadrez completo (roque, en passant, promoção, xeque, mate) com a regra da culpa, contra o computador (3 níveis)
ou contra um amigo no mesmo computador.

**Controles**
Mouse para tudo. Esc pausa, M liga/desliga o som, F11 tela cheia.

*O jogo está em português.*

Feito em Godot. Fonte Jersey 10 (SIL Open Font License).

### English

**Remorse** is chess with guilt.

Every piece that captures becomes **guilty**: it carries a little rain cloud over its head and can't capture
again until it spends a full turn next to a friendly bishop, who **absolves** it. Only the king never
feels guilt. Winning has a cost, and every sacrifice weighs.

**The campaign**
Aurélio, king of Alvor, had never lost a battle, and so much winning made him deaf, selfish and proud. At the
Battle of the Ford he used a handful of pawns as bait. One of them survived and came back as **Ermo, the Sorcerer
Pawn**, and cast the curse: every soldier of Alvor who brings down an enemy carries the guilt, and only the king
feels nothing. Weakened, the kingdom was ravaged by **Morvan, the Ash King**. Now you must cross the Frontier
with what is left of the army and, along the way, face what he has done.

- A map that changes every run: skirmishes, elite troops, chapels, markets, graveyards and taverns.
- A named army with permadeath: the fallen don't come back (unless you visit a graveyard).
- Guilt carries over from one battle to the next.
- Set your formation **before** you see the enemy.
- Enemy troops with their own fighting styles, relics, and a boss with a special power.

**Free play**
Full chess (castling, en passant, promotion, check, mate) with the guilt rule, against the computer
(3 levels) or a friend on the same computer.

**Controls**
Mouse for everything. Esc pauses, M toggles sound, F11 fullscreen.

*The game is in Portuguese only (for now).*

Made with Godot. Font: Jersey 10 (SIL Open Font License).
