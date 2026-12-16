extends SceneTree
## Mede o contorno do pulso da mão genérica no espaço das peças: raio por altura e ângulo (0 = topo, cresce para +X).
## gerar_reliquias.py usa o resultado para as peças de pulso passarem por cima do osso. Rodar de novo se a marca do pulso mudar.
## Uso: Godot --path magnum_opus -s res://tools/acessorios/medir_pulso.gd
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var model: Node3D = load("res://art/maos/generico3d/generico.glb").instantiate()
	root.add_child(model)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var tri := PackedVector3Array()
	for m in model.find_children("*", "MeshInstance3D", true, false):
		tri.append_array(m.mesh.get_faces())
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/maos/generico3d/acessorios.json"))["itens"]["pulso"]["pulso"]
	var q := Quaternion(s.rot[0], s.rot[1], s.rot[2], s.rot[3])
	var at := sk.get_bone_global_rest(sk.find_bone(s.osso)) * Transform3D(Basis(q).scaled_local(Vector3.ONE * s.escala), Vector3(s.pos[0], s.pos[1], s.pos[2]))
	var inv := at.affine_inverse()
	for i in tri.size(): tri[i] = inv * tri[i]
	var rows := []
	for k in 41:
		var y := -0.04 + k * 0.0025
		var row := []
		row.resize(144)
		row.fill(0.0)
		for i in range(0, tri.size(), 3):
			var cut := []
			for e in 3:
				var a := tri[i + e]
				var b := tri[i + (e + 1) % 3]
				if (a.y < y) != (b.y < y):
					cut.append(a.lerp(b, (y - a.y) / (b.y - a.y)))
			if cut.size() == 2 and Vector2(cut[0].x, cut[0].z).length() < 0.12:
				for t in 13:
					var p: Vector3 = cut[0].lerp(cut[1], t / 12.0)
					var n := int(fposmod(atan2(p.x, -p.z), TAU) / TAU * 144.0) % 144
					row[n] = maxf(row[n], Vector2(p.x, p.z).length())
		rows.append({"y": snappedf(y, 0.0001), "r": row.map(func(r: float) -> float: return snappedf(r, 0.00001))})
	var f := FileAccess.open("res://tools/acessorios/pulso.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f.close()
	quit()
