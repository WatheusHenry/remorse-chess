class_name MemoryBook
extends RefCounted
## Progresso entre campanhas. Não faz parte de run.save.
const PATH := "user://memories.cfg"
const POWERS := {
	"pardon": ["Perdão real", "Absolva uma peça à sua escolha."],
	"summon": ["Convocação", "Convoque um peão temporário em uma das duas primeiras fileiras."],
	"decree": ["Decreto real", "Proteja uma peça da culpa até seu próximo turno."],
	"sacrifice": ["Sacrifício", "Perca um soldado para absolver até três aliados."],
	"undo": ["Última ordem", "Desfaça seu lance e a resposta do adversário."],
}
const UNLOCKS := {
	"sacrifice": [3, "Sacrifício", "Poder real. Perca um soldado para absolver até três aliados."],
	"undo": [6, "Última ordem", "Poder real. Volte um turno completo por batalha."],
	"blood": [4, "Pacto de sangue", "Libera a Coroa de Sangue e o Contrato Sombrio nas próximas campanhas."],
	"legion": [5, "Legião", "Formação inicial opcional. Troque a torre por cinco peões."],
	"jade": [3, "Jade", "Aparência verde para as peças do seu exército."],
	"letter": [2, "Carta de Alvor", "Leia a carta de Aurélio e libere o encontro com a mensageira."],
}
const LETTER := "“Pedi que tocassem o sino quando todos estivessem a salvo. Passei a noite à janela. De manhã, o sineiro ainda esperava minha ordem.”"
var shards := 0
var owned: Array = []
var last_seed := -1
var jade := false
var path: String


func _init(file := PATH) -> void:
	path = file
	var cfg := ConfigFile.new()
	if file != "" and cfg.load(file) == OK:
		shards = cfg.get_value("book", "shards", 0)
		owned = cfg.get_value("book", "owned", [])
		last_seed = cfg.get_value("book", "seed", -1)
		jade = cfg.get_value("book", "jade", false)


func save() -> bool:
	if path == "":
		return true
	var cfg := ConfigFile.new()
	cfg.set_value("book", "shards", shards)
	cfg.set_value("book", "owned", owned)
	cfg.set_value("book", "seed", last_seed)
	cfg.set_value("book", "jade", jade)
	return cfg.save(path) == OK


func award(seed_id: int, wins: int, victory: bool) -> int:
	if last_seed == seed_id:
		return 0
	var amount := 1 + wins + (5 if victory else 0)
	var previous := last_seed
	last_seed = seed_id
	shards += amount
	if save():
		return amount
	shards -= amount
	last_seed = previous
	return 0


func unlock(key: String) -> bool:
	if not key in UNLOCKS or key in owned or shards < UNLOCKS[key][0]:
		return false
	shards -= UNLOCKS[key][0]
	owned.append(key)
	if save():
		return true
	owned.erase(key)
	shards += UNLOCKS[key][0]
	return false


func powers() -> Array:
	return POWERS.keys().filter(func(k): return k in ["pardon", "summon", "decree"] or k in owned)
