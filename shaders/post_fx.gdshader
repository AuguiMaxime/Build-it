shader_type canvas_item;
// Étalonnage de l'image du monde (sous l'interface) : palette commune, ombres
// légèrement bleutées, lumières chaudes, vignette et léger flou « maquette »
// (tilt-shift) en haut et en bas de l'écran.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float saturation = 1.05;
uniform float contrast = 1.05;
uniform float tilt_shift = 2.2; // rayon du flou en pixels, aux bords
uniform float vignette = 0.22;

void fragment() {
	vec2 uv = SCREEN_UV;
	float d = abs(uv.y - 0.55) * 2.0;
	float r = smoothstep(0.62, 1.05, d) * tilt_shift;
	vec3 col = texture(screen_tex, uv).rgb;
	if (r > 0.05) {
		vec2 px = SCREEN_PIXEL_SIZE * r;
		vec3 acc = col * 2.0;
		acc += texture(screen_tex, uv + vec2(px.x, 0.0)).rgb;
		acc += texture(screen_tex, uv - vec2(px.x, 0.0)).rgb;
		acc += texture(screen_tex, uv + vec2(0.0, px.y)).rgb;
		acc += texture(screen_tex, uv - vec2(0.0, px.y)).rgb;
		acc += texture(screen_tex, uv + px * 0.7).rgb;
		acc += texture(screen_tex, uv - px * 0.7).rgb;
		acc += texture(screen_tex, uv + vec2(px.x, -px.y) * 0.7).rgb;
		acc += texture(screen_tex, uv + vec2(-px.x, px.y) * 0.7).rgb;
		col = acc / 10.0;
	}
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	// Saturation, en épargnant les couleurs déjà très vives
	float s = max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b));
	col = mix(vec3(l), col, mix(saturation, 0.92, smoothstep(0.55, 0.9, s)));
	// Split-toning : ombres froides, lumières chaudes
	vec3 cool = vec3(0.94, 0.97, 1.06);
	vec3 warm = vec3(1.05, 1.0, 0.92);
	col *= mix(cool, warm, smoothstep(0.15, 0.85, l));
	// Contraste doux, et on relève un peu les tons moyens
	col = (col - 0.5) * contrast + 0.53;
	// Vignette
	vec2 v = (uv - 0.5) * vec2(1.0, 1.25);
	col *= 1.0 - vignette * smoothstep(0.4, 0.95, length(v));
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
