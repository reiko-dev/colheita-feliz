shader_type spatial;
// Planta estilizada: duas faixas de luz (toon), reforço de saturação,
// vento no vértice e brilho de borda quando está madura.
// Feito para o renderer Compatibility (WebGL 2): sem uniforms por instância.
render_mode cull_disabled, world_vertex_coords, specular_disabled, ambient_light_disabled;

uniform sampler2D textura_albedo : source_color, filter_linear_mipmap, repeat_disable;

// Posição da base da planta no mundo. Define a altura de cada vértice e a fase do vento.
uniform vec3 base_mundo = vec3(0.0);

group_uniforms cor;
uniform float saturacao : hint_range(0.0, 2.0) = 1.3;
uniform float ganho : hint_range(0.0, 2.0) = 1.05;
uniform vec3 cor_sombra : source_color = vec3(0.47, 0.55, 0.80);
uniform float limiar_luz : hint_range(-1.0, 1.0) = 0.0;
uniform float suavidade : hint_range(0.001, 0.5) = 0.05;

group_uniforms maduro;
uniform vec3 cor_brilho : source_color = vec3(1.0, 0.84, 0.36);
uniform float brilho_maduro : hint_range(0.0, 1.0) = 0.0;
uniform float intensidade_brilho : hint_range(0.0, 2.0) = 0.35;

// Multiplicador global do vento (Projeto > Configurações > Globais de shader).
global uniform float vento_intensidade;

group_uniforms vento;
uniform vec2 vento_direcao = vec2(0.8, 0.6);
uniform float vento_forca : hint_range(0.0, 0.3) = 0.07;
uniform float vento_velocidade : hint_range(0.0, 5.0) = 1.5;

void vertex() {
	// Com world_vertex_coords, VERTEX já está em coordenadas de mundo.
	float altura = max(VERTEX.y - base_mundo.y, 0.0);
	float fase = base_mundo.x * 0.9 + base_mundo.z * 1.3;
	float t = TIME * vento_velocidade;

	// Balanço lento do pé inteiro, mais forte no topo.
	float onda = sin(t + fase) * 0.65 + sin(t * 2.7 + fase * 1.9 + altura * 3.0) * 0.35;
	float rajada = 0.6 + 0.4 * sin(t * 0.31 + fase * 0.25);
	float forca = vento_forca * vento_intensidade;
	vec2 desvio = normalize(vento_direcao) * onda * rajada * forca * pow(altura, 1.5);

	// Tremor curto das folhas.
	float tremor = sin(t * 4.3 + VERTEX.x * 6.0 + VERTEX.z * 5.0 + fase) * 0.012 * altura * vento_intensidade;
	desvio += vec2(-vento_direcao.y, vento_direcao.x) * tremor;

	VERTEX.xz += desvio;
	// Compensa a altura para a planta dobrar em vez de esticar.
	VERTEX.y -= dot(desvio, desvio) * 0.5 / max(altura, 0.05);
}

void fragment() {
	vec3 cor = texture(textura_albedo, UV).rgb;
	float luminancia = dot(cor, vec3(0.299, 0.587, 0.114));
	cor = clamp(mix(vec3(luminancia), cor, saturacao) * ganho, 0.0, 1.0);

	ALBEDO = cor;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;

	float borda = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);
	EMISSION = cor_brilho * borda * intensidade_brilho * brilho_maduro;
}

void light() {
	float incidencia = dot(NORMAL, LIGHT);
	float faixa = smoothstep(limiar_luz - suavidade, limiar_luz + suavidade, incidencia);
	float luz = faixa * ATTENUATION;
	DIFFUSE_LIGHT += mix(cor_sombra, vec3(1.0), luz) * LIGHT_COLOR / PI;
}
