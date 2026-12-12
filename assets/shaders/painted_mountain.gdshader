shader_type spatial;
render_mode cull_disabled;
#include "res://assets/shaders/painted_rock.gdshaderinc"
varying vec3 world;
void vertex() { world=(MODEL_MATRIX*vec4(VERTEX,1)).xyz; }
void fragment() {
 vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0)).xyz);
 vec3 tint=mix(COLOR.rgb,vec3(.14,.132,.112),.78);
 ALBEDO=painted_rock(world,n,tint);
 NORMAL=mat3(VIEW_MATRIX)*rock_normal(world*rock_scale,n,1.1);
 ROUGHNESS=.91;
 SPECULAR=.24;
}
