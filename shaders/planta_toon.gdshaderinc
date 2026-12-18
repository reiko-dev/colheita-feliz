// Corpo de planta_toon.gdshader e de planta_toon_longe.gdshader (este define
// SEM_VENTO e pula a conta do vento no vértice).
render_mode cull_disabled, world_vertex_coords, specular_disabled, ambient_light_disabled;

uniform sampler2D textura_albedo : source_color, filter_linear_mipmap, repeat_disable;

// Posição da base da planta no mundo. Define a altura de cada vértice e a fase do vento.
uniform vec3 base_mundo = vec3(0.0);
// Desenho em lote (MultiMesh, ver CampoDePlantas): a base e o brilho de cada
// planta vêm nos dados da instância (x, z da base e brilho), e o pulso do
// brilho é feito aqui.
uniform bool em_lote = false;
// As faixas douradas e verdes dividem o atlas. Nos mipmaps pequenos
// elas se misturam. Cada cereal maduro usa os mesmos degradês em todo zoom.
uniform bool atlas_cereal = false;

group_uniforms cor;
uniform float saturacao : hint_range(0.0, 2.0) = 1.3;
uniform float ganho : hint_range(0.0, 2.0) = 1.05;
uniform vec3 cor_sombra : source_color = vec3(0.47, 0.55, 0.80);
uniform float limiar_luz : hint_range(-1.0, 1.0) = 0.0;
uniform float suavidade : hint_range(0.001, 0.5) = 0.05;

// Fruto ainda verde: 1 pinta de verde tudo o que a máscara marca como fruto
// (canal B), 0 mostra a cor madura. As fases novas das culturas usam isso.
uniform float fruto_verde : hint_range(0.0, 1.0) = 0.0;

group_uniforms maduro;
uniform vec3 cor_brilho : source_color = vec3(1.0, 0.84, 0.36);
uniform float brilho_maduro : hint_range(0.0, 1.0) = 0.0;
uniform float intensidade_brilho : hint_range(0.0, 2.0) = 0.35;

// Não são globais de shader: o driver da Adreno 830 (Galaxy S25) trava ao
// compilar shader com global uniform no renderer Compatibility. Quem quiser
// mudar o vento percorre os materiais (ver teste_crescimento.gd).
// vento_intensidade multiplica todo o vento. vento_so_folhas em 1 deixa caule
// e espigas quase parados; em 0 volta ao balanço antigo do pé inteiro.
uniform float vento_intensidade = 1.0;
uniform float vento_so_folhas = 1.0;

group_uniforms vento;
uniform vec2 vento_direcao = vec2(0.8, 0.6);
uniform float vento_forca : hint_range(0.0, 0.3) = 0.07;
uniform float vento_velocidade : hint_range(0.0, 5.0) = 1.5;
// Quanto do balanço do pé inteiro sobra no caule.
uniform float balanco_do_caule : hint_range(0.0, 1.0) = 0.14;
// Curso da ponta da folha, como fração da altura da planta.
uniform float folha_lateral : hint_range(0.0, 0.2) = 0.04;
uniform float folha_vertical : hint_range(0.0, 0.2) = 0.05;

// Altura do ponto no mundo, para cortar o que fica abaixo do chão.
varying float altura_no_mundo;
varying float peso_fruto;
varying float altura_da_base;
varying float brilho_da_planta;

