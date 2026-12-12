class_name Roadside
extends RefCounted
## Escolhas das paradas especiais. A mesma lista alimenta a tela e valida a ação.
const NAMES := {
	"forge": "Ferreiro", "camp": "Acampamento", "oracle": "Oráculo",
	"dice": "Casa de apostas", "altar": "Altar profano", "library": "Biblioteca",
	"event": "Encontro", "arena": "Arena",
}
const HINTS := {
	"forge": "Forjar uma proteção", "camp": "Descansar ou treinar", "oracle": "Mudar a recompensa",
	"dice": "Apostar ouro", "altar": "Trocar vida por relíquia", "library": "Trocar poder real",
	"event": "Descobrir o encontro",
}
const INTRO := {
	"forge": "Têmpera por 4 de ouro. A primeira captura de cada batalha não gera culpa.",
	"camp": "Treinar evita a culpa da primeira captura de cada batalha.",
	"oracle": "Escolha uma relíquia extra para a próxima vitória.",
	"dice": "Cara ganha, coroa perde. As chances são iguais.",
	"library": "Substitua o poder de Aurélio pelo resto da campanha.",
	"village": "Uma aldeia queimada pede proteção. Um peão pode ficar com as famílias.",
	"pilgrim": "Um peregrino oferece um mapa em troca de um lugar na carroça.",
	"letter": "Uma mensageira de Alvor traz sua carta de volta. O selo continua intacto.",
}


static func choices(run) -> Array:
	var d: Dictionary = run.data
	var node: Dictionary = run.visit_node()
	var options := []
	if node.is_empty() or node.get("used", false):
		return options
	var offer: Array = node.offer
	match node.get("event", node.kind):
		"forge", "altar":
			for u in d.army:
				if u.type == run.K:
					continue
				if node.kind == "forge" and (u.get("tempered", false) or d.gold < 4):
					continue
				if node.kind == "altar" and (offer.is_empty() or d.army.size() <= 2):
					continue
				options.append([u.uid, u.name])
		"camp":
			if not run.guilty_units().is_empty():
				options.append(["rest", "Descansar e absolver o exército"])
			if d.army.any(func(u): return u.type != run.K and not u.get("tempered", false)):
				options.append(["train", "Treinar a peça mais forte sem têmpera"])
			options.append(["explore", "Explorar e encontrar 3 de ouro"])
		"oracle":
			for key in offer:
				options.append([key, run.RELICS[key][0]])
		"dice":
			for stake in [2, 5, 10]:
				if d.gold >= stake:
					options.append([stake, "Apostar %d de ouro" % stake])
		"library":
			for key in run.power_choices():
				if key != d.get("power", ""):
					options.append([key, MemoryBook.POWERS[key][0]])
		"village":
			if d.army.size() > 2 and d.army.any(func(u): return u.type == run.P) and not offer.is_empty():
				var pawn: Dictionary = d.army.filter(func(u): return u.type == run.P).front()
				options.append(["guard", "Deixar %s e receber %s" % [pawn.name, run.RELICS[offer[0]][0]]])
			if d.gold >= 5 and not run.guilty_units().is_empty():
				options.append(["food", "Dividir provisões por 5 de ouro e absolver até 2"])
		"pilgrim":
			options.append(["map", "Dar carona e encontrar 4 de ouro"])
			if not run.guilty_units().is_empty():
				options.append(["rest", "Ouvir sua oração e absolver o exército"])
		"letter":
			options.append(["rest", "Ler a carta à tropa e absolver o exército"])
			if not run.army_full():
				options.append(["messenger", "Convidar a mensageira para a cavalaria"])
	return options


static func act(run, choice) -> String:
	var node: Dictionary = run.visit_node()
	if not choices(run).any(func(option): return is_same(option[0], choice)):
		return ""
	var d: Dictionary = run.data
	var result := ""
	match node.kind:
		"forge":
			var u: Dictionary = run.unit_by_uid(choice)
			u.tempered = true
			d.gold -= 4
			result = "%s recebeu a têmpera." % u.name
		"altar":
			var u: Dictionary = run.unit_by_uid(choice)
			d.army.erase(u)
			d.fallen.append(u)
			d.relics.append(node.offer[0])
			result = "%s caiu. Você recebeu %s." % [u.name, run.RELICS[node.offer[0]][0]]
		"dice":
			var win := randi_range(0, 1) == 1
			d.gold += choice if win else -choice
			result = ("Cara! Você ganhou %d de ouro." if win else "Coroa! Você perdeu %d de ouro.") % choice
		"library":
			d.power = choice
			result = "Aurélio aprendeu %s." % MemoryBook.POWERS[choice][0]
		"oracle":
			d.promised = choice
			result = "Sua próxima vitória trará %s." % run.RELICS[choice][0]
		"camp", "event":
			match choice:
				"rest":
					for u in run.guilty_units():
						u.guilty = false
					result = "Ninguém carrega culpa."
				"train":
					var eligible: Array = d.army.filter(func(u): return u.type != run.K and not u.get("tempered", false))
					eligible.sort_custom(func(a, b): return run.VALUE[a.type] > run.VALUE[b.type])
					eligible[0].tempered = true
					result = "%s ganhou têmpera e pode capturar uma vez por batalha sem culpa." % eligible[0].name
				"explore", "map":
					var gain := 3 if choice == "explore" else 4
					d.gold += gain
					result = "Você encontrou %d de ouro." % gain
				"guard":
					var pawn: Dictionary = d.army.filter(func(u): return u.type == run.P).front()
					d.army.erase(pawn)
					d.relics.append(node.offer[0])
					result = "%s ficou com as famílias. Você recebeu %s." % [pawn.name, run.RELICS[node.offer[0]][0]]
				"food":
					d.gold -= 5
					for u in run.guilty_units().slice(0, 2):
						u.guilty = false
					result = "Comida para a aldeia. Um pouco de paz para a tropa."
				"messenger":
					run._add_unit(run.N, "Marta")
					result = "Marta cavalga ao seu lado."
	node.used = true
	node.result = result
	run.save()
	return result
