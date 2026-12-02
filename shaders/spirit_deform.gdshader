shader_type canvas_item;

uniform vec2 quad_size = vec2(112.0);
uniform float pad_scale = 1.35;
uniform vec2 travel_px = vec2(0.0);
uniform float time_sec = 0.0;
// Optional normalized ellipses (center.xy, radius.zw). Zero radii leave the stock mapping alone.
uniform float deform_strength = 1.0;
uniform vec4 deform_region = vec4(0.0);
uniform vec4 protect_region = vec4(0.0);
uniform vec4 protect_region_2 = vec4(0.0);
uniform vec2 foot_uv = vec2(0.5, 0.94);
uniform bool tail_enabled = true;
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
// Optional wing segments store root.xy and tip.zw in the source portrait UV.
uniform vec4 wing_left = vec4(0.0);
uniform vec4 wing_right = vec4(0.0);
uniform vec2 wing_width = vec2(0.0);
uniform float wing_angle = 0.0;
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

float ellipse_weight(vec2 p, vec4 region) {
	vec2 local = (p - region.xy) / region.zw;
	return 1.0 - smoothstep(0.62, 1.0, length(local));
}

vec2 deform_uv(vec2 original) {
	vec2 p = original - foot_uv;
	float sy = max(0.55, 1.0 + squash_y);
	p.y /= sy;
	float h = clamp(-p.y / 0.88, 0.0, 1.25);
	p.x *= sqrt(sy);
	p.x -= lean_x * h * h;
	float breath = sin(time_sec * breath_freq);
	vec2 chest = p + foot_uv - chest_center;
	p -= chest * exp(-dot(chest, chest) * 18.0) * breath_amp * (0.5 + 0.5 * breath);
	p.y += breath * breath_amp * 0.35 * smoothstep(0.25, 0.85, h);

	vec2 uv = p + foot_uv;
	if (tail_enabled) {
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
	}
	return uv;
}

vec2 wing_shift(vec2 original, vec4 wing, float width, vec2 rotation) {
	if (width <= 0.0) {
		return vec2(0.0);
	}
	vec2 span = wing.zw - wing.xy;
	vec2 rel = original - wing.xy;
	float along = dot(rel, span) / max(dot(span, span), 0.001);
	float distance_to_span = length(rel - span * clamp(along, 0.0, 1.25));
	float weight = smoothstep(0.08, 0.69, along)
		* (1.0 - smoothstep(width * 0.60, width, distance_to_span));
	// Inverse rotation. The two sides hinge in opposite directions around their roots.
	float sine = -sign(span.x) * rotation.x;
	float cosine = rotation.y;
	vec2 rotated = vec2(cosine * rel.x - sine * rel.y, sine * rel.x + cosine * rel.y);
	return (rotated - rel) * weight;
}

void fragment() {
	vec2 original = (UV - 0.5) * pad_scale + 0.5;
	float weight = deform_strength;
	if (deform_region.z > 0.0 && deform_region.w > 0.0) {
		weight *= ellipse_weight(original, deform_region);
	}
	float unprotected = 1.0;
	if (protect_region.z > 0.0 && protect_region.w > 0.0) {
		float exposed = 1.0 - ellipse_weight(original, protect_region);
		weight *= exposed;
		unprotected *= exposed;
	}
	if (protect_region_2.z > 0.0 && protect_region_2.w > 0.0) {
		float exposed = 1.0 - ellipse_weight(original, protect_region_2);
		weight *= exposed;
		unprotected *= exposed;
	}
	vec2 uv = original;
	if (weight >= 1.0) {
		uv = deform_uv(original);
	} else if (weight > 0.0) {
		uv = mix(original, deform_uv(original), weight);
	}

	if (abs(wing_angle) > 0.0001 && unprotected > 0.0) {
		vec2 rotation = vec2(sin(wing_angle), cos(wing_angle));
		uv += unprotected * (wing_shift(original, wing_left, wing_width.x, rotation)
			+ wing_shift(original, wing_right, wing_width.y, rotation));
	}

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
