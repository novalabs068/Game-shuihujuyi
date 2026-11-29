// 左右和底边渐隐（立绘贴在画面上，不露出裁切的直边）
shader_type canvas_item;

// 大于 0 时按控件的矩形算边，否则按图片的边算
uniform vec2 rect_size = vec2(0.0);
uniform float bottom_fade = 0.16;
uniform float side_fade = 0.05;
varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 p = rect_size.x > 0.0 ? local_pos / rect_size : UV;
	// Godot 4 里 COLOR 一进来就已经是「贴图 × 顶点颜色」，再乘一次贴图会变暗
	COLOR.a *= smoothstep(0.0, side_fade, p.x) * smoothstep(0.0, side_fade, 1.0 - p.x);
	COLOR.a *= smoothstep(0.0, bottom_fade, 1.0 - p.y);
}
