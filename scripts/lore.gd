class_name Lore
extends RefCounted
## Textos da história: prólogo, epílogo do Ato I, falas e paradas do mapa.
## Tudo num lugar só, para dar para editar sem mexer no resto do código.
##
## Páginas de história: {"art": cena desenhada em story.gd, "title": ..., "text": BBCode}.
## Falas: [quem, texto]; quem é uma chave de SPEAKERS.

const KING := "Aurélio"
const KINGDOM := "Alvor"
const WITCH := "Ermo"
const ENEMY_KING := "Morvan"

const C_GOLD := "#ffe48a"
const C_ERMO := "#c9b8ff"
const C_ENEMY := "#ff8a9a"

## Quem fala: [nome, cor da placa, peça do retrato, cor da peça, tom]
## peça = tipo de RemorseGame (0 = sprite do Ermo).
const SPEAKERS := {
	"ermo": ["Ermo", "#c9b8ff", 0, 0, Color(1, 1, 1)],
	"rei": ["Aurélio", "#ffd75e", RemorseGame.KING, RemorseGame.WHITE, Color(1, 1, 1)],
	"abade": ["Abade", "#f3e2c3", RemorseGame.BISHOP, RemorseGame.WHITE, Color(1, 1, 1)],
	"general": ["General Cinzento", "#b9a6ae", RemorseGame.KNIGHT, RemorseGame.BLACK, Color(0.78, 0.76, 0.86)],
	"morvan": ["Morvan", "#e0405a", RemorseGame.KING, RemorseGame.BLACK, Color(1, 1, 1)],
}

const PROLOGUE := [
	{"art": "reign", "title": "O Reinado de Ouro",
		"text": "Aurélio governava [color=#ffe48a]Alvor[/color], o reino branco, e nunca tinha perdido uma batalha. "
		+ "O povo o chamava de [color=#ffe48a]o Justo[/color]. Com o tempo, ele mesmo passou a se chamar [color=#ffe48a]o Invicto[/color]."},
	{"art": "pride", "title": "Soberba",
		"text": "A cada vitória, ouvia menos. Afastou quem o contrariava; só o velho Abade ficou. "
		+ "Passou a tratar os soldados como peças. E mandou queimar tudo o que não conseguia conquistar.\n\nDepois, esqueceu."},
	{"art": "ford", "title": "A Batalha do Vau",
		"text": "No Vau, Aurélio deixou um punhado de peões segurando o rio, como isca, enquanto recuava com os nobres. "
		+ "Um sacrifício calculado.\n\nMorreram todos. Menos um."},
	{"art": "ermo", "title": "Ermo, o Peão Bruxo",
		"text": "Anos depois, aquele peão entrou no salão do trono.\n\n"
		+ "[color=#c9b8ff]\"Que cada golpe pese em quem o dá. E você, que nunca sentiu nada, vai ver os seus sentirem por você... "
		+ "até o dia em que encarar quem mais feriu.\"[/color]"},
	{"art": "curse", "title": "A Maldição",
		"text": "Desde então, todo soldado de Alvor que derruba um inimigo fica com o peso nas mãos e não consegue mais erguer a arma.\n\n"
		+ "Só o rei não sente nada. Não é um privilégio: é a parte mais cruel da maldição."},
	{"art": "fall", "title": "A Queda",
		"text": "Um reino em que cada soldado só golpeia uma vez é um reino indefeso. Dos confins do mapa veio "
		+ "[color=#ff8a9a]Morvan, o Rei de Cinza[/color], com o General Cinzento à frente das tropas.\n\nAlvor caiu em uma noite."},
	{"art": "flight", "title": "A Fuga",
		"text": "Aurélio escapou com o que sobrou: o Abade, um cavalo, uma torre e três peões.\n\n"
		+ "[color=#ffe48a]\"Basta vencer Morvan e eu fico livre.\"[/color]\n\nSeria só mais uma vitória. Ele ainda não entendeu."},
]

