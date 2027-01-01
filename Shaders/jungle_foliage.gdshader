shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Opaque ALPHA_SCISSOR cutout foliage shader (eliminates transparent overdraw on mobile GPUs!)
// Includes wind vertex sway and subtle tropical subsurface backlighting.

uniform vec3 leaf_color : source_color = vec3(0.14, 0.43, 0.16);
uniform vec3 leaf_tip_color : source_color = vec3(0.32, 0.62, 0.20);
uniform float wind_time = 0.0;
uniform float wind_strength = 0.32;
uniform float alpha_scissor : hint_range(0.1, 0.9) = 0.45;
uniform sampler2D leaf_texture : source_color, filter_linear_mipmap;
uniform bool use_texture = false;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height_weight = clamp(VERTEX.y * 0.25, 0.0, 1.0);
	float sway = sin(wind_time * 1.9 + wpos.x * 0.37 + wpos.z * 0.29) * wind_strength * height_weight;
	float flutter = cos(wind_time * 3.4 + wpos.z * 0.8 + VERTEX.x * 1.7) * (wind_strength * 0.35) * height_weight;
	VERTEX.x += sway;
	VERTEX.z += flutter;
}

void fragment() {
	float alpha = 1.0;
	vec3 col = mix(leaf_color, leaf_tip_color, clamp(UV.y, 0.0, 1.0));
	if (use_texture) {
		vec4 tex = texture(leaf_texture, UV);
		col *= tex.rgb;
		alpha = tex.a;
	} else {
		// Procedural palm frond cutout mask so foliage reads rich even without external textures
		float mid = abs(UV.x - 0.5);
		float taper = 1.0 - abs(UV.y - 0.5) * 1.8;
		float serrated = 0.08 * sin(UV.y * 28.0);
		alpha = step(mid, max(0.08, taper * 0.46 + serrated));
	}
	ALBEDO = col;
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ROUGHNESS = 0.68;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.28, 0.46, 0.14);
}
