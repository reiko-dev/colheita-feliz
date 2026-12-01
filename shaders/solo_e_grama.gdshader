shader_type spatial;
// Chão contínuo: grama e terra arada no mesmo plano, sem degrau.
// A terra vem de uma máscara com um punhado de texels por tile. A filtragem
// linear une tiles vizinhos sozinha: não existe sulco nem borda entre eles,
// só o contorno externo, arredondado e irregular.
render_mode specular_disabled, ambient_light_disabled;

uniform sampler2D mascara_solo : filter_linear, repeat_disable, hint_default_black;
// Canto (x, z) e tamanho, em metros, da área do mundo coberta pela máscara.
uniform vec2 origem_grade = vec2(0.0);
uniform vec2 tamanho_grade = vec2(16.0);

group_uniforms grama;
uniform vec3 grama_escura : source_color = vec3(0.30, 0.56, 0.24);
uniform vec3 grama_base : source_color = vec3(0.42, 0.70, 0.28);
uniform vec3 grama_clara : source_color = vec3(0.60, 0.82, 0.34);

group_uniforms terra;
uniform vec3 terra_funda : source_color = vec3(0.36, 0.22, 0.15);
uniform vec3 terra_clara : source_color = vec3(0.55, 0.36, 0.23);
// Distância entre as linhas de plantio e deslocamento da primeira, em metros.
uniform float passo_sulco = 0.6667;
uniform float deslocamento_sulco = 0.3333;

group_uniforms luz;
uniform vec3 cor_sombra : source_color = vec3(0.47, 0.55, 0.80);

varying vec3 pos_mundo;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pos_mundo.xz;

	// Campo de terra: 1 dentro dos tiles, 0 fora, com o contorno em 0.5.
	vec2 uv = (p - origem_grade) / tamanho_grade;
	float campo = texture(mascara_solo, uv).r;
	campo += (ruido(p * 3.1) - 0.5) * 0.16 + (ruido(p * 9.0) - 0.5) * 0.06;
	float solo = smoothstep(0.47, 0.53, campo);
	float aba = smoothstep(0.34, 0.47, campo) * (1.0 - solo);

	// Grama em três tons, em manchas largas.
	float tom = ruido(p * 0.55 + 3.7) * 0.7 + ruido(p * 2.3) * 0.3;
	vec3 grama = mix(grama_escura, grama_base, smoothstep(0.32, 0.38, tom));
	grama = mix(grama, grama_clara, smoothstep(0.60, 0.66, tom));
	// Riscos curtos de lâminas, alongados na direção do vento.
	float laminas = ruido(vec2(p.x * 9.0 + p.y * 3.0, p.y * 2.2));
	grama = mix(grama, grama * 1.12, smoothstep(0.62, 0.70, laminas) * 0.6);

	// Terra arada: linhas de plantio contínuas de um tile para o outro.
	float linha = sin((p.y - deslocamento_sulco) / passo_sulco * TAU + PI * 0.5);
	linha += (ruido(p * vec2(2.0, 7.0)) - 0.5) * 0.7;
	vec3 terra = mix(terra_funda, terra_clara, smoothstep(-0.2, 0.25, linha));
	terra *= 0.94 + 0.12 * ruido(p * 14.0);
	// Faixa de terra mais clara e solta perto do contorno.
	terra = mix(terra_clara * 1.06, terra, smoothstep(0.53, 0.78, campo));

	vec3 cor = mix(grama, terra, solo);
	cor = mix(cor, grama_escura * 0.86, aba * 0.55);

	ALBEDO = cor;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float luz = smoothstep(0.35, 0.65, ATTENUATION) * step(0.0, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += mix(cor_sombra, vec3(1.0), luz) * LIGHT_COLOR / PI;
}
