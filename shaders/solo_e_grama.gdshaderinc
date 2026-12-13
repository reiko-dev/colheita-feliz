render_mode specular_disabled, ambient_light_disabled;

uniform sampler2D mascara_solo : filter_linear, repeat_disable, hint_default_black;
// Canto (x, z) e tamanho, em metros, da área do mundo coberta pela máscara.
uniform vec2 origem_grade = vec2(0.0);
uniform vec2 tamanho_grade = vec2(16.0);
// Qual canteiro ocupa cada texel (RG = número de 16 bits, 0 = nenhum).
uniform sampler2D canteiros : filter_nearest, repeat_disable, hint_default_black;
uniform float metros_por_texel = 0.5;
// Linha de grama onde dois canteiros diferentes se encostam: a terra recua
// esta distância (m) de cada lado da divisa. A ocupação não muda.
uniform float emenda = 0.06;
// Arredondamento dos cantos da terra onde duas linhas se cruzam (m).
uniform float raio_da_emenda = 0.14;
// Quanto a borda da linha ondula (m), como o contorno de fora.
uniform float ondulacao_da_emenda = 0.025;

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
// Canteiro colhido que precisa ser arado de novo: barro claro e liso.
uniform vec3 barro_escuro : source_color = vec3(0.72, 0.47, 0.30);
uniform vec3 barro_claro : source_color = vec3(0.81, 0.57, 0.37);

group_uniforms vizinhos;
uniform vec3 cor_da_nevoa : source_color = vec3(0.78, 0.88, 0.80);
uniform float dessaturar : hint_range(0.0, 1.0) = 0.45;
uniform float nevoa : hint_range(0.0, 1.0) = 0.2;

group_uniforms luz;
uniform vec3 cor_sombra : source_color = vec3(0.47, 0.55, 0.80);

varying vec3 pos_mundo;

#ifdef RUIDO_EM_TEXTURA
// Quatro ruídos independentes, um por canal, que se repetem a cada
// CELULAS_DO_RUIDO unidades (tools/gerar_ruido.py). Com mipmaps: de longe o
// grão fino vira uma cor só, em vez de cintilar.
uniform sampler2D textura_de_ruido : filter_linear_mipmap, repeat_enable, hint_default_white;
const float CELULAS_DO_RUIDO = 64.0;

float ruido(vec2 p, int canal) {
	return texture(textura_de_ruido, p / CELULAS_DO_RUIDO)[canal];
}
#else
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p, int canal) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
#endif

// Distância até a borda de uma quina formada por duas bordas retas (u e v são
// as distâncias até cada uma), com a quina arredondada no raio r.
float canto_redondo(float u, float v, float r) {
	if (u < r && v < r) {
		return r - length(vec2(r) - vec2(max(u, 0.0), max(v, 0.0))) + min(min(u, v), 0.0);
	}
	return min(u, v);
}

float numero_do_canteiro(ivec2 t) {
	ivec2 limite = textureSize(canteiros, 0) - 1;
	if (t.x < 0 || t.y < 0 || t.x > limite.x || t.y > limite.y) {
		return 0.0;
	}
	vec2 rg = texelFetch(canteiros, t, 0).rg;
	return rg.r * 256.0 + rg.g;
}

