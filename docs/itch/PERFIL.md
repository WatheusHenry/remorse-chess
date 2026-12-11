# Personalizar o perfil no itch.io

O perfil é a sua página de criador (`seunome.itch.io`), onde aparecem todos os seus jogos.
As imagens desta pasta seguem o visual do Remorse.

| Arquivo | Tamanho | Onde vai |
|---|---|---|
| `perfil/avatar.png` | 480×480 | foto do perfil: o Ermo ao luar |
| `perfil/banner.png` | 1920×330, fundo transparente | banner do perfil: o seu nome entre o Ermo e o rei |
| `perfil/fundo.png` | 1920×1080 | fundo do perfil: céu, lua, castelos e um tabuleiro com os dois exércitos |

## 1. Foto, nome e texto (Edit profile)
Com a conta aberta, no menu do seu usuário (canto de cima, à direita) abra **Edit profile**
(fica também em Settings → Profile):
- **Avatar:** envie `perfil/avatar.png`.
- **Display name:** o nome que aparece nos jogos e comentários.
- **Profile:** o texto de apresentação (sugestão abaixo). O editor aceita negrito, links e imagens.
- **Links:** GitHub, redes sociais, site.

## 2. Banner, fundo e cores (Edit theme)
Abra a sua página (`seunome.itch.io`) com a conta logada: no topo aparece **Edit theme**.
- **Banner:** envie `perfil/banner.png`. Com banner, a imagem substitui o nome escrito em texto.
  Ele é transparente: o fundo aparece em volta do nome.
- **Background:** envie `perfil/fundo.png`, **sem repetir**, alinhado no centro e no topo.
  No perfil o fundo aparece inteiro (não fica atrás de uma coluna como na página do jogo). Por isso o meio é
  um céu escuro, para o texto e os jogos ficarem legíveis, e o pé da imagem termina na cor do fundo.
- **Cores** (as mesmas da página do Remorse):
  - Fundo: `#1a0d14`
  - Texto: `#f3e2c3`
  - Links: `#e0405a`
  - Botões: `#b45a6b`
- **Fonte:** uma "pixel" da lista (ex.: Pixelify Sans), ou a padrão.
- **Layout:** grade de jogos. Com um jogo só, a capa (`capa.png`) fica sozinha no meio, sob o banner.

## 3. Texto de apresentação (sugestão, ajuste do seu jeito)

**Português**

> Oi! Eu faço jogos pequenos com Godot e pixel art.
>
> **REMORSE** é o primeiro: um xadrez em que toda peça que captura fica culpada e se recusa a capturar de
> novo, até passar um lance ao lado de um bispo. Tem campanha roguelike com mapa, tropas, relíquias e um
> chefe diferente a cada partida, e roda no navegador.
>
> Comentários e ideias são sempre bem-vindos!

**English**

> Hi! I make small games with Godot and pixel art.
>
> **REMORSE** is the first one: a chess game where every piece that captures becomes guilty and refuses to
> capture again, until it spends a turn next to a bishop. It has a roguelike campaign with a map, troops,
> relics and a different boss every run, and it plays in the browser.
>
> Feedback and ideas are always welcome!

## 4. Trocar o nome do banner
O nome é desenhado com o mesmo alfabeto do logo do jogo. Com `|`, a parte de depois fica em creme
(ajuda a ler nomes colados, já que só há maiúsculas):

```
python3 tools/gen_logo.py "WATHEUS|HENRY" docs/itch/perfil/nome.png 3
godot --path . res://tools/gen_itch_art.tscn
```

O segundo comando regera todas as imagens do itch (jogo e perfil). Precisa de tela, não roda com `--headless`.
