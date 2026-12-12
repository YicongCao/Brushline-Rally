shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 paint : source_color;
uniform float roughness_amount = .25;
uniform float gloss = .9;
uniform float metal = .20;
uniform float emissive = 0.0;
uniform bool body_panel = false;
uniform sampler2D grit : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 bend;

void vertex() {
	local = VERTEX;
	vec3 slope = vec3(local.x*.096,local.y*.18,local.z*.045);
	bend = mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*(slope-NORMAL*dot(NORMAL,slope));
}

void fragment() {
	vec3 coat = paint.rgb;
	float dust = 0.0;
	if (body_panel) {
		vec2 uv = vec2(local.x+local.z,local.y);
		float splatter = texture(grit,uv*vec2(1.7,2.6)).r;
		float dirt = texture(grit,uv*vec2(.38,1.6)).g;
		float skirt = 1.0-smoothstep(-.39,.21,local.y+.2*(dirt-.5));
		dust = skirt*(.16+.66*smoothstep(.45,.78,splatter));
		dust += .065*smoothstep(.67,.84,dirt);
		coat = mix(coat*.88,vec3(.158,.105,.061),dust);
		NORMAL = normalize(NORMAL+bend);
	}
	ALBEDO = coat;
	ROUGHNESS = mix(roughness_amount,.85,dust);
	METALLIC = metal*(1.0-dust);
	SPECULAR = .45;
	CLEARCOAT = gloss*(1.0-dust);
	CLEARCOAT_ROUGHNESS = .18+dust*.6;
	EMISSION = paint.rgb*emissive;
}
