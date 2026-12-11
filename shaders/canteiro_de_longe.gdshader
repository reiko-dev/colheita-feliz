shader_type spatial;
// Peça que fica no lugar dos pés de um canteiro quando a câmera está bem
// longe (ver CampoDePlantas): um bloco da cor média da planta, com a mesma
// luz em duas faixas e um granulado leve para não parecer um ladrilho liso.
render_mode specular_disabled, ambient_light_disabled, shadows_disabled;

uniform vec3 cor_sombra : source_color = vec3(0.47, 0.55, 0.80);
// Quanto da peça conta como iluminada: a plantação de verdade mistura folha
// no sol e folha na sombra.
uniform float parte_no_sol : hint_range(0.0, 1.0) = 0.5;

varying vec3 no_mundo;

void vertex() {
	no_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 grao = floor(no_mundo.xz * 7.0);
	float acaso = fract(sin(dot(grao, vec2(12.9898, 78.233))) * 43758.5453);
	ALBEDO = COLOR.rgb * (0.66 + 0.42 * acaso * acaso);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float luz = step(0.0, dot(NORMAL, LIGHT)) * ATTENUATION * parte_no_sol;
	DIFFUSE_LIGHT += mix(cor_sombra, vec3(1.0), luz) * LIGHT_COLOR / PI;
}
