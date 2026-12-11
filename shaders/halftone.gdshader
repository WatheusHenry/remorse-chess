shader_type canvas_item;
// Fundo halftone animado: uma "nuvem" de ruído que se move, desenhada como
// uma grade de pontos cujo raio depende da intensidade do ruído.

uniform vec4 bg_color : source_color = vec4(0.07, 0.04, 0.06, 1.0);
uniform vec4 dot_color : source_color = vec4(0.33, 0.08, 0.25, 1.0);
uniform vec4 hot_color : source_color = vec4(0.55, 0.13, 0.40, 1.0);
uniform float cell = 8.0;          // tamanho da célula em pixels (resolução interna)
uniform float scale = 0.006;       // tamanho das manchas
uniform float speed = 0.06;
uniform float max_radius = 0.62;   // raio máximo do ponto, relativo à célula
uniform vec2 base_res = vec2(640.0, 360.0);  // pixels do jogo (independe da janela)
uniform float swirl = 0.0;         // redemoinho em torno do centro (menu)
uniform float tint = 0.0;          // 0..1: puxa o ruído para cima (pulso)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 px = floor(SCREEN_UV * base_res);
	vec2 cell_id = floor(px / cell);
	vec2 center = (cell_id + 0.5) * cell;
	float t = TIME * speed;
	// duas camadas de ruído andando em direções diferentes = movimento ondulante
	vec2 rel = center - base_res * 0.5;
	float ang = swirl * (TIME * 0.15 + 220.0 / (length(rel) + 60.0));
	float cs = cos(ang), sn = sin(ang);
	vec2 q = (vec2(cs * rel.x - sn * rel.y, sn * rel.x + cs * rel.y) + base_res * 0.5) * scale;
	float n = fbm(q + vec2(t, t * 0.4)) * 0.6 + fbm(q * 1.7 - vec2(t * 0.7, -t * 0.5) + 5.0) * 0.4;
	n = smoothstep(0.30 - tint * 0.2, 0.72, n);
	float r = n * max_radius * cell;
	float d = length(px + 0.5 - center);
	vec4 c = bg_color;
	if (d < r) {
		c = mix(dot_color, hot_color, step(0.75, n));
	}
	COLOR = c;
}