void vertex() {
	// Com world_vertex_coords, VERTEX já está em coordenadas de mundo.
	// A cor do vértice é a máscara gravada por tools/gerar_mascara_vento.py:
	// R = flexibilidade (0 caule e espiga, 1 ponta de folha), G = fase da folha.
	vec3 base = base_mundo;
	brilho_da_planta = brilho_maduro;
	if (em_lote) {
		base = vec3(INSTANCE_CUSTOM.x, 0.0, INSTANCE_CUSTOM.y);
		brilho_da_planta = INSTANCE_CUSTOM.z * (0.75 + 0.25 * sin(TIME * 2.6 + base.x * 1.7 + base.z * 2.3 + 0.8));
	}
	altura_da_base = base.y;
#ifndef SEM_VENTO
	float altura = max(VERTEX.y - base.y, 0.0);
	float fase = base.x * 0.9 + base.z * 1.3;
	float t = TIME * vento_velocidade;
	vec2 direcao = normalize(vento_direcao);
	vec2 de_lado = vec2(-direcao.y, direcao.x);
	float forca = vento_forca * vento_intensidade;
	float rajada = 0.6 + 0.4 * sin(t * 0.31 + fase * 0.25);
	float curva = pow(altura, 1.5);

#ifndef TRIGO
	// Modo antigo: o pé inteiro balança, mais forte no topo.
	float onda = sin(t + fase) * 0.65 + sin(t * 2.7 + fase * 1.9 + altura * 3.0) * 0.35;
	float tremor = sin(t * 4.3 + VERTEX.x * 6.0 + VERTEX.z * 5.0 + fase) * 0.012 * altura;
	vec2 pe_inteiro = direcao * onda * rajada * forca * curva + de_lado * tremor * vento_intensidade;

#endif
	// Modo novo: o caule cede devagar e pouco, e só as folhas batem.
	float flex = COLOR.r;
	float fase_folha = COLOR.g * TAU + fase;
	float tamanho = length(MODEL_MATRIX[1].xyz);
	float alcance = flex * tamanho * vento_intensidade * (0.45 + 0.55 * rajada);
	float bate = sin(t * 2.3 + fase_folha) * 0.6 + sin(t * 5.1 + fase_folha * 1.7) * 0.4;
	float sobe = sin(t * 1.9 + fase_folha + 1.3) * 0.7 + sin(t * 4.3 + fase_folha * 2.1) * 0.3;
	vec2 caule = direcao * sin(t * 0.6 + fase) * rajada * forca * balanco_do_caule * curva;
	vec2 folhas = caule + (direcao * bate + de_lado * sobe * 0.35) * folha_lateral * alcance;

#ifdef TRIGO
	vec2 desvio = folhas;
#else
	vec2 desvio = mix(pe_inteiro, folhas, vento_so_folhas);
#endif
	VERTEX.xz += desvio;
	// Compensa a altura para a planta dobrar em vez de esticar.
	VERTEX.y -= dot(desvio, desvio) * 0.5 / max(altura, 0.05);
	VERTEX.y += sobe * folha_vertical * alcance * vento_so_folhas;
#endif
	altura_no_mundo = VERTEX.y;
	peso_fruto = COLOR.b;
}

void fragment() {
#ifndef TRIGO
	// Parte enterrada (broto que só mostra as folhas, raiz da cenoura) não aparece,
	// nem na foto da loja, que não tem chão.
	if (altura_no_mundo < altura_da_base - 0.002) {
		discard;
	}
#endif
	vec3 cor = atlas_cereal ? textureLod(textura_albedo, UV, 0.0).rgb : texture(textura_albedo, UV).rgb;
	float luminancia = dot(cor, vec3(0.299, 0.587, 0.114));
	cor = clamp(mix(vec3(luminancia), cor, saturacao) * ganho, 0.0, 1.0);
	vec3 verde = vec3(0.47, 0.72, 0.27) * (0.55 + 0.7 * luminancia);
	cor = mix(cor, verde, clamp(peso_fruto * fruto_verde, 0.0, 1.0));

	ALBEDO = cor;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;

	float borda = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);
	EMISSION = cor_brilho * borda * intensidade_brilho * brilho_da_planta;
}

void light() {
	float incidencia = dot(NORMAL, LIGHT);
	float faixa = smoothstep(limiar_luz - suavidade, limiar_luz + suavidade, incidencia);
	float luz = faixa * ATTENUATION;
	DIFFUSE_LIGHT += mix(cor_sombra, vec3(1.0), luz) * LIGHT_COLOR / PI;
}
