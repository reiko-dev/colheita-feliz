shader_type canvas_item;
// Véu dos cartões flutuantes: a tela de trás aparece desfocada e escurecida.

uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
uniform float desfoque : hint_range(0.0, 5.0) = 2.4;
uniform vec4 tinta : source_color = vec4(0.13, 0.18, 0.09, 0.42);

void fragment() {
	vec3 fundo = textureLod(tela, SCREEN_UV, desfoque).rgb;
	COLOR = vec4(mix(fundo, tinta.rgb, tinta.a), 1.0);
}