// x: distância (m) até a divisa com outro canteiro; grande se não há nenhum
// perto. y: num texel sem canteiro, distância (m) até o canteiro mais perto
// (a união dos texels de canteiro, sem preencher os cantos de dentro); -1
// num texel de canteiro.
vec2 distancias_dos_canteiros(vec2 uv, ivec2 t) {
	float meu = numero_do_canteiro(t);
	vec2 f = fract(uv * vec2(textureSize(canteiros, 0)));
	// Lados em x, lados em z e cantos, separados, para arredondar as quinas.
	float em_x = 99.0;
	float em_z = 99.0;
	float em_canto = 99.0;
	float uniao = 99.0;
	for (int dx = -1; dx <= 1; dx++) {
		for (int dy = -1; dy <= 1; dy++) {
			if (dx == 0 && dy == 0) {
				continue;
			}
			float outro = numero_do_canteiro(t + ivec2(dx, dy));
			if (outro <= 0.0) {
				continue;
			}
			// Distância até o lado (ou canto) compartilhado com esse texel.
			vec2 d = vec2(
				dx > 0 ? 1.0 - f.x : (dx < 0 ? f.x : 0.0),
				dy > 0 ? 1.0 - f.y : (dy < 0 ? f.y : 0.0)
			);
			float distancia = length(d) * metros_por_texel;
			if (meu <= 0.0) {
				uniao = min(uniao, distancia);
			} else if (abs(outro - meu) > 0.001) {
				if (dy == 0) {
					em_x = min(em_x, distancia);
				} else if (dx == 0) {
					em_z = min(em_z, distancia);
				} else {
					em_canto = min(em_canto, distancia);
				}
			}
		}
	}
	if (meu <= 0.0) {
		return vec2(99.0, uniao);
	}
	float lados = emenda + canto_redondo(em_x - emenda, em_z - emenda, raio_da_emenda);
	return vec2(min(lados, em_canto), -1.0);
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pos_mundo.xz;

	// Campo de terra: 1 dentro dos tiles, 0 fora, com o contorno em 0.5.
	vec2 uv = (p - origem_grade) / tamanho_grade;
	vec4 mascara = texture(mascara_solo, uv);
	ivec2 texel = clamp(ivec2(floor(uv * vec2(textureSize(mascara_solo, 0)))), ivec2(0), textureSize(mascara_solo, 0) - 1);
	vec2 distancias = distancias_dos_canteiros(uv, texel);
	// Fora dos canteiros a terra só vai até onde iria a partir do canteiro
	// mais perto: a filtragem da máscara não preenche mais o canto de dentro
	// entre dois canteiros encostados em parte (a terra vazava na grama).
	float campo = distancias.y < 0.0 ? mascara.r : min(mascara.r, 0.5 - distancias.y / 0.5);
	campo += (ruido(p * 3.1, 0) - 0.5) * 0.16 + (ruido(p * 9.0, 1) - 0.5) * 0.06;
	float solo = smoothstep(0.47, 0.53, campo);
	float aba = smoothstep(0.34, 0.47, campo) * (1.0 - solo);

	// Grama em três tons, em manchas largas.
	float tom = ruido(p * 0.55 + 3.7, 2) * 0.7 + ruido(p * 2.3, 3) * 0.3;
	vec3 grama = mix(grama_escura, grama_base, smoothstep(0.30, 0.40, tom));
	grama = mix(grama, grama_clara, smoothstep(0.56, 0.68, tom));
	// Riscos curtos de lâminas, alongados na direção do vento.
	float laminas = ruido(vec2(p.x * 9.0 + p.y * 3.0, p.y * 2.2), 1);
	grama = mix(grama, grama * 1.08, smoothstep(0.62, 0.70, laminas) * 0.6);

	// Terra arada: linhas de plantio contínuas de um canteiro para o outro. O
	// canal B guarda a fase das linhas de cada canteiro (fração do passo), para
	// as fileiras acompanharem um canteiro deslocado meia casa. Lido sem
	// filtro: a fase não se mistura com a do vizinho.
	float fase = texelFetch(mascara_solo, texel, 0).b;
	float linha = sin((p.y - deslocamento_sulco - fase * passo_sulco) / passo_sulco * TAU + PI * 0.5);
	linha += (ruido(p * vec2(2.0, 7.0), 2) - 0.5) * 0.7;
	vec3 terra = mix(terra_funda, terra_clara, smoothstep(-0.2, 0.25, linha));
	float grao = ruido(p * 14.0, 0);
	terra *= 0.94 + 0.12 * grao;
	// Canal A: o canteiro foi colhido e precisa ser arado de novo. Fica barro
	// claro e liso, sem sulco. A filtragem linear da máscara faz a passagem
	// para o vizinho arado, com a divisa irregular.
	float seco = smoothstep(0.35, 0.65, mascara.a + (ruido(p * 2.6, 3) - 0.5) * 0.25);
	vec3 barro = mix(barro_escuro, barro_claro, ruido(p * 1.3 + 7.1, 2));
	barro *= 0.96 + 0.06 * grao;
	terra = mix(terra, barro, seco);
	// Faixa de terra mais clara e solta perto do contorno.
	terra = mix(terra_clara * 1.06, terra, smoothstep(0.53, 0.78, campo));

	// Emenda entre canteiros: perto da divisa com outro canteiro a terra dá
	// lugar à grama. Só onde os dois se tocam, então a borda de fora e um
	// canteiro encostado em parte ficam certos.
	float divisa = min(distancias.x, 1.0);
	// Onde a linha chega na borda de fora, a quina da terra também arredonda.
	// A borda de fora fica a (R - 0,5) x 0,5 m: a máscara cai de 1 a 0 em meio metro.
	float ate_a_borda = (campo - 0.5) * 0.5;
	divisa = emenda + canto_redondo(divisa - emenda, ate_a_borda, raio_da_emenda);
	// A mesma ondulação do contorno de fora, mais fraca para a linha não fechar.
	divisa += ((ruido(p * 3.1, 0) - 0.5) * 0.7 + (ruido(p * 9.0, 1) - 0.5) * 0.3) * 2.0 * ondulacao_da_emenda;
	// Meio pixel de suavização, sem passar de 2 cm: na troca de texel a
	// distância salta e fwidth explodiria.
	float aa = min(fwidth(divisa) * 0.75, 0.02) + 0.003;
	float costura = 1.0 - smoothstep(emenda - aa, emenda + aa, divisa);
	// Terra um pouco mais clara e solta junto da linha, como no contorno.
	terra = mix(terra_clara * 1.06, terra, 0.35 + 0.65 * smoothstep(emenda, emenda + 0.08, divisa));
	solo *= 1.0 - costura;
	// Grama mais escura avançando um pouco sobre a linha, como na borda de fora.
	aba = max(aba, costura * smoothstep(emenda * 0.3, emenda, divisa) * 0.7);

	vec3 cor = mix(grama, terra, solo);
	cor = mix(cor, grama_escura * 0.86, aba * 0.55);

	// Terreno que não é do jogador: sem cor e com névoa, com a divisa irregular.
	float dono = smoothstep(0.42, 0.58, mascara.g + (ruido(p * 1.7, 3) - 0.5) * 0.22);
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
