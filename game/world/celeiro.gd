class_name Celeiro
extends Node3D
## Construção do depósito: o celeiro que ocupa casas da área.
##
## Usa os modelos do Tripo (assets/models/celeiro): o pequeno no nível 1, o
## médio nos níveis 2 e 3 e o grande do 4 em diante. Todos são ajustados ao
## terreno ocupado (o mesmo em todos os níveis), com a porta virada para +z. A origem fica no centro do
## terreno ocupado, no chão.

const MODELOS := {
	1: "res://assets/models/celeiro/celeiro_1.glb",
	2: "res://assets/models/celeiro/celeiro_2.glb",
	3: "res://assets/models/celeiro/celeiro_3.glb",
}
## Giro, em graus, que deixa a porta de cada modelo virada para +z (os
## modelos convertidos olham para +x).
const GIRO_DA_PORTA := {1: -90.0, 2: -90.0, 3: -90.0}
## Quanto do terreno ocupado a caixa do modelo usa, vista de cima, com
## anexos e enfeites incluídos. É a mesma em todos os níveis e nunca passa de
## 1: o celeiro cresce em altura e detalhe a cada melhoria, mas fica sempre
## dentro das casas que ocupa, sem invadir as vizinhas. A pequena folga
## deixa a borda das casas à mostra e dá espaço para o pulinho.
const OCUPACAO := 0.94

## Lados do terreno ocupado, em metros.
var _lado := Vector2(4.0, 4.0)
var _nivel := 1
var _altura := 2.9
var _corpo: Node3D


func _init(lado_em_metros: Vector2 = Vector2(4.0, 4.0)) -> void:
	_lado = lado_em_metros
	_remontar()


func nivel() -> int:
	return _nivel


## Altura do telhado, para o toque e para o que aparece acima da construção.
func altura() -> float:
	return _altura


func definir_nivel(novo: int) -> void:
	novo = maxi(1, novo)
	if novo == _nivel:
		return
	var modelo_antes := _modelo_do_nivel(_nivel)
	_nivel = novo
	if _modelo_do_nivel(_nivel) != modelo_antes:
		_remontar()


## Pulinho de quando a construção muda de lugar ou sobe de nível.
func pular() -> void:
	scale = Vector3(1.12, 0.82, 1.12)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


static func _modelo_do_nivel(nivel_: int) -> int:
	if nivel_ <= 1:
		return 1
	return 2 if nivel_ <= 3 else 3


func _remontar() -> void:
	if _corpo != null:
		remove_child(_corpo)
		_corpo.queue_free()
	_corpo = Node3D.new()
	_corpo.name = "Corpo"
	add_child(_corpo)

	var qual := _modelo_do_nivel(_nivel)
	var caminho: String = MODELOS[qual]
	var dados := ModeloGlb.carregar(caminho)
	var giro := deg_to_rad(float(GIRO_DA_PORTA[qual]))
	var tamanho: Vector3 = dados["tamanho"]
	# Com o giro de 90°, largura e fundo trocam de lugar.
	var pegada := Vector2(tamanho.x, tamanho.z)
	if absf(sin(giro)) > 0.7:
		pegada = Vector2(tamanho.z, tamanho.x)
	var escala := minf(_lado.x * OCUPACAO / pegada.x, _lado.y * OCUPACAO / pegada.y)
	_altura = tamanho.y * escala

	var modelo := ModeloGlb.instanciar(caminho, escala)
	modelo.name = "Modelo"
	_corpo.rotation.y = giro
	_corpo.add_child(modelo)
