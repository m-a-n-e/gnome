// Acabamento final da imagem: aberração cromática leve nas bordas, cores mais vivas, sombras frias e luzes quentes,
// um pouco mais de contraste, vinheta e grão de filme (o brilho e o desfoque vêm do Environment e da câmera).
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float night = 0.0;
uniform float enabled = 1.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV, cc = uv - 0.5;
	float r2 = dot(cc, cc);
	vec2 off = cc * r2 * 0.012;
	vec3 c = vec3(texture(screen_tex, uv - off).r, texture(screen_tex, uv).g, texture(screen_tex, uv + off).b);
	vec3 orig = c;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(l), c, 1.04 + 0.04 * (1.0 - night));
	c *= mix(mix(vec3(0.97, 0.995, 1.03), vec3(0.95, 0.975, 1.06), night), mix(vec3(1.025, 1.0, 0.965), vec3(1.0, 0.99, 1.015), night), smoothstep(0.15, 0.75, l));
	c = clamp(c, 0.0, 1.0);
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.22);
	c *= 1.0 - (0.3 + 0.15 * night) * smoothstep(0.12, 0.62, r2 * 1.35);
	c += (h(uv * 1000.0 + fract(TIME) * 91.7) - 0.5) * 0.022;
	COLOR = vec4(mix(orig, c, enabled), 1.0);
}
