shader_type canvas_item;
// 像素图（场景瓦片、摆件、小人、像素特效）用的取样，见 pixel_sharp.gdshaderinc。
#include "res://scripts/ui/shaders/pixel_sharp.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = pixel_sharp(TEXTURE, UV, TEXTURE_PIXEL_SIZE) * tint;
}
