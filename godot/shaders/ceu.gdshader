// Céu: duas fotos HDRI (Poly Haven) misturadas conforme a hora; giram devagar com o sol.
// À noite soma um campo de estrelas que piscam por cima da Via Láctea da foto.
shader_type sky;
render_mode use_debanding;

uniform sampler2D ceu_a : filter_linear, repeat_enable;
uniform sampler2D ceu_b : filter_linear, repeat_enable;
uniform float mistura = 0.0;
uniform float giro_a = 0.0;
uniform float giro_b = 0.0;
uniform float exp_a = 1.0;
uniform float exp_b = 1.0;
uniform float amb_a = 1.0;
uniform float amb_b = 1.0;
uniform float estrelas = 0.0;
uniform vec3 nevoa = vec3(0.5);

vec3 pano(sampler2D t, vec3 d, float r) {
	float c = cos(r); float s = sin(r);
	vec3 q = vec3(c * d.x - s * d.z, d.y, s * d.x + c * d.z);
	vec2 uv = vec2(atan(q.x, -q.z) / (2.0 * PI) + 0.5, acos(clamp(q.y, -1.0, 1.0)) / PI);
	return textureLod(t, uv, 0.0).rgb;
}
float h13(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
vec3 h33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

void sky() {
	vec3 d = EYEDIR;
	bool cubo = AT_CUBEMAP_PASS;
	vec3 a = pano(ceu_a, d, giro_a) * (cubo ? amb_a : exp_a);
	vec3 b = pano(ceu_b, d, giro_b) * (cubo ? amb_b : exp_b);
	vec3 c = mix(a, b, mistura);
	c = min(c, vec3(cubo ? 4.0 : 40.0));   // o disco do sol é forte demais na foto
	if (!cubo && estrelas > 0.001 && d.y > 0.0) {
		for (int k = 0; k < 2; k++) {
			float esc = k == 0 ? 380.0 : 760.0;
			vec3 p = d * esc;
			vec3 cel = floor(p);
			float h = h13(cel + float(k) * 17.0);
			if (h > (k == 0 ? 0.9965 : 0.993)) {
				vec3 o = h33(cel) - 0.5;
				vec3 f = fract(p) - 0.5 - o * 0.5;
				float brilho = pow(fract(h * 731.7), 3.0) * (k == 0 ? 2.6 : 1.0);
				float pisca = 0.65 + 0.35 * sin(TIME * (1.5 + 3.0 * fract(h * 97.3)) + h * 50.0);
				float st = smoothstep(0.38, 0.0, length(f));
				vec3 cor = mix(vec3(0.75, 0.82, 1.0), vec3(1.0, 0.92, 0.8), fract(h * 53.1));
				c += cor * st * brilho * pisca * estrelas * smoothstep(0.0, 0.2, d.y);
			}
		}
	}
	// abaixo do horizonte: cor da neblina (o chão cobre quase tudo)
	c = mix(c, nevoa, smoothstep(0.0, -0.06, d.y));
	COLOR = c;
}
