shader_type spatial;
// Cores de diagnóstico do laboratório de modelos. `modo`:
// 0 argila (só a forma), 1 normais em cor (do mundo), 2 máscara de vento
// (COLOR_0: R flexibilidade, G fase da folha, B espiga), 3 UV em xadrez
// (fora de 0..1 fica vermelho), 4 textura sem luz, 5 textura com luz.
// `marcar_costas` pinta de rosa as faces vistas por trás: buraco ou normal
// invertida aparecem na hora.
render_mode cull_disabled, specular_disabled;

uniform int modo = 0;
uniform sampler2D textura : source_color, filter_linear_mipmap;
uniform bool marcar_costas = false;
uniform float quadros_do_xadrez = 16.0;

void fragment() {
	vec3 cor = vec3(0.74, 0.72, 0.70);
	bool sem_luz = false;
	if (modo == 1) {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		cor = n * 0.5 + 0.5;
		sem_luz = true;
	} else if (modo == 2) {
		cor = COLOR.rgb;
		sem_luz = true;
	} else if (modo == 3) {
		vec2 casa = floor(UV * quadros_do_xadrez);
		float alterna = mod(casa.x + casa.y, 2.0);
		cor = mix(vec3(0.96, 0.62, 0.22), vec3(0.18, 0.24, 0.32), alterna);
		if (UV.x < 0.0 || UV.x > 1.0 || UV.y < 0.0 || UV.y > 1.0) {
			cor = vec3(1.0, 0.0, 0.0);
		}
	} else if (modo == 4) {
		cor = texture(textura, UV).rgb;
		sem_luz = true;
	} else if (modo == 5) {
		cor = texture(textura, UV).rgb;
	}
	if (marcar_costas && !FRONT_FACING) {
		cor = vec3(1.0, 0.0, 0.85);
		sem_luz = true;
	}
	if (sem_luz) {
		ALBEDO = vec3(0.0);
		EMISSION = cor;
	} else {
		ALBEDO = cor;
	}
	ROUGHNESS = 0.9;
}
