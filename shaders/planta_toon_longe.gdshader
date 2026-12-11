shader_type spatial;
// A mesma planta de planta_toon.gdshader, sem o vento: de longe o balanço da
// folha é menor que um ponto da tela e a conta (uma dúzia de senos por
// vértice) é feita para a plantação inteira.
#define SEM_VENTO
#include "res://shaders/planta_toon.gdshaderinc"
