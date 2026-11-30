shader_type canvas_item;

uniform vec2 quad_size = vec2(112.0);
uniform float pad_scale = 1.35;
uniform vec2 travel_px = vec2(0.0);
uniform float time_sec = 0.0;
uniform float breath_amp = 0.022;
uniform float breath_freq = 2.4;
uniform float lean_x = 0.0;
uniform float squash_y = 0.0;
uniform vec2 chest_center = vec2(0.23, 0.52);
uniform vec2 tail_root = vec2(0.47, 0.61);
uniform vec2 tail_tip = vec2(0.82, 0.29);
uniform float tail_radius = 0.40;
uniform float tail_angle = 0.0;
uniform float tail_wave_amp = 0.14;
uniform float tail_wave_freq = 3.2;
uniform vec4 flash_color : source_color = vec4(1.0, 0.22, 0.12, 1.0);
uniform float flash_amount = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.65, 0.2, 1.0);
uniform float rim_amount = 0.0;
varying vec4 canvas_tint;

void vertex() {
	canvas_tint = COLOR;
	// Expand only the draw quad. DuelView's layout, pivot and projectile origin stay fixed.
	VERTEX = (VERTEX - quad_size * 0.5) * pad_scale + quad_size * 0.5 + travel_px;
}

void fragment() {
	vec2 foot = vec2(0.5, 0.94);
	vec2 p = (UV - 0.5) * pad_scale + 0.5 - foot;
	float sy = max(0.55, 1.0 + squash_y);
	p.y /= sy;
	float h = clamp(-p.y / 0.88, 0.0, 1.25);
	p.x *= sqrt(sy);
	p.x -= lean_x * h * h;
	float breath = sin(time_sec * breath_freq);
	vec2 chest = p + foot - chest_center;
	p -= chest * exp(-dot(chest, chest) * 18.0) * breath_amp * (0.5 + 0.5 * breath);
	p.y += breath * breath_amp * 0.35 * smoothstep(0.25, 0.85, h);

	vec2 uv = p + foot;
	vec2 axis = tail_tip - tail_root;
	float len = max(0.05, length(axis));
	vec2 dir = axis / len;
	vec2 rel = uv - tail_root;
	float along = clamp(dot(rel, dir) / len, 0.0, 1.3);
	float distance_to_axis = length(rel - dir * along * len);
	float mask = (1.0 - smoothstep(tail_radius * 0.35, tail_radius, distance_to_axis)) * smoothstep(0.0, 0.22, along);
	float wave = sin(time_sec * tail_wave_freq - along * 2.8) * tail_wave_amp;
	float a = -(tail_angle + wave) * along * mask;
	float s = sin(a);
	float c = cos(a);
	uv = tail_root + vec2(rel.x*c - rel.y*s, rel.x*s + rel.y*c);
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		COLOR = vec4(0.0);
	} else {
		vec4 tex = texture(TEXTURE, uv);
		if (rim_amount > 0.01 && tex.a > 0.1) {
			vec2 px = TEXTURE_PIXEL_SIZE * 2.0;
			float neighbors = texture(TEXTURE, uv + vec2(px.x, 0.0)).a + texture(TEXTURE, uv - vec2(px.x, 0.0)).a
				+ texture(TEXTURE, uv + vec2(0.0, px.y)).a + texture(TEXTURE, uv - vec2(0.0, px.y)).a;
			float edge = clamp((4.0 * tex.a - neighbors) * 1.5, 0.0, 1.0);
			tex.rgb = mix(tex.rgb, rim_color.rgb, edge * rim_amount);
		}
		tex.rgb = mix(tex.rgb, flash_color.rgb, flash_amount);
		COLOR = tex * canvas_tint;
	}
}
