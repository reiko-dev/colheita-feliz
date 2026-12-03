class_name LocalSaveRepository
extends SaveRepository
## Save num arquivo JSON local (por padrão em user://, que no Web fica no
## armazenamento do navegador).
##
## A gravação é feita num arquivo temporário e só depois trocada pelo
## definitivo: se o jogo fechar no meio, o save anterior continua inteiro. O
## save anterior fica guardado como cópia, usada se o principal não abrir.

const CAMINHO_PADRAO := "user://save.json"

var _caminho := CAMINHO_PADRAO


func _init(caminho: String = CAMINHO_PADRAO) -> void:
	_caminho = caminho


func carregar() -> Dictionary:
	var dados := _ler(_caminho)
	if dados.is_empty():
		dados = _ler(_caminho_da_copia())
	return dados


func salvar(dados: Dictionary) -> bool:
	var temporario := _caminho + ".tmp"
	var arquivo := FileAccess.open(temporario, FileAccess.WRITE)
	if arquivo == null:
		return false
	# Precisão inteira: os instantes de plantio têm casas decimais.
	arquivo.store_string(JSON.stringify(dados, "", true, true))
	arquivo.close()
	var pasta := DirAccess.open(_caminho.get_base_dir())
	if pasta == null:
		return false
	if FileAccess.file_exists(_caminho):
		pasta.rename(_caminho, _caminho_da_copia())
	return pasta.rename(temporario, _caminho) == OK


func apagar() -> bool:
	var pasta := DirAccess.open(_caminho.get_base_dir())
	if pasta == null:
		return false
	for caminho: String in [_caminho, _caminho_da_copia(), _caminho + ".tmp"]:
		if FileAccess.file_exists(caminho):
			pasta.remove(caminho)
	return not FileAccess.file_exists(_caminho)


func _caminho_da_copia() -> String:
	return _caminho + ".bak"


func _ler(caminho: String) -> Dictionary:
	if not FileAccess.file_exists(caminho):
		return {}
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if typeof(dados) != TYPE_DICTIONARY:
		return {}
	return dados
