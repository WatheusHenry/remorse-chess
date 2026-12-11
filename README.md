# Remorse Chess (protótipo 2D pixel art, Godot 4.8)

![screenshot](docs/screenshot.png)

Xadrez completo (roque, en passant, promoção com escolha, xeque, mate, afogamento) + mecânica de culpa.

## Como abrir
1. Godot 4.8 ou mais novo → **Importar** → selecione o `project.godot` desta pasta.
2. **F5** para jogar (dois jogadores no mesmo PC).

## Controles
- Clique na peça, depois na casa de destino. Pontos = lances; anéis = capturas.
- **✕ vermelho** = captura que a peça faria, mas a culpa bloqueia.
- **R** novo jogo · **Z** desfazer · **M** liga/desliga som · **F11** tela cheia · botão **Virar** gira o tabuleiro.

## Legenda visual
- **Ficha vermelha** embaixo da peça + **lágrima** = peça culpada (não captura).
- **Moldura dourada piscando** = peça sendo absolvida.
- **X vermelho** = captura que a culpa bloqueou.

## Regras implementadas
- Peça que captura recebe a **ficha de culpa** (disco vermelho embaixo dela).
- Peça culpada é **pacifista**: se move normalmente, mas não captura (nem en passant).
- **Absolvição**: um bispo que se **move** para uma casa adjacente (8 vizinhas) a uma peça aliada culpada inicia a absolvição (anel dourado). Ela conclui **no fim do próximo lance do mesmo jogador**, se o bispo não tiver se movido e as duas peças ainda estiverem lado a lado. Ou seja, o bispo "gasta" um turno parado.
- **Bispo que captura** fica culpado e se **autoabsolve no fim do próximo lance** do dono.
- Sem bispos, ninguém é absolvido, até um peão promover a bispo.
- Vitória por xeque-mate.

## Decisões de interpretação (fáceis de mudar)
| Ponto ambíguo | Escolha atual | Onde mudar |
|---|---|---|
| Culpada dá xeque? | **Não** por padrão (não ameaça ninguém). Opção na tela: "Peças culpadas dão xeque". | `guilty_give_check` em `scripts/remorse_game.gd` |
| Quando a absolvição conclui | Fim do próximo lance do dono | `_resolve_pending()` |
| Peça culpada andando para o lado de um bispo parado | Não absolve: o bispo precisa se mover até ela | `make_move()` |

Atenção: com "culpadas não dão xeque", **um lance de captura nunca dá xeque com a peça que capturou** (ela fica culpada na hora). Por exemplo, Dxf7 no mate do pastor não é mate. Os mates precisam vir de lances sem captura ou de xeque descoberto. Vale testar as duas opções.

## Arte
- Resolução interna 640×360, escalada para preencher a janela (janela padrão 1280×720), filtro *nearest*.
  Para pixels 100% uniformes, troque `display/window/stretch/scale_mode` para `integer` (o jogo fica menor em janelas que não são múltiplo de 640×360).
- Peças 32×32 em `assets/sprites/pieces.png` (linha 1 brancas, linha 2 pretas; ordem: peão, cavalo, bispo, torre, dama, rei).
- Os sprites são gerados por `tools/gen_art.py` (Pillow). Dá pra editar os PNGs direto no Aseprite, mas aí não rode o script de novo.
- Fonte: [Jersey 10](https://fonts.google.com/specimen/Jersey+10) (SIL Open Font License, ver `assets/fonts/OFL.txt`).

## Sons
- Efeitos chiptune sintetizados por `tools/gen_sfx.py` (numpy) em `assets/sfx/`: lance, captura, roque, culpa (duas notas tristes), início e fim da absolvição, absolvição interrompida, xeque, mate, empate, promoção, captura bloqueada, desfazer, seleção e cliques de botão.
- `scripts/sfx.gd` toca os efeitos do lance em sequência (ex.: captura → culpa → xeque) a partir de `RemorseGame.effects`.

## Estrutura
- `scripts/remorse_game.gd` — regras (sem dependência de interface; dá pra reaproveitar na versão 3D).
- `scripts/main.gd` — desenho 2D, input, painel.
- `tests/test_rules.gd` — testes: `godot --headless --path . -s tests/test_rules.gd`
