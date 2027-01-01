shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Low-tier / Battery Saver realistic olive-emerald Amazon water (no neon cyan!).

uniform float wave_time = 0.0;
uniform float wave_amplitude = 0.38;
uniform float current_speed = 3.0;
uniform vec3 shallow_color : source_color = vec3(0.075, 0.16, 0.09);
uniform vec3 deep_color : source_color = vec3(0.03, 0.09, 0.05);
uniform vec3 bank_mud_color : source_color = vec3(0.14, 0.11, 0.06);
uniform vec3 canopy_reflect_color : source_color = vec3(0.025, 0.065, 0.03);
uniform vec3 foam_color : source_color = vec3(0.92, 0.96, 0.95);
uniform vec3 sky_reflect_color : source_color = vec3(0.42, 0.62, 0.80);
uniform sampler2D normal_map_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying float v_bank_u;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = sin(wpos.z * 0.34 - wave_time * 1.8 + wpos.x * 0.20) * 0.55
		+ cos(wpos.x * 0.52 + wave_time * 1.4) * 0.45;
	VERTEX.y += h * wave_amplitude;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_bank_u = abs(UV.x * 2.0 - 1.0);
}

void fragment() {
	vec2 uv = v_world_pos.xz * 0.08 + vec2(0.0, -wave_time * current_speed * 0.03);
	vec3 n = texture(normal_map_a, uv).rgb * 2.0 - 1.0;
	float foam_lace = texture(foam_tex, v_world_pos.xz * 0.14 + vec2(0.0, -wave_time * 0.12)).a;
	vec3 norm = normalize(NORMAL + vec3(n.x * 0.22, 0.0, n.y * 0.22));
	float fresnel = clamp(0.06 + 0.64 * pow(1.0 - clamp(dot(norm, VIEW), 0.0, 1.0), 3.4), 0.0, 0.72);

	vec3 body = mix(deep_color, shallow_color, smoothstep(0.32, 0.86, v_bank_u));
	body = mix(body, bank_mud_color, smoothstep(0.84, 0.99, v_bank_u) * 0.62);
	vec3 refl = mix(sky_reflect_color * 0.70, canopy_reflect_color, smoothstep(0.34, 0.90, v_bank_u) * 0.88);
	vec3 col = mix(body, refl, fresnel);
	float foam = smoothstep(0.91, 0.99, v_bank_u) * (0.24 + 0.48 * foam_lace);
	col = mix(col, foam_color, clamp(foam, 0.0, 1.0) * 0.76);

	ALBEDO = col;
	ROUGHNESS = 0.08;
	METALLIC = 0.01;
	NORMAL = norm;
}
