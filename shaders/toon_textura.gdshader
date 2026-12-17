shader_type spatial;
// Modelo texturizado (personagem, celeiro, cenário) com a mesma luz em duas
// faixas das plantas. Serve também para MultiMesh: com `usar_cor_da_instancia`
// ligado, a cor de cada instância tinge a textura (variação no cenário).
// Feito para o renderer Compatibility (WebGL 2).
render_mode specular_disabled, ambient_light_disabled;

uniform sampler2D textura_albedo : source_color, filter_linear_mipmap;
uniform bool usar_cor_da_instancia = false;
uniform bool cores_lineares_da_malha = false;
uniform float saturacao : hint_range(0.0, 2.0) = 1.15;
uniform vec3 cor_sombra : source_color = vec3(0.47, 0.55, 0.80);
uniform float limiar_luz : hint_range(-1.0, 1.0) = 0.0;
uniform float suavidade : hint_range(0.001, 0.5) = 0.05;
// Balanço com o vento no alto da peça, em unidades da malha (só no cenário).
// Base e altura da peça também são medidas na malha.
uniform float balanco = 0.0;
uniform float base_da_peca = 0.0;
uniform float altura_da_peca = 1.0;
uniform float vento_intensidade = 1.0;

varying vec3 tinta;

void vertex() {
	tinta = usar_cor_da_instancia ? COLOR.rgb : vec3(1.0);
	if (cores_lineares_da_malha) {
		// O GLB guarda cores lineares. WebGL trabalha em sRGB no Compatibility.
		tinta = OUTPUT_IS_SRGB ? mix(12.92 * COLOR.rgb,
			1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055,
			step(vec3(0.0031308), COLOR.rgb)) : COLOR.rgb;
	}
	if (balanco > 0.0) {
		vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float peso = clamp((VERTEX.y - base_da_peca) / altura_da_peca, 0.0, 1.0);
		float onda = sin(TIME * 1.7 + mundo.x * 0.6 + mundo.z * 0.4);
		VERTEX.x += onda * balanco * peso * peso * vento_intensidade;
	}
}

void fragment() {
	vec3 cor = texture(textura_albedo, UV).rgb * tinta;
	float cinza = dot(cor, vec3(0.299, 0.587, 0.114));
	ALBEDO = clamp(mix(vec3(cinza), cor, saturacao), 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float incidencia = dot(NORMAL, LIGHT);
	float faixa = smoothstep(limiar_luz - suavidade, limiar_luz + suavidade, incidencia);
	float luz = faixa * ATTENUATION;
	DIFFUSE_LIGHT += mix(cor_sombra, vec3(1.0), luz) * LIGHT_COLOR / PI;
}
