// Grama: cada instância é uma folha. A posição vem da grade (INSTANCE_ID) em volta do nó,
// que acompanha o gnomo; o sorteio de cada folha depende da célula no mundo, então nada "pula".
// A folha se curva sem esticar (arco), balança com o vento e deita onde o gnomo passa.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, specular_disabled;
#include "res://shaders/terreno.gdshaderinc"

uniform int grade = 430;            // folhas por lado
uniform float passo = 0.065;        // distância entre folhas (m)
uniform float altura = 0.42;        // altura média (m)
uniform float largura = 0.034;      // largura da base (m)
uniform int anel = 0;               // 0 perto, 1 meio, 2 longe
// blocos: cada anel é dividido em blocos (MultiMeshes separadas) para o Godot não desenhar os que estão
// fora da câmera; cada bloco tem tile_n x tile_n folhas e começa na célula tile_off da grade
uniform int tile_n = 0;
instance uniform vec2 tile_off = vec2(0.0);
uniform vec3 centro = vec3(0.0);     // posição do gnomo (a densidade cai com a distância a partir dele)
uniform float brilho = 1.0;
// densidade contínua: D(d) = D0 * (R0/d)^P depois de R0; cada anel cobre um trecho e eles se cruzam suavemente
const float R0 = 5.0;
const float P = 2.06;
const float R1 = 12.0;   // perto -> meio
const float R2 = 32.0;   // meio -> longe
const float RF = 80.0;   // fim da grama (dali em diante só o chão com cor de grama)
const float CRUZA = 3.0;
uniform vec4 cor_base : source_color = vec4(0.165, 0.455, 0.275, 1.0);
uniform vec4 cor_meio : source_color = vec4(0.345, 0.722, 0.361, 1.0);
uniform vec4 cor_ponta : source_color = vec4(0.651, 0.882, 0.518, 1.0);
uniform vec4 cor_seca : source_color = vec4(0.725, 0.902, 0.561, 1.0);
uniform vec2 vento_dir = vec2(0.8, 0.6);
uniform float vento_forca = 1.0;
uniform float agora = 0.0;
// rastro: segmentos (x0, z0, x1, z1) e (raio, instante, altura dos pés, tempo para voltar)
uniform vec4 seg_a[128];
uniform vec4 seg_b[128];
uniform int seg_n = 0;
uniform vec4 seg_caixa = vec4(0.0);  // (minx, minz, maxx, maxz) de todos os segmentos
uniform vec4 casa_ret = vec4(0.0, 0.0, 0.0, 0.0);   // (x, z do centro, meia largura x, z) da casa
uniform float casa_ang = 0.0;

varying vec3 v_cor;
varying vec3 v_n;
varying float v_t;

