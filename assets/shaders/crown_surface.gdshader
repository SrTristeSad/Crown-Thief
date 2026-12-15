shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform int surface_kind = 0;
uniform vec4 surface_color : source_color = vec4(0.34, 0.40, 0.27, 1.0);
uniform vec4 shore_color : source_color = vec4(0.53, 0.48, 0.34, 1.0);
uniform vec2 surface_size = vec2(8.0);
uniform bool radial = false;

void fragment() {
	vec2 centered = UV * 2.0 - vec2(1.0);
	vec2 p = (UV - vec2(0.5)) * surface_size;
	float shape = radial ? length(centered) : max(abs(centered.x), abs(centered.y));
	float edge = 1.0 - shape;
	float ripple_edge = 0.018 * sin(p.x * 1.4 + p.y * 0.7) + 0.012 * sin(p.y * 2.2 - p.x * 0.6);
	float fade = smoothstep(0.035, 0.18, edge + ripple_edge);
	float mottling = 1.0 + 0.035 * sin(p.x * 1.3 + p.y * 0.8) + 0.025 * sin(p.y * 2.0);
	vec3 col = surface_color.rgb * mottling;
	float opacity = 0.63;
	float rough = 1.0;
	vec3 glow = vec3(0.0);

	if (surface_kind == 1) {
		// A compacted center and worn edges, contained in the existing patch.
		float center = smoothstep(0.16, 0.42, edge + ripple_edge);
		col = mix(surface_color.rgb * 0.72, surface_color.rgb * 1.12, center) * mottling;
		opacity = 0.81;
	} else if (surface_kind == 2) {
		// Bank, shallow rim and deeper water; animation is strictly visual.
		float depth = smoothstep(0.16, 0.39, edge + ripple_edge);
		vec3 water = mix(surface_color.rgb * 1.23, surface_color.rgb * 0.76, depth);
		float wave = sin(p.x * 1.9 + p.y * 1.1 + TIME * 0.85 + 0.42 * sin(p.y * 1.7));
		float wave2 = sin(p.y * 2.5 - p.x * 0.85 - TIME * 0.56);
		water *= 1.0 + 0.055 * wave + 0.035 * wave2;
		float wet = smoothstep(0.10, 0.25, edge + ripple_edge);
		col = mix(shore_color.rgb, water, wet);
		float shore_line = smoothstep(0.23, 0.26, edge) - smoothstep(0.27, 0.31, edge);
		col += vec3(0.035, 0.045, 0.046) * shore_line;
		rough = mix(0.94, 0.29, wet);
		opacity = 0.96;
	} else if (surface_kind == 3) {
		float molten = smoothstep(0.14, 0.30, edge + ripple_edge);
		float flow = 0.5 + 0.5 * sin(p.x * 1.7 + p.y * 1.4 + TIME * 0.55);
		vec3 hot = mix(surface_color.rgb * 0.72, surface_color.rgb * 1.25, flow);
		col = mix(vec3(0.085, 0.052, 0.036), hot, molten);
		glow = hot * molten * 0.55;
		rough = 0.78;
		opacity = 1.0;
	} else if (surface_kind == 4) {
		opacity = 0.94;
		rough = 0.80;
	}
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = rough;
	EMISSION = glow;
	ALPHA = fade * opacity * surface_color.a;
}
