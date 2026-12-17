// Pós-processamento numa passada só, num quadrado que cobre a tela:
//  - profundidade de campo: desfoca o que está longe (árvores distantes), mas o céu em si fica nítido
//    (estrelas, lua e nuvens ficam nítidas)
//  - aberração cromática bem leve nas bordas
//  - tom dividido: sombras um pouco azuladas, luzes um pouco quentes
//  - vinheta e granulado de filme bem sutis
shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;

uniform float foco_inicio = 28.0;    // até aqui tudo nítido (m)
uniform float foco_cheio = 110.0;    // daqui em diante o desfoque é máximo
uniform float desfoque_max = 5.5;    // raio máximo, em pixels (na altura de 1080)
uniform float vinheta = 0.32;
uniform float granulado = 0.014;
uniform float aberracao = 0.0;   // aberração cromática (0 = desligada: nas folhas finas virava franja roxa)
uniform vec3 sombra_tom : source_color = vec3(0.42, 0.50, 0.62);
uniform vec3 luz_tom : source_color = vec3(1.0, 0.90, 0.76);
uniform float tom_forca = 0.10;
uniform float tempo = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float dist_linear(vec2 uv, mat4 inv_proj) {
	float d = texture(prof, uv).r;
	if (d <= 0.000001) return -1.0;   // céu (z invertido: longe = 0)
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

vec3 limpa(vec3 c) {
	// valores inválidos (NaN/infinito) de algum pixel não podem se espalhar no desfoque
	if (any(isnan(c)) || any(isinf(c))) return vec3(0.0);
	return clamp(c, vec3(0.0), vec3(64.0));
}

float coc(float z) {
	if (z < 0.0) return 0.0;
	return smoothstep(foco_inicio, foco_cheio, z);
}

const vec2 DISCO[16] = vec2[](
	vec2(0.0, 0.0), vec2(0.54, 0.0), vec2(-0.27, 0.47), vec2(-0.27, -0.47),
	vec2(0.0, 0.92), vec2(0.8, 0.46), vec2(0.8, -0.46), vec2(0.0, -0.92),
	vec2(-0.8, -0.46), vec2(-0.8, 0.46), vec2(0.42, 0.73), vec2(0.42, -0.73),
	vec2(-0.85, 0.0), vec2(0.85, 0.0), vec2(-0.42, 0.73), vec2(-0.42, -0.73)
);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float esc = VIEWPORT_SIZE.y / 1080.0;
	float z = dist_linear(uv, INV_PROJECTION_MATRIX);
	float k = coc(z);
	vec3 c;
	if (k > 0.01) {
		// desfoque em disco; amostras do céu ou mais perto que o ponto não entram (sem halos)
		float r = k * desfoque_max * esc;
		vec3 soma = vec3(0.0); float peso = 0.0;
		for (int i = 0; i < 16; i++) {
			vec2 o = uv + DISCO[i] * r * px;
			float zi = dist_linear(o, INV_PROJECTION_MATRIX);
			// o céu entra como fundo (assim a borda das árvores contra o céu também desfoca);
			// só o que está mais perto que o foco fica de fora (sem halos)
			float w = (zi < 0.0) ? 1.0 : clamp(coc(zi) * 1.5, 0.0, 1.0);
			if (i == 0) w = 1.0;
			soma += limpa(textureLod(tela, o, 0.0).rgb) * w; peso += w;
		}
		c = soma / peso;
	} else {
		c = limpa(textureLod(tela, uv, 0.0).rgb);
	}
	// aberração cromática nas bordas
	vec2 dc = uv - 0.5;
	float borda = dot(dc, dc) * 4.0;
	if (aberracao > 0.0) {
		vec2 off = dc * aberracao * borda;
		c.r = mix(c.r, textureLod(tela, uv + off, 0.0).r, 0.6);
		c.b = mix(c.b, textureLod(tela, uv - off, 0.0).b, 0.6);
	}
	// tom dividido
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 tom = mix(sombra_tom, luz_tom, smoothstep(0.05, 0.7, l));
	c = mix(c, c * tom * 1.25, tom_forca);
	// vinheta
	c *= 1.0 - vinheta * smoothstep(0.25, 1.1, borda);
	// granulado
	float g = fract(sin(dot(uv * VIEWPORT_SIZE + tempo * 61.0, vec2(12.9898, 78.233))) * 43758.5453);
	c = max(c + (g - 0.5) * granulado * smoothstep(0.0, 0.25, l) * (1.0 - l * 0.5), vec3(0.0));   // quase nada no escuro
	ALBEDO = c;
}