void vertex() {
	int id = INSTANCE_ID;
	vec2 ij = tile_n > 0 ? vec2(float(id % tile_n), float(id / tile_n)) + tile_off - float(grade) * 0.5
	                     : vec2(float(id % grade), float(id / grade)) - float(grade) * 0.5;
	vec2 cell = round(NODE_POSITION_WORLD.xz / passo) + ij;
	vec2 r2 = hash22(cell);
	float r1 = hash12(cell + 71.3);
	vec2 root = (cell + (r2 - 0.5) * 0.95) * passo;
	float dist = length(root - centro.xz);
	// quanto desta grade fica: densidade desejada / densidade da grade, com cruzamento entre anéis
	float D0 = 1.0 / (0.065 * 0.065);
	float Dd = D0 * pow(R0 / max(dist, R0), P);
	float x1 = smoothstep(R1 - CRUZA, R1, dist);
	float x2 = smoothstep(R2 - CRUZA, R2, dist);
	float parte = anel == 0 ? 1.0 - x1 : (anel == 1 ? x1 * (1.0 - x2) : x2);
	float keep = Dd / (1.0 / (passo * passo)) * parte;
	float rk = hash12(cell + 13.7);
	float vis = smoothstep(rk, rk + 0.12, keep);   // a folha cresce/encolhe em vez de surgir de repente
	float alarga = clamp(sqrt(D0 / Dd), 1.0, 18.0);  // menos folhas, mais largas: a cobertura fica igual
	float m = mancha(root);
	float tufo = vnoise(root * 1.1 + 3.0);  // tufos: grupos mais altos e mais baixos
	float hgt = altura * (0.6 + 0.6 * r1) * (0.7 + 0.6 * tufo) * mix(0.35, 1.0, vis);
	hgt *= 1.0 - smoothstep(RF - 18.0, RF, dist);
	hgt *= step(0.001, vis);
	// dentro da casa (e embaixo dos degraus) não tem grama
	{
		vec2 d = root - casa_ret.xy;
		vec2 l = vec2(cos(casa_ang) * d.x - sin(casa_ang) * d.y, sin(casa_ang) * d.x + cos(casa_ang) * d.y);
		if (abs(l.x) < casa_ret.z && abs(l.y) < casa_ret.w) hgt = 0.0;
	}
	float gy = terreno_h(root);

	// direção da folha e inclinação natural
	float yaw = r2.x * 6.2832 + r2.y * 3.0;
	vec2 face = vec2(cos(yaw), sin(yaw));
	vec2 across = vec2(-face.y, face.x);
	vec2 B = face * (0.3 + 0.55 * r1 * r1);  // folhas bem curvadas, fofas
	// vento: rajadas que andam pelo campo + tremidinha de cada folha
	vec2 wd = normalize(vento_dir);
	float raj = fbm(root * 0.07 - wd * TIME * 1.1);
	B += wd * vento_forca * (0.08 + 0.55 * raj * raj) + vec2(-wd.y, wd.x) * 0.05 * sin(TIME * 3.1 + r1 * 40.0);
	B += wd * 0.04 * sin(TIME * 7.0 + r1 * 25.0 + dot(root, wd) * 3.0);

	// rastro do gnomo
	float deita = 0.0; vec2 pdir = face;
	if (root.x > seg_caixa.x && root.y > seg_caixa.y && root.x < seg_caixa.z && root.y < seg_caixa.w) {
		for (int i = 0; i < seg_n; i++) {
			vec4 a = seg_a[i]; vec4 b = seg_b[i];
			vec2 ab = a.zw - a.xy; float l2 = dot(ab, ab);
			float u = l2 > 1e-6 ? clamp(dot(root - a.xy, ab) / l2, 0.0, 1.0) : 0.0;
			vec2 dv = root - (a.xy + ab * u); float d = length(dv);
			if (d > b.x) continue;
			float age = agora - b.y;
			float volta = 1.0 - smoothstep(0.8, b.w, age);
			volta = volta * volta * (3.0 - 2.0 * volta);  // volta devagar e suave
			float toca = 1.0 - smoothstep(hgt * 0.5, hgt * 1.05, b.z);
			float s = (1.0 - smoothstep(b.x * 0.2, b.x, d)) * volta * toca;
			if (s > deita) {
				deita = s;
				vec2 rad = d > 1e-4 ? dv / d : face;
				vec2 pd = l2 > 1e-4 ? rad * 0.75 + (ab / sqrt(l2)) * 0.65 : rad;
				pdir = dot(pd, pd) > 1e-6 ? normalize(pd) : rad;  // nunca normalizar vetor zero (gera NaN = pontos piscando)
			}
		}
	}
	B = mix(B, pdir * 1.42, smoothstep(0.0, 1.0, deita));
	float ang = max(length(B), 1e-3); vec2 bd = B / ang;

	float t = UV.y; float side = UV.x;
	float ax = hgt * (1.0 - cos(ang * t)) / ang;
	float ay = hgt * sin(ang * t) / ang;
	float w = largura * alarga * vis * (0.75 + 0.5 * r2.y) * pow(1.0 - t, 0.75) * step(0.001, hgt);
	vec3 pos = vec3(root.x, gy, root.y) + vec3(across.x, 0.0, across.y) * side * w + vec3(bd.x, 0.0, bd.y) * ax + vec3(0.0, ay, 0.0);
	VERTEX = pos;
	vec3 tan = normalize(vec3(bd.x, 0.0, bd.y) * sin(ang * t) + vec3(0.0, cos(ang * t), 0.0));
	vec3 nb = cross(vec3(across.x, 0.0, across.y), tan);
	nb = dot(nb, nb) > 1e-8 ? normalize(nb) : vec3(0.0, 1.0, 0.0);
	if (nb.y < 0.0) nb = -nb;
	v_n = normalize(mix(nb, vec3(0.0, 1.0, 0.0), 0.55));
	NORMAL = v_n;

	// cor: escura na base, verde no meio, ponta amarelada; manchas mais secas pelo campo
	vec3 c = mix(cor_base.rgb, cor_meio.rgb, smoothstep(0.0, 0.55, t));
	vec3 ponta = mix(cor_ponta.rgb, cor_seca.rgb, smoothstep(0.55, 0.8, m));
	c = mix(c, ponta, smoothstep(0.35, 1.0, t) * (0.6 + 0.4 * r2.x));
	c *= 0.82 + 0.3 * tufo;  // tufos mais altos um pouco mais claros
	c *= (0.88 + 0.24 * r2.y) * brilho;
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.6, t));  // pé da folha mais escuro: dá profundidade
	c = mix(c, c * vec3(1.12, 1.16, 0.95) + vec3(0.03, 0.04, 0.0), smoothstep(0.2, 0.9, deita));  // grama deitada mostra o lado claro
	v_cor = c;
	v_t = t;
}

void fragment() {
	ALBEDO = v_cor;
	NORMAL = normalize((VIEW_MATRIX * vec4(v_n, 0.0)).xyz);  // mesma luz dos dois lados da folha
	ROUGHNESS = 1.0;
	BACKLIGHT = v_cor * 0.35;
}

// luz suave e estilizada: meio-lambert, sem brilho especular, sombras claras
void light() {
	float w = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += mix(0.35, 1.0, w * w) * ATTENUATION * LIGHT_COLOR / PI;
}
