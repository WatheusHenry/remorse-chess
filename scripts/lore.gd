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
		+ "[color=#c9b8ff]\"O senhor disse que voltava pra nos buscar. Eu esperei até o rio baixar.\"[/color]\n\n"
		+ "[color=#c9b8ff]\"Agora cada golpe vai pesar nas mãos dos seus soldados. E o senhor vai assistir.\"[/color]"},
	{"art": "curse", "title": "A Maldição",
		"text": "Desde então, todo soldado de Alvor que derruba um inimigo fica com o peso nas mãos e não consegue mais erguer a arma.\n\n"
		+ "Só o rei não sente nada. Não é um privilégio: é a parte mais cruel da maldição."},
	{"art": "fall", "title": "A Queda",
		"text": "Um reino em que cada soldado só golpeia uma vez é um reino indefeso. Dos confins do mapa veio "
		+ "[color=#ff8a9a]Morvan, o Rei de Cinza[/color], com o General Cinzento à frente das tropas.\n\nAlvor caiu em uma noite."},
	{"art": "flight", "title": "A Fuga",
		"text": "Aurélio escapou com o que sobrou: o Abade, um cavalo, uma torre e três peões.\n\n"
		+ "[color=#ffe48a]\"Que caminho Morvan tomou?\"[/color]\n"
		+ "\"Majestade, a gente mal saiu da cidade.\"\n"
		+ "[color=#ffe48a]\"Eu sei, Abade. Por onde?\"[/color]"},
]

## Epílogo do Ato I (depois de vencer o General). A última página recebe o resumo da campanha.
const EPILOGUE := [
	{"art": "general_down", "title": "O General Cai",
		"text": "O General Cinzento cai de joelhos. Aponta para a outra margem do rio.\n\n"
		+ "[color=#ff8a9a]\"Ali, perto da ponte. Ainda dá pra ver a roda do moinho.\"[/color]"},
	{"art": "ashlands", "title": "As Terras de Cinza",
		"text": "Aurélio reconhece a curva do rio. Lembra do moinho, das casas e dos campos de trigo. "
		+ "Agora só vê cinzas.\n\n"
		+ "[color=#ffe48a]\"Fui eu que mandei pôr fogo.\"[/color]"},
	{"art": "ermo_watch", "title": "Ermo",
		"text": "[color=#c9b8ff]\"E eu que achei que o senhor tinha esquecido.\"[/color]\n\n"
		+ "[color=#ffe48a]\"Ermo... quem morava aqui?\"[/color]\n\n"
		+ "[color=#c9b8ff]\"Pergunte ao Morvan. Ele sabe o nome de cada um.\"[/color]"},
	{"art": "survivors", "title": "Fim do Ato I", "text": ""},
]

const EPILOGUE_SUMMARY := "Voltaram com o rei: %s.\nFicaram pelo caminho: %d.\n\n[color=#ffe48a]Continua no Ato II: As Terras de Cinza.[/color]"

# ---------------------------------------------------------------- falas

## Aparece acima do tabuleiro até o primeiro lance, sem interromper o jogo.
const FIRST_BATTLE := "Abade: Majestade, eles nos alcançaram."

## Na volta ao mapa, use os nomes dos soldados daquela campanha.
const FIRST_GUILT := [
	["rei", "Por que {guilty} está tremendo tanto?"],
	["ermo", "E o senhor, Majestade? Está tremendo?"],
	["rei", "Não."],
	["ermo", "É. No Vau também não tremeu."],
]

const FIRST_FALLEN := [
	["rei", "Quem ficou pra trás?"],
	["ermo", "Foi {fallen}."],
	["rei", "Eu devia ter mandado recuar."],
	["ermo", "Lá no Vau, a gente esperou essa ordem a noite inteira."],
]

## Se os dois acontecimentos coincidirem, há uma única conversa.
const FIRST_FALLEN_AND_GUILT := [
	["rei", "Por que {guilty} não veio comer?"],
	["ermo", "Desde que {fallen} caiu, só repete a mesma coisa."],
	["rei", "O quê?"],
	["ermo", "Que dava tempo de chegar lá."],
]

const BOSS := [
	["general", "Ainda reconhece essa ponte, Aurélio?"],
	["rei", "Já cruzei tantas. Onde está Morvan?"],
	["general", "Do outro lado. Ele disse que você não ia lembrar."],
]

const GAME_OVER := [
	["rei", "Ermo... quantos conseguiram sair?"],
	["ermo", "É a primeira vez que o senhor me pergunta isso."],
]

# ---------------------------------------------------------------- paradas do mapa

const STOP_TEXT := {
	"forge": "O ferreiro testa o aço e espera sua escolha.",
	"camp": "A chuva parou. Alguém acendeu uma fogueira.",
	"oracle": "Ela já sabe o que você veio perguntar.",
	"dice": "Uma moeda no ar. A mesa inteira em silêncio.",
	"altar": "O preço está escrito na pedra.",
	"library": "O Abade abre o livro dos antigos reis.",
	"event": "A tropa para por um instante.",
	"chapel": "O Abade acende as velas. Aurélio fica de pé.",
	"shop": "O mascate vende de tudo, até perdão.",
	"grave": "O Abade ainda se lembra de cada nome.",
	"tavern": "Entre um brinde e outro, alguém se oferece pra lutar.",
}
