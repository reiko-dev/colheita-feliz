class_name VersaoDoJogo
extends RefCounted
## Versão e build do jogo, para mostrar ao jogador (Opções) e mandar na
## telemetria.
##
## A cada release o tools/configurar_build.py grava res://data/build.json com
## {"versao": "0.1.412", "build": 412, "commit", "ambiente"}: o build é o número
## de commits do commit publicado e a versão é MAJOR.MINOR do project.godot
## (application/config/version) mais o build. Sem o arquivo (rodando pelo
## editor), vale MAJOR.MINOR e build 0, mostrado como "local".
## A tela de abertura (assets/ui/abertura.png) leva o mesmo texto, desenhado
## por tools/abertura.py.

const CAMINHO_DO_BUILD := "res://data/build.json"


## {"versao": String, "build": int, "commit": String, "ambiente": String}
static func ler(caminho: String = CAMINHO_DO_BUILD) -> Dictionary:
	var versao := String(ProjectSettings.get_setting("application/config/version", ""))
	var dados := {"versao": versao if versao != "" else "dev", "build": 0, "commit": "", "ambiente": "local"}
	if FileAccess.file_exists(caminho):
		var build: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
		if typeof(build) == TYPE_DICTIONARY:
			dados["versao"] = String(build.get("versao", dados["versao"]))
			dados["build"] = int(build.get("build", 0))
			dados["commit"] = String(build.get("commit", ""))
			dados["ambiente"] = String(build.get("ambiente", "local"))
	return dados


## "Versão 0.1.412 · build 412", com " · prévia" no ambiente dev e
## "Versão 0.1 · local" fora de um build. Igual ao da tela de abertura.
static func texto(dados: Dictionary) -> String:
	if int(dados.get("build", 0)) <= 0:
		return Textos.t("versao.local", [String(dados.get("versao", ""))])
	var linha := Textos.t("versao.build", [String(dados.get("versao", "")), int(dados["build"])])
	if String(dados.get("ambiente", "")) == "dev":
		linha += Textos.t("versao.previa")
	return linha
