shader_type canvas_item;

uniform sampler2D next_texture : filter_linear, repeat_disable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float direction = 1.0;

void fragment() {
    // Mirror the geometry so the cube turns the opposite way
    float x = direction > 0.0 ? UV.x : 1.0 - UV.x;

    float angle = progress * 1.5707963;
    float s = sin(angle);
    float c = cos(angle);

    float current_left = 0.5 - 0.5 * s - 0.5 * c;
    float current_right = 0.5 - 0.5 * s + 0.5 * c;

    float next_left = 0.5 + 0.5 * c - 0.5 * s;
    float next_right = 0.5 + 0.5 * c + 0.5 * s;

    float current_width = max(current_right - current_left, 0.001);
    float next_width = max(next_right - next_left, 0.001);

    if (x >= current_left && x <= current_right) {
        float image_x = (x - current_left) / current_width;
        // Undo the mirror for sampling so the image isn't flipped
        if (direction < 0.0) {
            image_x = 1.0 - image_x;
        }
        vec4 color = texture(TEXTURE, vec2(image_x, UV.y));
        color.rgb *= mix(1.0, 0.4, s);
        COLOR = color;
    } else if (x >= next_left && x <= next_right) {
        float image_x = (x - next_left) / next_width;
        if (direction < 0.0) {
            image_x = 1.0 - image_x;
        }
        vec4 color = texture(next_texture, vec2(image_x, UV.y));
        color.rgb *= mix(0.3, 1.0, s);
        COLOR = color;
    } else {
        COLOR = vec4(0.0, 0.0, 0.0, 0.0);
    }
}