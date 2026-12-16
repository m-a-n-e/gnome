// Céu procedural (sem fotos): atmosfera que muda com o sol, muitas nuvens com volume e luz,
// sol e lua nas posições que o main.gd calcula, lua grande com crateras e fases,
// estrelas que piscam e aurora boreal em cortinas à noite.
// Nuvens: camada projetada com sombra própria (lei de Beer) e contorno prateado.
// Aurora: segue o "Aurora sky shader" de BluePhoenix1 (godotshaders.com, CC0), derivado de "Auroras" de nimitz
// (Shadertoy XtGGRt); roda na passada de meia resolução e, mais barata, na luz ambiente.
shader_type sky;
render_mode use_half_res_pass, use_debanding;

uniform vec3 sol_dir = vec3(0.3, 0.8, -0.5);
uniform vec3 lua_dir = vec3(-0.3, 0.6, 0.6);
uniform vec3 cor_sol : source_color = vec3(1.0, 0.95, 0.85);
uniform float noite = 0.0;       // 0 dia, 1 noite
uniform float poente = 0.0;      // 0..1 quanto do céu está alaranjado
uniform float aurora = 1.0;      // força da aurora (à noite)
uniform float cobertura = 0.33;
uniform float cobertura_noite = 0.36;  // quantidade de nuvens
uniform float giro_estrelas = 0.0;
uniform float tempo = 0.0;       // segundos, para o vento das nuvens e a aurora

// ---------- ruído ----------
float h12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float h13(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
vec3 h33(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.xxy + p.yxx) * p.zyx); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1, 0)), f.x), mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p, int n) {
	float s = 0.0; float a = 0.5;
	for (int i = 0; i < 6; i++) { if (i >= n) break; s += vn(p) * a; p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + vec2(3.1, 7.7); a *= 0.5; }
	return s;
}

// ---------- atmosfera ----------
vec3 atmosfera(vec3 d) {
	float y = max(d.y, 0.0);
	float alt = sol_dir.y;
	vec3 z_dia = vec3(0.10, 0.30, 0.78); vec3 h_dia = vec3(0.55, 0.74, 0.95);
	vec3 z_poe = vec3(0.16, 0.20, 0.48); vec3 h_poe = vec3(1.00, 0.52, 0.24);
	vec3 z_noi = vec3(0.010, 0.008, 0.040); vec3 h_noi = vec3(0.030, 0.030, 0.095);   // noite azul-violeta
	vec3 zen = mix(z_dia, z_poe, poente); vec3 hor = mix(h_dia, h_poe, poente);
	zen = mix(zen, z_noi, noite); hor = mix(hor, h_noi, noite);
	// o laranja do poente fica concentrado do lado do sol
	float lado = dot(normalize(vec3(d.x, 0.0, d.z) + 1e-5), normalize(vec3(sol_dir.x, 0.0, sol_dir.z) + 1e-5)) * 0.5 + 0.5;
	vec3 hor_l = mix(hor, mix(h_dia, h_noi, noite) * vec3(0.9, 0.8, 1.0), poente * (1.0 - lado) * 0.75);
	vec3 c = mix(hor_l, zen, pow(y, 0.45));
	// brilho em volta do sol (espalhamento)
	float cs = max(dot(d, sol_dir), 0.0);
	float vis_sol = smoothstep(-0.12, 0.02, alt);
	c += cor_sol * (pow(cs, 6.0) * 0.25 + pow(cs, 40.0) * 0.5) * vis_sol * (1.0 + poente * 1.5);
	// clarão da lua
	float cl = max(dot(d, lua_dir), 0.0);
	c += vec3(0.25, 0.32, 0.45) * pow(cl, 30.0) * 0.12 * noite;
	return c;
}

