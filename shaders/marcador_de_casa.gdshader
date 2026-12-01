shader_type spatial;
// Quadrado de cantos arredondados deitado no chão: miolo translúcido e borda
// mais forte. Serve para o tile fantasma, o destaque da casa e as ordens na fila.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 cor : source_color = vec4(1.0);
uniform float preenchimento : hint_range(0.0, 1.0) = 0.25;
uniform float borda : hint_range(0.0, 1.0) = 0.9;
uniform float raio : hint_range(0.0, 1.0) = 0.22;

void fragment() {
	// Distância com sinal até o contorno: negativa dentro, zero na borda.
	vec2 q = abs(UV - 0.5) * 2.0 - (1.0 - raio);
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - raio;
	float dentro = 1.0 - smoothstep(-0.02, 0.0, d);
	float faixa = smoothstep(-0.13, -0.10, d);
	ALBEDO = cor.rgb;
	ALPHA = cor.a * dentro * mix(preenchimento, borda, faixa);
}
