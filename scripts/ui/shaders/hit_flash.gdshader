shader_type canvas_item;
// 挨打闪白：amount 从 1 到 0，人像整个变成宣纸白再还原（只调亮的话，红衣黄衣会变成刺眼的亮黄）。

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.97, 0.9, 1.0);

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, amount);
}
