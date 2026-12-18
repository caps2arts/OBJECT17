shader_type canvas_item;
uniform bool online = false;
uniform float interference = 0.0;
float noise(vec2 p){
	return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);
}
void fragment(){
	vec2 uv=UV;
	float tick=floor(TIME*18.);
	float grain=noise(floor(uv*vec2(640.,360.))+tick);
	float line=noise(vec2(floor(uv.y*125.),tick));
	uv.x+=(line-.5)*(.001+interference*.06);
	float y=dot(texture(TEXTURE,uv).rgb,vec3(.29,.61,.10));
	float scan=.91+.09*sin(uv.y*360.*3.14159);
	float vignette=1.-.95*dot(uv-.5,uv-.5);
	float signal=online ? pow(y,.8)*1.26+(grain-.5)*.078+grain*interference : .035+grain*.19+line*.045;
	COLOR=vec4(vec3(.71,1.,.90)*signal*scan*vignette,1.);
}
