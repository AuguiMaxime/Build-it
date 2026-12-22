shader_type canvas_item;
// Fond derrière la carte : une mer calme en dégradé, avec de lentes ondulations.

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 top_color : source_color = vec4(0.16, 0.42, 0.52, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.26, 0.60, 0.66, 1.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = mix(top_color.rgb, bottom_color.rgb, uv.y);
	vec2 p = FRAGCOORD.xy / vec2(900.0, 300.0);
	float w = texture(noise_tex, p + vec2(TIME * 0.006, 0.0)).r * 0.6
			+ texture(noise_tex, p * 2.3 - vec2(TIME * 0.01, 0.0)).r * 0.4;
	col += vec3(0.05, 0.08, 0.08) * smoothstep(0.6, 0.72, w);
	col -= vec3(0.02, 0.03, 0.03) * smoothstep(0.45, 0.3, w);
	COLOR = vec4(col, 1.0);
}
