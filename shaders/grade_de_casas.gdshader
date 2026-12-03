shader_type spatial;
// Linhas finas da grade de casas, desenhadas por cima do chão.
// Aparecem só no modo de colocação, para o jogador ver onde cabe um tile.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float tamanho_da_casa = 2.0;
uniform vec4 cor : source_color = vec4(1.0, 1.0, 1.0, 0.45);
// Largura da linha, em metros.
uniform float espessura = 0.05;
// De 0.0 (invisível) a 1.0. A cena anima este valor.
uniform float opacidade : hint_range(0.0, 1.0) = 0.0;

// A mesma máscara do chão: o canal G diz onde é terreno do jogador. A grade
// só aparece ali.
uniform sampler2D mascara_solo : filter_nearest, repeat_disable, hint_default_white;
uniform vec2 origem_grade = vec2(0.0);
uniform vec2 tamanho_grade = vec2(16.0);

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Distância, em metros, até a linha de grade mais próxima.
	vec2 distancia = abs(fract(pos_mundo.xz / tamanho_da_casa + 0.5) - 0.5) * tamanho_da_casa;
	float linha = 1.0 - smoothstep(espessura * 0.5, espessura, min(distancia.x, distancia.y));
	ALBEDO = cor.rgb;
	// Um tiquinho para dentro da casa, para a linha da borda também aparecer.
	vec2 casa = (floor(pos_mundo.xz / tamanho_da_casa - 0.02) + 0.5) * tamanho_da_casa;
	vec2 vizinha = (floor(pos_mundo.xz / tamanho_da_casa + 0.02) + 0.5) * tamanho_da_casa;
	float dono = max(
		texture(mascara_solo, (casa - origem_grade) / tamanho_grade).g,
		texture(mascara_solo, (vizinha - origem_grade) / tamanho_grade).g
	);
	ALPHA = cor.a * linha * opacidade * step(0.5, dono);
}
