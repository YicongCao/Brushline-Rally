shader_type spatial;
render_mode cull_back, diffuse_burley;
#include "res://assets/shaders/painted_rock.gdshaderinc"

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 normal = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 blocks = mineral(world*.041,normal);
	vec3 strata = mineral(world*vec3(.17,.36,.17),normal);
	float height = world.y+sin(world.x*.019)*1.7+sin(world.z*.032+world.x*.007)*1.3+blocks.r*.73;
	float band = .52+.23*sin(height*1.34)+.17*sin(height*3.7)+.08*sin(height*12.7);
	float seam = 1.0-smoothstep(.0,.055,fract(height*.206));
	vec3 stone = mix(vec3(.195,.058,.031),vec3(.45,.195,.092),band);
	stone = mix(stone,vec3(.58,.36,.20),seam*.32+smoothstep(.58,.85,normal.y)*.48);
	stone *= clamp(.15+strata.g*3.4+blocks.g*2.2,.28,1.78);
	ALBEDO = stone;
	ROUGHNESS = .92;
	SPECULAR = .26;
	NORMAL = mat3(VIEW_MATRIX)*rock_normal(world*vec3(.17,.36,.17),normal,1.35);
}
