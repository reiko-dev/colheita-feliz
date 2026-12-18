shader_type spatial;
// O cereal maduro em lote nasce acima do chão e usa só o vento das folhas.
// Evita o descarte de fragmentos e o segundo cálculo de vento nesse zoom.
#define TRIGO
#include "res://shaders/planta_toon.gdshaderinc"
