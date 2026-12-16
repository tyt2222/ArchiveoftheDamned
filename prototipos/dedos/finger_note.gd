extends HintNote

# A prévia da jogada, falando de ferir a mão no lugar de perder cartas do baralho.


func present(title: String, lines: Array) -> void:
	super(title, lines.map(func(line: Array) -> Array:
		var text := Idioma.t(line[0])
		var lost := RegEx.create_from_string("^O rival perde (\\d+) do baralho$").search(text)
		if lost != null:
			text = "Fere a mão do rival: %s" % lost.get_string(1)
		return [text.replace("Solte sobre o baralho do rival.", "Solte sobre a mão do rival."), line[1]]))
