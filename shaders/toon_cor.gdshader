shader_type spatial;
// Cor única com a mesma luz em duas faixas das plantas.
// Serve para o personagem provisório, a cerca e outros objetos simples.
render_mode specular_disabled, ambient_light_disabled;

uniform vec3 cor : source_color = vec3(0.8, 0.8, 0.8);
uniform vec3 cor_sombra : source_color = vec3(0.47, 0.55, 0.80);
uniform float limiar_luz : hint_range(-1.0, 1.0) = 0.0;
uniform float suavidade : hint_range(0.001, 0.5) = 0.05;
// Malha juntada de várias peças (galinheiro): a cor vem de cada vértice, do
// jeito que está no código (sem converter).
uniform bool usar_cor_do_vertice = false;

void fragment() {
	ALBEDO = usar_cor_do_vertice ? COLOR.rgb : cor;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float incidencia = dot(NORMAL, LIGHT);
	float faixa = smoothstep(limiar_luz - suavidade, limiar_luz + suavidade, incidencia);
	float luz = faixa * ATTENUATION;
	DIFFUSE_LIGHT += mix(cor_sombra, vec3(1.0), luz) * LIGHT_COLOR / PI;
}
