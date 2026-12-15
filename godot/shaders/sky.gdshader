// Céu do jogo: degradê do dia, sol, lua grande com crateras, estrelas e via láctea, nuvens cheias e três camadas de montanhas.
// Dentro da árvore (mode = 0) o céu é desenhado na tela como no protótipo; lá fora (mode = 1) segue a direção do olhar.
// Na passada de cubemap ele vira só um degradê céu/chão, que o Godot usa como luz ambiente (a "luz hemisférica").
shader_type sky;

uniform float yaw = 0.0;
uniform float hor = 0.5;
uniform float aspect = 1.0;
uniform float span = 7.0;
uniform float mode = 0.0;
uniform float tan_h = 0.05;
uniform float pix = 0.002;
uniform vec3 sun_d = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_d = vec3(0.0, -1.0, 0.0);
uniform vec3 zen = vec3(0.2, 0.4, 0.8);
uniform vec3 hor_c = vec3(0.6, 0.8, 0.9);
uniform vec3 glow = vec3(1.0, 0.8, 0.4);
uniform vec3 fogc = vec3(0.35, 0.47, 0.17);
uniform vec3 mtn = vec3(1.0);
uniform vec3 c_lit = vec3(1.0);
uniform vec3 c_dark = vec3(0.6);
uniform float night = 0.0;
uniform float time = 0.0;
uniform vec3 hemi_sky = vec3(0.7, 0.83, 1.0);
uniform vec3 hemi_ground = vec3(0.16, 0.12, 0.04);

float rg(float a, float s) { return sin(a * 3.0 + s) * 0.5 + sin(a * 7.0 + s * 2.1) * 0.27 + sin(a * 13.0 + s * 3.7) * 0.13 + abs(sin(a * 23.0 + s)) * 0.08; }
vec3 hx(float r, float g, float b) { return vec3(r, g, b) / 255.0; }
float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { v += a * n2(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; } return v; }

