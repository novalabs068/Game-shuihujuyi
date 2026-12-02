// 像素图的「锐利双线性」取样：每个像素格里面取同一个颜色（方块不糊），只在两格交界处用不到 1 个屏幕点做过渡。
// 屏幕放大倍数不是整数时（手机常见 1.5 倍，3 倍放大的像素图一格占 4.5 个屏幕点），
// 最近邻取样会让格子忽宽忽窄、走动和镜头移动时边缘发抖；这样取样格子一样大，边缘也干净。
// 节点的 texture_filter 要设成线性（UiKit.pixel_crisp 会设好）。图缩小显示时退回普通的双线性。
vec4 pixel_sharp(sampler2D tex, vec2 uv, vec2 texel) {
	vec2 size = 1.0 / texel;
	vec2 p = uv * size;
	vec2 w = max(fwidth(p), vec2(1e-5));
	vec2 seam = floor(p + 0.5);
	vec2 sharp = seam + clamp((p - seam) / w, -0.5, 0.5);
	vec2 q = max(w.x, w.y) < 1.0 ? sharp : p;
	return texture(tex, q / size);
}
