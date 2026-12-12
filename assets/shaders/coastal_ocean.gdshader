shader_type spatial;
uniform float cinematic_time = -1.0;
float scene_time() { return cinematic_time >= 0.0 ? cinematic_time : TIME; }
render_mode cull_disabled;
varying vec3 world;
uniform vec3 shallow : source_color = vec3(0.09,0.54,0.53);
uniform vec3 deep : source_color = vec3(0.02,0.19,0.34);
uniform vec3 sun_direction = vec3(-0.4,0.78,-0.48);
uniform float sparkle_strength = 1.9;
float hash21(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float twinkles(vec2 p,float phase){
 vec2 cell=floor(p);
 vec2 offset=fract(p)-.5;
 float seed=hash21(cell);
 float distance_to_center=length(offset);
 float aa=fwidth(distance_to_center);
 float spot=1.0-smoothstep(.035,.13+aa,distance_to_center);
 float pulse=smoothstep(.52,.94,.5+.5*sin(scene_time()*(.65+seed*.9)+seed*37.0+phase));
 float footprint=max(length(dFdx(p)),length(dFdy(p)));
 float resolved=1.0-smoothstep(.25,1.1,footprint);
 return spot*step(.68,seed)*pulse*resolved;
}
void vertex(){ world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
vec2 chop(vec2 point, vec2 frequency, float phase) {
 float wave = dot(point,frequency)+phase;
 float attenuation = 1.0-smoothstep(.4,3.0,fwidth(wave));
 return normalize(frequency)*cos(wave)*attenuation;
}
void fragment(){
 float clock=scene_time();
 vec2 water=world.xz;
 float wave=sin(world.x*0.11+clock*.65)*sin(world.z*.16-clock*.35);
 vec2 swell=chop(water,vec2(.17,.39),clock*1.2)*.043+chop(water,vec2(.83,-.19),clock*1.9)*.026;
 vec2 ripples=chop(water,vec2(2.54,.78),clock*3.26+wave)*.056+chop(water,vec2(-1.52,4.13),clock*4.37)*.029;
 vec2 slope=swell+ripples+chop(water,vec2(7.2,11.7),clock*5.7+wave)*.061;
 vec3 normal=normalize(vec3(slope.x,1.0,slope.y));
 vec3 to_camera=normalize(CAMERA_POSITION_WORLD-world);
 float sun_band=pow(max(0.0,dot(normalize(to_camera.xz),-normalize(sun_direction.xz))),5.0);
 vec2 drift=vec2(sin(scene_time()*.15),cos(scene_time()*.12))*.08;
 vec2 fine=world.xz*.55;
 float fine_footprint=max(length(dFdx(fine)),length(dFdy(fine)));
 float distant_scale=smoothstep(.03,.18,fine_footprint);
 float sparkle=(twinkles(fine+drift,0.0)+twinkles(world.xz*.075+drift,1.7)*.85*distant_scale)*(.5+sun_band*.5);
 float fresnel=pow(1.0-clamp(dot(normal,to_camera),0.0,1.0),4.0);
 float glint=pow(max(0.0,dot(reflect(-sun_direction,normal),to_camera)),88.0);
 float shelf=.41+wave*.11+.25*sin(water.x*.013+sin(water.y*.018));
 ALBEDO=mix(deep,shallow,shelf)*(1.0-.65*fresnel);
 EMISSION=vec3(1.0,.93,.72)*(glint*2.0+sparkle*.45)*sparkle_strength;
 ROUGHNESS=.145+wave*.036; METALLIC=.02; SPECULAR=.34;
 NORMAL=mat3(VIEW_MATRIX)*normal;
}
