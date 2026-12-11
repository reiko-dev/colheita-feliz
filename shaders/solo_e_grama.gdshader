shader_type spatial;
// Chão contínuo: grama e terra arada no mesmo plano, sem degrau.
// A terra vem do canal R de uma máscara com um punhado de texels por tile. A
// filtragem linear une tiles vizinhos sozinha: não existe sulco nem borda
// entre eles, só o contorno externo, arredondado e irregular.
// O canal G da mesma máscara diz o que é do jogador: fora dos terrenos dele o
// chão fica dessaturado e com uma névoa leve, e ganha cor quando é comprado.
render_mode specular_disabled, ambient_light_disabled;

uniform sampler2D mascara_solo : filter_linear, repeat_disable, hint_default_black;
// Canto (x, z) e tamanho, em metros, da área do mundo coberta pela máscara.
uniform vec2 origem_grade = vec2(0.0);
uniform vec2 tamanho_grade = vec2(16.0);

group_uniforms grama;
uniform vec3 grama_escura : source_color = vec3(0.35, 0.60, 0.25);
uniform vec3 grama_base : source_color = vec3(0.41, 0.67, 0.27);
uniform vec3 grama_clara : source_color = vec3(0.49, 0.73, 0.30);

group_uniforms terra;
uniform vec3 terra_funda : source_color = vec3(0.36, 0.22, 0.15);
uniform vec3 terra_clara : source_color = vec3(0.55, 0.36, 0.23);
// Distância entre as linhas de plantio e deslocamento da primeira, em metros.
uniform float passo_sulco = 0.6667;
uniform float deslocamento_sulco = 0.3333;

group_uniforms sem_arar;
// PROPOSTA: 0 desliga; 1 lisa clara; 2 seca rachada; 3 palhada; 4 mato; 5 mista.
uniform int variante_sem_arar = 1;

group_uniforms vizinhos;
uniform vec3 cor_da_nevoa : source_color = vec3(0.78, 0.88, 0.80);
uniform float dessaturar : hint_range(0.0, 1.0) = 0.45;
uniform float nevoa : hint_range(0.0, 1.0) = 0.2;

group_uniforms luz;
uniform vec3 cor_sombra : source_color = vec3(0.47, 0.55, 0.80);

