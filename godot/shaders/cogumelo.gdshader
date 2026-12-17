// Cogumelos estilizados (arte/cogumelos/gerar_cogumelos.py).
// Chapéu: textura RGBA de "pintura" -> R = tom (escuro..claro), G = bolinhas, B = parte de baixo
// (lamelas), A = oclusão. A cor vem de cada cogumelo (INSTANCE_CUSTOM.rgb na MultiMesh), então o
// mesmo modelo sai roxo, laranja, verde-água... Sombras puxam para o frio e luzes para o quente,
// como pintura à mão. À noite as bolinhas brilham de leve.
// Pé: textura de cor normal (creme com sulcos), com um pouco de luz atravessando.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform bool chapeu = true;
uniform sampler2D tex_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 cor_padrao : source_color = vec3(0.44, 0.3, 0.86);   // quando não vem da MultiMesh
uniform float noite = 0.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	if (v_custom.a <= 0.0) v_custom = vec4(cor_padrao, 0.5);
}

void fragment() {
	// encostado na câmera: some em pontilhado em vez de cortar
	float perto = 1.0 - smoothstep(0.35, 1.1, -VERTEX.z);
	const vec3 magic = vec3(0.06711056, 0.00583715, 52.9829189);
	if (perto > 0.0 && perto >= fract(magic.z * fract(dot(FRAGCOORD.xy, magic.xy)))) discard;
	vec4 t = texture(tex_cor, UV);
	NORMAL_MAP = texture(tex_normal, UV).rgb;
	if (chapeu) {
		vec3 c = v_custom.rgb;
		// leve variação de cada cogumelo
		c *= 0.93 + 0.14 * fract(v_custom.a * 7.31);
		// o tonemapper do jogo (filmic) desbota as cores fortes: compensa saturando um pouco
		c = clamp(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 1.3), 0.0, 1.0);
		vec3 escuro = mix(c * c, c * vec3(0.55, 0.5, 0.68), 0.45) * 0.9;  // sombra mais saturada e um pouco fria
		vec3 claro = mix(c, vec3(1.0, 0.95, 0.88), 0.08) * 1.12;         // luz quente
		vec3 cap = mix(escuro, claro, smoothstep(0.08, 0.95, t.r));
		vec3 bol = mix(vec3(0.98, 0.96, 1.0), c, 0.16) * mix(0.8, 1.04, smoothstep(0.7, 1.0, t.r));
		cap = mix(cap, bol, t.g);
		vec3 baixo = mix(c * 0.5, vec3(0.86, 0.78, 0.7), 0.5) * mix(0.55, 1.05, t.r);
		cap = mix(cap, baixo, t.b);
		ALBEDO = cap * mix(0.45, 1.0, t.a);
		ROUGHNESS = mix(0.48, 0.75, max(t.g, t.b));
		SPECULAR = 0.38;
		RIM = 0.2; RIM_TINT = 0.85;
		BACKLIGHT = c * 0.18 * (1.0 - t.b);
		// bolinhas e lamelas brilhando de leve à noite
		EMISSION = (bol * t.g * 0.55 + c * t.b * 0.08) * noite;
		NORMAL_MAP_DEPTH = 0.8;
	} else {
		ALBEDO = t.rgb;
		ROUGHNESS = 0.7;
		SPECULAR = 0.3;
		RIM = 0.25; RIM_TINT = 0.5;
		BACKLIGHT = t.rgb * vec3(0.35, 0.25, 0.12);
		// brilho quente embaixo do pé, como na referência (UV.y: 0 em cima, 1 no chão)
		float quente = smoothstep(0.35, 0.95, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
		EMISSION = vec3(1.0, 0.62, 0.3) * 0.16 * quente + t.rgb * 0.05;
		NORMAL_MAP_DEPTH = 1.0;
	}
	AO = clamp(t.a, 0.0, 1.0);
	if (!chapeu) AO = 1.0;
	AO_LIGHT_AFFECT = 0.3;
}
