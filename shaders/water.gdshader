shader_type spatial;
// Океан: волны считаются в мировых координатах, поэтому плоскость воды
// может ездить вслед за самолётом, а волны остаются на месте.

uniform vec4 deep_color : source_color = vec4(0.02, 0.16, 0.3, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.06, 0.45, 0.55, 1.0);
uniform vec4 foam_color : source_color = vec4(0.9, 0.95, 1.0, 1.0);
uniform float amplitude = 1.6;
uniform float choppy = 1.0;

varying vec3 world_pos;
varying float wave_h;

float wave_height(vec2 p, float t) {
	float h = 0.0;
	h += 0.6 * sin(dot(p, vec2(0.8, 0.6)) * 0.03 + t * 0.9);
	h += 0.4 * sin(dot(p, vec2(-0.4, 0.9)) * 0.05 + t * 1.3);
	h += 0.25 * sin(dot(p, vec2(0.2, -1.0)) * 0.09 + t * 1.7) * choppy;
	h += 0.12 * sin(dot(p, vec2(-0.9, -0.3)) * 0.17 + t * 2.3) * choppy;
	return h * amplitude;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	float h = wave_height(w.xz, t);
	VERTEX.y += h;
	float e = 3.0;
	float hx = wave_height(w.xz + vec2(e, 0.0), t);
	float hz = wave_height(w.xz + vec2(0.0, e), t);
	NORMAL = normalize(vec3(h - hx, e, h - hz));
	world_pos = w;
	wave_h = h;
}

void fragment() {
	vec2 p = world_pos.xz;
	float t = TIME;
	vec3 dn = vec3(
		sin(p.x * 0.35 + t * 2.0) * 0.07 + sin((p.x + p.y) * 0.6 - t * 2.5) * 0.05 * choppy,
		0.0,
		cos(p.y * 0.4 + t * 1.7) * 0.07 + sin((p.x - p.y) * 0.7 + t * 3.0) * 0.05 * choppy);
	vec3 n = normalize(NORMAL + (VIEW_MATRIX * vec4(dn, 0.0)).xyz);
	NORMAL = n;
	float fres = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, clamp(0.25 + wave_h * 0.08, 0.0, 1.0));
	float foam = smoothstep(amplitude * 0.9, amplitude * 1.3, wave_h);
	col = mix(col, foam_color.rgb, foam * 0.5);
	ALBEDO = col;
	ROUGHNESS = 0.06 + fres * 0.1;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