// ---------- nuvens ----------
// Duas camadas: cúmulos fofos (com volume, sombra própria e contorno iluminado) e cirros finos lá no alto.
// A parte de sombra pega a cor do céu (azulada de dia, lilás no poente, azul-marinho à noite), nunca cinza.
float dens(vec2 p) {
	vec2 w = vec2(tempo * 0.010, tempo * 0.004);
	vec2 q = p + vec2(fbm(p * 0.35 + w * 0.5, 3), fbm(p * 0.35 + 5.2 - w * 0.5, 3)) * 1.1;   // dobra: formas orgânicas
	float forma = fbm(q * 0.2 - w * 0.4 + 11.0, 3);   // onde há grupos de nuvens
	float base = fbm(q * 1.25 + w, 6);                 // o "couve-flor" de cada nuvem
	float c = base * 0.6 + forma * 0.65;
	float cob = mix(cobertura, cobertura_noite, noite);
	return clamp((c - (1.02 - cob)) * 6.0, 0.0, 1.0);
}
vec3 luz_ceu_topo() {   // cor do céu lá em cima: é a "luz ambiente" que pinta a sombra das nuvens
	vec3 dia = vec3(0.42, 0.55, 0.80); vec3 poe = vec3(0.55, 0.42, 0.62); vec3 noi = vec3(0.035, 0.045, 0.10);
	return mix(mix(dia, poe, poente), noi, noite);
}
vec4 nuvens(vec3 d) {
	if (d.y < 0.01) return vec4(0.0);
	vec3 L = noite > 0.5 ? lua_dir : sol_dir;
	vec3 cor_luz = noite > 0.5 ? vec3(0.42, 0.50, 0.70) * smoothstep(-0.05, 0.25, lua_dir.y) : cor_sol * smoothstep(-0.1, 0.1, sol_dir.y);
	vec3 amb = luz_ceu_topo();
	// cirros (bem alto, finos e alongados)
	vec2 pc = d.xz / (d.y + 0.08) * 0.45;
	float ang = 0.6; pc = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * pc;
	float ci = fbm(vec2(pc.x * 0.7, pc.y * 3.2) + vec2(tempo * 0.004, 0.0), 5);
	ci = smoothstep(0.56, 0.8, ci) * smoothstep(0.35, 0.65, fbm(pc * 0.5 + 9.0, 2));
	float a_ci = ci * mix(0.35, 0.22, noite) * smoothstep(0.03, 0.2, d.y);
	vec3 c_ci = amb * 0.8 + cor_luz * mix(1.1, 0.6, noite) + cor_sol * pow(max(dot(d, sol_dir), 0.0), 8.0) * (1.0 - noite);
	// cúmulos
	vec2 p = d.xz / (d.y + 0.05) * 0.9;
	float den = dens(p);
	vec4 cu = vec4(0.0);
	if (den > 0.001) {
		vec2 ld = normalize(L.xz + 1e-4) * 0.08;
		float s = 0.0;
		for (int i = 1; i <= 5; i++) s += dens(p + ld * float(i));
		float luz = exp(-s * 0.45);
		float fino = 1.0 - smoothstep(0.0, 0.7, den);          // bordas finas: luz atravessa
		luz = mix(luz, 1.0, fino * 0.35);
		float contra = pow(max(dot(d, L), 0.0), 10.0) * fino;  // contorno brilhante olhando para o sol/lua
		vec3 col = amb * mix(0.95, 1.7, noite) * (0.7 + 0.3 * den) + cor_luz * luz * mix(1.6, 1.0, noite) + cor_luz * contra * 2.2;
		col = mix(col, vec3(1.0), 0.12 * luz * (1.0 - noite) * (1.0 - poente));   // topos bem brancos de dia
		float a = smoothstep(0.0, 0.3, den) * smoothstep(0.01, 0.1, d.y) * mix(1.0, 0.82, noite);
		cu = vec4(col, a);
	}
	// junta: cúmulos na frente dos cirros
	vec3 col = mix(c_ci, cu.rgb, cu.a);
	float a = cu.a + a_ci * (1.0 - cu.a);
	col = a > 0.0 ? (cu.rgb * cu.a + c_ci * a_ci * (1.0 - cu.a)) / a : col;
	// some aos poucos no horizonte, virando névoa
	col = mix(col, atmosfera(vec3(d.x, 0.02, d.z)), smoothstep(0.18, 0.01, d.y) * 0.7);
	return vec4(col, a);
}

