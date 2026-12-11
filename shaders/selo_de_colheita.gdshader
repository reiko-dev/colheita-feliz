shader_type spatial;
// Selo de "pronto para colher": um disco com a foto da cultura, sempre de
// frente para a câmera e por cima das plantas. Todos os selos de uma cultura
// são desenhados de uma vez (MultiMesh, ver SelosDeColheita): o balanço no ar
// é feito aqui, e o tamanho de cada um (o pulo de entrada e a saída) vem nos
// dados da instância (x = tamanho, y = fase do balanço).
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D figura : source_color, filter_linear_mipmap, repeat_disable;

void vertex() {
	vec3 centro = MODEL_MATRIX[3].xyz;
	centro.y += sin(TIME * 2.4 + INSTANCE_CUSTOM.y) * 0.06;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(centro, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	VERTEX *= INSTANCE_CUSTOM.x;
}

void fragment() {
	vec4 cor = texture(figura, UV);
	ALBEDO = cor.rgb;
	ALPHA = cor.a;
}
