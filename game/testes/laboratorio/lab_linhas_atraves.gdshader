shader_type spatial;
// Linhas do laboratório (arame, normais, caixa, pivô) com a cor do vértice.
// Puxa as linhas 0,2% para perto da câmera para não brigarem com a malha.
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_test_disabled;

void vertex() {
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.998;
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
