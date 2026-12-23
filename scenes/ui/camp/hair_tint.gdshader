shader_type spatial;
// Recolours the dark voxels of a head (its hair) and keeps the skin.

uniform sampler2D skin : source_color, filter_nearest;
uniform vec3 hair : source_color;

void fragment() {
	vec3 texel = texture(skin, UV).rgb;
	float light = dot(texel, vec3(0.3, 0.6, 0.1));
	float is_hair = 1.0 - smoothstep(0.09, 0.13, light);
	ALBEDO = mix(texel, hair * (0.55 + light * 7.0), is_hair);
	ROUGHNESS = 1.0;
}
