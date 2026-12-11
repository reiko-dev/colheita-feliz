shader_type spatial;
// Planta estilizada: duas faixas de luz (toon), reforço de saturação,
// vento no vértice (só as folhas batem) e brilho de borda quando está madura.
// Feito para o renderer Compatibility (WebGL 2): sem uniforms por instância.
#include "res://shaders/planta_toon.gdshaderinc"