varying vec3 pos_mundo;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Distância até a borda da célula de Voronoi mais próxima (rachaduras).
float rachadura(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash2(i + g) * 0.8 + 0.1;
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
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
	vec4 mascara = texture(mascara_solo, uv);
	float campo = mascara.r;
	campo += (ruido(p * 3.1) - 0.5) * 0.16 + (ruido(p * 9.0) - 0.5) * 0.06;
	float solo = smoothstep(0.47, 0.53, campo);
	float aba = smoothstep(0.34, 0.47, campo) * (1.0 - solo);

	// Grama em três tons, em manchas largas.
	float tom = ruido(p * 0.55 + 3.7) * 0.7 + ruido(p * 2.3) * 0.3;
	vec3 grama = mix(grama_escura, grama_base, smoothstep(0.30, 0.40, tom));
	grama = mix(grama, grama_clara, smoothstep(0.56, 0.68, tom));
	// Riscos curtos de lâminas, alongados na direção do vento.
	float laminas = ruido(vec2(p.x * 9.0 + p.y * 3.0, p.y * 2.2));
	grama = mix(grama, grama * 1.08, smoothstep(0.62, 0.70, laminas) * 0.6);

	// Terra arada: linhas de plantio contínuas de um canteiro para o outro. O
	// canal B guarda a fase das linhas de cada canteiro (fração do passo), para
	// as fileiras acompanharem um canteiro deslocado meia casa. Lido sem
	// filtro: a fase não se mistura com a do vizinho.
	ivec2 texel = clamp(ivec2(floor(uv * vec2(textureSize(mascara_solo, 0)))), ivec2(0), textureSize(mascara_solo, 0) - 1);
	float fase = texelFetch(mascara_solo, texel, 0).b;
	float linha = sin((p.y - deslocamento_sulco - fase * passo_sulco) / passo_sulco * TAU + PI * 0.5);
	linha += (ruido(p * vec2(2.0, 7.0)) - 0.5) * 0.7;
	vec3 terra = mix(terra_funda, terra_clara, smoothstep(-0.2, 0.25, linha));
	terra *= 0.94 + 0.12 * ruido(p * 14.0);
	// PROPOSTA: canteiro colhido que precisa ser arado de novo (canal A).
	float seco = smoothstep(0.35, 0.65, mascara.a + (ruido(p * 2.6) - 0.5) * 0.25);
	if (variante_sem_arar > 0 && seco > 0.0) {
		vec3 velha = terra;
		float mancha = ruido(p * 1.3 + 7.1);
		vec3 areia = mix(vec3(0.66, 0.50, 0.33), vec3(0.75, 0.59, 0.40), mancha);
		areia *= 0.95 + 0.08 * ruido(p * 11.0);
		// Tocos e palha da colheita: riscos curtos espalhados.
		vec2 cel = floor(p / 0.22);
		vec2 f = fract(p / 0.22) - 0.5 + (hash2(cel) - 0.5) * 0.5;
		float ang = hash(cel + 3.3) * 3.1416;
		vec2 dir = vec2(cos(ang), sin(ang));
		float t = clamp(dot(f, dir), -0.22, 0.22);
		float dist = length(f - dir * t);
		float tem = step(0.55, hash(cel + 9.1));
		float palha = (1.0 - smoothstep(0.035, 0.06, dist)) * tem;
		float sombra_palha = (1.0 - smoothstep(0.05, 0.09, length(f + vec2(0.04, -0.05) - dir * t))) * tem;
		vec3 cor_palha = mix(vec3(0.88, 0.75, 0.40), vec3(0.97, 0.88, 0.58), hash(cel + 1.7));
		float tufo = ruido(p * 4.5 + 2.0) * 0.65 + ruido(p * 13.0) * 0.35;
		vec3 broto = mix(grama_escura, grama_clara, ruido(p * 20.0));
		if (variante_sem_arar == 6) {
			// A1 Creme: mais clara e fria, quase areia de praia.
			vec3 c = mix(vec3(0.74, 0.62, 0.46), vec3(0.83, 0.71, 0.53), mancha);
			velha = c * (0.96 + 0.06 * ruido(p * 11.0));
		} else if (variante_sem_arar == 7) {
			// A2 Barro quente: clara puxando para o laranja/terracota.
			vec3 c = mix(vec3(0.72, 0.47, 0.30), vec3(0.81, 0.57, 0.37), mancha);
			velha = c * (0.95 + 0.08 * ruido(p * 11.0));
		} else if (variante_sem_arar == 8) {
			// A3 Granulada: a A com pedrinhas e grãos claros e escuros.
			vec3 c = areia;
			float g = hash(floor(p * 28.0));
			c = mix(c, c * 0.80, step(0.93, g));
			c = mix(c, c * 1.16, step(0.07, 1.0 - g) * step(g, 0.05) + step(0.995, g));
			velha = c;
		} else if (variante_sem_arar == 9) {
			// A4 Sulco fantasma: a A com as linhas antigas bem apagadas.
			float lf = smoothstep(-0.2, 0.25, linha);
			velha = mix(areia * 0.93, areia * 1.04, lf);
		} else if (variante_sem_arar == 10) {
			// A5 Bordas macias: a A com o centro mais claro e a beira mais escura.
			float centro = smoothstep(0.55, 0.95, campo);
			velha = mix(areia * 0.86, areia * 1.05, centro);
		} else if (variante_sem_arar == 1) {
			// Lisa e clara (a mais próxima da referência): sem sulco, tom areia.
			velha = areia;
		} else if (variante_sem_arar == 2) {
			// Seca rachada: tom areia, rachaduras finas e irregulares.
			vec2 w = p + vec2(ruido(p * 3.0), ruido(p * 3.0 + 5.0)) * 0.35;
			float r = rachadura(w * 1.7);
			float onde = smoothstep(0.35, 0.55, ruido(p * 0.9 + 11.0));
			velha = mix(areia, vec3(0.42, 0.29, 0.19), (1.0 - smoothstep(0.015, 0.045, r)) * onde);
		} else if (variante_sem_arar == 3) {
			// Palhada: sulco quase apagado e restos de palha da colheita.
			float linha_fraca = mix(0.5, smoothstep(-0.2, 0.25, linha), 0.3);
			vec3 batida = mix(vec3(0.55, 0.40, 0.27), vec3(0.66, 0.50, 0.34), linha_fraca);
			batida *= 0.95 + 0.08 * ruido(p * 12.0);
			batida = mix(batida, batida * 0.72, sombra_palha * 0.6);
			velha = mix(batida, cor_palha, palha);
		} else if (variante_sem_arar == 4) {
			// Mato voltando: terra apagada com tufos verdes nascendo.
			float linha_fraca = mix(0.5, smoothstep(-0.2, 0.25, linha), 0.4);
			vec3 batida = mix(vec3(0.47, 0.33, 0.22), vec3(0.60, 0.44, 0.29), linha_fraca);
			float verde = smoothstep(0.55, 0.60, tufo);
			float borda_tufo = smoothstep(0.50, 0.55, tufo) * (1.0 - verde);
			batida = mix(batida, batida * 0.7, borda_tufo);
			velha = mix(batida, broto, verde);
		} else {
			// Mista: seca clara, umas rachaduras, palha e algum brotinho.
			vec2 w = p + vec2(ruido(p * 3.0), ruido(p * 3.0 + 5.0)) * 0.35;
			float r = rachadura(w * 1.7);
			float onde = smoothstep(0.45, 0.6, ruido(p * 0.9 + 11.0));
			vec3 mista = mix(areia, vec3(0.45, 0.32, 0.21), (1.0 - smoothstep(0.015, 0.04, r)) * onde);
			mista = mix(mista, mista * 0.75, sombra_palha * 0.5 * step(0.7, hash(cel + 4.4)));
			mista = mix(mista, cor_palha, palha * step(0.7, hash(cel + 4.4)));
			velha = mix(mista, broto, smoothstep(0.64, 0.68, tufo));
		}
		terra = mix(terra, velha, seco);
	}
	// Faixa de terra mais clara e solta perto do contorno.
	terra = mix(terra_clara * 1.06, terra, smoothstep(0.53, 0.78, campo));

	vec3 cor = mix(grama, terra, solo);
	cor = mix(cor, grama_escura * 0.86, aba * 0.55);

	// Terreno que não é do jogador: sem cor e com névoa, com a divisa irregular.
	float dono = smoothstep(0.42, 0.58, mascara.g + (ruido(p * 1.7) - 0.5) * 0.22);
	vec3 apagada = mix(cor, vec3(dot(cor, vec3(0.299, 0.587, 0.114))), dessaturar);
	apagada = mix(apagada, cor_da_nevoa, nevoa);
	cor = mix(apagada, cor, dono);

	ALBEDO = cor;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float luz = smoothstep(0.35, 0.65, ATTENUATION) * step(0.0, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += mix(cor_sombra, vec3(1.0), luz) * LIGHT_COLOR / PI;
}
