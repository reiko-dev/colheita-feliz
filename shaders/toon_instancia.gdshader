shader_type spatial;
// Luz em duas faixas com a cor vinda de cada instância do MultiMesh.
// Serve para o cenário (flores, pedras, arbustos, copas e troncos): centenas
// de peças com cores diferentes numa chamada de desenho só.
render_mode specular_disabled, ambient_light_disabled;

uniform vec3 cor_sombra : source_color = vec3(0.47, 0.55, 0.80);
// 1.0 deixa cada face com uma luz só (visual facetado); 0.0 deixa liso.
uniform float facetado : hint_range(0.0, 1.0) = 1.0;
// Balanço com o vento, em metros, no alto da peça.
uniform float balanco = 0.0;
uniform float altura_da_peca = 1.0;
global uniform float vento_intensidade;

varying vec3 cor_da_instancia;

void vertex() {
	cor_da_instancia = COLOR.rgb;
	if (balanco > 0.0) {
		vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float peso = clamp(VERTEX.y / altura_da_peca + 0.5, 0.0, 1.0);
		float onda = sin(TIME * 1.7 + mundo.x * 0.6 + mundo.z * 0.4);
		VERTEX.x += onda * balanco * peso * peso * vento_intensidade;
	}
}

void fragment() {
	if (facetado > 0.5) {
		NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	}
	ALBEDO = cor_da_instancia;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float faixa = smoothstep(-0.05, 0.05, dot(NORMAL, LIGHT));
	float luz = faixa * ATTENUATION;
	DIFFUSE_LIGHT += mix(cor_sombra, vec3(1.0), luz) * LIGHT_COLOR / PI;
}
