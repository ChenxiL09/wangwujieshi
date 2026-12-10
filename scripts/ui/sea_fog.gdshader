shader_type canvas_item;
render_mode unshaded;

uniform vec2 boat;
uniform vec2 heading;
uniform float light = 0.45;
uniform float ink = 0.0;

void fragment() {
	vec2 at = (UV - boat) * vec2(1.333, 1.0);
	float distance_to_boat = length(at);
	float cone = smoothstep(0.74, 0.98, dot(normalize(at + vec2(0.001)), heading));
	float near = 1.0 - smoothstep(0.038, 0.115, distance_to_boat);
	float visibility = max(near, cone * (1.0 - smoothstep(0.06, light * 0.42, distance_to_boat)));
	float waves = sin(UV.x * 46.0 - TIME * 0.31 + sin(UV.y * 40.0 + TIME * 0.18) * 1.8);
	float opacity = clamp((0.53 + ink + waves * 0.09) * (1.0 - visibility), 0.0, 0.92);
	COLOR = vec4(0.041, 0.097, 0.126, opacity);
}
