// Paredão de terra e pedras. Rocha e terra vêm das texturas de arte/paredao/gerar_texturas.py,
// presas à malha pela UV (u = metros em volta do mundo, v = altura); os pedregulhos usam projeção
// pelos 3 eixos do mundo (triplanar). Cores do vértice (gerar_paredao.py): R = oclusão (fendas e
// debaixo das marquises), G = tom do bloco, B = tom da camada, A = terra (1) ou rocha (0).
// Onde a superfície vira para cima (beiradas das camadas, a rampa, o platô) cresce grama/musgo
// com a mesma cor e as mesmas manchas da grama do campo.
shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://shaders/terreno.gdshaderinc"

uniform sampler2D rocha_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rocha_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terra_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terra_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool triplanar = false;       // pedregulhos
uniform bool usa_cor_vertice = true;
uniform vec4 cor_meio : source_color = vec4(0.345, 0.722, 0.361, 1.0);
uniform vec4 cor_ponta : source_color = vec4(0.651, 0.882, 0.518, 1.0);
uniform vec4 cor_seca : source_color = vec4(0.725, 0.902, 0.561, 1.0);
uniform vec4 cor_musgo : source_color = vec4(0.30, 0.42, 0.20, 1.0);
uniform vec3 tom_rocha = vec3(1.12, 1.05, 0.95);
uniform vec2 vento_dir = vec2(0.8, 0.6);

varying vec3 v_w;
varying vec3 v_nw;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nw = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// normal de textura (0..1) para vetor tangente (-1..1)
vec3 nt(vec4 s) { return vec3(s.xy * 2.0 - 1.0, 1.0); }
float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }

// projeção pelos 3 eixos do mundo: devolve cor e normal em espaço de mundo
void tri(sampler2D tc, sampler2D tn, vec3 p, vec3 n, float esc, out vec3 cor, out vec3 nw) {
	vec3 w = pow(abs(n), vec3(6.0)); w /= (w.x + w.y + w.z);
	vec2 ux = p.zy * esc, uy = p.xz * esc, uz = p.xy * esc;
	cor = texture(tc, ux).rgb * w.x + texture(tc, uy).rgb * w.y + texture(tc, uz).rgb * w.z;
	vec3 tx = nt(texture(tn, ux)), ty = nt(texture(tn, uy)), tz = nt(texture(tn, uz));
	// "whiteout": soma a inclinação de cada projeção na normal da superfície
	vec3 ax = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	vec3 ay = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	vec3 az = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	nw = normalize(ax.zyx * w.x + ay.xzy * w.y + az.xyz * w.z);
}

