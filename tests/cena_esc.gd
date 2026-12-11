extends SceneTree
## Teste da tecla Esc: com janela aberta, fecha só a de cima e não faz mais
## nada (a semente continua na mão); sem janela, larga a semente. Na tela de
## saída (Entrar ou Jogar como convidado) o Esc não faz nada.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_esc.gd
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_esc.json"
const PLANTAR := 2

var _total := 0
var _falhas := 0
var _cena: Node


func _init() -> void:
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


## Aperta e solta a tecla Esc de verdade, pelo caminho da entrada.
func _esc() -> void:
	for apertada in [true, false]:
		var tecla := InputEventKey.new()
		tecla.keycode = KEY_ESCAPE
		tecla.physical_keycode = KEY_ESCAPE
		tecla.pressed = apertada
		root.push_input(tecla, true)
	await process_frame


func _ferramenta() -> int:
	return int(_cena.get("_ferramenta"))


func _rodar() -> void:
	await process_frame
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await _esperar(0.5)
	var hud: FarmHud = _cena.get("_hud")
	var fazenda: Farm = _cena.get("_fazenda")

	# Se algum aviso abriu sozinho no começo, o Esc tira do caminho.
	for i in 4:
		if hud.tem_janela_aberta():
			await _esc()
	_conferir(not hud.tem_janela_aberta(), "começa sem janela aberta")

	# Semente na mão, para ver que o Esc de uma janela não larga a semente.
	_cena.call("_ao_pedir_compra", "milho", 2)
	_conferir(_ferramenta() == PLANTAR and fazenda.quantidade_de_sementes("milho") == 0, "escolheu a semente e ficou com ela na mão")

	# As janelas abrem direto pelo HUD: abrir a loja pela cena larga a
	# ferramenta de propósito, e aqui a semente na mão mostra se o Esc vazou.
	# 1. Loja aberta: o Esc fecha a loja e só isso.
	hud.loja.abrir()
	await process_frame
	_conferir(hud.loja.aberta(), "a loja abriu")
	await _esc()
	_conferir(not hud.loja.aberta(), "Esc fecha a loja")
	_conferir(_ferramenta() == PLANTAR, "o mesmo Esc não larga a semente")
	_conferir(hud.texto_da_semente_na_mao() != "", "o indicador da semente continua no HUD")

	# 2. Duas janelas: o Esc fecha a de cima e deixa a de baixo.
	hud.loja.abrir()
	hud.deposito.abrir()
	await process_frame
	_conferir(hud.loja.aberta() and hud.deposito.aberta(), "loja e depósito abertos juntos")
	await _esc()
	_conferir(not hud.deposito.aberta() and hud.loja.aberta(), "Esc fecha só o depósito, que está por cima")
	await _esc()
	_conferir(not hud.loja.aberta(), "o segundo Esc fecha a loja")
	_conferir(_ferramenta() == PLANTAR, "a semente continua na mão depois de fechar as duas")

	# 3. Confirmação por cima de uma janela: Esc responde "não" e a janela fica.
	hud.opcoes.abrir()
	await process_frame
	var respostas: Array = []
	var anotar := func(aceitou: bool) -> void: respostas.append(aceitou)
	hud.respondeu_confirmacao.connect(anotar)
	hud.pedir_confirmacao("Teste", "Pergunta de teste", "Sim")
	await _esc()
	_conferir(not hud.confirmacao_aberta(), "Esc fecha a confirmação")
	_conferir(respostas == [false], "fechar a confirmação com Esc vale como \"não\" (%s)" % [respostas])
	_conferir(hud.opcoes.aberta(), "a janela de baixo continua aberta")
	await _esc()
	_conferir(not hud.opcoes.aberta(), "o segundo Esc fecha as Opções")
	hud.respondeu_confirmacao.disconnect(anotar)

	# 4. Cada janela do jogo fecha com Esc, avisando como o X avisa.
	var janelas := {
		"missões": hud.missoes, "amigos": hud.amigos, "roleta": hud.roleta, "rankings": hud.rankings,
		"Season": hud.season, "loja de Gemas": hud.premium, "obra": hud.obra, "conta": hud.conta,
	}
	for nome: String in janelas:
		var janela: Control = janelas[nome]
		var fechadas: Array = []
		var anotar_fechou := func() -> void: fechadas.append(true)
		janela.connect("fechou", anotar_fechou)
		janela.visible = true
		await _esc()
		_conferir(not janela.visible, "Esc fecha a janela %s" % nome)
		_conferir(fechadas.size() == 1, "a janela %s avisa que fechou" % nome)
		janela.disconnect("fechou", anotar_fechou)
	_conferir(_ferramenta() == PLANTAR, "a semente segue na mão depois de todas as janelas")

	# 5. Tela de saída: Esc não entra, não vira convidado e não fecha a tela.
	var pedidos: Array = []
	var anotar_entrar := func() -> void: pedidos.append("entrar")
	var anotar_convidado := func() -> void: pedidos.append("convidado")
	hud.saida.pediu_entrar.connect(anotar_entrar)
	hud.saida.pediu_convidado.connect(anotar_convidado)
	hud.saida.abrir(Servidor.MOTIVO_SAIU)
	await _esc()
	await _esc()
	_conferir(hud.saida.aberta(), "Esc não fecha a tela de saída")
	_conferir(pedidos.is_empty(), "Esc na tela de saída não pede entrar nem jogar como convidado")
	_conferir(_ferramenta() == PLANTAR, "Esc na tela de saída não passa para o jogo")
	hud.saida.pediu_entrar.disconnect(anotar_entrar)
	hud.saida.pediu_convidado.disconnect(anotar_convidado)
	hud.saida.fechar()

	# 6. Aviso de convidado: dos detalhes volta ao resumo; do resumo continua.
	var continuou: Array = []
	var anotar_continuou := func() -> void: continuou.append(true)
	hud.aviso_de_convidado.continuou.connect(anotar_continuou)
	hud.aviso_de_convidado.mostrar_detalhes()
	await _esc()
	_conferir(hud.aviso_de_convidado.aberta() and not hud.aviso_de_convidado.nos_detalhes(), "Esc nos detalhes do aviso volta ao resumo")
	await _esc()
	_conferir(not hud.aviso_de_convidado.aberta() and continuou.size() == 1, "Esc no resumo continua como convidado")
	hud.aviso_de_convidado.continuou.disconnect(anotar_continuou)

	# 7. Sem janela nenhuma, o Esc larga a semente, como antes.
	_conferir(not hud.tem_janela_aberta(), "nenhuma janela aberta antes do último Esc")
	await _esc()
	_conferir(_ferramenta() == 0 and hud.texto_da_semente_na_mao() == "", "sem janela, Esc larga a semente")

	_cena.queue_free()
	await _esperar(0.2)
	LocalSaveRepository.new(SAVE).apagar()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