// ---------- aurora ----------
// Mesmo método do "Aurora sky shader" de BluePhoenix1 (godotshaders.com, CC0), que por sua vez
// vem de "Auroras" de nimitz: 30 passos com jitter, ruído triangular e um degradê de cor por altura.
uniform float aurora_brilho = 1.15;
uniform float aurora_vel = 0.12;
const float AU_ALT = 42.0;
const float AU_ESC = 0.8;
float tri(float x) { return clamp(abs(fract(x) - 0.5), 0.01, 0.49); }
vec2 tri2(vec2 p) { return vec2(tri(p.x) + tri(p.y), tri(p.y + tri(p.x))); }
float ruido_tri(vec2 p, float spd, float t) {
	float z = 1.8; float z2 = 2.5; float rz = 0.0;
	float a = t * spd; p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;   // gira devagar
	p *= 0.95;
	vec2 bp = p;
	for (int i = 0; i < 4; i++) {
		vec2 dg = tri2(bp * 1.85) * 0.75;
		float r = t * spd;
		dg = mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * dg;
		p -= dg / z2;
		bp *= 1.3; z2 *= 0.45; z *= 0.42;
		p *= 1.21 + (rz - 1.0) * 0.02;
		rz += tri(p.x + tri(p.y)) * z;
		p = mat2(vec2(-0.95534, -0.29552), vec2(0.29552, -0.95534)) * p;
	}
	return clamp(1.0 / pow(rz * 29.0, 1.3), 0.0, 0.55);
}
// degradê: barra rosa embaixo (como nas fotos), verde-água, ciano, violeta e bastante rosa no alto
vec3 au_degrade(float x) {
	vec3 rosa = vec3(1.0, 0.30, 0.62); vec3 verde = vec3(0.05, 0.95, 0.65); vec3 ciano = vec3(0.2, 0.8, 1.0);
	vec3 violeta = vec3(0.62, 0.35, 1.0); vec3 rosa_alto = vec3(1.0, 0.35, 0.78);
	x = clamp(x, 0.0, 1.0);
	if (x < 0.08) return mix(rosa, verde, smoothstep(0.0, 0.08, x));
	if (x < 0.32) return mix(verde, ciano, (x - 0.08) / 0.24);
	if (x < 0.55) return mix(ciano, violeta, (x - 0.32) / 0.23);
	return mix(violeta, rosa_alto, smoothstep(0.55, 0.8, x));
}
vec3 aurora_cor_n(vec3 d, int passos) {
	if (d.y < -0.1) return vec3(0.0);
	float n = float(passos);
	float jit = fract(sin(dot(d.xz, vec2(13.0, 78.0))) * 43758.5453);
	float esc = AU_ALT / n;
	vec3 soma = vec3(0.0); vec3 media = vec3(0.0);
	float t = tempo * aurora_vel;
	for (int i = 0; i < 30; i++) {
		if (i >= passos) break;
		float ds = (float(i) + jit) * esc;
		float prof = (AU_ESC + pow(ds, 1.4) * 0.002) / (d.y * 2.0 + 0.4);
		vec3 pos = prof * d;
		float rn = ruido_tri(pos.zx, 0.06, t);
		vec3 c = au_degrade(ds / AU_ALT) * rn;
		media = mix(media, c, 0.5);
		soma += media * exp2(-ds * 0.065 - 2.5) * smoothstep(0.0, 5.0, ds) * esc;
	}
	soma *= clamp(d.y * 15.0 + 0.4, 0.0, 1.0);
	soma = pow(max(soma, vec3(0.0)) / 0.5, vec3(1.7)) * 0.5;   // mais contraste: cortinas definidas, céu escuro entre elas
	return soma * aurora_brilho * 1.3;
}
vec3 aurora_cor(vec3 d) { return aurora_cor_n(d, 30); }

