shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Vibrant Battery-Saver / Low-tier & GLES3 water shader with seamless normal sparkle & foam.

uniform float wave_time = 0.0;
uniform float wave_amplitude = 0.42;
uniform float current_speed = 3.0;
uniform vec3 shallow_color : source_color = vec3(0.07, 0.58, 0.48);
uniform vec3 deep_color : source_color = vec3(0.02, 0.28, 0.34);
uniform vec3 foam_color : source_color = vec3(0.90, 0.99, 1.0);
uniform vec3 sky_reflect_color : source_color = vec3(0.32, 0.72, 0.96);
uniform sampler2D normal_map_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying float v_crest;
varying float v_bank_u;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = sin(wpos.z * 0.38 - wave_time * 2.1 + wpos.x * 0.22) * 0.55
		+ cos(wpos.x * 0.58 + wave_time * 1.6) * 0.45;
	VERTEX.y += h * wave_amplitude;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_crest = clamp(h * 0.5 + 0.5, 0.0, 1.0);
	v_bank_u = abs(UV.x * 2.0 - 1.0);
}

void fragment() {
	vec2 uv = v_world_pos.xz * 0.11 + vec2(0.0, -wave_time * current_speed * 0.06);
	vec3 n = texture(normal_map_a, uv).rgb * 2.0 - 1.0;
	float foam_lace = texture(foam_tex, v_world_pos.xz * 0.16 + vec2(0.0, -wave_time * 0.22)).a;
	vec3 norm = normalize(NORMAL + vec3(n.x * 0.42, 0.0, n.y * 0.42));
	float fresnel = pow(1.0 - clamp(dot(norm, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_color, shallow_color, smoothstep(0.35, 0.96, v_bank_u) * 0.8 + v_crest * 0.18);
	col = mix(col, sky_reflect_color, fresnel * 0.46);
	float foam = smoothstep(0.76, 0.98, v_bank_u) * (0.5 + 0.7 * foam_lace);
	col = mix(col, foam_color, clamp(foam, 0.0, 1.0) * 0.85);
	ALBEDO = col;
	ROUGHNESS = 0.14;
	METALLIC = 0.04;
	NORMAL = norm;
}
