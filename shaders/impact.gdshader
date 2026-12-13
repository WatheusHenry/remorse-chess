shader_type canvas_item;
// Impact Frames: passada de tela cheia por baixo do filtro CRT (scripts/impact_frames.gd).
// mode 1 = quadro escuro (cena em dois tons de tinta), 2 = quadro claro (negativo em creme),
// 3 = retorno: onda de choque, aberração cromática radial e um clarão que somem com progress.
// Tudo em pixels do jogo (640x360) para manter a cara de pixel art.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 base_res = vec2(640.0, 360.0);
uniform int mode = 0;
uniform float progress = 0.0;        // 0..1 dentro do retorno
uniform vec2 center = vec2(320.0, 180.0);   // ponto do impacto, em pixels do jogo
uniform float power = 1.0;           // 1 captura, 1.25 xeque, 1.6 xeque-mate
uniform vec4 ink : source_color = vec4(0.102, 0.051, 0.078, 1.0);
uniform vec4 shade : source_color = vec4(0.369, 0.145, 0.216, 1.0);
uniform vec4 paper : source_color = vec4(0.953, 0.886, 0.765, 1.0);
uniform vec4 paper_d : source_color = vec4(0.851, 0.749, 0.604, 1.0);
uniform vec4 flash : source_color = vec4(1.0, 0.957, 0.863, 1.0);

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// raios que saem do impacto, em fatias fixas (sem ruído: o quadro fica parado)
float rays(vec2 d) {
	float a = atan(d.y, d.x) / 6.2831853 + 0.5;
	float slice = floor(a * 44.0);
	float h = fract(sin(slice * 91.7) * 4375.85);
	float reach = mix(60.0, 170.0, h) * power;
	float on = step(0.6, h) * step(36.0, length(d)) * step(length(d), reach);
	return on;
}

void fragment() {
	vec2 px = floor(SCREEN_UV * base_res) + 0.5;
	vec2 d = px - center;
	if (mode == 1 || mode == 2) {
		vec3 s = texture(screen_tex, SCREEN_UV).rgb;
		// 3 degraus de brilho: casas e peças continuam reconhecíveis, só que achatadas
		float q = floor(luma(s) * 3.0 + 0.35) / 3.0;
		vec3 col;
		if (mode == 1) {
			col = mix(ink.rgb, shade.rgb, q * 0.85);
			col = mix(col, shade.rgb, rays(d) * 0.75);
		} else {
			col = mix(paper.rgb, paper_d.rgb, (1.0 - q) * 0.9);
			col = mix(col, paper_d.rgb, rays(d) * 0.8);
		}
		COLOR = vec4(col, 1.0);
	} else if (mode == 3) {
		float p = clamp(progress, 0.0, 1.0);
		float fade = 1.0 - p;
		float len = max(length(d), 0.001);
		vec2 dir = d / len;
		// onda de choque: anel de 2 px que se abre, empurrando os pixels vizinhos em degraus inteiros
		float radius = mix(12.0, 110.0 * power, 1.0 - fade * fade);
		float band = exp(-pow((len - radius) / 8.0, 2.0));
		vec2 push = floor(dir * band * 3.0 * power * fade + 0.5);
		vec2 uv = (px - push) / base_res;
		// aberração cromática só perto do impacto
		float near = exp(-len / (70.0 * power));
		float ab = floor(2.0 * power * fade * near + 0.5);
		vec2 off = dir * ab / base_res;
		vec3 col;
		col.r = texture(screen_tex, uv + off).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - off).b;
		float ring = step(abs(len - radius), 1.0);
		col = mix(col, flash.rgb, ring * 0.6 * fade);
		col = mix(col, flash.rgb, 0.35 * pow(fade, 8.0));
		COLOR = vec4(col, 1.0);
	} else {
		COLOR = vec4(0.0);
	}
}
