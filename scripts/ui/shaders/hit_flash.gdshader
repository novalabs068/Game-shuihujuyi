shader_type canvas_item;
// 挨打闪白：amount 从 1 到 0，人像整个变成宣纸白再还原（只调亮的话，红衣黄衣会变成刺眼的亮黄）。
// pixel_art：像素小人用锐利双线性取样（见 pixel_sharp.gdshaderinc），版画立绘照常取样。
#include "res://scripts/ui/shaders/pixel_sharp.gdshaderinc"

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.97, 0.9, 1.0);
uniform bool pixel_art = false;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	if (pixel_art) {
		COLOR = pixel_sharp(TEXTURE, UV, TEXTURE_PIXEL_SIZE) * tint;
	}
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, amount);
}