vec3 sky_col(float h, float el, float az, float fw, float fe) {
	vec3 d = vec3(sin(az) * cos(el), sin(el), cos(az) * cos(el));
	vec3 sky = mix(hor_c, zen, pow(smoothstep(0.0, 1.25, el), 0.55));
	float cs = dot(d, sun_d), sv = smoothstep(-0.25, 0.05, sun_d.y);
	sky += glow * (pow(max(cs, 0.0), 10.0) * 0.7 + pow(max(cs, 0.0), 2.0) * 0.35 * (1.0 - smoothstep(0.0, 0.6, el))) * sv;
	if (night > 0.01) {
		vec3 sp = d * 230.0, ce = floor(sp);
		float r = h3(ce);
		vec3 off = vec3(h3(ce + 1.7), h3(ce + 3.1), h3(ce + 5.3)) * 0.6 + 0.2;
		float dd = length(fract(sp) - off);
		float sz = 0.05 + 0.13 * step(0.992, r), st = smoothstep(sz + fe * 230.0, sz * 0.3, dd) * smoothstep(0.9, 1.0, r) * (0.65 + 0.35 * sin(time * 2.3 + r * 80.0));
		float mw = exp(-pow(dot(d, normalize(vec3(0.45, 0.35, -0.82))), 2.0) * 14.0) * (0.35 + 0.65 * fbm(vec2(az * 3.0, el * 6.0)));
		sky += (vec3(st) * hx(235.0, 240.0, 255.0) * 1.6 + mw * hx(70.0, 80.0, 130.0) * 0.35) * night * smoothstep(-0.02, 0.15, el);
	}
	{
		float md = acos(clamp(dot(d, moon_d), -1.0, 1.0)), RM = 0.085, mv = smoothstep(-0.08, 0.05, moon_d.y);
		vec3 ax = normalize(cross(moon_d, vec3(0, 1, 0))), ay = cross(ax, moon_d);
		vec2 lp = vec2(dot(d, ax), dot(d, ay)) / RM;
		float cr = 0.72 + 0.28 * fbm(lp * 2.2 + 3.0) - 0.18 * smoothstep(0.45, 0.6, n2(lp * 3.1 + 7.0)) - 0.1 * smoothstep(0.5, 0.62, n2(lp * 6.0 + 1.0));
		float limb = sqrt(max(0.0, 1.0 - dot(lp, lp)));
		vec3 mc = hx(240.0, 236.0, 222.0) * cr * (0.75 + 0.25 * limb);
		sky += hx(150.0, 170.0, 230.0) * (exp(-md * 7.0) * 0.35 + exp(-md * 22.0) * 0.4) * mv * (0.4 + 0.6 * night);
		sky = mix(sky, mc, smoothstep(RM + fe, RM - fe, md) * mv * (0.35 + 0.65 * night));
	}
	{
		float sd = acos(clamp(cs, -1.0, 1.0));
		sky = mix(sky, mix(glow * 1.3, hx(255.0, 252.0, 232.0), smoothstep(-0.02, 0.3, sun_d.y)), smoothstep(0.04 + fe, 0.04 - fe, sd) * smoothstep(-0.06, 0.0, el));
	}
	if (el > -0.03) {
		vec2 uv = d.xz / (max(d.y, 0.0) + 0.1) * 1.15 + vec2(time * 0.006, time * 0.0025);
		float c = fbm(uv), c2 = fbm(uv * 2.3 + vec2(4.0, 1.0)), cv = smoothstep(0.29, 0.55, c * 0.82 + c2 * 0.24);
		float ls = fbm(uv + sun_d.xz / (abs(sun_d.y) + 0.3) * 0.05 + vec2(time * 0.006, time * 0.0025));
		float lit = clamp((c - ls) * 5.0 + 0.62 - 0.35 * smoothstep(0.55, 0.85, c), 0.0, 1.0);
		vec3 cc = mix(c_dark, c_lit, lit) * (0.85 + 0.15 * c2);
		cc += glow * pow(max(cs, 0.0), 6.0) * (1.0 - cv) * 0.9 * sv;
		float a = cv * smoothstep(-0.03, 0.16, el) * 0.96;
		sky = mix(sky, cc, a);
	}
	vec3 c = sky;
	float m1 = 5.0 + 2.4 * rg(az, 1.0), m2 = 3.0 + 1.5 * rg(az * 1.4, 4.0), m3 = 1.4 + 0.7 * rg(az * 2.3, 7.0);
	vec3 c1 = mix(hx(132.0, 160.0, 196.0), hx(250.0, 252.0, 255.0), smoothstep(6.1, 6.4, h)) * mtn;
	c = mix(c, mix(mix(hx(120.0, 150.0, 170.0) * mtn, fogc, 0.3), c1, smoothstep(0.0, 6.0, h)), smoothstep(m1 + fw, m1 - fw, h));
	c = mix(c, mix(hx(112.0, 146.0, 120.0), hx(98.0, 132.0, 150.0), smoothstep(0.0, 4.0, h)) * mtn, smoothstep(m2 + fw, m2 - fw, h));
	c = mix(c, mix(fogc, hx(108.0, 150.0, 84.0) * mtn, smoothstep(0.0, 2.0, h)), smoothstep(m3 + fw, m3 - fw, h));
	return mix(c, fogc, smoothstep(fw, -fw, h));
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		// luz ambiente hemisférica (céu em cima, chão embaixo), calibrada para dar o mesmo resultado do protótipo
		COLOR = max(mix(hemi_ground, hemi_sky, 0.5 + 0.75 * EYEDIR.y), vec3(0.0));
	} else {
		vec2 p = vec2(SCREEN_UV.x * 2.0 - 1.0, 1.0 - SCREEN_UV.y * 2.0);
		vec3 a = vec3(0.0), b = vec3(0.0);
		if (mode < 0.999) {
			vec2 q = vec2(p.x * aspect, p.y) * span;
			float h0 = q.y - hor * span, fw = span * pix * 1.2;
			a = sky_col(h0, h0 * 0.045, yaw + 3.14159 - q.x * 0.045, fw, fw * 0.045);
		}
		if (mode > 0.001) {
			vec3 rd = EYEDIR;
			float el = asin(clamp(rd.y, -1.0, 1.0)), fe = tan_h * pix * 1.2;
			b = sky_col(el * 51.57, el, atan(rd.x, rd.z), fe * 51.57, fe);
		}
		vec3 c = max(mix(a, b, mode), 0.0);
		COLOR = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
	}
}
