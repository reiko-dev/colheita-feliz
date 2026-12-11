shader_type spatial;
// O mesmo chão de solo_e_grama.gdshader, com o ruído lido de uma textura em
// vez de calculado em cada pixel (32 senos a menos por pixel da tela inteira).
// É o chão dos níveis de qualidade baixo e médio.
#define RUIDO_EM_TEXTURA
#include "res://shaders/solo_e_grama.gdshaderinc"