void fragment() {
	vec3 nw_geo = normalize(v_nw);
	vec4 vc = usa_cor_vertice ? COLOR : vec4(1.0, 0.5, 0.5, 0.0);
	vec3 c_r; vec3 c_t; vec3 n_r_w; vec3 n_t_w;
	float m_terra = vc.a;
	vec3 cor;
	vec3 n_tan = vec3(0.0, 0.0, 1.0);
	if (triplanar) {
		tri(rocha_cor, rocha_normal, v_w, nw_geo, 1.0 / 2.2, c_r, n_r_w);
		vec3 c_r2; vec3 n_r2;
		tri(rocha_cor, rocha_normal, v_w + 3.7, nw_geo, 1.0 / 9.0, c_r2, n_r2);
		c_r *= 0.7 + 0.6 * lum(c_r2);
		cor = c_r * tom_rocha;
		// terra grudada embaixo e nas partes de cima viradas para o céu
		tri(terra_cor, terra_normal, v_w, nw_geo, 1.0 / 1.6, c_t, n_t_w);
		float suja = smoothstep(0.55, 0.95, nw_geo.y) * 0.5;
		cor = mix(cor, c_t, suja);
		n_r_w = normalize(mix(n_r_w, n_t_w, suja));
		// grama/musgo no alto da pedra
		float topo = smoothstep(0.62, 0.92, nw_geo.y + 0.25 * (fbm(v_w.xz * 1.3) - 0.5));
		cor = mix(cor, cor_musgo.rgb * (0.8 + 0.4 * fbm(v_w.xz * 4.0)), topo * 0.55);
		NORMAL = normalize((VIEW_MATRIX * vec4(n_r_w, 0.0)).xyz);
		ALBEDO = cor;
		ROUGHNESS = 0.9;
		SPECULAR = 0.35;
		AO = 1.0 - 0.35 * smoothstep(0.2, -0.6, nw_geo.y);
		AO_LIGHT_AFFECT = 0.4;
	} else {
		vec2 uv = UV;
		// rocha: ladrilho de 3 m com variação de 12 m por cima (esconde a repetição)
		vec3 r1 = texture(rocha_cor, uv / 3.0).rgb;
		vec3 r2 = texture(rocha_cor, uv / 12.0 + vec2(0.37, 0.61)).rgb;
		c_r = r1 * (0.72 + 0.56 * lum(r2));
		vec3 nr = nt(texture(rocha_normal, uv / 3.0));
		vec3 nr2 = nt(texture(rocha_normal, uv / 12.0 + vec2(0.37, 0.61)));
		nr = normalize(vec3(nr.xy + nr2.xy * 0.8, nr.z));
		// tom de cada bloco e de cada camada (faixas de cor como rocha sedimentar)
		vec3 t_camada = mix(vec3(1.06, 0.97, 0.86), vec3(0.88, 0.87, 0.86), vc.b);
		t_camada = mix(t_camada, vec3(1.08, 0.92, 0.80), smoothstep(0.82, 0.95, vc.b) * 0.8);   // algumas camadas avermelhadas
		c_r *= t_camada * mix(0.88, 1.1, vc.g) * tom_rocha;
		// terra: ladrilho de 2 m
		// terra: ladrilho de 2 m misturado com outro de ~5 m girado, para não ver a repetição
		vec2 uvt2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv / 5.3 + vec2(0.21, 0.47);
		float qual_t = smoothstep(0.3, 0.7, fbm(uv * 0.35 + 11.0));
		c_t = mix(texture(terra_cor, uv / 2.0).rgb, texture(terra_cor, uvt2).rgb, qual_t);
		vec3 ntt = normalize(mix(nt(texture(terra_normal, uv / 2.0)), nt(texture(terra_normal, uvt2)), qual_t));
		c_t *= 0.85 + 0.3 * fbm(uv * 0.6 + 5.0);
		// transição rocha <-> terra com borda irregular (a terra "escorre" pelas fendas)
		float ruido = fbm(vec2(uv.x * 0.45, uv.y * 0.9));
		m_terra = smoothstep(0.35, 0.65, vc.a + (ruido - 0.5) * 0.8 + (0.5 - lum(r1)) * 0.4);
		cor = mix(c_r, c_t, m_terra);
		n_tan = normalize(mix(nr, ntt, m_terra));
		// musgo nas partes meio inclinadas e úmidas (mais embaixo e nas fendas)
		float musgo = smoothstep(0.25, 0.6, nw_geo.y + 0.35 * (fbm(v_w.xz * 0.35 + v_w.y * 0.2) - 0.5)) * (1.0 - m_terra);
		musgo *= 0.55 + 0.45 * (1.0 - vc.r);
		cor = mix(cor, cor_musgo.rgb * (0.75 + 0.5 * fbm(uv * 1.7)), musgo * 0.75);
		// grama onde a superfície vira para cima: degraus das camadas, rampa, beirada e platô
		vec2 p = v_w.xz;
		float gr = smoothstep(0.62, 0.86, nw_geo.y + 0.22 * (fbm(p * 0.6 + 7.0) - 0.5));
		gr *= 1.0 - 0.6 * smoothstep(0.75, 0.2, vc.r);       // não cobre o fundo das fendas
		// na rampa de cascalho (terra com G = 0) a grama só aparece em manchas
		float rampa = vc.a * (1.0 - smoothstep(0.15, 0.35, vc.g));
		float manchas = smoothstep(0.55, 0.72, fbm(p * 0.28 + 3.1));
		gr *= 1.0 - rampa;
		cor = mix(cor, cor_musgo.rgb * (0.7 + 0.6 * fbm(p * 3.0)) * (0.8 + 0.4 * lum(c_t)), manchas * rampa * 0.6);
		float m = mancha(p);
		vec3 ponta = mix(cor_ponta.rgb, cor_seca.rgb, smoothstep(0.55, 0.8, m));
		vec3 cg = mix(cor_meio.rgb, ponta, 0.45);
		float g1 = fbm(p * vec2(6.0, 1.6)); float g2 = vnoise(p * 21.0);
		cg *= 0.86 + 0.14 * g1 + 0.08 * g2;
		vec2 wd = normalize(vento_dir);
		float raj = fbm(p * 0.07 - wd * TIME * 1.1);
		cg *= 0.9 + 0.2 * raj * raj;
		cg *= 0.92;
		// faixa de terra de cima: a grama do platô escorre por cima da beirada, com franja irregular e mais
		// escura (é o lado de baixo das folhas)
		float faixa = vc.a * smoothstep(0.35, 0.45, vc.g) * (1.0 - smoothstep(0.55, 0.65, vc.g));
		float franja = 0.55 + 0.3 * (fbm(vec2(uv.x * 1.7, 0.0) + 2.0) - 0.5) + 0.12 * (vnoise(vec2(uv.x * 9.0, 1.0)) - 0.5);
		float escorre = smoothstep(franja - 0.06, franja + 0.06, vc.b) * faixa;
		gr = max(gr, escorre);
		cg = mix(cg, cg * vec3(0.62, 0.7, 0.62), escorre * (1.0 - smoothstep(0.75, 1.0, vc.b)));
		cor = mix(cor, cg, gr);
		n_tan = normalize(mix(n_tan, vec3((g2 - 0.5) * 0.3, (g1 - 0.5) * 0.3, 1.0), gr));
		// oclusão do vértice (fendas, debaixo das marquises) e um pouco mais escuro perto do chão
		float ao = mix(1.0, vc.r, 0.85);
		ALBEDO = cor * mix(0.62, 1.0, ao);
		AO = ao;
		AO_LIGHT_AFFECT = 0.55;
		NORMAL_MAP = n_tan * 0.5 + 0.5;
		NORMAL_MAP_DEPTH = 1.0;
		ROUGHNESS = mix(0.88, 1.0, max(m_terra, gr));
		SPECULAR = mix(0.4, 0.2, max(m_terra, gr));
	}
}
