shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;

varying vec3 local;
varying vec3 curve;

void vertex() {
	local = VERTEX;
	vec3 slope = vec3(VERTEX.x*.21,VERTEX.y*.27,VERTEX.z*.08);
	curve = mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*(slope-NORMAL*dot(slope,NORMAL));
}

void fragment() {
	NORMAL = normalize(NORMAL+curve);
	float edge = pow(1.0-clamp(dot(VIEW,NORMAL),0.0,1.0),3.0);
	float wire = abs(fract(local.y*18.0)-.5);
	float heater = (1.0-smoothstep(.009,.009+fwidth(local.y)*18.0,wire))*step(.98,local.z);
	ALBEDO = mix(vec3(.012,.027,.032),vec3(.085,.059,.034),heater*.42);
	METALLIC = .15;
	ROUGHNESS = .095;
	SPECULAR = .82;
	CLEARCOAT = .7;
	CLEARCOAT_ROUGHNESS = .11;
	ALPHA = mix(.015,.81+.17*edge,smoothstep(.88,1.45,length(VERTEX)));
}
