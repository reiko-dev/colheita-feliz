shader_type spatial;
// Chão contínuo: grama e terra arada no mesmo plano, sem degrau.
// A terra vem do canal R de uma máscara com um punhado de texels por tile. A
// filtragem linear une tiles vizinhos sozinha: não existe sulco nem borda
// entre eles, só o contorno externo, arredondado e irregular.
// O canal G da mesma máscara diz o que é do jogador: fora dos terrenos dele o
// chão fica dessaturado e com uma névoa leve, e ganha cor quando é comprado.
// O ruído é calculado em cada pixel: é a versão do nível de qualidade alto.
// A versão leve (solo_e_grama_leve.gdshader) lê o ruído de uma textura.
#include "res://shaders/solo_e_grama.gdshaderinc"
