extends SceneTree
# Tira do pacote só as 6 árvores usadas (versão de outono), com as texturas comprimidas de
# assets/arvores/tex, e grava cada uma como assets/arvores/<nome>.res. A casca vinha com os
# triângulos ao contrário (o lado de dentro virado para fora): aqui a ordem é invertida.
# Uso: copie pacote_arvores.glb (do zip "gravel-rally-tree-pack") para assets/arvores/ e rode
#   godot --headless --path . --script res://tools/extrair_arvores.gd ; depois o .glb pode sair do projeto.
const TEX := {
	"furrowed bark": "casca_sulcada", "beech bark": "casca_faia", "birch bark": "casca_betula", "plane bark": "casca_platano",
	"lobed leaves": "folhas_lobadas", "ovate leaves": "folhas_ovais", "small leaves": "folhas_pequenas",
	"palmate leaves": "folhas_palmadas", "round leaves": "folhas_redondas",
}
func _init():
	var pack: Node = (load("res://assets/arvores/pacote_arvores.glb") as PackedScene).instantiate()
	for n in ["Oak", "Beech", "Hornbeam", "Birch", "Plane", "Walnut"]:
		var mi: MeshInstance3D = pack.find_child("%s (autumn)" % n, true, false)
		var m: ArrayMesh = mi.mesh
		var novo := ArrayMesh.new()
		for si in m.get_surface_count():
			var orig: BaseMaterial3D = m.surface_get_material(si)
			var folha := orig.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			var a := m.surface_get_arrays(si)
			if not folha:
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				for t in range(0, ix.size(), 3):
					var x := ix[t + 1]; ix[t + 1] = ix[t + 2]; ix[t + 2] = x
				a[Mesh.ARRAY_INDEX] = ix
			novo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var mat := StandardMaterial3D.new()
			mat.resource_name = orig.resource_name
			var chave := ""
			for k in TEX:
				if orig.albedo_texture.resource_path.contains(k + ".png"): chave = k
			mat.albedo_texture = load("res://assets/arvores/tex/%s.png" % TEX[chave])
			if folha:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold = orig.alpha_scissor_threshold
			else:
				mat.normal_enabled = true
				mat.normal_texture = load("res://assets/arvores/tex/%s_n.png" % TEX[chave])
			novo.surface_set_material(si, mat)
		print(n, " ", ResourceSaver.save(novo, "res://assets/arvores/%s.res" % n, ResourceSaver.FLAG_COMPRESS))
	quit()