// ---------- estrelas, sol, lua ----------
vec3 estrelas(vec3 d) {
	float c = cos(giro_estrelas); float s = sin(giro_estrelas);
	vec3 q = vec3(c * d.x - s * d.y, s * d.x + c * d.y, d.z);   // gira em torno do eixo norte-sul
	vec3 r = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		float esc = k == 0 ? 300.0 : (k == 1 ? 620.0 : 1100.0);
		vec3 p = q * esc; vec3 cel = floor(p);
		float h = h13(cel + float(k) * 19.0);
		if (h > (k == 0 ? 0.986 : (k == 1 ? 0.968 : 0.94))) {
			vec3 f = fract(p) - 0.5 - (h33(cel) - 0.5) * 0.5;
			float b = pow(fract(h * 731.7), 3.0) * (k == 0 ? 3.5 : (k == 1 ? 1.4 : 0.6));
			float pisca = 0.6 + 0.4 * sin(tempo * (1.2 + 3.0 * fract(h * 97.3)) + h * 60.0);
			vec3 cor = mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.9, 0.75), fract(h * 53.1));
			r += cor * smoothstep(0.42, 0.0, length(f)) * b * pisca;
		}
	}
	// faixa leitosa (Via Láctea) bem suave
	float vl = exp(-pow(q.y * 3.2 + 0.4 * sin(q.x * 3.0), 2.0)) * fbm(q.xz * 6.0, 4);
	r += vec3(0.09, 0.09, 0.15) * vl * vl * 2.6;
	return r;
}
vec3 disco_sol(vec3 d) {
	float cs = dot(d, sol_dir);
	float disco = smoothstep(0.99975, 0.99988, cs);
	return cor_sol * disco * 22.0;
}
vec4 disco_lua(vec3 d) {
	float R = 0.06;    // raio angular ~3,4° (bem maior que a lua de verdade)
	vec3 f = normalize(lua_dir);
	vec3 rt = normalize(cross(vec3(0.0, 1.0, 0.0), f)); vec3 up = cross(f, rt);
	vec2 uv = vec2(dot(d, rt), dot(d, up)) / R;
	float r2 = dot(uv, uv);
	if (dot(d, f) < 0.0 || r2 > 1.6) return vec4(0.0);
	float halo = exp(-r2 * 1.6) * 0.18;
	if (r2 > 1.0) return vec4(vec3(0.5, 0.6, 0.8) * halo, 0.0);
	vec3 n = vec3(uv, sqrt(1.0 - r2));
	// fase: o lado virado para o sol fica claro
	vec3 sl = normalize(vec3(dot(sol_dir, rt), dot(sol_dir, up), dot(sol_dir, f)) * vec3(1.0, 1.0, -1.0) + vec3(0.0, 0.0, 0.35));
	float fase = smoothstep(-0.08, 0.12, dot(n, sl));
	// mares escuros e crateras
	float mar = fbm(uv * 2.2 + 4.0, 4);
	float cr = 0.0;
	for (int i = 0; i < 6; i++) {
		vec2 c = (vec2(h12(vec2(float(i), 1.3)), h12(vec2(float(i), 7.1))) - 0.5) * 1.5;
		float rr = 0.08 + 0.12 * h12(vec2(float(i), 3.3));
		float dd = length(uv - c) / rr;
		cr += smoothstep(1.0, 0.75, dd) * 0.25 - smoothstep(1.15, 1.0, dd) * smoothstep(0.9, 1.0, dd) * 0.15;
	}
	float alb = 0.82 - smoothstep(0.45, 0.62, mar) * 0.3 - cr + vn(uv * 18.0) * 0.06;
	vec3 cor = vec3(1.0, 0.97, 0.9) * alb * (0.05 + 0.95 * fase) * 2.2;
	cor *= 0.75 + 0.25 * n.z;
	float vis = mix(0.35, 1.0, noite);   // de dia ela aparece clarinha
	return vec4(cor * vis + vec3(0.5, 0.6, 0.8) * halo, smoothstep(1.0, 0.96, r2) * vis);
}

void sky() {
	vec3 d = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		// luz ambiente: só a atmosfera, um pouco mais escura onde costuma haver nuvem
		vec3 c = atmosfera(d);
		if (d.y > 0.0) c = mix(c, mix(vec3(0.75, 0.8, 0.9), vec3(0.03, 0.04, 0.06), noite) * mix(vec3(1.0), cor_sol, 0.4), cobertura * 0.35);
		// a aurora também ilumina o chão (versão barata, poucos passos)
		float an = smoothstep(0.75, 1.0, noite) * aurora;
		if (an > 0.001 && d.y > -0.1) c += aurora_cor_n(d, 10) * an * 0.45;
		COLOR = d.y < 0.0 ? atmosfera(vec3(d.x, 0.0, d.z)) * 0.6 : c;
	} else if (AT_HALF_RES_PASS) {
		// metade da resolução: nuvens e aurora (as partes caras)
		vec4 nv = nuvens(d);
		float an = smoothstep(0.75, 1.0, noite);   // só quando já está bem escuro
		vec3 au = an > 0.001 && aurora > 0.0 ? aurora_cor(d) * an * aurora : vec3(0.0);
		// licença poética: neste mundo a aurora fica mais perto do chão que as nuvens; passa na frente delas
		// e ilumina a parte de baixo delas com a sua cor
		vec3 nv_cor = nv.rgb + au * 0.45;
		COLOR = nv_cor * nv.a + au;
		ALPHA = nv.a;
	} else {
		vec3 c = atmosfera(d);
		if (d.y > 0.0) {
			c += estrelas(d) * noite * smoothstep(0.0, 0.15, d.y);
			vec4 lu = disco_lua(d);
			c = mix(c, lu.rgb, lu.a) + lu.rgb * (1.0 - lu.a);
			c += disco_sol(d);
		}
		float a = HALF_RES_COLOR.a;
		c = c * (1.0 - a) + HALF_RES_COLOR.rgb;
		// abaixo do horizonte: continua a cor do horizonte (o chão cobre)
		if (d.y < 0.0) c = atmosfera(vec3(d.x, 0.0, d.z)) * mix(1.0, 0.7, smoothstep(0.0, -0.2, d.y));
		COLOR = c;
	}
}
