shader_type canvas_item;
// Pós-processamento CRT: curvatura, aberração cromática, linhas de varredura,
// máscara de fósforo sutil, vinheta e um leve tremor de brilho.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 base_res = vec2(640.0, 360.0);  // uma linha de varredura por pixel do jogo
uniform float curvature = 0.035;
uniform float scanline = 0.22;
uniform float aberration = 0.9;   // em pixels do jogo
uniform float vignette = 0.45;
uniform float flicker = 0.012;

void fragment() {
	vec2 c = SCREEN_UV * 2.0 - 1.0;
	c *= 1.0 + curvature * dot(c, c);
	vec2 uv = c * 0.5 + 0.5;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec2 ab = vec2(aberration / base_res.x, 0.0);
		vec3 col;
		col.r = texture(screen_tex, uv + ab).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - ab).b;
		float row = fract(uv.y * base_res.y);
		col *= 1.0 - scanline * smoothstep(0.45, 0.95, row);
		float column = mod(floor(FRAGCOORD.x), 3.0);
		col *= 0.96 + 0.04 * vec3(column == 0.0 ? 1.0 : 0.0, column == 1.0 ? 1.0 : 0.0, column == 2.0 ? 1.0 : 0.0) * 3.0 / 3.0;
		float v = 1.0 - vignette * pow(length(c * vec2(0.75, 0.9)), 2.2);
		col *= clamp(v, 0.0, 1.0);
		col *= 1.0 + flicker * sin(TIME * 47.0);
		col = mix(col, col * 1.08, 0.5);  // compensa o escurecimento
		COLOR = vec4(col, 1.0);
	}
}