## Epílogo do Ato I (depois de vencer o General). A última página recebe o resumo da campanha.
const EPILOGUE := [
	{"art": "general_down", "title": "O General Cai",
		"text": "O General Cinzento cai de joelhos. Antes do fim, ele ri.\n\n"
		+ "[color=#ff8a9a]\"Estas terras eram verdes, Invicto. Antes de você passar por elas.\"[/color]"},
	{"art": "ashlands", "title": "As Terras de Cinza",
		"text": "Além da fronteira, tudo é cinza. Aurélio reconhece o rio, a ponte, o moinho queimado. "
		+ "Ele já esteve aqui. Foi ele quem mandou queimar.\n\nPela primeira vez, o rei não sabe o que dizer."},
	{"art": "ermo_watch", "title": "Ermo",
		"text": "[color=#c9b8ff]\"Está começando a lembrar. Que bom.\"[/color]\n\n"
		+ "[color=#c9b8ff]\"Mas lembrar não basta. Morvan espera no fim das cinzas, e a conta ainda não foi paga.\"[/color]"},
	{"art": "survivors", "title": "Fim do Ato I", "text": ""},
]

const EPILOGUE_SUMMARY := "Voltaram com o rei: %s.\nFicaram pelo caminho: %d.\n\n[color=#ffe48a]Continua no Ato II: As Terras de Cinza.[/color]"

# ---------------------------------------------------------------- falas

## Começo de cada campanha, no mapa.
const INTRO := [
	["ermo", "Então o Invicto fugiu. É a primeira vez, não é?"],
	["rei", "Saia da minha frente, peão. Vou atravessar a fronteira, vencer Morvan e acabar com a sua maldição."],
	["ermo", "Vá. Cada passo vai custar alguém. Eu vou estar olhando."],
	["abade", "Majestade... eles vão segui-lo, todos eles. Tente trazê-los de volta."],
]

## Antes da primeira batalha da campanha.
const FIRST_BATTLE := [
	["abade", "Lembre-se, Majestade: quem derrubar um inimigo vai carregar o peso. Não golpeia de novo até ser absolvido."],
	["rei", "Então que golpeiem bem na primeira vez."],
]

## Na volta ao mapa, a primeira vez que alguém está culpado.
const FIRST_GUILT := [
	["ermo", "Viu a nuvem em cima deles? Pesada, não é?"],
	["ermo", "Você não sente nada. Eles sentem por você."],
]

## Na volta ao mapa, a primeira vez que alguém cai. %s = nome de quem caiu.
const FIRST_FALLEN := [
	["abade", "%s não volta mais, Majestade."],
	["rei", "Era só uma peça."],
	["abade", "Tinha nome. %s."],
]

## Antes da batalha contra o chefe do Ato I.
const BOSS := [
	["general", "Então este é o Invicto. Menor do que contam as histórias."],
	["rei", "Saia do caminho, General. Meu assunto é com Morvan."],
	["general", "Meu rei mandou lembranças das Terras de Cinza. Lembra delas? Não... claro que não."],
]

## Quando o rei cai.
const GAME_OVER := [
	["ermo", "Caiu, Invicto. E nem assim sentiu, não é?"],
	["ermo", "A maldição continua. E o seu povo continua pagando por ela."],
]

# ---------------------------------------------------------------- paradas do mapa

const STOP_TEXT := {
	"chapel": "Uma capela de pedra. O Abade acende as velas e os soldados se ajoelham. Aurélio fica de pé, como sempre.",
	"shop": "Um mascate vende de tudo, até perdão em pergaminho. Não pergunta de onde vem o ouro.",
	"grave": "Cruzes novas na beira da estrada, algumas de Alvor. O Abade sabe chamar os mortos de volta, mas quem volta lembra.",
	"tavern": "Refugiados de Alvor afogam a culpa em vinho barato. Alguns ainda querem lutar pelo rei que os deixou para trás.",
}
