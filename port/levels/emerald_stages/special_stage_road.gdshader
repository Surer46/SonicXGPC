shader_type canvas_item;

uniform sampler2D road_tex : filter_nearest;
uniform sampler2D mode7_tex : filter_nearest;
uniform vec2 view_size = vec2(427.0, 240.0);
uniform vec2 origin = vec2(53.5, 8.0);
uniform float is_top = 0.0;
uniform float horizon_y = 140.0;
uniform float outer_base_hw = 6.5;
uniform float outer_slope = 2.48;
uniform float inner_slope = 2.02;
uniform float road_scroll = 0.0;
uniform float mode7_line_center = 160.5;
uniform float mode7_line_hw = 48.5;
uniform float mode7_v_scale = 2200.0;
uniform float road_alpha = 0.609375;
uniform float mode7_alpha = 1.0;
uniform float warn_alpha = 0.0;
uniform vec3 warn_color = vec3(0.9725, 0.9882, 0.9725);

void fragment() {
	vec2 screen_px = floor(UV * view_size);
	float wx = screen_px.x - origin.x;
	float wy = screen_px.y - origin.y;
	float dy = mix(wy - horizon_y, horizon_y - wy, is_top);

	if (dy < 0.0) {
		COLOR = vec4(0.0);
	} else {
		float outer_hw = outer_base_hw + outer_slope * dy;
		float dx = abs(wx - 160.0);
		if (dx > outer_hw) {
			COLOR = vec4(0.0);
		} else {
			float row_y = clamp(mix(dy, 99.0 - dy, is_top), 0.0, 99.0);
			float ty = (floor(row_y) + 0.5) / 100.0;
			vec3 base_col = texture(road_tex, vec2(0.5, ty)).rgb;

			float inner_hw = outer_base_hw + inner_slope * dy;
			if (dx > inner_hw) {
				float ref_row = mix(50.5, 49.5, is_top) / 100.0;
				vec3 ref_mid = max(texture(road_tex, vec2(0.5, ref_row)).rgb, vec3(0.02));
				vec3 ref_edge = texture(road_tex, vec2(48.5 / 336.0, ref_row)).rgb;
				base_col = clamp(base_col * (ref_edge / ref_mid), vec3(0.0), vec3(1.0));
			}

			vec4 out_col = vec4(base_col, clamp(road_alpha, 0.0, 1.0));

			float dy_safe = max(dy, 1.0);
			// El último píxel de la pista cae siempre dentro de la línea amarilla.
			float u_m7 = mode7_line_center + clamp((wx - 160.0) / outer_hw, -1.0, 0.99) * mode7_line_hw;
			if (mode7_alpha > 0.0) {
				float v_m7 = mod(road_scroll + (mode7_v_scale / dy_safe), 200.0);
				vec2 m7_uv = vec2((floor(u_m7) + 0.5) / 320.0, (floor(v_m7) + 0.5) / 200.0);
				vec4 m7 = texture(mode7_tex, m7_uv);
				float ma = m7.a * clamp(mode7_alpha, 0.0, 1.0);
				float a_out = ma + out_col.a * (1.0 - ma);
				if (a_out > 0.0) {
					out_col.rgb = (m7.rgb * ma + out_col.rgb * out_col.a * (1.0 - ma)) / a_out;
					out_col.a = a_out;
				}
			}

			if (warn_alpha > 0.0) {
				float wa = clamp(warn_alpha, 0.0, 1.0);
				float a_out = wa + out_col.a * (1.0 - wa);
				if (a_out > 0.0) {
					out_col.rgb = (warn_color * wa + out_col.rgb * out_col.a * (1.0 - wa)) / a_out;
					out_col.a = a_out;
				}
			}

			COLOR = out_col;
		}
	}
}
