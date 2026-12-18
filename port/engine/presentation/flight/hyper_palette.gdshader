shader_type canvas_item;

// Recolorea solo los píxeles amarillos del pelaje (tono en [0.09, 0.19],
// saturación > 0.25) para la forma Hyper. No toca rojos, blancos, piel ni contorno.
uniform vec3 target_tint = vec3(1.0, 1.0, 1.0);
uniform float hue_min = 0.09;
uniform float hue_max = 0.19;
uniform float sat_min = 0.25;
uniform bool active = true;

varying vec4 v_modulate;

vec3 rgb2hsv(vec3 c) {
	float c_max = max(c.r, max(c.g, c.b));
	float c_min = min(c.r, min(c.g, c.b));
	float delta = c_max - c_min;
	float h = 0.0;
	if (delta > 0.00001) {
		if (c_max == c.r) {
			h = mod((c.g - c.b) / delta, 6.0);
		} else if (c_max == c.g) {
			h = (c.b - c.r) / delta + 2.0;
		} else {
			h = (c.r - c.g) / delta + 4.0;
		}
		h /= 6.0;
		if (h < 0.0) {
			h += 1.0;
		}
	}
	float s = (c_max > 0.00001) ? (delta / c_max) : 0.0;
	return vec3(h, s, c_max);
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 out_rgb = tex.rgb;
	if (active && tex.a > 0.0) {
		vec3 hsv = rgb2hsv(tex.rgb);
		if (hsv.x >= hue_min && hsv.x <= hue_max && hsv.y > sat_min) {
			out_rgb = mix(vec3(hsv.z), target_tint * hsv.z, hsv.y);
		}
	}
	COLOR = vec4(out_rgb, tex.a) * v_modulate;
}
