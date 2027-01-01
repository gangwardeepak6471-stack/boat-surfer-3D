shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Ultra-lightweight Battery Saver / Low-Tier & GLES3 fallback water shader.
// Zero depth/screen texture reads to minimize GPU bandwidth on budget Android devices.

uniform float wave_time = 0.0;
uniform float wave_amplitude = 0.45;
uniform float current_speed = 3.0;
uniform vec3 shallow_color : source_color = vec3(0.11, 0.46, 0.30);
uniform vec3 deep_color : source_color = vec3(0.03, 0.20, 0.24);
uniform vec3 foam_color : source_color = vec3(0.86, 0.96, 0.94);
uniform vec3 sky_reflect_color : source_color = vec3(0.42, 0.68, 0.74);
uniform float river_half_width = 18.0;

varying vec3 v_world_pos;
varying float v_crest;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = sin(wpos.z * 0.42 - wave_time * 2.1 + wpos.x * 0.2) * 0.55
		+ cos(wpos.x * 0.65 + wave_time * 1.6) * 0.45;
	VERTEX.y += h * wave_amplitude;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_crest = clamp(h * 0.5 + 0.5, 0.0, 1.0);
}

void fragment() {
	float edge = clamp(abs(v_world_pos.x) / max(river_half_width, 1.0), 0.0, 1.0);
	float stripe = sin(v_world_pos.z * 0.55 - wave_time * current_speed) * 0.5 + 0.5;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_color, shallow_color, edge * 0.75 + v_crest * 0.15);
	col = mix(col, sky_reflect_color, fresnel * 0.45);
	float foam = smoothstep(0.82, 0.98, edge + stripe * 0.08);
	col = mix(col, foam_color, foam * 0.7);
	ALBEDO = col;
	ROUGHNESS = 0.18;
	METALLIC = 0.0;
}
