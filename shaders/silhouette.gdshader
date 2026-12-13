shader_type canvas_item;
// Silhueta chapada: usa só o alfa da textura e a cor de modulate do desenho.
// Usado pelos Impact Frames para recortar as peças em uma cor só.

varying vec4 fill;

void vertex() {
	fill = COLOR;
}

void fragment() {
	COLOR = vec4(fill.rgb, step(0.5, texture(TEXTURE, UV).a) * fill.a);
}
