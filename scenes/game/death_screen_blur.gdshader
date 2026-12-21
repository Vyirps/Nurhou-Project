shader_type canvas_item;

// Blurs whatever is drawn behind this control, then lays the panel's StyleBox colour
// over it using that colour's alpha as the tint strength.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 5.0) = 2.0;

void fragment() {
	vec2 step_size = SCREEN_PIXEL_SIZE * exp2(blur_amount);
	vec3 sum = vec3(0.0);
	float total = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			float w = 1.0 / (1.0 + float(x * x + y * y));
			sum += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * step_size, blur_amount).rgb * w;
			total += w;
		}
	}
	vec3 blurred = sum / total;
	COLOR = vec4(mix(blurred, COLOR.rgb, COLOR.a), 1.0);
}
