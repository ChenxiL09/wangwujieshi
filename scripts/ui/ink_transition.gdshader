shader_type canvas_item;
render_mode unshaded;

uniform float closure : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = abs((UV - vec2(0.5)) * vec2(1.27, 1.0));
	float edge = max(p.x, p.y) + 0.22 * min(p.x, p.y);
	float grain = sin(UV.x * 173.0 + sin(UV.y * 81.0)) * sin(UV.y * 133.0);
	float radius = mix(0.85, -0.12, closure);
	float ink = smoothstep(radius - 0.09, radius + 0.025, edge + grain * 0.015);
	vec3 pigment = mix(vec3(0.046, 0.077, 0.067), vec3(0.106, 0.155, 0.113), grain * 0.24 + 0.28);
	COLOR = vec4(pigment, ink);
}
