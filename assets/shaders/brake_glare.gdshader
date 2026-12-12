shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float intensity = 0.0;
varying float visibility;

void vertex() {
	vec3 ray = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	float distance_to_lamp = max(length(ray),.001);
	float facing = dot(normalize(MODEL_MATRIX[2].xyz),ray/distance_to_lamp);
	visibility = smoothstep(.08,.73,facing)*(1.0-smoothstep(28.0,65.0,distance_to_lamp));
	MODELVIEW_MATRIX = mat4(vec4(1,0,0,0),vec4(0,1,0,0),vec4(0,0,1,0),MODELVIEW_MATRIX[3]);
}

void fragment() {
	vec2 point = (UV-.5)*vec2(2.0,1.0);
	float radius = dot(point,point);
	float core = exp(-radius*310.0);
	float halo = exp(-radius*28.0);
	float blade = exp(-abs(point.y)*99.0-abs(point.x)*4.1);
	float feather = 1.0-smoothstep(.36,.5,max(abs(point.y),abs(point.x)*.5));
	ALBEDO = vec3(1.0,.012,.004)*(halo*.54+blade*1.7)+vec3(1.0,.155,.047)*core*2.6;
	ALPHA = intensity*visibility*feather;
}
