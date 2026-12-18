shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normals : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D irradiance : filter_linear,repeat_disable;
uniform sampler2D direction_map : filter_linear,repeat_disable;
uniform bool powered = false;
uniform bool slab = false;
uniform bool floor_tile = false;
varying vec3 world;
varying vec3 face;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 face=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
vec2 atlas(vec2 xy,float z){
 return (vec2(mod(z,20.),floor(z/20.))+(xy*63.+.5)/64.)/vec2(20.,16.);
}
void fragment(){
 vec3 p=clamp((world+vec3(1.6,.1,10.2))/vec3(3.2,3.2,20.4),vec3(0.),vec3(1.));
 float layer=p.z*319.;
 vec2 a=atlas(p.xy,floor(layer)), b=atlas(p.xy,min(319.,floor(layer)+1.));
 vec3 energy=mix(texture(irradiance,a).rgb,texture(irradiance,b).rgb,fract(layer));
 energy *= mix(1.,0.,smoothstep(10.,11.,abs(world.z)));
 if(!powered) energy*=mix(.24,1.,smoothstep(.07,.45,energy.r-energy.g));
 vec3 dir=mix(texture(direction_map,a).rgb,texture(direction_map,b).rgb,fract(layer))*2.-1.;
 vec2 coord=UV;
 if(floor_tile)coord=vec2(world.x,-world.z)/2.8;
 if(slab)coord=vec2((abs(face.x)>.65 ? -world.z*sign(face.x) : world.x)/3.,world.y/3.);
 if(slab && abs(face.y)>.6)coord=world.xz/3.;
 vec3 albedo=texture(base,coord).rgb;
 vec3 maps=texture(orm,coord).rgb;
 vec3 bump=texture(normals,coord).rgb;
 if(slab){
   float grime=texture(base,vec2(world.z*.53,world.y*.079)).r;
   float low=1.-smoothstep(.12,.94,world.y+grime*.42);
   albedo*=mix(vec3(1.),vec3(.34,.49,.43),low*.86);
 }
 float front=max(dot(face,dir),0.);
 ALBEDO=albedo;
 AO=maps.r;
 METALLIC=maps.b;
 ROUGHNESS=max(.085,maps.g);
 NORMAL_MAP=bump;
 NORMAL_MAP_DEPTH=floor_tile?.75:1.1;
 EMISSION=albedo*energy*energy*3.*(.28+.92*front)*maps.r*(1.-maps.b*.48);
 // Analytic reflection of the fixed fluorescent strips beyond the screen edge.
 if(powered && floor_tile && face.y>.98){
   vec3 v=normalize(world-CAMERA_POSITION_WORLD);
   vec3 r=reflect(v,normalize(vec3((bump.r-.5)*.39,1.,(.5-bump.g)*.39)));
   vec2 hit=world.xz+2.67*r.xz/max(r.y,.03);
   float strip=round((hit.y-.5)/4.);
   vec2 dist=max(vec2(0.),abs(vec2(hit.x, hit.y-(strip*4.+.5)))-vec2(.10,.61));
   float blur=.07+maps.g*.81;
   float coat=exp(-dot(dist,dist)/(blur*blur))*pow(1.-maps.g,3.);
   if(abs(strip)<=2. && strip!= -1.) EMISSION+=vec3(.37,.63,.57)*coat*(1.-abs(v.y));
 }
}
