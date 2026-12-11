shader_type canvas_item;
// Transição em losangos de pixel: progress 0 = invisível, 1 = tela coberta.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float cell = 24.0;   // em pixels do jogo
uniform vec2 base_res = vec2(640.0, 360.0);
uniform vec4 color : source_color = vec4(0.1, 0.05, 0.08, 1.0);

void fragment() {
	vec2 px = SCREEN_UV * base_res;
	vec2 id = floor(px / cell);
	vec2 f = fract(px / cell) - 0.5;
	float order = (id.x + id.y) / (base_res.x / cell + base_res.y / cell);  // diagonal
	float size = clamp(progress * 2.0 - order, 0.0, 1.0);
	float d = abs(f.x) + abs(f.y);
	COLOR = d < size ? color : vec4(0.0);
}
