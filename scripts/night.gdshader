shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 size_px;
// xy = car centre or lamp, z = signed beam length (zero for a lamp), w = half-length.
uniform vec4 lights[16];
uniform int count;

void fragment() {
	vec2 pixel = floor(UV * size_px / 2.0) * 2.0 + 1.0;
	vec3 scene_rgb = textureLod(scene, SCREEN_UV, 0.0).rgb;
	vec3 light = vec3(0.13, 0.17, 0.30);
	vec3 glow = vec3(0.0);
	for (int i = 0; i < count; i++) {
		vec4 source = lights[i];
		vec2 d = pixel - source.xy;
		if (source.z == 0.0) {
			float r = length(d);
			float falloff = 1.0 - smoothstep(0.0, 115.0, r);
			light += vec3(1.38, 0.94, 0.46) * falloff;
			glow += vec3(1.0, 0.67, 0.24) * (0.13 * falloff + 0.55 * (1.0 - smoothstep(1.0, 18.0, r)));
		} else {
			float forward = -sign(source.z) * d.y;
			float ahead = forward - source.w;
			float range_px = abs(source.z);
			if (ahead < range_px && forward > -source.w - 24.0) {
				float lateral = abs(d.x);
				float bulb = abs(lateral - 8.0);
				float width = max(4.0, 6.0 + ahead * 0.44);
				float beam = (1.0 - smoothstep(width * 0.45, width, bulb))
						* (1.0 - smoothstep(0.16, 1.0, ahead / range_px))
						* smoothstep(-3.0, 5.0, ahead);
				vec3 tint = source.z < 0.0 ? vec3(1.00, 0.79, 0.53) : vec3(0.76, 0.92, 1.0);
				light += tint * beam * 1.35;
				glow += tint * (0.11 * beam + 0.88 * (1.0 - smoothstep(1.5, 10.0, length(vec2(bulb, ahead)))));
				float body = (1.0 - smoothstep(13.0, 19.0, lateral)) * (1.0 - smoothstep(source.w, source.w + 5.0, abs(forward)));
				light = max(light, vec3(0.72, 0.74, 0.88) * body);
				glow += vec3(0.95, 0.06, 0.13) * (1.0 - smoothstep(1.0, 8.0, length(vec2(bulb, forward + source.w - 3.0))));
			}
		}
	}
	COLOR = vec4(scene_rgb * min(light, vec3(1.7)) + glow, 1.0);
}
