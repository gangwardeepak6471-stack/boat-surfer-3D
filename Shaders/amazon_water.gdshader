shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Mobile-optimized Gerstner wave water shader (Ultra / High / Medium tiers)
// Features: multi-layer Gerstner displacement, animated wave normals, Fresnel sky/jungle reflection,
// depth-based muddy emerald -> deep teal absorption, shoreline foam, and boat wake trail ring.

uniform float wave_time = 0.0;
uniform float wave_amplitude = 0.55;
uniform float wave_choppiness = 0.35;
uniform float current_speed = 3.2;
uniform vec2 wind_dir = vec2(0.35, 0.94);

uniform vec3 shallow_color : source_color = vec3(0.11, 0.44, 0.28);
uniform vec3 deep_color : source_color = vec3(0.02, 0.16, 0.21);
uniform vec3 foam_color : source_color = vec3(0.88, 0.98, 0.96);
uniform vec3 sky_reflect_color : source_color = vec3(0.45, 0.72, 0.80);
uniform vec3 sun_dir = vec3(-0.35, 0.68, -0.64);
uniform vec3 sun_color : source_color = vec3(1.0, 0.90, 0.68);
uniform vec3 boat_world_pos = vec3(0.0, 0.0, 0.0);
uniform float river_half_width = 18.0;
uniform float rain_intensity = 0.0;
uniform float depth_fade_distance = 4.5;
uniform float roughness_base : hint_range(0.02, 0.5) = 0.06;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;

varying vec3 v_world_pos;
varying float v_crest;
varying float v_edge_dist;

vec3 gerstner_wave(vec2 pos, vec2 dir, float steep, float wl, float spd, float t, inout vec3 tangent, inout vec3 binormal) {
	float k = 6.2831853 / wl;
	float c = sqrt(9.81 / k) * spd;
	vec2 d = normalize(dir);
	float f = k * (dot(d, pos) - c * t);
	float a = (steep / k) * wave_amplitude;
	tangent += vec3(
		-d.x * d.x * (steep * sin(f)),
		d.x * (steep * cos(f)),
		-d.x * d.y * (steep * sin(f))
	) * wave_amplitude;
	binormal += vec3(
		-d.x * d.y * (steep * sin(f)),
		d.y * (steep * cos(f)),
		-d.y * d.y * (steep * sin(f))
	) * wave_amplitude;
	return vec3(d.x * (a * cos(f)), a * sin(f), d.y * (a * cos(f)));
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, 1.0);
	vec3 disp = vec3(0.0);

	disp += gerstner_wave(wpos.xz, vec2(0.18, 0.98), 0.24 * wave_choppiness + 0.14, 15.0, 1.05, wave_time, tangent, binormal);
	disp += gerstner_wave(wpos.xz, vec2(-0.62, 0.78), 0.18 * wave_choppiness + 0.10, 9.2, 1.25, wave_time, tangent, binormal);
	disp += gerstner_wave(wpos.xz, vec2(0.75, 0.66), 0.14 * wave_choppiness + 0.06, 5.4, 1.45, wave_time, tangent, binormal);
	disp += gerstner_wave(wpos.xz, vec2(-0.35, -0.94), 0.10 * wave_choppiness + 0.04, 3.3, 1.65, wave_time, tangent, binormal);

	VERTEX.xyz += disp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_crest = clamp(disp.y * 1.4 + 0.25, 0.0, 1.0);
	v_edge_dist = max(0.0, river_half_width - abs(v_world_pos.x));

	vec3 wn = normalize(cross(binormal, tangent));
	NORMAL = normalize(mat3(MODEL_MATRIX) * wn);
}

