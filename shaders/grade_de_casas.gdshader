shader_type spatial;
// Linhas finas da grade, desenhadas por cima do chão. Aparecem só no modo de
// colocação, em volta do ponto apontado: as linhas de casa (2 m) mais fortes e
// as de unidade (0,5 m), onde as coisas podem encaixar, mais claras.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float tamanho_da_casa = 2.0;
uniform float tamanho_da_unidade = 0.5;
uniform vec4 cor : source_color = vec4(1.0, 1.0, 1.0, 0.45);
// Largura da linha, em metros.
uniform float espessura = 0.05;
// Quanto as linhas de unidade aparecem, perto das de casa (0 a 1).
uniform float forca_da_unidade = 0.45;
// De 0.0 (invisível) a 1.0. A cena anima este valor.
uniform float opacidade : hint_range(0.0, 1.0) = 0.0;
// A grade some longe do ponto apontado. Raio 0 mostra a grade toda.
uniform vec2 centro_foco = vec2(0.0);
uniform float raio_foco = 0.0;

// A mesma máscara do chão: o canal G diz onde é terreno do jogador. A grade
// só aparece ali.
uniform sampler2D mascara_solo : filter_nearest, repeat_disable, hint_default_white;
uniform vec2 origem_grade = vec2(0.0);
uniform vec2 tamanho_grade = vec2(16.0);

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float linha_a_cada(vec2 ponto, float passo, float largura) {
	// Distância, em metros, até a linha mais próxima.
	vec2 distancia = abs(fract(ponto / passo + 0.5) - 0.5) * passo;
	return 1.0 - smoothstep(largura * 0.5, largura, min(distancia.x, distancia.y));
}

void fragment() {
	float casa_linha = linha_a_cada(pos_mundo.xz, tamanho_da_casa, espessura);
	float unidade_linha = linha_a_cada(pos_mundo.xz, tamanho_da_unidade, espessura * 0.6) * forca_da_unidade;
	float linha = max(casa_linha, unidade_linha);
	ALBEDO = cor.rgb;
	// Um tiquinho para dentro da casa, para a linha da borda também aparecer.
	vec2 casa = (floor(pos_mundo.xz / tamanho_da_casa - 0.02) + 0.5) * tamanho_da_casa;
	vec2 vizinha = (floor(pos_mundo.xz / tamanho_da_casa + 0.02) + 0.5) * tamanho_da_casa;
	float dono = max(
		texture(mascara_solo, (casa - origem_grade) / tamanho_grade).g,
		texture(mascara_solo, (vizinha - origem_grade) / tamanho_grade).g
	);
	float perto = 1.0;
	if (raio_foco > 0.0) {
		perto = 1.0 - smoothstep(raio_foco * 0.6, raio_foco, distance(pos_mundo.xz, centro_foco));
	}
	ALPHA = cor.a * linha * opacidade * step(0.5, dono) * perto;
}
