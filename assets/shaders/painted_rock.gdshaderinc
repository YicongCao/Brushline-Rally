uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rock_scale = .13;
uniform float rock_strength = .80;

vec3 projection_weights(vec3 normal) {
	vec3 weights = pow(abs(normal),vec3(5.0));
	return weights/max(dot(weights,vec3(1.0)),.0001);
}

vec3 mineral(vec3 point, vec3 normal) {
	vec3 weights = projection_weights(normal);
	return texture(rock_albedo,point.zy).rgb*weights.x
		+ texture(rock_albedo,point.xz).rgb*weights.y
		+ texture(rock_albedo,point.xy).rgb*weights.z;
}

vec3 rock_normal(vec3 point, vec3 normal, float strength) {
	vec3 weights = projection_weights(normal);
	vec2 side = texture(rock_relief,point.zy).rg*2.0-1.0;
	vec2 top = texture(rock_relief,point.xz).rg*2.0-1.0;
	vec2 front = texture(rock_relief,point.xy).rg*2.0-1.0;
	vec3 relief = vec3(0.0,-side.y,side.x)*weights.x+vec3(top.x,0.0,-top.y)*weights.y+vec3(front.x,-front.y,0.0)*weights.z;
	return normalize(normal+strength*(relief-normal*dot(normal,relief)));
}

vec3 painted_rock(vec3 position, vec3 normal, vec3 tint) {
	vec3 point = position*rock_scale;
	vec3 variation = vec3(sin(point.z*.84),sin(point.x*1.2+point.z*.53),cos(point.y*.78));
	vec3 stone = mineral(point+variation*.098,normal);
	float band = sin(point.y*3.3+variation.x+variation.y*.45);
	stone *= .99+.135*band+.107*variation.y;
	float detail = dot(stone,vec3(.25,.65,.10))/.15;
	return tint*mix(1.0,clamp(detail,.18,2.0),rock_strength);
}