void fragment() {
	vec2 flow_uv = v_world_pos.xz * 0.18 - vec2(0.0, wave_time * current_speed * 0.08);
	vec2 flow_uv2 = v_world_pos.xz * 0.42 + vec2(wave_time * 0.07, -wave_time * current_speed * 0.14);

	float n1 = value_noise(flow_uv);
	float n2 = value_noise(flow_uv2);
	float detail_dx = value_noise(flow_uv + vec2(0.15, 0.0)) - n1;
	float detail_dz = value_noise(flow_uv + vec2(0.0, 0.15)) - n1;

	// Rain ripple rings during storm weather
	float rain_rip = 0.0;
	if (rain_intensity > 0.05) {
		vec2 rp = v_world_pos.xz * 1.6;
		float cell = hash21(floor(rp));
		vec2 local = fract(rp) - 0.5;
		float phase = fract(wave_time * 1.8 + cell);
		float ring = abs(length(local) - phase * 0.48);
		rain_rip = smoothstep(0.06, 0.0, ring) * (1.0 - phase) * rain_intensity;
	}

	vec3 view_dir = normalize(VIEW);
	vec3 norm = normalize(NORMAL + vec3(detail_dx * 0.55 + rain_rip * 0.4, 0.0, detail_dz * 0.55 + rain_rip * 0.4));
	float fresnel = pow(1.0 - clamp(dot(norm, view_dir), 0.0, 1.0), 4.0);

	// Depth-based absorption (muddy emerald edges -> deep teal river center)
	float raw_depth = texture(depth_texture, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 view_pos_bg = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_pos_bg.xyz /= max(view_pos_bg.w, 0.0001);
	float water_depth = max(0.0, -view_pos_bg.z + VERTEX.z);
	float depth_fac = clamp(water_depth / max(depth_fade_distance, 0.5), 0.0, 1.0);

	float shore_fac = clamp(1.0 - v_edge_dist / 5.5, 0.0, 1.0);
	vec3 body_col = mix(shallow_color, deep_color, clamp(depth_fac * 0.78 + (1.0 - shore_fac) * 0.35, 0.0, 1.0));

	// Subtle caustics shimmer near surface
	float caustics = smoothstep(0.55, 0.92, n1 * 0.55 + n2 * 0.45) * (1.0 - depth_fac * 0.7);
	body_col += shallow_color * caustics * 0.28;

	// Dynamic boat wake foam V-pattern behind boat_world_pos
	vec2 rel_b = v_world_pos.xz - boat_world_pos.xz;
	float behind = clamp(rel_b.y / 18.0, 0.0, 1.0);
	float wake_width = 1.15 + rel_b.y * 0.24;
	float wake_band = smoothstep(0.95, 0.15, abs(abs(rel_b.x) - wake_width)) * step(0.0, rel_b.y) * (1.0 - behind);
	float center_prop = smoothstep(1.3, 0.0, abs(rel_b.x)) * step(0.0, rel_b.y) * (1.0 - clamp(rel_b.y / 11.0, 0.0, 1.0));
	float boat_wake = clamp((wake_band * 0.75 + center_prop * 0.85) * (0.65 + 0.35 * n2), 0.0, 1.0);

	// Shoreline & crest foam
	float shore_foam = smoothstep(0.45, 0.0, v_edge_dist / 2.2) * (0.55 + 0.45 * n1);
	float depth_foam = smoothstep(0.48, 0.02, water_depth) * (0.5 + 0.5 * n2);
	float crest_foam = smoothstep(0.68, 0.96, v_crest) * (0.4 + 0.6 * n1) * wave_choppiness;
	float foam = clamp(max(max(shore_foam, depth_foam * 0.6), max(crest_foam, boat_wake)) + rain_rip * 0.25, 0.0, 1.0);

	// Sky reflection + sun specular glint
	vec3 col = mix(body_col, sky_reflect_color, clamp(fresnel * 0.72 + 0.08, 0.0, 0.82));
	vec3 half_v = normalize(normalize(sun_dir) + view_dir);
	float spec = pow(max(dot(norm, half_v), 0.0), 160.0);
	col += sun_color * spec * 1.15;
	col = mix(col, foam_color, foam * 0.86);

	ALBEDO = col;
	ROUGHNESS = mix(roughness_base, 0.62, foam * 0.75);
	METALLIC = mix(0.08, 0.0, foam);
	SPECULAR = 0.72;
	NORMAL = norm;
}
