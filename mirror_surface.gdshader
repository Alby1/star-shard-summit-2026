shader_type spatial;
render_mode cull_disabled, unshaded;

uniform sampler2D reflection_texture : source_color, filter_linear;

void fragment() {
	vec2 mirror_uv = UV;
	if (!FRONT_FACING) {
		mirror_uv.x = 1.0 - mirror_uv.x;
	}
	ALBEDO = texture(reflection_texture, mirror_uv).rgb;
}
